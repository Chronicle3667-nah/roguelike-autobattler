extends Node2D
## A battle node: runs its waves through the Preparation phase (place,
## summon, evolve, equip, level the leader) and the automatic Battle phase,
## then handles the wave result (reward pick, life loss and retry, draw).

enum Phase { PREPARATION, BATTLE, RESULT }

const PREP_CAMERA := Vector2(0, 225)
const ENEMY_CAMERA := Vector2(0, -225)
const PREP_ZOOM := 1.25
const BATTLE_CAMERA := Vector2(0, 40)
const BATTLE_ZOOM := 1.2
const REWARD_CHOICES := 3

var phase := Phase.PREPARATION
var waves: Array[WaveData] = []
var wave_index := 0
var time_left := -1.0
var gate_offer: Array[MonsterData] = []
var _viewing_enemy := false
var _reward_options: Array = []  # MonsterData or GearData

@onready var camera: Camera2D = %Camera
@onready var board: BoardView = %Board
@onready var arena: Arena = %Arena
@onready var hud: BattleHud = %Hud


func _ready() -> void:
	if not RunState.active:
		# Launched directly from the editor: start a test run with the first leader.
		RunState.start_run(GameData.leaders[0])
		RunState.current_node = RunState.act_map.rows[0][0]
	var map := RunState.act_map
	waves = WaveFactory.build(RunState.pending_encounter, RunState.act, RunState.depth(), map.theme, RunState.rng)
	for wave in waves:
		for spawn in wave.enemies:
			MetaProgress.mark_seen(spawn.instance.data)
	board.roster = RunState.roster
	board.is_over_sell_area = hud.is_over_sell_area
	board.unit_hovered.connect(_on_unit_hovered)
	board.unit_clicked.connect(_on_unit_clicked)
	board.sell_requested.connect(_on_sell_requested)
	board.gear_dropped.connect(_on_gear_dropped)
	board.board_changed.connect(_refresh_ui)
	arena.finished.connect(_on_battle_finished)
	arena.enemy_defeated.connect(_on_enemy_defeated)
	hud.ready_pressed.connect(_on_ready_pressed)
	hud.view_enemy_pressed.connect(_on_view_enemy_pressed)
	hud.gate_bar.summon_pressed.connect(_on_summon_pressed)
	hud.gate_bar.refresh_pressed.connect(_on_refresh_pressed)
	hud.gate_bar.upgrade_pressed.connect(_on_upgrade_pressed)
	hud.gate_bar.lock_toggled.connect(_on_lock_toggled)
	hud.gate_bar.offer_hovered.connect(_on_offer_hovered)
	hud.gate_bar.offer_unhovered.connect(_on_offer_unhovered)
	hud.gear_panel.gear_drag_started.connect(board.begin_gear_drag)
	hud.gear_panel.combine_requested.connect(_on_combine_requested)
	hud.reward_dialog.picked.connect(_on_reward_picked)
	hud.reward_dialog.reroll_requested.connect(_on_reward_reroll)
	board.rebuild()
	_next_gate_offer()
	_start_preparation()


func _process(delta: float) -> void:
	if phase != Phase.BATTLE or time_left < 0.0:
		return
	time_left -= delta
	hud.set_timer(maxf(time_left, 0.0))
	if time_left <= 0.0:
		_on_time_up()


# --- Preparation phase ---

func _start_preparation() -> void:
	phase = Phase.PREPARATION
	_viewing_enemy = false
	_move_camera(PREP_CAMERA, PREP_ZOOM)
	board.set_battle_mode(false)
	board.show_enemies(waves[wave_index])
	board.refresh()
	hud.set_preparation(true)
	hud.set_view_enemy_text(false)
	hud.set_timer(-1.0)
	_refresh_ui()
	_check_leader_evolution()


func _refresh_ui() -> void:
	var roster := RunState.roster
	hud.update_status(RunState.gold, RunState.lives, RunState.max_lives, _wave_text())
	hud.update_field_cap(roster.field_count(), roster.field_cap)
	hud.synergy_tracker.update_team(roster.fielded())
	hud.gate_bar.show_offer(gate_offer, RunState.gold)
	hud.gate_bar.show_leader(RunState.leader, RunState.leader_progress(), RunState.level_up_cost(), RunState.gold)
	hud.gear_panel.show_gear(RunState.gear_inventory)
	board.refresh()


func _wave_text() -> String:
	var wave := waves[wave_index]
	var tag := ""
	if wave.has_boss:
		tag = " - Boss"
	elif wave.has_elite:
		tag = " - Elite"
	return "Act %d  ·  Wave %d / %d%s" % [RunState.act + 1, wave_index + 1, waves.size(), tag]


## GDD Gate lock: a locked offer is kept for the next Preparation phase
## (also in the next battle node); otherwise a new offer is rolled.
func _next_gate_offer() -> void:
	if RunState.gate_locked:
		RunState.gate_locked = false
		gate_offer = RunState.locked_gate_offer
	else:
		_roll_gate_offer()
	hud.gate_bar.set_locked(false)


func _on_lock_toggled(locked: bool) -> void:
	RunState.gate_locked = locked
	# Same array, so later summons and refreshes stay in the locked offer.
	RunState.locked_gate_offer = gate_offer


## GDD synergy preview: hovering a Gate card shows which synergies it raises.
func _on_offer_hovered(index: int) -> void:
	if phase == Phase.PREPARATION and gate_offer[index]:
		hud.synergy_tracker.update_team(RunState.roster.fielded(), gate_offer[index])


func _on_offer_unhovered() -> void:
	hud.synergy_tracker.update_team(RunState.roster.fielded())


func _roll_gate_offer() -> void:
	gate_offer.clear()
	for i in GateBar.OFFER_SIZE:
		var monster := GameData.roll_gate_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.01, 0.15)), RunState.gate_unlocked_forms)
		gate_offer.append(monster)
		MetaProgress.mark_seen(monster)


func _on_summon_pressed(index: int) -> void:
	var monster := gate_offer[index]
	if monster == null or RunState.gold < monster.summon_price:
		return
	if RunState.roster.free_bench_index() == -1:
		hud.flash_message("Bench is full")
		return
	RunState.spend_gold(monster.summon_price)
	RunState.add_monster(monster)
	gate_offer[index] = null
	_refresh_ui()


func _on_refresh_pressed() -> void:
	if RunState.pay_refresh():
		_roll_gate_offer()
		_refresh_ui()


func _on_upgrade_pressed() -> void:
	if RunState.level_up():
		_refresh_ui()
		_check_leader_evolution()


func _on_sell_requested(unit: MonsterInstance) -> void:
	RunState.sell(unit)
	_refresh_ui()


func _on_gear_dropped(gear: GearData, unit: MonsterInstance) -> void:
	if not RunState.equip_gear(gear, unit):
		hud.flash_message("No free gear slot")
	_refresh_ui()


func _on_combine_requested(indices: Array[int]) -> void:
	var pieces: Array[GearData] = []
	for i in indices:
		pieces.append(RunState.gear_inventory[i])
	var recipe := GameData.find_recipe(pieces)
	var choice := -1
	if recipe and recipe.has_effect(GearData.Effect.SECOND_CLASS):
		var names := PackedStringArray()
		for key in GameEnums.MonsterClass.keys():
			names.append(key.capitalize())
		choice = await hud.choice_dialog.ask("Class Emblem", "Choose the class this emblem grants.", names)
	elif recipe == null and GameData.is_element_emblem_recipe(pieces):
		var names := PackedStringArray()
		for key in GameEnums.Element.keys():
			names.append(key.capitalize())
		choice = await hud.choice_dialog.ask("Element Emblem", "Choose the element this emblem grants.", names)
	var result := RunState.combine_gear(indices, choice)
	hud.flash_message("Crafted %s" % result.display_name if result else "No recipe for these pieces")
	_refresh_ui()


func _on_unit_hovered(unit: MonsterInstance) -> void:
	hud.show_info(MonsterInfo.describe(unit.data, unit) if unit else "")


func _on_unit_clicked(unit: MonsterInstance) -> void:
	if phase != Phase.PREPARATION:
		return
	# Actions on a monster: Evolve (with the comparison view), Train, Unequip gear.
	var actions: Array[Callable] = []
	var options := PackedStringArray()
	var title := unit.data.display_name
	var body := ""
	var columns := PackedStringArray()
	if RunState.roster.can_evolve(unit):
		var next := unit.data.next_form
		title = "Evolve %s?" % unit.data.display_name
		body = "Combines 3 copies into 1 %s." % next.display_name
		columns = PackedStringArray(["Current\n\n" + MonsterInfo.describe(unit.data), "Evolved\n\n" + MonsterInfo.describe(next)])
		options.append("Evolve")
		actions.append(func() -> void: RunState.evolve(unit))
	var cost := RunState.training_cost(unit)
	if cost >= 0:
		options.append("Train +%d%% (%d Gold)" % [roundi(GameData.balance.training_percent), cost])
		actions.append(func() -> void:
			if not RunState.train(unit):
				hud.flash_message("Not enough Gold"))
		if body == "":
			body = "Training: +%d%% all stats for the run, up to %d times (trained %d)." % [roundi(GameData.balance.training_percent), GameData.balance.training_costs.size(), unit.training]
	if not unit.gear.is_empty():
		options.append("Unequip gear")
		actions.append(_ask_unequip.bind(unit))
	if actions.is_empty():
		return
	options.append("Cancel")
	var answer := await hud.choice_dialog.ask(title, body, options, columns)
	if answer >= 0 and answer < actions.size():
		await actions[answer].call()
		_refresh_ui()


## Lets the player take a piece of gear off; it returns to the inventory.
func _ask_unequip(unit: MonsterInstance) -> void:
	var options := PackedStringArray()
	for piece in unit.gear:
		options.append(piece.display_name)
	options.append("Cancel")
	var answer := await hud.choice_dialog.ask("Unequip gear", "Take a piece off %s? It goes back to your gear." % unit.data.display_name, options)
	if answer >= 0 and answer < unit.gear.size():
		RunState.unequip_gear(unit.gear[answer], unit)
		_refresh_ui()


func _on_view_enemy_pressed() -> void:
	_viewing_enemy = not _viewing_enemy
	_move_camera(ENEMY_CAMERA if _viewing_enemy else PREP_CAMERA, PREP_ZOOM)
	hud.set_view_enemy_text(_viewing_enemy)


## Asks for the branch when a leader evolution is ready (level and condition met).
func _check_leader_evolution() -> void:
	var leader := RunState.leader
	var pending := RunState.pending_leader_evolution()
	if pending == 0:
		return
	var options: PackedStringArray
	var columns: PackedStringArray
	var data := leader.data
	if pending == 2:
		options = PackedStringArray(["Melee branch", "Ranged branch"])
		columns = PackedStringArray([_form_text(data.melee_form), _form_text(data.ranged_form)])
	else:
		var melee := leader.first_branch == LeaderState.FirstBranch.MELEE
		options = PackedStringArray(["Attack version", "Support version"])
		columns = PackedStringArray([
			_form_text(data.melee_fighter_form if melee else data.ranged_fighter_form),
			_form_text(data.melee_support_form if melee else data.ranged_support_form)])
	var answer := await hud.choice_dialog.ask("%s can evolve!" % leader.current_form().monster.display_name, "Choose its evolution path.", options, columns)
	RunState.evolve_leader(answer + 1)
	_refresh_ui()
	# GDD leader milestone: each evolution gives a gear pick matched to the branch.
	var melee := leader.first_branch == LeaderState.FirstBranch.MELEE
	var ids: Array[StringName] = GameData.MELEE_COMPONENTS if melee else GameData.RANGED_COMPONENTS
	await _pick_gear("Evolution gift: pick a %s piece" % ("melee" if melee else "ranged"), GameData.gear_choices(RunState.rng, 1, GameData.balance.gear_pick_choices, ids))
	# Both evolutions can be ready at once (e.g. levels bought before the condition was met).
	_check_leader_evolution()


func _form_text(form: LeaderFormData) -> String:
	var text := MonsterInfo.describe(form.monster)
	text += "\n\nTeam passive - %s: %s" % [form.team_bonus_name, form.team_bonus_description]
	if form.ultimate:
		text += "\nUltimate (Lv 10) - %s: %s" % [form.ultimate.display_name, form.ultimate.description]
	if form.is_support:
		text += "\nCan cast its ultimate from the leader bench."
	return text


# --- Battle phase ---

func _on_ready_pressed() -> void:
	if phase != Phase.PREPARATION:
		return
	if RunState.roster.fielded().is_empty():
		hud.flash_message("Place at least one monster on the field")
		return
	for emblem in RunState.reward_top_synergies(RunState.roster.fielded()):
		hud.flash_message("Synergy at its top tier: +%s" % emblem.display_name)
	phase = Phase.BATTLE
	hud.set_preparation(false)
	board.set_battle_mode(true)
	_move_camera(BATTLE_CAMERA, BATTLE_ZOOM)
	var wave := waves[wave_index]
	time_left = wave.time_limit if wave.timed else -1.0
	hud.set_timer(time_left)
	var leader := RunState.roster.leader()
	arena.blessings = RunState.blessings
	arena.enemy_hp_multiplier = Ascension.enemy_hp_multiplier(RunState.ascension_level)
	arena.start(RunState.roster.fielded(), wave, RunState.team_forms(), leader, RunState.leader.has_ultimate() and _leader_can_cast(leader))


## A leader casts its ultimate from the field, or from the leader bench if it is a support form.
func _leader_can_cast(leader: MonsterInstance) -> bool:
	return leader.is_on_field() or RunState.leader.current_form().is_support


func _unhandled_input(event: InputEvent) -> void:
	# Battle: clicking the leader activates its ultimate when the bar is full.
	if phase != Phase.BATTLE or arena.leader_unit == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if get_global_mouse_position().distance_to(arena.leader_unit.position) < 30.0:
			var ultimate := RunState.leader.current_form().ultimate
			if ultimate and arena.try_cast_ultimate(ultimate):
				get_viewport().set_input_as_handled()


func _on_enemy_defeated(spawn: WaveData.EnemySpawn) -> void:
	var balance := GameData.balance
	var gold := balance.gold_per_boss_kill if spawn.is_boss else (balance.gold_per_elite_kill if spawn.is_elite else balance.gold_per_kill)
	if RunState.blessings.has(Blessing.Type.GREED):
		gold += Blessing.GREED_GOLD_PER_KILL
	RunState.add_gold(gold)
	# Geared enemies drop the piece they wear.
	if not spawn.instance.gear.is_empty():
		RunState.gear_inventory.append_array(spawn.instance.gear)
		hud.flash_message("Dropped: %s" % spawn.instance.gear[0].display_name)
		spawn.instance.gear.clear()
	hud.update_status(RunState.gold, RunState.lives, RunState.max_lives, _wave_text())


func _on_time_up() -> void:
	# GDD draw: move on to the next wave, no reward, no life lost, Gold kept.
	phase = Phase.RESULT
	arena.running = false
	RunState.add_progress(arena.stats)
	var meter := arena.meter
	arena.clear()
	await _show_damage_meter(meter)
	await hud.choice_dialog.ask("Time's up - draw", "No wave reward. Moving on to the next wave.", PackedStringArray(["Continue"]))
	_advance_wave()


func _on_battle_finished(player_won: bool) -> void:
	phase = Phase.RESULT
	arena.store_enemy_health()
	RunState.add_progress(arena.stats)
	await get_tree().create_timer(0.8).timeout
	var meter := arena.meter
	arena.clear()
	await _show_damage_meter(meter)
	if player_won:
		await _wave_won()
	else:
		await _wave_lost()


func _wave_won() -> void:
	var wave := waves[wave_index]
	# GDD: Gold bonus for each wave won (not on a draw or loss).
	RunState.add_gold(GameData.balance.wave_win_gold)
	# Elite wave bonus: extra Gold, a gear component and an extra monster pick.
	var balance := GameData.balance
	var rng := RunState.rng
	if wave.has_elite and RunState.pending_encounter == WaveFactory.Encounter.ELITE:
		# GDD elite drop: Gold, a component picked from 3, and an extra monster pick.
		RunState.add_gold(balance.elite_wave_bonus_gold)
		await _pick_gear("Elite defeated! +%d Gold. Pick a component" % balance.elite_wave_bonus_gold, GameData.gear_choices(rng, 1, balance.gear_pick_choices))
		await _offer_reward("Elite reward: pick 1")
	elif wave.has_boss and RunState.pending_encounter == WaveFactory.Encounter.ACT_BOSS:
		# GDD boss chest (acts 1 and 2): a tier 2 piece picked from 3.
		await _pick_gear("Boss chest: pick a tier 2 piece", GameData.gear_choices(rng, 2, balance.gear_pick_choices))
	elif not wave.has_elite and not wave.has_boss and rng.randf() < balance.wave_loot_chance:
		# GDD loot drop: a normal wave won may also drop a component.
		var loot := GameData.random_component(rng)
		RunState.gear_inventory.append(loot)
		hud.flash_message("Loot: %s" % loot.display_name)
	await _offer_reward("Wave cleared! Pick 1")
	_advance_wave()


## Shows `choices` and adds the picked piece to the gear inventory.
func _pick_gear(title: String, choices: Array[GearData]) -> void:
	if choices.is_empty():
		return
	var names := PackedStringArray()
	var lines := PackedStringArray()
	for piece in choices:
		names.append(piece.display_name)
		lines.append("%s: %s %s" % [piece.display_name, MonsterInfo.stats_text(piece), piece.description])
	var answer := await hud.choice_dialog.ask(title, "\n".join(lines), names)
	RunState.gear_inventory.append(choices[clampi(answer, 0, choices.size() - 1)])
	_refresh_ui()


func _offer_reward(title: String) -> void:
	_roll_reward_options()
	_open_reward(title)
	await hud.reward_dialog.picked


## GDD mixed wave reward: each card has a chance to be a component instead of a monster.
func _roll_reward_options() -> void:
	_reward_options.clear()
	for i in REWARD_CHOICES:
		if RunState.rng.randf() < GameData.balance.reward_component_chance:
			_reward_options.append(GameData.random_component(RunState.rng))
		else:
			_reward_options.append(GameData.roll_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.015, 0.25)), true))


func _open_reward(title: String) -> void:
	hud.reward_dialog.open(title, _reward_options, RunState.refresh_cost(), RunState.gold, RunState.roster.free_bench_index() == -1)


func _on_reward_reroll() -> void:
	if not RunState.pay_refresh():
		return
	_roll_reward_options()
	_open_reward("Pick 1")
	_refresh_ui()


func _on_reward_picked(choice: Resource) -> void:
	if choice is GearData:
		RunState.gear_inventory.append(choice)
	elif choice is MonsterData:
		RunState.add_reward_monster(choice)


func _wave_lost() -> void:
	if RunState.lose_life():
		await hud.choice_dialog.ask("Wave lost", "-1 life. Your team is fully healed. Defeated enemies stay dead and survivors keep their damage.", PackedStringArray(["Retry wave"]))
		_start_preparation()
		return
	if RunState.can_continue():
		var cost := GameData.balance.continue_cost
		var answer := await hud.choice_dialog.ask("Out of lives", "Pay %d Summoner Essence to continue with %d lives? (once per run)" % [cost, GameData.balance.continue_lives], PackedStringArray(["Continue (%d Essence)" % cost, "End run"]))
		if answer == 0 and RunState.use_continue():
			_start_preparation()
			return
	else:
		await hud.choice_dialog.ask("Out of lives", "The run is over.", PackedStringArray(["Return to the village"]))
	RunState.end_run(false)


func _advance_wave() -> void:
	wave_index += 1
	if wave_index >= waves.size():
		RunState.complete_node()
		return
	_next_gate_offer()
	_start_preparation()


## GDD wave damage meter: each monster's damage dealt, damage taken and
## healing done in the wave that just ended.
func _show_damage_meter(meter: Dictionary) -> void:
	if meter.is_empty():
		return
	var units := meter.keys()
	units.sort_custom(func(a: MonsterInstance, b: MonsterInstance) -> bool: return meter[a].dealt > meter[b].dealt)
	var names := PackedStringArray()
	var numbers := PackedStringArray()
	for unit: MonsterInstance in units:
		var entry: Dictionary = meter[unit]
		names.append(unit.data.display_name)
		numbers.append("Dealt %d   Taken %d   Healed %d" % [entry.dealt, entry.taken, entry.healed])
	await hud.choice_dialog.ask("Wave damage", "", PackedStringArray(["Continue"]), PackedStringArray(["\n".join(names), "\n".join(numbers)]))


func _move_camera(target: Vector2, zoom_level: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(camera, "position", target, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "zoom", Vector2.ONE * zoom_level, 0.35).set_trans(Tween.TRANS_SINE)
