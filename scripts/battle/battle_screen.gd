extends Node2D
## A battle node: runs its waves through the Preparation phase (place,
## summon, evolve, equip, level the leader) and the automatic Battle phase,
## then handles the wave result (reward pick, life loss and retry, draw).

enum Phase { PREPARATION, BATTLE, RESULT }

## Gate bar height at Normal text size.
## Battle: both sides fit between the status pill and the Gate bar.
const CUTSCENE_SCENE := preload("res://scenes/battle/ultimate_cutscene.tscn")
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
## Gear pieces geared enemies dropped in this node (GDD round 6: at most 1).
var _node_drops := 0
## Lives lost in this node, and whether the leader ended the last wave
## alive on the field (Mythic Trial tasks).
var _lives_lost_here := 0
var _leader_alive_end := false
## Backpack index of the gear piece being dragged (-1: none, or an item).
var _drag_index := -1
## Gold / red outline and result tip while dragging gear over gear.
var _combine_preview: CombinePreview

@onready var camera: Camera2D = %Camera
@onready var board: BoardView = %Board
@onready var arena: Arena = %Arena
@onready var hud: BattleHud = %Hud


func _ready() -> void:
	if not RunState.active:
		# Launched directly from the editor: start a test run with the first leader.
		RunState.start_run(GameData.leaders[0])
		RunState.current_node = RunState.act_map.rows[0][0]
	# GDD step 2: the whole team is full again at each node.
	RunState.roster.heal_all()
	var map := RunState.act_map
	var mutant := RunState.current_node != null and RunState.current_node.mutant
	waves = WaveFactory.build(RunState.pending_encounter, RunState.act, RunState.depth(), map.theme, RunState.rng, mutant, RunState.threat_multiplier())
	RunLog.add("Battle: Threat %d (enemies x%.2f)" % [RunState.threat_score(), RunState.threat_multiplier()])
	for wave in waves:
		for spawn in wave.enemies:
			MetaProgress.mark_seen(spawn.instance.data)
	board.roster = RunState.roster
	board.is_over_sell_area = hud.is_over_sell_area
	board.tray_room = func() -> Rect2:
		var left: Control = hud.get_node("LeftColumn")
		var right: Control = hud.get_node("RightColumn")
		var x0 := left.get_global_rect().end.x + 8.0
		var x1 := right.get_global_rect().position.x - 8.0
		var bottom := hud.gate_bar.get_global_rect().position.y
		return Rect2(x0, bottom - BoardView.tray_height(), x1 - x0, BoardView.tray_height())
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
	arena.cutscene = CUTSCENE_SCENE.instantiate()
	add_child(arena.cutscene)
	hud.gear_panel.gear_drag_started.connect(func(piece: GearData, index: int) -> void:
		_drag_index = index
		board.begin_gear_drag(piece))
	hud.gear_panel.item_drag_started.connect(func(item: ItemData) -> void:
		_drag_index = -1
		board.begin_gear_drag(item))
	hud.gear_panel.item_hovered.connect(func(item: ItemData) -> void: hud.inspect_panel.show_item(item))
	hud.gear_panel.combine_requested.connect(_on_backpack_combine)
	hud.inspect_panel.gear_combine_requested.connect(_combine)
	board.gear_drag_moved.connect(func(_gear: Resource) -> void: _update_combine_hover())
	_combine_preview = CombinePreview.new()
	hud.add_child(_combine_preview)
	hud.gear_panel.gear_hovered.connect(_on_gear_hovered)
	hud.gear_panel.unequip_requested.connect(_on_unequip_requested)
	hud.gear_panel.discard_requested.connect(_discard_gear)
	hud.synergy_tracker.synergy_hovered.connect(hud.inspect_panel.show_synergy)
	hud.reward_dialog.reroll_requested.connect(_on_reward_reroll)
	board.rebuild()
	_next_gate_offer()
	_start_preparation()


func _process(delta: float) -> void:
	if phase == Phase.PREPARATION:
		# Equipped gear dragged from the inspect panel (Godot drag-and-drop).
		_update_combine_hover()
	if phase != Phase.BATTLE:
		return
	_update_ultimate_bar()
	if time_left < 0.0 or arena.is_frozen():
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
	hud.synergy_tracker.update_team(roster.fighting())
	hud.gate_bar.show_offer(gate_offer, RunState.gold)
	hud.gate_bar.show_leader(RunState.leader, RunState.leader_progress(), RunState.level_up_cost(), RunState.gold, roster.field_count(), roster.field_cap)
	if phase == Phase.PREPARATION:
		hud.gate_bar.set_ultimate(0.0, false, "Ultimate charges in battle" if RunState.leader.has_ultimate() else "Ultimate at Lv 10", not RunState.leader.has_ultimate())
	hud.gear_panel.show_gear(RunState.gear_inventory, RunState.items)
	hud.gear_panel.show_bag(RunState.bag)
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
		hud.synergy_tracker.update_team(RunState.roster.fighting(), gate_offer[index])
		hud.inspect_panel.show_monster(gate_offer[index])


func _on_offer_unhovered() -> void:
	hud.synergy_tracker.update_team(RunState.roster.fighting())


func _roll_gate_offer() -> void:
	gate_offer.clear()
	for i in GateBar.OFFER_SIZE:
		var monster := GameData.roll_gate_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.01, 0.15)), RunState.act)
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
	RunState.add_monster(monster, "Gate")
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
	var index := _drag_index
	_drag_index = -1
	_combine_preview.hide_preview()
	if gear is ItemData:
		if unit:
			await _use_item(gear, unit)
			_refresh_ui()
		return
	if hud.gear_panel.discard_at(get_viewport().get_mouse_position()):
		await _discard_gear(null, gear)
		return
	# GDD drag-to-combine: onto a backpack piece, an equipped piece in the
	# inspect panel, or a monster holding a piece it combines with.
	var target := _combine_target(get_viewport().get_mouse_position(), null, index)
	if not target.is_empty():
		if await _combine(null, index, target.unit, target.index) or not target.token:
			# Combined, or no recipe on a gear slot: the piece goes back.
			return
	if unit == null:
		return
	if not RunState.equip_gear(gear, unit):
		hud.flash_message("No free gear slot")
	_refresh_ui()


## Backpack discard zone: throws a piece away for no Gold, after a confirm.
## `unit` null = a backpack piece; otherwise a piece equipped on it.
func _discard_gear(unit: MonsterInstance, piece: GearData) -> void:
	if phase != Phase.PREPARATION or piece == null:
		return
	var answer := await hud.choice_dialog.ask_cards("Discard %s?" % piece.display_name, "It's gone for good and gives no Gold. Sell gear in a shop to get Gold.", [piece], PackedStringArray(["Discard", "Cancel"]))
	if answer != 0:
		return
	if unit:
		unit.gear.erase(piece)
	else:
		RunState.gear_inventory.erase(piece)
	RunState.roster.changed.emit()
	_refresh_ui()


## Equipped gear dropped on a backpack piece: combines with it, or (no
## recipe) is unequipped as usual.
func _on_backpack_combine(source_unit: MonsterInstance, source_index: int, target_index: int) -> void:
	if await _combine(source_unit, source_index, null, target_index):
		return
	if source_index < source_unit.gear.size():
		_on_unequip_requested(source_unit, source_unit.gear[source_index])


## A null unit is the backpack.
func _gear_piece(unit: MonsterInstance, index: int) -> GearData:
	var list: Array[GearData] = unit.gear if unit else RunState.gear_inventory
	return list[index] if index >= 0 and index < list.size() else null


## The gear the pointer is over for a combine: a backpack piece, an own
## equipped piece in the inspect panel or, for a backpack drag, an own
## monster holding a piece the dragged one combines with (TFT style).
## Returns {unit, index, rect, token}, or {} when there is none.
func _combine_target(screen_pos: Vector2, source_unit: MonsterInstance, source_index: int) -> Dictionary:
	var slot := hud.gear_panel.slot_at(screen_pos)
	if slot >= 0:
		return {unit = null, index = slot, rect = hud.gear_panel.slot_rect(slot), token = false}
	var chip := hud.inspect_panel.gear_chip_at(screen_pos)
	if chip:
		return {unit = chip.unit, index = chip.index, rect = chip.get_global_rect(), token = false}
	var source := _gear_piece(source_unit, source_index)
	if source_unit == null and source:
		var unit := board.unit_at(board.get_global_mouse_position())
		if unit:
			for i in unit.gear.size():
				if RunState.combine_result(source, unit.gear[i]):
					return {unit = unit, index = i, rect = board.token_screen_rect(unit), token = true}
	return {}


## Outline and result tip for the piece being dragged (backpack drag or an
## equipped piece dragged from the inspect panel).
func _update_combine_hover() -> void:
	var source_unit: MonsterInstance = null
	var source_index := _drag_index
	var viewport := get_viewport()
	if source_index < 0 and viewport.gui_is_dragging():
		var data: Variant = viewport.gui_get_drag_data()
		if data is Dictionary and data.get("type") == "equipped_gear":
			source_unit = data.unit
			source_index = data.index
	var source := _gear_piece(source_unit, source_index)
	var target := {} if source == null else _combine_target(viewport.get_mouse_position(), source_unit, source_index)
	if target.is_empty() or (target.unit == source_unit and target.index == source_index):
		_combine_preview.hide_preview()
		return
	var result := RunState.combine_result(source, _gear_piece(target.unit, target.index))
	if result:
		_combine_preview.show_result(target.rect, result, _emblem_note(result))
	else:
		_combine_preview.show_refused(target.rect)


## Emblems are picked on combine; the tip names the choice.
static func _emblem_note(result: GearData) -> String:
	if result.recipe_any_three_same:
		return "Element Emblem (choose the element)"
	if result.has_effect(GearData.Effect.SECOND_CLASS):
		return "Class Emblem (choose the class)"
	return ""


## GDD drag-to-combine: the source piece combines onto the target piece; the
## result takes the target's place (equipped on a monster, or in the
## backpack). Returns false when no recipe matches.
func _combine(source_unit: MonsterInstance, source_index: int, target_unit: MonsterInstance, target_index: int) -> bool:
	_combine_preview.hide_preview()
	if phase != Phase.PREPARATION:
		return false
	var source := _gear_piece(source_unit, source_index)
	var target := _gear_piece(target_unit, target_index)
	if source == null or target == null or (source_unit == target_unit and source_index == target_index):
		return false
	var result := RunState.combine_result(source, target)
	if result == null:
		hud.flash_message("No recipe")
		return false
	var choice := -1
	if result.has_effect(GearData.Effect.SECOND_CLASS):
		var names := PackedStringArray()
		for key in GameEnums.MonsterClass.keys():
			names.append(key.capitalize())
		choice = await hud.choice_dialog.ask("Class Emblem", "Choose the class this emblem grants.", names)
	elif result.recipe_any_three_same:
		var names := PackedStringArray()
		for key in GameEnums.Element.keys():
			names.append(key.capitalize())
		choice = await hud.choice_dialog.ask("Element Emblem", "Choose the element this emblem grants.", names)
	var made := RunState.combine_pieces(source_unit, source_index, target_unit, target_index, choice)
	if made == null:
		return false
	hud.flash_message("Crafted %s" % made.display_name)
	_refresh_ui()
	# The target moved up one if the source sat before it in the same list.
	var at := target_index - (1 if source_unit == target_unit and source_index < target_index else 0)
	if target_unit:
		_on_unit_hovered(target_unit)
		board.flash_unit(target_unit)
		hud.inspect_panel.flash_gear(target_unit, at)
	else:
		hud.gear_panel.flash_slot(at)
	return true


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
	# Click menu: Evolve when 3 copies are on the team (free, as always) and
	# Unequip gear. Paid upgrades (Training, single Evolve, Mutate) are shop
	# only (Chronicle).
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
	if not unit.gear.is_empty():
		options.append("Unequip gear")
		actions.append(_ask_unequip.bind(unit))
	if unit.is_mutated():
		body += "\n\nMutation: %s's passive (%s)." % [unit.mutation.display_name, unit.mutation.passive.display_name]
	if actions.is_empty():
		return
	options.append("Cancel")
	var answer := await hud.choice_dialog.ask(title, body.strip_edges(), options, columns, 0, column_monsters)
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
	if item.is_healing():
		if await _use_healing(item, unit):
			RunState.bag.erase(item)
		return
	if item.kind == ItemData.Kind.TWIST_SERUM:
		if not unit.is_mutated() or unit.mutation_other == null or unit.mutation_other.passive == null:
			hud.flash_message("Twist Serum only works on a mutated monster with another passive to take")
			return
		var columns := PackedStringArray([
			"[b]Before[/b]\n" + _mutation_line(unit.mutation),
			"[b]After[/b]\n" + _mutation_line(unit.mutation_other)])
		var answer := await hud.choice_dialog.ask("Twist Serum on %s" % unit.data.display_name, "Switch the inherited passive to the other sacrificed monster's.", PackedStringArray(["Confirm", "Cancel"]), columns, 0, [unit.mutation, unit.mutation_other])
		if answer == 0:
			RunState.twist_mutation(unit)
		return
	if unit.is_mutated():
		hud.flash_message("%s already has a mutation" % unit.data.display_name)
		return
	var sources: Array[MonsterInstance] = []
	var cards: Array = []
	var hints := PackedStringArray()
	for other in RunState.roster.units:
		if other != unit and other.is_mutated():
			sources.append(other)
			cards.append(other.data)
			hints.append("%s's passive: %s" % [other.mutation.display_name, other.mutation.passive.display_name])
	if sources.is_empty():
		hud.flash_message("No mutated monster to take a mutation from")
		return
	var source := sources[0]
	if sources.size() > 1:
		var pick := await hud.choice_dialog.ask_cards("Graft Stone", "Move which mutation to %s?" % unit.data.display_name, cards, PackedStringArray(["Cancel"]), true, -1, hints)
		if pick < 0 or pick >= sources.size():
			return
		source = sources[pick]
	var columns := PackedStringArray([
		"[b]Before[/b]\n%s: no mutation\n\n%s: %s" % [unit.data.display_name, source.data.display_name, _mutation_line(source.mutation)],
		"[b]After[/b]\n%s: %s\n\n%s: no mutation" % [unit.data.display_name, _mutation_line(source.mutation), source.data.display_name]])
	var answer := await hud.choice_dialog.ask("Graft Stone on %s" % unit.data.display_name, "Move the mutation from %s." % source.data.display_name, PackedStringArray(["Confirm", "Cancel"]), columns, 0, [source.data, unit.data])
	if answer == 0:
		RunState.graft_mutation(source, unit)


## GDD healing items, between waves (the Preparation phase). Potion and
## Revive Ember act on `unit`; Mending Mist asks for a row or the whole
## team. Returns true when the item was used (nothing is spent otherwise).
func _use_healing(item: ItemData, unit: MonsterInstance) -> bool:
	var balance := GameData.balance
	var roster := RunState.roster
	match item.kind:
		ItemData.Kind.POTION:
			if unit.is_dead():
				hud.flash_message("%s has fallen: use a Revive Ember" % unit.data.display_name)
				return false
			if unit.hp_fraction >= 1.0:
				hud.flash_message("%s is at full HP" % unit.data.display_name)
				return false
			unit.heal_fraction(balance.potion_heal)
		ItemData.Kind.REVIVE_EMBER:
			if not unit.is_dead():
				hud.flash_message("Revive Ember only works on a fallen monster")
				return false
			unit.revive(balance.revive_hp)
		ItemData.Kind.MENDING_MIST:
			var rows: Array[GameEnums.Row] = [GameEnums.Row.FRONT, GameEnums.Row.BACK, GameEnums.Row.NONE]
			var options := PackedStringArray([
				"Frontline +%d%%" % roundi(balance.mist_row_heal * 100.0),
				"Backline +%d%%" % roundi(balance.mist_row_heal * 100.0),
				"Whole team +%d%%" % roundi(balance.mist_team_heal * 100.0),
				"Cancel"])
			var pick := await hud.choice_dialog.ask("Mending Mist", "Heal one row, or the whole team (fallen monsters are not healed).", options)
			if pick < 0 or pick >= rows.size():
				return false
			var hurt := roster.units.filter(func(u: MonsterInstance) -> bool:
				return not u.is_dead() and u.hp_fraction < 1.0 and (rows[pick] == GameEnums.Row.NONE or u.row() == rows[pick]))
			if hurt.is_empty():
				hud.flash_message("Nobody there needs healing")
				return false
			roster.heal_row(rows[pick], balance.mist_team_heal if rows[pick] == GameEnums.Row.NONE else balance.mist_row_heal)
	RunLog.add("Used %s" % item.display_name + ("" if item.kind == ItemData.Kind.MENDING_MIST else " on %s" % unit.data.display_name))
	roster.changed.emit()
	return true


## "🧬 Kindled Feathers (from Ashwing): +8% attack speed..."
static func _mutation_line(source: MonsterData) -> String:
	return "[color=#b48cff]%s %s[/color] (from %s)\n%s" % [MutationMark.ICON, source.passive.display_name, source.display_name, Readable.format(source.passive.description)]


## Lets the player take a piece of gear off; it returns to the inventory.
func _ask_unequip(unit: MonsterInstance) -> void:
	var answer := await hud.choice_dialog.ask_cards("Unequip gear", "Pick a piece to take off %s. It goes back to your gear." % unit.data.display_name, unit.gear, PackedStringArray(["Cancel"]), true)
	if answer >= 0 and answer < unit.gear.size():
		if not GearIntake.has_room():
			hud.flash_message("The backpack is full")
			return
		RunState.unequip_gear(unit.gear[answer], unit)
		_refresh_ui()


func _on_view_enemy_pressed() -> void:
	_viewing_enemy = not _viewing_enemy
	_move_camera(_enemy_camera() if _viewing_enemy else _prep_camera(), _prep_zoom())
	hud.set_view_enemy_text(_viewing_enemy)


## Asks for the branch when a leader evolution is ready (level and condition met).
func _check_leader_evolution() -> void:
	var leader := RunState.leader
	var pending := RunState.pending_leader_evolution()
	if pending == 0:
		return
	var options: PackedStringArray
	var columns: PackedStringArray
	var icons: Array = []
	var forms: Array[LeaderFormData] = []
	var data := leader.data
	if pending == 2:
		options = PackedStringArray(["Melee branch", "Ranged branch"])
		forms = [data.melee_form, data.ranged_form]
		# Branch symbols: crossed swords for Melee, the bow for Ranged.
		icons = [load("res://Sprites/UI/icons/branch_melee.png"), load(Readable.ICONS + "ranged.png")]
	else:
		var melee := leader.first_branch == LeaderState.FirstBranch.MELEE
		options = PackedStringArray(["Attack version", "Support version"])
		forms = [data.melee_fighter_form if melee else data.ranged_fighter_form, data.melee_support_form if melee else data.ranged_support_form]
		icons = [load(Readable.ICONS + "attack.png"), load(Readable.ICONS + "team_passive.png")]
	# Each column shows the form's sprite above its text.
	var sprites: Array = []
	for form in forms:
		columns.append(_form_text(form))
		sprites.append(form.monster)
	var answer := await hud.choice_dialog.ask("%s can evolve!" % leader.current_form().monster.display_name, "Choose its evolution path.", options, columns, -1, sprites, icons, false)
	RunState.evolve_leader(answer + 1)
	_refresh_ui()
	# GDD round 7: the leader milestone gear pick is removed; the evolution
	# is the reward.
	# Both evolutions can be ready at once (e.g. levels bought before the condition was met).
	_check_leader_evolution()


## A leader form in the inspect panel's style: stat icons, colored numbers,
## keyword pills and attack-kind tags.
func _form_text(form: LeaderFormData) -> String:
	var text := MonsterInfo.describe_bb(form.monster)
	text += "\n\n%s\n%s" % [Readable.pill_bb(&"team", "Team passive · " + form.team_bonus_name, Readable.ICONS + "team_passive.png"), Readable.format(form.team_bonus_description)]
	if form.ultimate:
		text += "\n\n%s [color=#9aa1b9](Lv 10)[/color]\n%s" % [Readable.kind_tag(Readable.Kind.ULTIMATE, form.ultimate.display_name), Readable.format(form.ultimate.description)]
	if form.is_support:
		text += "\n[color=#9aa1b9]Can cast its ultimate from the leader bench.[/color]"
	return text


# --- Battle phase ---

func _on_ready_pressed() -> void:
	if phase != Phase.PREPARATION:
		return
	if RunState.roster.fighting().is_empty():
		hud.flash_message("Place at least one living monster on the field")
		return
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
	arena.ultimate_start_charge = RunState.ultimate_charge
	arena.start(RunState.roster.fighting(), wave, RunState.team_forms(), leader, RunState.leader.has_ultimate() and _leader_can_cast(leader))
	# Act hazard for this act's element (none in act 1).
	arena.hazard.setup(arena, RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE, RunState.act)
	hud.damage_meter.track(arena.meter)
	if not arena.ultimate_enabled():
		hud.gate_bar.set_ultimate(0.0, false, _no_ultimate_reason(leader), true)


func _no_ultimate_reason(leader: MonsterInstance) -> String:
	if not RunState.leader.has_ultimate():
		return "Ultimate at Lv 10"
	return "Leader is down" if leader.is_dead() else "Leader must be fielded"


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
		var item := RunState.random_mutation_item()
		RunState.add_item(item, "drop")
		hud.flash_message("Dropped: %s" % item.display_name)
	# Geared enemies sometimes drop the piece they wear (offered after the
	# wave): GDD round 6, 15% each, at most 1 drop per node.
	if not spawn.instance.gear.is_empty():
		if _node_drops < balance.enemy_gear_drops_per_node and RunState.rng.randf() < balance.enemy_gear_drop_chance:
			_node_drops += 1
			_pending_drops.append(spawn.instance.gear[0])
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
	_leader_alive_end = arena.leader_unit != null and arena.leader_unit.alive and not arena.leader_unit.has_meta(&"benched")
	RunState.add_progress(arena.stats)
	await get_tree().create_timer(0.8).timeout
	_end_wave()
	await _receive_drops()
	if player_won:
		await _wave_won()
	else:
		await _wave_lost()


func _wave_won() -> void:
	# GDD: Gold bonus for each wave won (not on a draw or loss).
	RunState.add_gold(GameData.balance.wave_win_gold)
	RunState.waves_won += 1
	RunLog.add("Wave %d won" % (wave_index + 1))
	if wave_index + 1 >= waves.size():
		await _node_cleared()
	_advance_wave()


## GDD round 5: no pick after each wave. Clearing the node gives its fixed
## Gold and 1 pick of 3; an elite node adds the elite component (1 of 3),
## an act boss the boss chest. The final boss ends the run.
func _node_cleared() -> void:
	var encounter := RunState.pending_encounter
	var gold := RunState.node_gold(encounter)
	RunState.add_gold(gold)
	RunLog.add("Node cleared: +%d Gold, %d lives lost here" % [gold, _lives_lost_here])
	var trial_message := RunState.trial_battle_cleared(encounter, _lives_lost_here, RunState.roster.fighting(), _leader_alive_end)
	if trial_message != "":
		await hud.choice_dialog.ask("Mythic Trial", trial_message, PackedStringArray(["Continue"]))
		_refresh_ui()
	if encounter == WaveFactory.Encounter.FINAL_BOSS:
		return
	await _offer_reward("Node cleared! +%d Gold. Pick 1" % gold)
	var balance := GameData.balance
	var rng := RunState.rng
	if encounter == WaveFactory.Encounter.ELITE or encounter == WaveFactory.Encounter.AMBUSH_ELITE:
		await _pick_gear("Elite defeated! Pick a component", GameData.gear_choices(rng, 1, balance.gear_pick_choices), "elite drop")
	elif encounter == WaveFactory.Encounter.ACT_BOSS:
		# Boss chest (acts 1 and 2): a tier 2 piece picked from 3; one of the
		# picks can be a mutation item instead.
		var choices: Array = []
		choices.assign(GameData.gear_choices(rng, 2, balance.gear_pick_choices))
		if not choices.is_empty() and rng.randf() < balance.boss_chest_item_chance:
			choices[rng.randi() % choices.size()] = RunState.random_mutation_item()
		var picked: Resource = await RewardDialog.pick(hud, "Boss chest: pick 1", choices)
		if picked is ItemData:
			RunState.add_item(picked, "boss chest")
		else:
			await GearIntake.receive(picked, hud.choice_dialog, "boss chest")
		_refresh_ui()
	# GDD: elite and boss nodes always give 1 Potion on top.
	if encounter in [WaveFactory.Encounter.ELITE, WaveFactory.Encounter.AMBUSH_ELITE, WaveFactory.Encounter.ACT_BOSS]:
		var potion := GameData.item_of_kind(ItemData.Kind.POTION)
		var source := "boss" if encounter == WaveFactory.Encounter.ACT_BOSS else "elite"
		if await ItemBagIntake.receive(potion, hud, source):
			hud.flash_message("+1 Potion (%s)" % source)
		_refresh_ui()


## Shows `choices` and adds the picked piece to the gear inventory.
func _pick_gear(title: String, choices: Array[GearData], source: String) -> void:
	if choices.is_empty():
		return
	var piece := await RewardDialog.pick_gear(hud, title, choices)
	await GearIntake.receive(piece, hud.choice_dialog, source)
	_refresh_ui()


func _offer_reward(title: String) -> void:
	_roll_reward_options()
	_open_reward(title)
	var choice: Resource = await hud.reward_dialog.picked
	if choice is GearData:
		await GearIntake.receive(choice, hud.choice_dialog, "node reward")
	elif choice is MonsterData:
		RunState.add_reward_monster(choice)
	elif choice is ItemData:
		await ItemBagIntake.receive(choice, hud, "node reward")
	_refresh_ui()


## GDD mixed wave reward: each card has a chance to be a component instead of a monster.
func _roll_reward_options() -> void:
	_reward_options.clear()
	for i in REWARD_CHOICES:
		if RunState.rng.randf() < GameData.balance.reward_component_chance:
			_reward_options.append(GameData.random_component(RunState.rng))
		else:
			_reward_options.append(GameData.roll_gate_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.015, 0.25)), RunState.act))
	# GDD: sometimes one of the choices is a healing item instead.
	if RunState.rng.randf() < GameData.balance.reward_healing_chance:
		_reward_options[RunState.rng.randi() % _reward_options.size()] = RunState.random_healing_item()


func _open_reward(title: String) -> void:
	hud.reward_dialog.open(title, _reward_options, RunState.refresh_cost(), RunState.gold, RunState.roster.free_bench_index() == -1, RewardHints.for_options(_reward_options))


func _on_reward_reroll() -> void:
	if not RunState.pay_refresh():
		return
	_roll_reward_options()
	_open_reward("Pick 1")
	_refresh_ui()


func _wave_lost() -> void:
	_lives_lost_here += 1
	# GDD: after a lost wave the team heals fully, the dead included.
	RunState.roster.heal_all()
	RunLog.add("Wave %d lost" % (wave_index + 1))
	var trial_message := RunState.trial_life_lost()
	if trial_message != "":
		hud.flash_message(trial_message)
	if RunState.lose_life():
		await hud.choice_dialog.ask("Wave lost", "-1 life. Your team is fully healed. Defeated enemies stay dead; survivors heal half of the HP they lost.", PackedStringArray(["Retry wave"]))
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
	# GDD round 6: the ultimate charge carries over until it's used.
	if arena.ultimate_enabled() and arena.leader_unit and is_instance_valid(arena.leader_unit):
		RunState.ultimate_charge = arena.leader_unit.ultimate_progress
	arena.store_player_health()
	hud.damage_meter.freeze()
	RunState.record_damage(arena.meter)
	arena.clear()


## Gear dropped by geared enemies goes to the backpack (prompt when full).
func _receive_drops() -> void:
	while not _pending_drops.is_empty():
		await GearIntake.receive(_pending_drops.pop_front(), hud.choice_dialog, "drop")
	_refresh_ui()


## The field fits between the status pill and the bench tray on the gate bar
## (bigger text grows the bar and the side columns; the board follows).
## Zoom can go up to MAX_PREP_ZOOM now that the bench left the field.
const MAX_PREP_ZOOM := 1.4


## World span the prep view must show on one side: the front row label (or
## the special leader slot) down to the back row.
func _side_span() -> Vector2:
	var radius := BoardLayout.SLOT_RADIUS
	var top := minf(BoardLayout.FRONT_Y - radius - 22.0, BoardLayout.LEADER_SLOT_A_Y - radius)
	return Vector2(top, BoardLayout.BACK_Y + radius)


func _view_band() -> Vector2:
	var top: float = hud.get_node("TopPill").get_global_rect().end.y + 8.0
	var bottom: float = hud.gate_bar.get_global_rect().position.y - BoardView.tray_height() - 8.0
	return Vector2(top, bottom)


func _camera_for(world_mid_y: float) -> Vector2:
	var zoom_level := _prep_zoom()
	var left: Control = hud.get_node("LeftColumn")
	var right: Control = hud.get_node("RightColumn")
	var view := get_viewport().get_visible_rect().size
	var middle := (left.get_global_rect().end.x + right.get_global_rect().position.x) / 2.0
	var band := _view_band()
	var screen_mid := (band.x + band.y) / 2.0
	return Vector2((view.x / 2.0 - middle) / zoom_level, world_mid_y - (screen_mid - view.y / 2.0) / zoom_level)


func _prep_camera() -> Vector2:
	var span := _side_span()
	return _camera_for((span.x + span.y) / 2.0)


## Enemy view: the enemy side, mirrored, in the same band.
func _enemy_camera() -> Vector2:
	var span := _side_span()
	return _camera_for(-(span.x + span.y) / 2.0)


## Zoom that fits the field (and the cap badge on it) between the side
## columns, and one side of it between the status pill and the tray.
func _prep_zoom() -> float:
	var left: Control = hud.get_node("LeftColumn")
	var right: Control = hud.get_node("RightColumn")
	var room := right.get_global_rect().position.x - left.get_global_rect().end.x
	var span := _side_span()
	var band := _view_band()
	return clampf(minf(room / BoardView.needed_width(), (band.y - band.x) / (span.y - span.x)), 0.5, MAX_PREP_ZOOM)


func _move_camera(target: Vector2, zoom_level: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(camera, "position", target, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "zoom", Vector2.ONE * zoom_level, 0.35).set_trans(Tween.TRANS_SINE)
