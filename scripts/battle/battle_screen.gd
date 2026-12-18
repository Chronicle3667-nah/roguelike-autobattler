extends Node2D
## A battle node: runs its waves through the Preparation phase (place,
## summon, evolve, equip, level the leader) and the automatic Battle phase,
## then handles the wave result (reward pick, life loss and retry, draw).

enum Phase { PREPARATION, BATTLE, RESULT }

const PREP_CAMERA := Vector2(0, 225)
## Gate bar height at Normal text size.
const GATE_BAR_HEIGHT := 154.0
const ENEMY_CAMERA := Vector2(0, -225)
const PREP_ZOOM := 1.1
## Battle: both sides fit between the status pill and the Gate bar.
const BATTLE_CAMERA := Vector2(0, 55)
const BATTLE_ZOOM := 1.0
const REWARD_CHOICES := 3

var phase := Phase.PREPARATION
var waves: Array[WaveData] = []
var wave_index := 0
var time_left := -1.0
var gate_offer: Array[MonsterData] = []
var _viewing_enemy := false
var _reward_options: Array = []  # MonsterData or GearData
## Gear dropped by geared enemies during the wave; offered after it.
var _pending_drops: Array[GearData] = []
## Begin battle was pressed and is waiting on a prompt (no double start).
var _starting := false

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
	var mutant := RunState.current_node != null and RunState.current_node.mutant
	waves = WaveFactory.build(RunState.pending_encounter, RunState.act, RunState.depth(), map.theme, RunState.rng, mutant)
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
	GameSettings.text_size_changed.connect(_refresh_ui)
	# Bigger text grows the gate bar: keep the bench in view above it.
	# The side columns can widen too (long synergy names at big text).
	for panel: Control in [hud.gate_bar, hud.get_node("LeftColumn"), hud.get_node("RightColumn")]:
		panel.resized.connect(func() -> void:
			if phase == Phase.PREPARATION and not _viewing_enemy:
				_move_camera(_prep_camera(), _prep_zoom()))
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
	hud.gate_bar.leader_hovered.connect(_on_leader_hovered)
	hud.gate_bar.ultimate_pressed.connect(_try_ultimate)
	hud.gear_panel.gear_drag_started.connect(board.begin_gear_drag)
	hud.gear_panel.item_drag_started.connect(board.begin_gear_drag)
	hud.gear_panel.item_hovered.connect(func(item: ItemData) -> void: hud.inspect_panel.show_item(item))
	hud.gear_panel.combine_requested.connect(_on_combine_requested)
	hud.gear_panel.gear_hovered.connect(_on_gear_hovered)
	hud.gear_panel.unequip_requested.connect(_on_unequip_requested)
	hud.synergy_tracker.synergy_hovered.connect(hud.inspect_panel.show_synergy)
	hud.reward_dialog.reroll_requested.connect(_on_reward_reroll)
	board.rebuild()
	_next_gate_offer()
	_start_preparation()


func _process(delta: float) -> void:
	if phase != Phase.BATTLE:
		return
	_update_ultimate_bar()
	if time_left < 0.0:
		return
	time_left -= delta
	hud.set_timer(maxf(time_left, 0.0))
	if time_left <= 0.0:
		_on_time_up()


# --- Preparation phase ---

func _start_preparation() -> void:
	phase = Phase.PREPARATION
	_viewing_enemy = false
	_move_camera(_prep_camera(), _prep_zoom())
	board.set_battle_mode(false)
	board.show_enemies(waves[wave_index])
	board.refresh()
	hud.set_preparation(true)
	hud.inspect_panel.clear_info()
	hud.set_view_enemy_text(false)
	hud.set_timer(-1.0)
	_refresh_ui()
	_check_leader_evolution()


func _refresh_ui() -> void:
	var roster := RunState.roster
	_update_status()
	hud.synergy_tracker.update_team(roster.fielded())
	hud.gate_bar.show_offer(gate_offer, RunState.gold)
	hud.gate_bar.show_leader(RunState.leader, RunState.leader_progress(), RunState.level_up_cost(), RunState.gold, roster.field_count(), roster.field_cap)
	if phase == Phase.PREPARATION:
		hud.gate_bar.set_ultimate(0.0, false, "Ultimate charges in battle" if RunState.leader.has_ultimate() else "Ultimate at Lv 10", not RunState.leader.has_ultimate())
	hud.gear_panel.show_gear(RunState.gear_inventory, RunState.items)
	board.refresh()


func _update_status() -> void:
	hud.update_status(RunState.lives, RunState.max_lives, _location_text(), _wave_text())


## "Act 1 › Row 3 · Battle" for the status pill.
func _location_text() -> String:
	var row := RunState.current_node.row + 1 if RunState.current_node else 1
	var names := ["Battle", "Elite", "Boss", "Final boss", "Ambush", "Elite ambush"]
	return "Act %d › Row %d · %s" % [RunState.act + 1, row, names[RunState.pending_encounter]]


func _wave_text() -> String:
	var wave := waves[wave_index]
	var tag := ""
	if wave.has_boss:
		tag = " · Boss"
	elif wave.has_elite:
		tag = " · Elite"
	return "Wave %d/%d%s" % [wave_index + 1, waves.size(), tag]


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
		hud.inspect_panel.show_monster(gate_offer[index])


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
	RunState.monsters_summoned += 1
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


func _on_gear_dropped(gear: Resource, unit: MonsterInstance) -> void:
	if gear is ItemData:
		await _use_item(gear, unit)
		_refresh_ui()
		return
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
	if result:
		hud.gear_panel.clear_selection()
	_refresh_ui()


## Inspect panel: hovering keeps the last thing shown (null is ignored).
func _on_unit_hovered(unit: MonsterInstance) -> void:
	if unit == null:
		return
	var own := RunState.roster.units.has(unit) and phase == Phase.PREPARATION
	if unit.is_leader:
		hud.inspect_panel.show_leader(RunState.leader, unit, own)
	else:
		hud.inspect_panel.show_monster(unit.data, unit, own)


func _on_leader_hovered() -> void:
	hud.inspect_panel.show_leader(RunState.leader, RunState.roster.leader(), phase == Phase.PREPARATION)


func _on_gear_hovered(piece: GearData) -> void:
	hud.inspect_panel.show_gear(piece)
	if hud.recipe_menu.visible:
		hud.recipe_menu.show_piece(piece)


## Equipped gear dragged from the inspect panel onto the backpack.
func _on_unequip_requested(unit: MonsterInstance, piece: GearData) -> void:
	if phase != Phase.PREPARATION:
		return
	if not GearIntake.has_room():
		hud.flash_message("The backpack is full")
		return
	RunState.unequip_gear(piece, unit)
	_on_unit_hovered(unit)
	_refresh_ui()


func _on_unit_clicked(unit: MonsterInstance) -> void:
	if phase != Phase.PREPARATION:
		return
	# Actions on a monster: Evolve (with the comparison view), Train and
	# Unequip gear. Mutation items are dragged from the backpack instead.
	var actions: Array[Callable] = []
	var options := PackedStringArray()
	var title := unit.data.display_name
	var body := ""
	var columns := PackedStringArray()
	var column_monsters: Array = []
	if RunState.roster.can_evolve(unit):
		var next := unit.data.next_form
		title = "Evolve %s?" % unit.data.display_name
		body = "Combines 3 copies into 1 %s." % next.display_name
		columns = MonsterInfo.compare_bbcode(unit.data, next)
		column_monsters = [unit.data, next]
		options.append("Evolve")
		actions.append(_evolve_unit.bind(unit))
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
	if unit.is_mutated():
		body += "\n\nMutation: %s's passive (%s)." % [unit.mutation.display_name, unit.mutation.passive.display_name]
	if actions.is_empty():
		return
	options.append("Cancel")
	var answer := await hud.choice_dialog.ask(title, body, options, columns, 0, column_monsters)
	if answer >= 0 and answer < actions.size():
		await actions[answer].call()
		_refresh_ui()


## Evolves `unit`. GDD: when a mutated copy is among the 3, the player picks
## which copy (normal or mutated) becomes the evolved form.
func _evolve_unit(unit: MonsterInstance) -> void:
	var group := RunState.roster.evolution_group(unit)
	var choices: Array[MonsterInstance] = []
	var normal: MonsterInstance
	for copy in group:
		if copy.is_mutated():
			choices.append(copy)
		elif normal == null:
			normal = copy
	if choices.is_empty():
		RunState.evolve(unit)
		return
	if normal:
		choices.push_front(normal)
	var options := PackedStringArray()
	for copy in choices:
		options.append("Mutated copy (%s's passive)" % copy.mutation.display_name if copy.is_mutated() else "Normal copy")
	var answer := await hud.choice_dialog.ask("Which copy evolves?", "The evolved %s keeps the picked copy's mutation, if it has one." % unit.data.next_form.display_name, options)
	if answer >= 0:
		RunState.evolve(unit, choices[answer])


## GDD mutation items, dragged from the backpack onto a monster: before /
## after view, then Confirm. Twist Serum goes on a mutated monster and swaps
## its inherited passive for the other sacrificed monster's. Graft Stone goes
## on the monster that should get a mutation (the leader too) and moves one
## there from a mutated monster.
func _use_item(item: ItemData, unit: MonsterInstance) -> void:
	if phase != Phase.PREPARATION:
		return
	if item.kind == ItemData.Kind.TWIST_SERUM:
		if not unit.is_mutated() or unit.mutation_other == null or unit.mutation_other.passive == null:
			hud.flash_message("Twist Serum only works on a mutated monster with another passive to take")
			return
		var columns := PackedStringArray([
			"[b]Before[/b]\n" + _mutation_line(unit.mutation),
			"[b]After[/b]\n" + _mutation_line(unit.mutation_other)])
		var answer := await hud.choice_dialog.ask("Twist Serum on %s" % unit.data.display_name, "Switch the inherited passive to the other sacrificed monster's.", PackedStringArray(["Confirm", "Cancel"]), columns, 0)
		if answer == 0:
			RunState.twist_mutation(unit)
		return
	if unit.is_mutated():
		hud.flash_message("%s already has a mutation" % unit.data.display_name)
		return
	var sources: Array[MonsterInstance] = []
	var names := PackedStringArray()
	for other in RunState.roster.units:
		if other != unit and other.is_mutated():
			sources.append(other)
			names.append("%s (%s's passive)" % [other.data.display_name, other.mutation.display_name])
	if sources.is_empty():
		hud.flash_message("No mutated monster to take a mutation from")
		return
	var source := sources[0]
	if sources.size() > 1:
		names.append("Cancel")
		var pick := await hud.choice_dialog.ask("Graft Stone", "Move which mutation to %s?" % unit.data.display_name, names)
		if pick < 0 or pick >= sources.size():
			return
		source = sources[pick]
	var columns := PackedStringArray([
		"[b]Before[/b]\n%s: no mutation\n\n%s: %s" % [unit.data.display_name, source.data.display_name, _mutation_line(source.mutation)],
		"[b]After[/b]\n%s: %s\n\n%s: no mutation" % [unit.data.display_name, _mutation_line(source.mutation), source.data.display_name]])
	var answer := await hud.choice_dialog.ask("Graft Stone on %s" % unit.data.display_name, "Move the mutation from %s." % source.data.display_name, PackedStringArray(["Confirm", "Cancel"]), columns, 0)
	if answer == 0:
		RunState.graft_mutation(source, unit)


## "🧬 Kindled Feathers (from Ashwing): +8% attack speed..."
static func _mutation_line(source: MonsterData) -> String:
	return "[color=#b48cff]%s %s[/color] (from %s)\n%s" % [MutationMark.ICON, source.passive.display_name, source.display_name, Readable.format(source.passive.description)]


## Lets the player take a piece of gear off; it returns to the inventory.
func _ask_unequip(unit: MonsterInstance) -> void:
	var options := PackedStringArray()
	for piece in unit.gear:
		options.append(piece.display_name)
	options.append("Cancel")
	var answer := await hud.choice_dialog.ask("Unequip gear", "Take a piece off %s? It goes back to your gear." % unit.data.display_name, options)
	if answer >= 0 and answer < unit.gear.size():
		if not GearIntake.has_room():
			hud.flash_message("The backpack is full")
			return
		RunState.unequip_gear(unit.gear[answer], unit)
		_refresh_ui()


func _on_view_enemy_pressed() -> void:
	_viewing_enemy = not _viewing_enemy
	_move_camera(ENEMY_CAMERA if _viewing_enemy else _prep_camera(), PREP_ZOOM if _viewing_enemy else _prep_zoom())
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
	text += "\n\nTeam passive - %s: %s" % [form.team_bonus_name, Readable.plain(form.team_bonus_description)]
	if form.ultimate:
		text += "\n★ Ultimate (Lv 10) - %s: %s" % [form.ultimate.display_name, Readable.plain(form.ultimate.description)]
	if form.is_support:
		text += "\nCan cast its ultimate from the leader bench."
	return text


# --- Battle phase ---

func _on_ready_pressed() -> void:
	if phase != Phase.PREPARATION or _starting:
		return
	if RunState.roster.fielded().is_empty():
		hud.flash_message("Place at least one monster on the field")
		return
	_starting = true
	for emblem in RunState.reward_top_synergies(RunState.roster.fielded()):
		hud.flash_message("Synergy at its top tier: +%s" % emblem.display_name)
		await GearIntake.receive(emblem, hud.choice_dialog)
	_starting = false
	_refresh_ui()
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
	hud.damage_meter.track(arena.meter)
	if not arena.ultimate_enabled():
		hud.gate_bar.set_ultimate(0.0, false, "Ultimate at Lv 10" if not RunState.leader.has_ultimate() else "Leader must be fielded", true)


## A leader casts its ultimate from the field, or from the leader bench if it is a support form.
func _leader_can_cast(leader: MonsterInstance) -> bool:
	return leader.is_on_field() or RunState.leader.current_form().is_support


func _unhandled_input(event: InputEvent) -> void:
	# Battle: clicking the leader activates its ultimate when the bar is full.
	if phase != Phase.BATTLE or arena.leader_unit == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if get_global_mouse_position().distance_to(arena.leader_unit.position) < 30.0 and _try_ultimate():
			get_viewport().set_input_as_handled()


## GDD: tap the leader portrait or the leader on the board to use the ultimate.
func _try_ultimate() -> bool:
	if phase != Phase.BATTLE or arena.leader_unit == null:
		return false
	var ultimate := RunState.leader.current_form().ultimate
	return ultimate != null and arena.try_cast_ultimate(ultimate)


func _update_ultimate_bar() -> void:
	if not arena.ultimate_enabled() or arena.leader_unit == null or not is_instance_valid(arena.leader_unit):
		return
	var charge := arena.leader_unit.ultimate_progress
	hud.gate_bar.set_ultimate(charge, charge >= 1.0 and arena.leader_unit.alive, "")


func _on_enemy_defeated(spawn: WaveData.EnemySpawn) -> void:
	var balance := GameData.balance
	var gold := balance.gold_per_boss_kill if spawn.is_boss else (balance.gold_per_elite_kill if spawn.is_elite else balance.gold_per_kill)
	if RunState.blessings.has(Blessing.Type.GREED):
		gold += Blessing.GREED_GOLD_PER_KILL
	RunState.add_gold(gold)
	# GDD: beating a mutant elite drops a Twist Serum or a Graft Stone.
	if spawn.is_elite and spawn.instance.is_mutated():
		var kind: ItemData.Kind = ItemData.Kind.TWIST_SERUM if RunState.rng.randf() < 0.5 else ItemData.Kind.GRAFT_STONE
		var item := GameData.item_of_kind(kind)
		RunState.items.append(item)
		hud.flash_message("Dropped: %s" % item.display_name)
	# Geared enemies drop the piece they wear (offered after the wave).
	if not spawn.instance.gear.is_empty():
		_pending_drops.append_array(spawn.instance.gear)
		hud.flash_message("Dropped: %s" % spawn.instance.gear[0].display_name)
		spawn.instance.gear.clear()
	hud.gate_bar.show_offer(gate_offer, RunState.gold)


func _on_time_up() -> void:
	# GDD draw: move on to the next wave, no reward, no life lost, Gold kept.
	phase = Phase.RESULT
	arena.running = false
	RunState.add_progress(arena.stats)
	_end_wave()
	await _receive_drops()
	await hud.choice_dialog.ask("Time's up - draw", "No wave reward. Moving on to the next wave.", PackedStringArray(["Continue"]))
	_advance_wave()


func _on_battle_finished(player_won: bool) -> void:
	phase = Phase.RESULT
	arena.store_enemy_health()
	RunState.add_progress(arena.stats)
	await get_tree().create_timer(0.8).timeout
	_end_wave()
	await _receive_drops()
	if player_won:
		await _wave_won()
	else:
		await _wave_lost()


func _wave_won() -> void:
	var wave := waves[wave_index]
	# GDD: Gold bonus for each wave won (not on a draw or loss).
	RunState.add_gold(GameData.balance.wave_win_gold)
	RunState.waves_won += 1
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
		hud.flash_message("Loot: %s" % loot.display_name)
		await GearIntake.receive(loot, hud.choice_dialog)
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
		lines.append("%s: %s %s" % [piece.display_name, MonsterInfo.stats_text(piece), Readable.plain(piece.description)])
	var answer := await hud.choice_dialog.ask(title, "\n".join(lines), names)
	await GearIntake.receive(choices[clampi(answer, 0, choices.size() - 1)], hud.choice_dialog)
	_refresh_ui()


func _offer_reward(title: String) -> void:
	_roll_reward_options()
	_open_reward(title)
	var choice: Resource = await hud.reward_dialog.picked
	if choice is GearData:
		await GearIntake.receive(choice, hud.choice_dialog)
	elif choice is MonsterData:
		RunState.add_reward_monster(choice)
	_refresh_ui()


## GDD mixed wave reward: each card has a chance to be a component instead of a monster.
func _roll_reward_options() -> void:
	_reward_options.clear()
	for i in REWARD_CHOICES:
		if RunState.rng.randf() < GameData.balance.reward_component_chance:
			_reward_options.append(GameData.random_component(RunState.rng))
		else:
			_reward_options.append(GameData.roll_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.015, 0.25)), true))


func _open_reward(title: String) -> void:
	hud.reward_dialog.open(title, _reward_options, RunState.refresh_cost(), RunState.gold, RunState.roster.free_bench_index() == -1, RewardHints.for_options(_reward_options))


func _on_reward_reroll() -> void:
	if not RunState.pay_refresh():
		return
	_roll_reward_options()
	_open_reward("Pick 1")
	_refresh_ui()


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


## Wave over: the live damage meter keeps its numbers (GDD: it stays open
## after the wave) and they count toward the run's MVP.
func _end_wave() -> void:
	hud.damage_meter.freeze()
	RunState.record_damage(arena.meter)
	arena.clear()


## Gear dropped by geared enemies goes to the backpack (prompt when full).
func _receive_drops() -> void:
	while not _pending_drops.is_empty():
		await GearIntake.receive(_pending_drops.pop_front(), hud.choice_dialog)
	_refresh_ui()


## Bigger text makes the gate bar taller and the side columns wider: the
## board moves up and zooms out to stay in view between them.
func _prep_camera() -> Vector2:
	var zoom_level := _prep_zoom()
	var left: Control = hud.get_node("LeftColumn")
	var right: Control = hud.get_node("RightColumn")
	var view := get_viewport().get_visible_rect().size
	var middle := (left.get_global_rect().end.x + right.get_global_rect().position.x) / 2.0
	var extra := maxf(0.0, hud.gate_bar.size.y - GATE_BAR_HEIGHT)
	# Keep the bench row the same distance above the gate bar as at Normal.
	var bench_screen := view.y / 2.0 + (BoardLayout.BENCH_Y - PREP_CAMERA.y) * PREP_ZOOM - extra
	return Vector2((view.x / 2.0 - middle) / zoom_level, BoardLayout.BENCH_Y - (bench_screen - view.y / 2.0) / zoom_level)


## Zoom that fits the field (and the cap badge on it) between the side columns.
func _prep_zoom() -> float:
	var left: Control = hud.get_node("LeftColumn")
	var right: Control = hud.get_node("RightColumn")
	var room := right.get_global_rect().position.x - left.get_global_rect().end.x
	var needed := BoardView.needed_width()
	# Also fit from the front row's label down to the bench, between the
	# status pill and the gate bar.
	var top: float = hud.get_node("TopPill").get_global_rect().end.y + 8.0
	var bottom: float = hud.gate_bar.get_global_rect().position.y - 8.0
	var span := (BoardLayout.BENCH_Y + BoardLayout.SLOT_RADIUS) - (BoardLayout.FRONT_Y - BoardLayout.SLOT_RADIUS - 22.0)
	return clampf(minf(room / needed, (bottom - top) / span), 0.5, PREP_ZOOM)


func _move_camera(target: Vector2, zoom_level: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(camera, "position", target, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "zoom", Vector2.ONE * zoom_level, 0.35).set_trans(Tween.TRANS_SINE)
