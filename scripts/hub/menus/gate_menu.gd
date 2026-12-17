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
	# Leader tile: sprite, name and traits.
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"CardPanel"
	panel.add_control(tile)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	tile.add_child(row)
	row.add_child(MonsterIcon.big(leader.base_form.monster, 2))
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.text = "[color=#9aa1b9]LEADER (selected in the Altar hall)[/color]\n[b]%s[/b]\n%s" % [leader.display_name, Readable.traits_bb([leader.element], [leader.monster_class], true)]
	row.add_child(info)
	var monsters: PackedStringArray = []
	for id in MetaProgress.codex_picks:
		var monster := GameData.monster_by_id(id)
		if monster:
			monsters.append(monster.display_name)
	panel.add_label("Codex monsters: %s" % (", ".join(monsters) if not monsters.is_empty() else "none"))
	var gear: PackedStringArray = []
	for id in MetaProgress.blacksmith_picks:
		var piece := GameData.gear_by_id(id)
		if piece:
			gear.append(piece.display_name)
	panel.add_label("Gear: %s" % (", ".join(gear) if not gear.is_empty() else "none"))
	panel.add_label("Lives: %d" % MetaProgress.max_lives())
	# GDD Ascension: unlocked after the first win; picked here before a run.
	if MetaProgress.ascension_unlocked():
		_ascension(panel)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 16)
	panel.add_control(buttons)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(180, 44)
	back.pressed.connect(panel.close)
	buttons.add_child(back)
	var start := Button.new()
	start.text = "Start run ➜"
	start.theme_type_variation = &"GreenButton"
	start.custom_minimum_size = Vector2(180, 44)
	start.pressed.connect(func() -> void:
		RunState.start_run(leader)
		panel.get_tree().change_scene_to_file(RunState.CAMPAIGN_SCENE))
	buttons.add_child(start)


## "Ascension ◀ n ▶" with the active modifiers under it.
static func _ascension(panel: AreaPanel) -> void:
	var level := MetaProgress.ascension_level
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	panel.add_control(row)
	var title := Label.new()
	title.text = "Ascension (higher = harder runs)"
	title.theme_type_variation = &"HeaderLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	for step in [-1, 1]:
		var button := Button.new()
		button.text = "◀" if step < 0 else "▶"
		button.custom_minimum_size = Vector2(44, 36)
		button.focus_mode = Control.FOCUS_NONE
		button.disabled = level + step < 0 or level + step > Ascension.max_level()
		button.pressed.connect(func() -> void:
			MetaProgress.set_ascension(level + step)
			panel.refresh())
		row.add_child(button)
		if step < 0:
			var value := Label.new()
			value.text = str(level)
			value.custom_minimum_size.x = 30
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(value)
	panel.add_label(Ascension.describe(level) if level > 0 else "Off", 13, Color(0.7, 0.72, 0.8))
