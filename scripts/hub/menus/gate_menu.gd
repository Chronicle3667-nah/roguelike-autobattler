class_name GateMenu
extends RefCounted
## Summoning Gate (GDD Hub page, outdoor): starts a run with the leader
## selected in the Summoner Altar hall. Shows that leader, the codex monsters
## and gear brought along and the lives; the Ascension level is picked here.


static func build(panel: AreaPanel) -> void:
	var leader := GameData.leader_by_id(MetaProgress.selected_leader)
	if leader == null:
		panel.add_label("You need a leader first. Pick one at the monolith in the Summoner Altar hall.", 18, Color(1, 0.6, 0.4))
		panel.add_button("Back", panel.close)
		return
	# Stone portal window, no extra Close (Chronicle 2026-12-24).
	var frame := StyleBoxTexture.new()
	frame.texture = load("res://Sprites/UI/gate/frame.png")
	frame.set_texture_margin_all(32.0)
	frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	frame.set_content_margin_all(40.0)
	panel.set_box(frame, false)
	# The leader floating over its summoning circle.
	panel.add_control(GateCircle.make(leader.base_form.monster, leader.element))
	var name := RichTextLabel.new()
	name.bbcode_enabled = true
	name.fit_content = true
	name.scroll_active = false
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.custom_minimum_size.x = 420
	name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	name.text = "[center][b]%s[/b]   %s\n[color=#9aa1b9]Leader, chosen in the Altar hall[/color][/center]" % [leader.display_name, Readable.traits_bb([leader.element], [leader.monster_class], true)]
	panel.add_control(name)
	# What comes along: codex monsters, gear, lives.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 36)
	panel.add_control(row)
	var monsters: Array = []
	for id in MetaProgress.codex_picks:
		var monster := GameData.monster_by_id(id)
		if monster:
			monsters.append(monster)
	row.add_child(_card_group("CODEX MONSTERS", monsters, "None picked (Research Center)"))
	var gear: Array = []
	for id in MetaProgress.blacksmith_picks:
		var piece := GameData.gear_by_id(id)
		if piece:
			gear.append(piece)
	row.add_child(_card_group("GEAR", gear, "None picked (Blacksmith)"))
	# Lives, and Ascension under them (GDD: unlocked after the first win).
	var side := _lives_group(MetaProgress.max_lives())
	row.add_child(side)
	if MetaProgress.ascension_unlocked():
		_ascension(panel, side)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 16)
	buttons.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_control(buttons)
	var back := Button.new()
	back.text = "Back"
	back.theme_type_variation = &"ArcaneButton"
	back.custom_minimum_size = Vector2(160, 44)
	back.size_flags_vertical = Control.SIZE_SHRINK_END
	back.pressed.connect(panel.close)
	buttons.add_child(back)
	var start := Button.new()
	start.text = "Start run"
	start.custom_minimum_size = Vector2(220, 44)
	start.size_flags_vertical = Control.SIZE_SHRINK_END
	BannerButton.apply(start, leader.element)
	start.pressed.connect(func() -> void:
		RunState.start_run(leader)
		panel.get_tree().change_scene_to_file(RunState.CAMPAIGN_SCENE))
	buttons.add_child(start)


static func _group(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"HeaderLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return box


## Small cards for what the run starts with.
static func _card_group(title: String, things: Array, empty: String) -> VBoxContainer:
	var box := _group(title)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override(&"separation", 6)
	box.add_child(cards)
	if things.is_empty():
		var none := Label.new()
		none.text = empty
		none.theme_type_variation = &"MutedLabel"
		none.custom_minimum_size.y = 40
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cards.add_child(none)
	for thing: Resource in things:
		var card: MonsterCard = load("res://scenes/ui/monster_card.tscn").instantiate()
		card.custom_minimum_size = Vector2(100, 100)
		card.focus_mode = Control.FOCUS_NONE
		cards.add_child(card)
		if thing is MonsterData:
			card.set_monster(thing)
		else:
			card.set_gear(thing)
	return box


static func _lives_group(lives: int) -> VBoxContainer:
	var box := _group("LIVES")
	var hearts := HBoxContainer.new()
	hearts.alignment = BoxContainer.ALIGNMENT_CENTER
	hearts.add_theme_constant_override(&"separation", 4)
	hearts.custom_minimum_size.y = 40
	box.add_child(hearts)
	for i in lives:
		var heart := TextureRect.new()
		heart.texture = load("res://Sprites/UI/icons16/stat_hp.png")
		heart.custom_minimum_size = Vector2(32, 32)
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hearts.add_child(heart)
	return box


## Ascension as skull pips (Chronicle 2026-12-24): click a skull to set the
## level, click the highest lit one to lower it; that level's modifiers below.
static func _ascension(panel: AreaPanel, parent: Control) -> void:
	var level := MetaProgress.ascension_level
	var box := _group("ASCENSION %d" % level if level > 0 else "ASCENSION: OFF")
	parent.add_child(box)
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override(&"separation", 4)
	box.add_child(pips)
	for i in range(1, Ascension.max_level() + 1):
		var skull := TextureButton.new()
		skull.texture_normal = load("res://Sprites/UI/gate/skull_on.png" if i <= level else "res://Sprites/UI/gate/skull_off.png")
		skull.ignore_texture_size = true
		skull.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		skull.custom_minimum_size = Vector2(28, 28)
		skull.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		skull.focus_mode = Control.FOCUS_NONE
		skull.tooltip_text = "Ascension %d" % i
		var target := i - 1 if i == level else i
		skull.pressed.connect(func() -> void:
			MetaProgress.set_ascension(target)
			panel.refresh())
		pips.add_child(skull)
	var effects := Label.new()
	effects.text = Ascension.describe(level) if level > 0 else "Higher = harder runs. Click a skull to raise it."
	effects.theme_type_variation = &"MutedLabel"
	effects.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effects.custom_minimum_size.x = 260
	box.add_child(effects)
