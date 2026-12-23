class_name SummonerAltarMenu
extends RefCounted
## Leader select, opened from the monolith in the Summoner Altar hall (GDD
## Hub page): five leader portraits in a row; below, the viewed leader's
## evolution branch tree drawn with the forms; the clicked form's condition,
## team passive, skill and ultimate show in a panel right of the tree.
## Unlock (Essence) or Select, and Back, sit at the bottom of the info panel;
## the Essence count is on the title line. The first leader is free.
## The run itself starts at the Gate (the Ascension level is picked there).

static var viewed: LeaderData
static var viewed_form: LeaderFormData
## Leader rail scroll, kept across refreshes.
static var rail_scroll := 0

## Portraits shown at once on the rail, and the width of one.
const RAIL_SLOTS := 5
const RAIL_STEP := 122.0


static func build(panel: AreaPanel) -> void:
	if viewed == null:
		viewed = GameData.leader_by_id(MetaProgress.selected_leader) if MetaProgress.has_starting_leader() else GameData.leaders[0]
		viewed_form = null
	# Arcane summoner kit (Chronicle 2026-12-23).
	panel.set_style(&"ArcanePanel", &"ArcaneButton")
	var first := not MetaProgress.has_starting_leader()
	if first:
		panel.add_label("Choose your first leader for free. It acts like your class for each run.", 16, Color(1, 0.85, 0.4))
	panel.add_control(_portraits(panel))
	panel.set_corner_text("✦ Summoner Essence: %d" % MetaProgress.essence)
	# Tree on the left, the selected form's info to its right (UIDraft layout).
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	# Keep the boxes clear of the window's scroll bar.
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_right", 14)
	margin.add_theme_constant_override(&"margin_left", 4)
	margin.add_child(row)
	panel.add_control(margin)
	# The evolution tree sits in its own arcane box (Chronicle 2026-12-23).
	var tree_box := PanelContainer.new()
	tree_box.theme_type_variation = &"ArcaneTreeBox"
	row.add_child(tree_box)
	var tree := LeaderTree.new()
	tree.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tree.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tree_box.add_child(tree)
	tree.build(viewed, viewed_form)
	tree.form_selected.connect(func(form: LeaderFormData) -> void:
		viewed_form = form
		panel.refresh())
	var info_panel := PanelContainer.new()
	info_panel.theme_type_variation = &"ArcaneBox"
	# A narrower box, sized to its text, with the info centered.
	# The info box takes the rest of the row and the tree's height.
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
	var shown_form: LeaderFormData = viewed_form if viewed_form else viewed.base_form
	info.text = "[center]%s[/center]" % _form_text(viewed, shown_form)
	info_box.add_child(MonsterIcon.big(shown_form.monster, 3))
	info_box.add_child(info)
	# Back and Select sit at the bottom of the box.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(spacer)
	_actions(panel, info_box, first)


## The leader rail: portraits on an arcane shelf that scrolls sideways with
## the arrows once there are more leaders than fit (Chronicle 2026-12-23).
static func _portraits(panel: AreaPanel) -> Control:
	var center := CenterContainer.new()
	var rail := PanelContainer.new()
	rail.theme_type_variation = &"ArcaneRail"
	center.add_child(rail)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 6)
	rail.add_child(line)
	var left := Button.new()
	left.theme_type_variation = &"ArcaneArrowL"
	left.custom_minimum_size = Vector2(28, 40)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.focus_mode = Control.FOCUS_NONE
	line.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.custom_minimum_size.x = RAIL_SLOTS * RAIL_STEP
	line.add_child(scroll)
	var right := Button.new()
	right.theme_type_variation = &"ArcaneArrowR"
	right.custom_minimum_size = left.custom_minimum_size
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.focus_mode = Control.FOCUS_NONE
	line.add_child(right)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 18)
	scroll.add_child(row)
	var bar := scroll.get_h_scroll_bar()
	var update := func() -> void:
		rail_scroll = scroll.scroll_horizontal
		left.disabled = scroll.scroll_horizontal <= 0
		right.disabled = scroll.scroll_horizontal >= int(bar.max_value - bar.page)
	bar.changed.connect(update)
	bar.value_changed.connect(func(_v: float) -> void: update.call())
	left.pressed.connect(func() -> void: scroll.scroll_horizontal -= int(RAIL_STEP))
	right.pressed.connect(func() -> void: scroll.scroll_horizontal += int(RAIL_STEP))
	scroll.ready.connect(func() -> void:
		scroll.set_deferred(&"scroll_horizontal", rail_scroll)
		update.call_deferred())
	for leader in GameData.leaders:
		var item := FormButton.new()
		item.setup(leader.base_form.monster, leader == viewed, 56.0, RAIL_STEP - 18.0)
		item.button.theme_type_variation = &"ArcaneNodeButton"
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
	return center


## Condition, team passive, skill and ultimate of one form.
static func _form_text(leader: LeaderData, form: LeaderFormData) -> String:
	var monster := form.monster
	var lines: PackedStringArray = ["[b]%s[/b]  [color=#9aa1b9]%s[/color]" % [monster.display_name, Readable.traits_bb([monster.element], [monster.monster_class], true)]]
	if form == leader.base_form:
		lines.append("[color=#9aa1b9]Starting form. Evolves at Lv %d with %s %d.[/color]" % [LeaderState.FIRST_EVOLUTION_LEVEL, leader.condition_text(), leader.first_evolution_goal])
	elif form == leader.melee_form or form == leader.ranged_form:
		lines.append("[color=#9aa1b9]First evolution: Lv %d and %s %d. Evolves again at Lv %d with %s %d.[/color]" % [LeaderState.FIRST_EVOLUTION_LEVEL, leader.condition_text(), leader.first_evolution_goal, LeaderState.FINAL_EVOLUTION_LEVEL, leader.condition_text(), leader.final_evolution_goal])
	else:
		lines.append("[color=#9aa1b9]Final evolution: Lv %d and %s %d.[/color]" % [LeaderState.FINAL_EVOLUTION_LEVEL, leader.condition_text(), leader.final_evolution_goal])
	lines.append("%s\n%s" % [Readable.pill_bb(&"team", "Team passive · " + form.team_bonus_name, Readable.ICONS + "team_passive.png"), Readable.format(form.team_bonus_description)])
	if monster.skill:
		lines.append("%s\n%s" % [MonsterInfo.skill_header_bbcode(monster.skill), Readable.format(monster.skill.description)])
	if form.ultimate:
		lines.append("%s [color=#9aa1b9](Lv 10)[/color]\n%s" % [Readable.kind_tag(Readable.Kind.ULTIMATE, form.ultimate.display_name), Readable.format(form.ultimate.description)])
	if form.is_support:
		lines.append("[color=#9aa1b9]Can cast its ultimate from the leader bench.[/color]")
	return "\n\n".join(lines)


## Unlock / Select and Back, under the form's info.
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
	_button(right, "Back", panel.close, false, &"ArcaneButton")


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
