class_name SummonerAltarMenu
extends RefCounted
## Summoner Altar, the leader select (GDD UI page): five leader portraits in
## a row; below, the viewed leader's evolution branch tree drawn with the
## forms; the clicked form's condition, team passive, skill and ultimate
## show in a panel right of the tree.
## Unlock / select, the Ascension selector, Start run and Back sit at the
## bottom of the info panel; the Essence count is on the title line.
## The first leader is free.

static var viewed: LeaderData
static var viewed_form: LeaderFormData


static func build(panel: AreaPanel) -> void:
	if viewed == null:
		viewed = GameData.leader_by_id(MetaProgress.selected_leader) if MetaProgress.has_starting_leader() else GameData.leaders[0]
		viewed_form = null
	var first := not MetaProgress.has_starting_leader()
	if first:
		panel.add_label("Choose your first leader for free. It acts like your class for each run.", 16, Color(1, 0.85, 0.4))
	panel.add_control(_portraits(panel))
	panel.set_corner_text("✦ Summoner Essence: %d" % MetaProgress.essence)
	# Tree on the left, the selected form's info to its right (UIDraft layout).
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	panel.add_control(row)
	var tree := LeaderTree.new()
	tree.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(tree)
	tree.build(viewed, viewed_form)
	tree.form_selected.connect(func(form: LeaderFormData) -> void:
		viewed_form = form
		panel.refresh())
	var info_panel := PanelContainer.new()
	info_panel.theme_type_variation = &"CardPanel"
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info_panel)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override(&"separation", 8)
	info_panel.add_child(info_box)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.add_theme_font_size_override(&"normal_font_size", 13)
	info.add_theme_font_size_override(&"bold_font_size", 14)
	info.text = _form_text(viewed, viewed_form if viewed_form else viewed.base_form)
	info_box.add_child(info)
	# The options sit at the bottom of the box, under a flexible gap.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(spacer)
	_actions(panel, info_box, first)


static func _portraits(panel: AreaPanel) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	for leader in GameData.leaders:
		var item := FormButton.new()
		item.setup(leader.base_form.monster, leader == viewed, 64.0)
		var status := Label.new()
		status.add_theme_font_size_override(&"font_size", 11)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if MetaProgress.selected_leader == leader.id:
			status.text = "Selected"
			status.modulate = Color("#6fdc8c")
		elif MetaProgress.unlocked_leaders.has(leader.id):
			status.text = "Unlocked"
		else:
			status.text = "%d Essence" % leader.unlock_cost
			status.modulate = Color("#9aa1b9")
		item.add_child(status)
		item.pressed.connect(func() -> void:
			viewed = leader
			viewed_form = null
			panel.refresh())
		row.add_child(item)
	return row


## Condition, team passive, skill and ultimate of one form.
static func _form_text(leader: LeaderData, form: LeaderFormData) -> String:
	var monster := form.monster
	var lines: PackedStringArray = ["[b]%s[/b]  [color=#9aa1b9]%s[/color]" % [monster.display_name, monster.archetype_text()]]
	if form == leader.base_form:
		lines.append("[color=#9aa1b9]Starting form. Evolves at Lv %d with %s %d.[/color]" % [LeaderState.FIRST_EVOLUTION_LEVEL, leader.condition_text(), leader.first_evolution_goal])
	elif form == leader.melee_form or form == leader.ranged_form:
		lines.append("[color=#9aa1b9]First evolution: Lv %d and %s %d. Evolves again at Lv %d with %s %d.[/color]" % [LeaderState.FIRST_EVOLUTION_LEVEL, leader.condition_text(), leader.first_evolution_goal, LeaderState.FINAL_EVOLUTION_LEVEL, leader.condition_text(), leader.final_evolution_goal])
	else:
		lines.append("[color=#9aa1b9]Final evolution: Lv %d and %s %d.[/color]" % [LeaderState.FINAL_EVOLUTION_LEVEL, leader.condition_text(), leader.final_evolution_goal])
	lines.append("[b]Team passive - %s[/b]\n%s" % [form.team_bonus_name, form.team_bonus_description])
	if monster.skill:
		lines.append("[b]Skill - %s[/b]\n%s" % [monster.skill.display_name, monster.skill.description])
	if form.ultimate:
		lines.append("[b]Ultimate (Lv 10) - %s[/b]\n%s" % [form.ultimate.display_name, form.ultimate.description])
	if form.is_support:
		lines.append("[color=#9aa1b9]Can cast its ultimate from the leader bench.[/color]")
	return "\n\n".join(lines)


## Unlock / select, Ascension, Start run and Back, under the form's info.
static func _actions(panel: AreaPanel, right: VBoxContainer, first: bool) -> void:
	var unlocked := MetaProgress.unlocked_leaders.has(viewed.id)
	if not unlocked:
		var cost := 0 if first else viewed.unlock_cost
		_button(right, "Choose %s (free)" % viewed.display_name if first else "Unlock for %d Essence" % cost, func() -> void:
			MetaProgress.unlock_leader(viewed)
			panel.refresh(), MetaProgress.essence < cost, &"GoldButton")
	elif MetaProgress.selected_leader != viewed.id:
		_button(right, "Select %s" % viewed.display_name, func() -> void:
			MetaProgress.select_leader(viewed)
			panel.refresh(), false, &"GoldButton")
	# GDD Ascension: unlocked after the first win; picked before a run.
	if MetaProgress.ascension_unlocked():
		var level := MetaProgress.ascension_level
		var title := Label.new()
		title.text = "ASCENSION %d" % level
		title.theme_type_variation = &"HeaderLabel"
		right.add_child(title)
		var row := HBoxContainer.new()
		right.add_child(row)
		for step in [-1, 1]:
			var button := Button.new()
			button.text = "−" if step < 0 else "+"
			button.custom_minimum_size = Vector2(44, 36)
			button.focus_mode = Control.FOCUS_NONE
			button.disabled = level + step < 0 or level + step > Ascension.max_level()
			button.pressed.connect(func() -> void:
				MetaProgress.set_ascension(level + step)
				panel.refresh())
			row.add_child(button)
		var describe := Label.new()
		describe.text = Ascension.describe(level) if level > 0 else "Off"
		describe.theme_type_variation = &"MutedLabel"
		describe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(describe)
	# A locked leader shows only Unlock; Start run appears once it's unlocked.
	var leader := GameData.leader_by_id(MetaProgress.selected_leader)
	if unlocked:
		_button(right, "Start run with %s" % leader.display_name if leader else "Start run", func() -> void:
			RunState.start_run(leader)
			panel.get_tree().change_scene_to_file(RunState.CAMPAIGN_SCENE), leader == null, &"GreenButton")
	_button(right, "Back", panel.close, false, &"")


static func _button(parent: Control, text: String, action: Callable, disabled: bool, variation: StringName) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40.0
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = variation
	button.pressed.connect(action)
	parent.add_child(button)
	return button
