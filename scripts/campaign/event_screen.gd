extends Control
## Event node. Picks one of the MVP event types (names are GDD placeholders):
## Treasure, Evolution, Recruit, Ambush, Special shop, Forge, Trade-off altar,
## Salvage camp, Blessing, Wandering tamer, Unstable Lab and Mythic Trial.
## Also shows the Treasure node.
## GDD layout: event art on the left; title, text and choice buttons on the
## right, with the Team & backpack button under the choices.

enum EventType { TREASURE, EVOLUTION, RECRUIT, AMBUSH, SPECIAL_SHOP, FORGE, TRADE_OFF_ALTAR, SALVAGE_CAMP, BLESSING, WANDERING_TAMER, UNSTABLE_LAB, MYTHIC_TRIAL }

const TREASURE_PIECES := 2
const RECRUIT_CHOICES := 3
## GDD Blessing: pick 1 of this many.
const BLESSING_CHOICES := 3
## Chance an Ambush is an elite fight.
const AMBUSH_ELITE_CHANCE := 0.3
## Width of each journal page.
const PAGE_WIDTH := 480.0

var _event: EventType
## Unstable Lab: its free Twist Serum was handed out (the lab page reopens on Back).
var _lab_serum_given := false

@onready var _title: Label = %Title
@onready var _description: Label = %Description
@onready var _options: VBoxContainer = %Options
@onready var _reward_dialog: RewardDialog = %RewardDialog
@onready var _choice_dialog: ChoiceDialog = %ChoiceDialog
@onready var _team_view: TeamView = %TeamView
@onready var _art: MapNodeView = %Art


func _ready() -> void:
	if not RunState.active:
		RunState.start_run(GameData.leaders[0])
		RunState.current_node = RunState.act_map.rows[0][0]
	%TeamButton.pressed.connect(_team_view.open)
	_style_journal()
	# Treasure and Mythic Trial map nodes always open their own event; the
	# Mythic Trial is no longer a random event (GDD round 6).
	var node_type := RunState.current_node.type if RunState.current_node else MapNode.Type.EVENT
	if node_type == MapNode.Type.TREASURE:
		_event = EventType.TREASURE
	elif node_type == MapNode.Type.MYTHIC_TRIAL:
		_event = EventType.MYTHIC_TRIAL
	else:
		var types: Array = EventType.values()
		types.erase(EventType.MYTHIC_TRIAL)
		# GDD round 7: the Wandering tamer appears from act 2.
		if RunState.act < 1:
			types.erase(EventType.WANDERING_TAMER)
		_event = types[RunState.rng.randi() % types.size()]
	RunLog.add("Event: %s" % EventType.keys()[_event].capitalize())
	# Placeholder art: the map icon of the node type.
	_art.setup(node_type if node_type == MapNode.Type.TREASURE or node_type == MapNode.Type.MYTHIC_TRIAL else MapNode.Type.EVENT, MapNodeView.State.LEGEND, "")
	# The event's own picture (Chronicle 2026-12-23, tools/make_events.py).
	var picture := TextureRect.new()
	picture.texture = load("res://Sprites/UI/map/events/%s.png" % EventType.keys()[_event].to_lower())
	picture.custom_minimum_size = Vector2(256, 256)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_sibling(picture)
	_art.hide()
	match _event:
		EventType.TREASURE:
			_treasure()
		EventType.EVOLUTION:
			_evolution()
		EventType.RECRUIT:
			_recruit()
		EventType.AMBUSH:
			_ambush()
		EventType.SPECIAL_SHOP:
			_special_shop()
		EventType.FORGE:
			_forge()
		EventType.TRADE_OFF_ALTAR:
			_trade_off_altar()
		EventType.SALVAGE_CAMP:
			_salvage_camp()
		EventType.BLESSING:
			_blessing()
		EventType.WANDERING_TAMER:
			_wandering_tamer()
		EventType.UNSTABLE_LAB:
			_unstable_lab()
		EventType.MYTHIC_TRIAL:
			_mythic_trial()


## GDD Treasure: gear (2 components) or a mutation item, 50 / 50; sometimes
## a mutation item is in the chest as well.
func _treasure() -> void:
	_title.text = "Treasure"
	var rng := RunState.rng
	var balance := GameData.balance
	var found: Array[GearData] = []
	var found_items: Array[ItemData] = []
	var names: PackedStringArray = []
	if rng.randf() < balance.treasure_gear_chance:
		var components := GameData.gear_of_tier(1)
		for i in TREASURE_PIECES:
			found.append(components[rng.randi() % components.size()])
	else:
		found_items.append(RunState.random_mutation_item())
	if rng.randf() < balance.treasure_item_chance:
		found_items.append(RunState.random_mutation_item())
	for piece in found:
		names.append(piece.display_name)
	for item in found_items:
		names.append(item.display_name)
	_description.text = "You find a hidden cache: %s." % ", ".join(names)
	_add_option("Take it and move on", func() -> void:
		_clear_options()
		for item in found_items:
			RunState.add_item(item, "event: Treasure")
		for piece in found:
			await GearIntake.receive(piece, _choice_dialog, "event: Treasure")
		RunState.complete_node())


func _evolution() -> void:
	_title.text = "Evolution"
	_description.text = "A strange shrine offers to evolve one of your monsters for free."
	var any := false
	for unit in RunState.roster.units:
		if unit.is_leader or unit.data.next_form == null:
			continue
		any = true
		var button := _add_option("Evolve %s -> %s" % [unit.data.display_name, unit.data.next_form.display_name], func() -> void:
			RunState.evolve_single(unit)
			RunState.complete_node())
		RichTip.set_tip(button, "[b]Evolved:[/b]\n" + MonsterInfo.describe_bb(unit.data.next_form))
	if not any:
		_description.text += "\nYou have no monster that can evolve."
	_add_option("Leave", RunState.complete_node)


func _recruit() -> void:
	_title.text = "Recruit"
	_description.text = "A wild monster wants to join you."
	var options: Array[MonsterData] = []
	for i in RECRUIT_CHOICES:
		options.append(GameData.roll_gate_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.015, 0.25)), RunState.act))
	_reward_dialog.open("Recruit: pick 1 monster", options, -1, RunState.gold, RunState.roster.free_bench_index() == -1, RewardHints.for_options(options))
	var picked: Resource = await _reward_dialog.picked
	if picked is MonsterData:
		RunState.add_reward_monster(picked, "event: Recruit")
	RunState.complete_node()


func _ambush() -> void:
	var elite := RunState.rng.randf() < AMBUSH_ELITE_CHANCE
	_title.text = "Ambush!"
	_description.text = "Monsters jump out of hiding%s!" % (", led by an elite" if elite else "")
	_add_option("Fight", RunState.start_battle.bind(WaveFactory.Encounter.AMBUSH_ELITE if elite else WaveFactory.Encounter.AMBUSH))


func _special_shop() -> void:
	_title.text = "Special Shop"
	_description.text = "A travelling merchant offers rare gear at a discount."
	_add_option("Browse", func() -> void:
		RunState.special_shop = true
		get_tree().change_scene_to_file(RunState.SHOP_SCENE))
	_add_option("Leave", RunState.complete_node)


## Replaces the options with one button per piece; picking one ends the node.
func _offer_gear_pick(text: String, choices: Array[GearData]) -> void:
	_clear_options()
	_description.text = text
	var piece := await RewardDialog.pick_gear(self, text, choices)
	await GearIntake.receive(piece, _choice_dialog, "event")
	RunState.complete_node()


func _clear_options() -> void:
	for child in _options.get_children():
		child.queue_free()


## GDD Forge: trade 2 components for a random tier 2 piece, or reroll one
## piece into another of the same tier.
func _forge() -> void:
	_clear_options()
	_title.text = "Forge"
	_description.text = "A smith offers to work your gear. Choose one."
	var components := RunState.gear_inventory.filter(func(g: GearData) -> bool: return g.tier == 1)
	var trade := _add_option("Trade 2 components for a random tier 2 piece", _forge_pick_first)
	trade.disabled = components.size() < 2
	var reroll := _add_option("Reroll a gear piece into another of the same tier", _forge_pick_reroll)
	reroll.disabled = RunState.gear_inventory.is_empty()
	_add_option("Leave", RunState.complete_node)


func _forge_pick_first() -> void:
	_show_picker("Pick 2 components from your backpack. You get a random tier 2 piece.", false, 2,
		func(g: GearData) -> bool: return g.tier == 1,
		func(picked: Array) -> String: return "Trade %s + %s" % [picked[0].display_name, picked[1].display_name],
		func(picked: Array) -> void:
			var result := RunState.forge_trade(picked[0], picked[1])
			_finish("The smith hands you a %s." % result.display_name if result else "The trade failed."),
		_forge)


func _forge_pick_reroll() -> void:
	_show_picker("Pick the piece to reroll into another of the same tier.", false, 1,
		func(_g: GearData) -> bool: return true,
		func(picked: Array) -> String: return "Reroll %s" % picked[0].display_name,
		func(picked: Array) -> void:
			var result := RunState.forge_reroll(picked[0])
			_finish("Your %s became a %s." % [picked[0].display_name, result.display_name] if result else "Nothing happened."),
		_forge)


## GDD Trade-off altar: sacrifice a monster for a gear pick. Common gives a
## tier 2 pick (1 of 3); Rare or Mythical gives a tier 3 pick (1 of 3).
func _trade_off_altar() -> void:
	_clear_options()
	_title.text = "Trade-off Altar"
	_description.text = "Sacrifice a monster for gear. Commons give a tier 2 pick, Rares and Mythicals a tier 3 pick. Its gear returns to you."
	var sacrifice := _add_option("Sacrifice a monster", func() -> void:
		_show_picker("Pick the monster to sacrifice.", true, 1,
			func(u: MonsterInstance) -> bool: return not u.is_leader,
			func(picked: Array) -> String: return "Sacrifice %s (tier %d pick)" % [picked[0].data.display_name, _altar_tier(picked[0])],
			func(picked: Array) -> void:
				var tier := _altar_tier(picked[0])
				RunState.sacrifice(picked[0])
				_offer_gear_pick("Pick 1 tier %d piece." % tier, GameData.gear_choices(RunState.rng, tier, GameData.balance.gear_pick_choices)),
			_trade_off_altar))
	sacrifice.disabled = RunState.roster.units.all(func(u: MonsterInstance) -> bool: return u.is_leader)
	_add_option("Leave", RunState.complete_node)


static func _altar_tier(unit: MonsterInstance) -> int:
	return 2 if unit.data.rarity == GameEnums.Rarity.COMMON else 3


## GDD Salvage camp: break one tier 2 or 3 piece back into its components.
func _salvage_camp() -> void:
	_clear_options()
	_title.text = "Salvage Camp"
	_description.text = "Break one tier 2 or 3 piece back into its components (unequipped pieces only)."
	var can_break := func(g: GearData) -> bool: return g.tier >= 2 and not g.recipe.is_empty()
	var salvage := _add_option("Break a piece", func() -> void:
		_show_picker("Pick the piece to break.", false, 1, can_break,
			func(picked: Array) -> String: return "Break %s" % picked[0].display_name,
			func(picked: Array) -> void:
				RunState.salvage_gear(picked[0])
				_finish("You get back: %s." % MonsterInfo.recipe_text(picked[0])),
			_salvage_camp))
	salvage.disabled = not RunState.gear_inventory.any(can_break)
	_add_option("Leave", RunState.complete_node)


## GDD Blessing: pick 1 of 3 blessings for the rest of the run.
func _blessing() -> void:
	_title.text = "Blessing"
	_description.text = "A shrine offers a blessing for the rest of the run. Pick 1."
	var types: Array = Blessing.Type.values().filter(func(t: int) -> bool: return not RunState.blessings.has(t))
	for i in mini(BLESSING_CHOICES, types.size()):
		var type: Blessing.Type = types.pop_at(RunState.rng.randi() % types.size())
		_add_option(Blessing.text(type), func() -> void:
			RunState.add_blessing(type)
			RunState.complete_node())
	if RunState.blessings.size() == Blessing.Type.size():
		_description.text = "You already carry every blessing."
		_add_option("Leave", RunState.complete_node)


## GDD Wandering tamer: trade a monster for a random monster of the same
## rarity, one form higher. Form 3 monsters and Mythicals can't be traded.
func _wandering_tamer() -> void:
	_clear_options()
	_title.text = "Wandering Tamer"
	_description.text = "A tamer offers to trade one of your Common Form 1 monsters for a random Common Form 2. Its gear returns to you."
	var trade := _add_option("Trade a monster", func() -> void:
		_show_picker("Pick the monster to trade.", true, 1, RunState.can_tamer_trade,
			func(picked: Array) -> String: return "Trade %s %s" % [picked[0].data.display_name, MonsterInfo.form_stars_text(picked[0].data)],
			func(picked: Array) -> void:
				var result := RunState.tamer_trade(picked[0])
				_finish("The tamer hands you a %s." % result.display_name),
			_wandering_tamer))
	trade.disabled = not RunState.roster.units.any(RunState.can_tamer_trade)
	_add_option("Leave", RunState.complete_node)


## GDD Unstable Lab: a free mutation, but only 2 offers and no rerolls;
## also gives a free Twist Serum.
func _unstable_lab() -> void:
	_clear_options()
	_title.text = "Unstable Lab"
	_description.text = "A free mutation: sacrifice 2 monsters (not the leader) for 1 of %d monsters from their traits. It inherits one of their passives, 50 / 50. No rerolls. The lab also gives you a free Twist Serum." % GameData.balance.unstable_lab_offers
	if not _lab_serum_given:
		_lab_serum_given = true
		RunState.add_item(GameData.item_of_kind(ItemData.Kind.TWIST_SERUM), "event: Unstable Lab")
	var choose := _add_option("Choose 2 monsters", func() -> void:
		_show_picker("Pick 2 monsters to sacrifice.", true, 2,
			func(u: MonsterInstance) -> bool: return not u.is_leader,
			func(picked: Array) -> String:
				return "Mutate" if not Mutation.candidates(picked[0].data, picked[1].data).is_empty() else "",
			func(picked: Array) -> void:
				_clear_options()
				var result := await MutationFlow.run(picked[0], picked[1], GameData.balance.unstable_lab_offers, 0, self, _choice_dialog)
				_finish("%s crawls out of the vat, carrying %s's passive." % [result.data.display_name, result.mutation.display_name]),
			_unstable_lab, _lab_preview))
	choose.disabled = RunState.roster.units.filter(func(u: MonsterInstance) -> bool: return not u.is_leader).size() < 2
	_add_option("Leave", RunState.complete_node)


## GDD Mythic Trial: names a Mythical and a task; finish it and the Mythical
## joins for free, fail it and nothing is lost.
func _mythic_trial() -> void:
	_title.text = "Mythic Trial"
	if not MythicTrial.can_offer():
		# GDD: never more than one active quest.
		_description.text = "A Mythical watches you from afar, but you are still on your current trial: %s." % RunState.trial.task_text()
		_add_option("Move on", RunState.complete_node)
		return
	var trial := MythicTrial.roll(RunState.rng)
	var monster := trial.monster
	_title.text = "Mythic Trial"
	_description.text = "%s, a Mythical %s monster, watches you from afar. Prove yourself and it will join you for free.\n\nTask: %s." % [monster.display_name, GameEnums.element_name(monster.element), trial.task_text()]
	var accept := _add_option("Accept the trial", func() -> void:
		RunState.start_trial(trial)
		_finish("The trial begins: %s." % trial.task_text()))
	RichTip.set_tip(accept, MonsterInfo.describe_bb(monster))
	_add_option("Leave", RunState.complete_node)


## Trait pool and the 50 / 50 passive preview of the picked pair.
static func _lab_preview(picked: Array) -> String:
	var first: MonsterData = picked[0].data
	var second: MonsterData = picked[1].data
	var lines: PackedStringArray = [Mutation.pool_text(first, second)]
	for source in [first, second]:
		lines.append("50%%: %s's passive - %s" % [source.display_name, source.passive.display_name if source.passive else "none"])
	if Mutation.candidates(first, second).is_empty():
		lines.append("No monster has these traits. Pick another pair.")
	return "\n".join(lines)


## GDD event picker: the choice area turns into a picker of the backpack
## (`team` false) or the team, with Back and Confirm. `allowed` greys out
## what can't be picked; `confirm_text` names the Confirm button for the
## picked entries ("" keeps it disabled); `preview` (optional) shows text
## under the picker once `count` entries are picked.
func _show_picker(text: String, team: bool, count: int, allowed: Callable, confirm_text: Callable, on_confirm: Callable, back: Callable, preview := Callable()) -> void:
	_clear_options()
	_description.text = text
	var entries: Array = RunState.roster.units.duplicate() if team else RunState.gear_inventory.duplicate()
	var picked: Array[int] = []
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	_options.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	var header := Label.new()
	header.text = "YOUR TEAM" if team else "YOUR BACKPACK"
	header.theme_type_variation = &"HeaderLabel"
	box.add_child(header)
	var hint := Label.new()
	hint.text = "Pick %d" % count
	hint.theme_type_variation = &"MutedLabel"
	box.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	box.add_child(grid)
	var preview_label := RichTextLabel.new()
	preview_label.bbcode_enabled = true
	preview_label.fit_content = true
	preview_label.scroll_active = false
	preview_label.custom_minimum_size.x = 360.0
	preview_label.add_theme_color_override(&"default_color", MutationMark.COLOR)
	preview_label.hide()
	box.add_child(preview_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	var back_button := Button.new()
	back_button.text = "Back"
	back_button.custom_minimum_size = Vector2(120, 40)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.pressed.connect(back)
	row.add_child(back_button)
	var confirm := Button.new()
	confirm.theme_type_variation = &"GreenButton"
	confirm.custom_minimum_size = Vector2(220, 40)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.size_flags_stretch_ratio = 2.0
	row.add_child(confirm)
	_options.add_child(row)
	var buttons: Array[Button] = []
	var update := func() -> void:
		var chosen := picked.map(func(i: int) -> Variant: return entries[i])
		var label: String = confirm_text.call(chosen) if picked.size() == count else ""
		confirm.text = label if label != "" else "Confirm"
		confirm.disabled = label == ""
		preview_label.visible = preview.is_valid() and picked.size() == count
		if preview_label.visible:
			preview_label.text = preview.call(chosen)
		for i in buttons.size():
			buttons[i].set_pressed_no_signal(picked.has(i))
	for i in entries.size():
		var button := _picker_entry(entries[i], team)
		button.disabled = not allowed.call(entries[i])
		if button.disabled:
			button.modulate.a = 0.35
		button.toggled.connect(func(on: bool) -> void:
			if on and not picked.has(i):
				picked.append(i)
				if picked.size() > count:
					picked.pop_front()
			elif not on:
				picked.erase(i)
			update.call())
		buttons.append(button)
		grid.add_child(button)
	confirm.pressed.connect(func() -> void:
		var chosen := picked.map(func(i: int) -> Variant: return entries[i])
		on_confirm.call(chosen))
	update.call()


## One toggle in the picker: a gear piece by name, or a monster portrait.
func _picker_entry(entry: Variant, team: bool) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = &"SlotButton"
	# Picked entries get a gold frame.
	var picked_style := StyleBoxFlat.new()
	picked_style.bg_color = Color(0.95, 0.76, 0.31, 0.15)
	picked_style.border_color = Color("#f2c14e")
	picked_style.set_border_width_all(2)
	picked_style.set_corner_radius_all(4)
	for state in [&"pressed", &"hover_pressed"]:
		button.add_theme_stylebox_override(state, picked_style)
	if team:
		var unit: MonsterInstance = entry
		button.custom_minimum_size = Vector2(72, 72)
		RichTip.set_tip(button, MonsterInfo.describe_bb(unit.data, unit))
		var icon := MonsterIcon.new()
		icon.monster = unit.data
		icon.mutated = unit.is_mutated()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 10
		icon.offset_top = 8
		icon.offset_right = -10
		icon.offset_bottom = -12
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		if unit.is_leader:
			var mark := Label.new()
			mark.text = "👑"
			mark.add_theme_font_size_override(&"font_size", 11)
			mark.position = Vector2(3, 1)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(mark)
	else:
		var piece: GearData = entry
		button.custom_minimum_size = Vector2(72, 70)
		button.text = piece.display_name
		GearIcon.apply(button, piece, 2, true)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD
		button.add_theme_font_size_override(&"font_size", 11)
		button.add_theme_color_override(&"font_color", GearPanel.TIER_COLORS[piece.tier - 1])
		RichTip.set_tip(button, MonsterInfo.describe_gear_bb(piece))
	return button


func _finish(text: String) -> void:
	_clear_options()
	_description.text = text
	_add_option("Continue", RunState.complete_node)


## An open journal on the darkened act map (Chronicle 2026-12-23): the
## event's picture on the left page, title, story and choices in ink on the
## right page.
func _style_journal() -> void:
	MapBackdrop.add_to(self)
	var row: HBoxContainer = $Center/Row
	var art_panel: PanelContainer = $Center/Row/ArtPanel
	var layout: VBoxContainer = $Center/Row/Layout
	var cover := PanelContainer.new()
	cover.add_theme_stylebox_override(&"panel", JournalTheme.cover_box())
	cover.theme = JournalTheme.get_theme()
	$Center.add_child(cover)
	row.reparent(cover, false)
	row.add_theme_constant_override(&"separation", 0)
	art_panel.theme_type_variation = &""
	art_panel.add_theme_stylebox_override(&"panel", JournalTheme.page_box("left"))
	# Both pages the same width (Chronicle 2026-12-23).
	art_panel.custom_minimum_size = Vector2(PAGE_WIDTH, 460)
	var frame := PanelContainer.new()
	var frame_box := StyleBoxTexture.new()
	frame_box.texture = preload("res://Sprites/UI/map/art_frame.png")
	frame_box.set_texture_margin_all(16.0)
	frame_box.set_content_margin_all(20.0)
	frame.add_theme_stylebox_override(&"panel", frame_box)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art_panel.add_child(frame)
	_art.reparent(frame, false)
	_art.custom_minimum_size = Vector2(256, 256)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override(&"panel", JournalTheme.page_box("right"))
	right.custom_minimum_size = Vector2(PAGE_WIDTH, 460)
	row.add_child(right)
	layout.reparent(right, false)
	layout.custom_minimum_size.x = PAGE_WIDTH - 60.0
	_description.custom_minimum_size.x = PAGE_WIDTH - 60.0
	%TeamButton.theme_type_variation = &"ArcaneButton"
	%TeamButton.theme = load("res://resources/ui/game_theme.tres")


func _add_option(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(PAGE_WIDTH - 60.0, 44)
	button.pressed.connect(action)
	_options.add_child(button)
	return button
