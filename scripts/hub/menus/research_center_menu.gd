class_name ResearchCenterMenu
extends RefCounted
## Monster Research Center / codex (GDD UI page): milestone track on top,
## then every base form sorted by element, with an element and class filter
## bar above. Unseen monsters show as a dark silhouette named "???". The detail panel on the right
## has the capacity slot bar (a hovered pick shows as a ghost, red when it
## won't fit), the evolution line drawn with the forms (click a form for its
## stats, skill, passive and attacks) and the Choose button. Chosen monsters
## come into the next run and use capacity by rarity.

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
const ALL := -1
const GRID_HEIGHT := 400.0
const DETAIL_WIDTH := 360.0
const STUDY := "res://Sprites/UI/study/"
const CREAM := Color("#fae8b4")

## Menu state kept while the panel refreshes.
static var element_filter := ALL
static var class_filter := ALL
static var selected: MonsterData
static var selected_form: MonsterData


static func build(panel: AreaPanel) -> void:
	_style_window(panel)
	var seen := MetaProgress.seen_base_forms()
	var monsters := MetaProgress.codex_base_forms()
	var columns := panel.add_split(DETAIL_WIDTH)
	var left := columns[0]
	# The detail side on an open notebook page.
	var page := PanelContainer.new()
	JournalTheme.paper(page)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns[1].add_child(page)
	var right := VBoxContainer.new()
	right.add_theme_constant_override(&"separation", 8)
	page.add_child(right)
	left.add_child(_milestone_track())
	left.add_child(_filter_bar(panel, GameEnums.Element.keys(), element_filter, func(value: int) -> void: element_filter = value))
	left.add_child(_filter_bar(panel, GameEnums.MonsterClass.keys(), class_filter, func(value: int) -> void: class_filter = value))
	monsters = monsters.filter(func(m: MonsterData) -> bool:
		# An unseen monster's class stays hidden, so the class filter skips it.
		return (element_filter == ALL or m.element == element_filter) and (class_filter == ALL or (seen.has(m) and m.monster_class == class_filter)))
	monsters.sort_custom(func(a: MonsterData, b: MonsterData) -> bool:
		if a.element != b.element:
			return a.element < b.element
		return a.display_name < b.display_name)
	# Detail column: capacity bar first, so card hovers can show their ghost.
	var used := MetaProgress.research_used()
	var capacity := MetaProgress.research_capacity()
	var capacity_label := Label.new()
	capacity_label.theme_type_variation = &"HeaderLabel"
	capacity_label.text = "CAPACITY %d / %d  ·  Common 1, Rare 2" % [used, capacity]
	right.add_child(capacity_label)
	var bar := CapacityBar.new()
	bar.bookmarks = true
	bar.custom_minimum_size.y = 38.0
	right.add_child(bar)
	bar.set_values(used, capacity)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = GRID_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for monster in monsters:
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		grid.add_child(card)
		if not seen.has(monster):
			card.set_unknown(monster)
			continue
		var chosen := MetaProgress.codex_picks.has(monster.id)
		card.set_monster(monster, "Chosen" if chosen else "Cost %d" % MetaProgress.research_cost(monster))
		card.modulate = Color(1, 1, 0.6) if chosen else Color.WHITE
		card.pressed.connect(func() -> void:
			selected = monster
			selected_form = monster
			panel.refresh())
		if not chosen:
			card.mouse_entered.connect(func() -> void: bar.ghost = MetaProgress.research_cost(monster))
			card.mouse_exited.connect(func() -> void: bar.ghost = 0)
	if selected and monsters.has(selected) and seen.has(selected):
		_detail(panel, right, bar, used, capacity)
	else:
		var hint := Label.new()
		hint.text = "Pick a monster to see its evolution line and bring it into the next run."
		hint.theme_type_variation = &"MutedLabel"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(hint)
	JournalTheme.ink_colors(page)


## Scholar's study look (Chronicle 2026-12-24, tools/make_study_ui.py): a
## bookshelf frame around a green leather desk, brass Close.
static func _style_window(panel: AreaPanel) -> void:
	var box := StyleBoxTexture.new()
	box.texture = load(STUDY + "frame.png")
	box.set_texture_margin_all(32.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(36.0)
	box.content_margin_top = 34.0
	panel.set_box(box)
	brass(panel.close_button(), "button")


## Brass-edged look for a button: "tab" (filters) or "button" (Choose, Close).
static func brass(button: Button, kind: String) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var plate := StyleBoxTexture.new()
		plate.texture = load(STUDY + "%s_%s.png" % [kind, state])
		plate.set_texture_margin_all(8.0)
		plate.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		plate.content_margin_left = 10.0
		plate.content_margin_right = 10.0
		plate.content_margin_top = 4.0
		plate.content_margin_bottom = 5.0
		button.add_theme_stylebox_override(state, plate)
	button.add_theme_stylebox_override(&"hover_pressed", button.get_theme_stylebox(&"pressed"))
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	var text := Color("#2b1a0e") if kind == "button" else CREAM
	for key in [&"font_color", &"font_hover_color"]:
		button.add_theme_color_override(key, text)
	button.add_theme_color_override(&"font_pressed_color", Color("#ffe08a") if kind == "tab" else Color("#2b1a0e"))
	button.add_theme_color_override(&"font_hover_pressed_color", Color("#ffe08a") if kind == "tab" else Color("#2b1a0e"))
	button.add_theme_color_override(&"font_disabled_color", Color("#9a9a9a"))


## "CODEX · N seen" and the 10 / 25 / 50 milestones as a track of wax
## seals, pressed once reached, each with its Essence reward.
static func _milestone_track() -> HBoxContainer:
	var balance := GameData.balance
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var title := _brass_label("CODEX · %d seen" % MetaProgress.seen_monsters.size())
	row.add_child(title)
	for i in balance.codex_seen_milestones.size():
		var done := i < MetaProgress.codex_milestones_claimed
		var line := ColorRect.new()
		line.color = Color("#d6ac50") if done else Color(0.84, 0.67, 0.31, 0.35)
		line.custom_minimum_size = Vector2(20, 2)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(line)
		var seal := TextureRect.new()
		seal.texture = load(STUDY + ("seal_on.png" if done else "seal_off.png"))
		seal.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		seal.tooltip_text = "Reached" if done else "Not reached yet"
		row.add_child(seal)
		var label := _brass_label("%d" % balance.codex_seen_milestones[i])
		label.modulate.a = 1.0 if done else 0.6
		row.add_child(label)
		var crystal := TextureRect.new()
		crystal.texture = load("res://Sprites/UI/icons/essence.png")
		crystal.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		crystal.modulate.a = label.modulate.a
		row.add_child(crystal)
		var reward := _brass_label("+%d" % balance.codex_seen_rewards[i])
		reward.modulate.a = label.modulate.a
		row.add_child(reward)
	return row


static func _brass_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"HeaderLabel"
	label.add_theme_color_override(&"font_color", Color("#f6d682"))
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override(&"outline_size", 4)
	return label


## A row of toggle buttons: "All" plus one per name. `on_pick` gets ALL or the index.
static func _filter_bar(panel: AreaPanel, names: Array, current: int, on_pick: Callable) -> HFlowContainer:
	var row := HFlowContainer.new()
	for i in range(ALL, names.size()):
		var button := Button.new()
		button.text = "All" if i == ALL else String(names[i]).capitalize()
		if i != ALL:
			# Trait icon (same art as the synergy tracker) beside the word.
			button.icon = load(Readable.ICONS + String(names[i]).to_lower() + ".png")
			button.expand_icon = false
			button.add_theme_constant_override(&"icon_max_width", 16)
		button.toggle_mode = true
		button.button_pressed = i == current
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 13)
		brass(button, "tab")
		button.pressed.connect(func() -> void:
			on_pick.call(i)
			panel.refresh())
		row.add_child(button)
	return row


## Evolution line, info of the clicked form, then Choose / Remove.
static func _detail(panel: AreaPanel, right: VBoxContainer, bar: CapacityBar, used: int, capacity: int) -> void:
	right.add_child(FormButton.line(selected, selected_form, func(form: MonsterData) -> void:
		selected_form = form
		panel.refresh()))
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.add_theme_font_size_override(&"normal_font_size", 12)
	info.add_theme_font_size_override(&"bold_font_size", 13)
	var form := selected_form if selected_form else selected
	right.add_child(MonsterIcon.big(form, 3))
	info.text = "[b]%s[/b]\n[color=#9aa1b9]%s[/color]\n%s\n\n%s" % [form.display_name, MonsterInfo.subtitle(form), MonsterInfo.tags_bbcode(form), _stats_line(form)] + "\n\n" + MonsterInfo.body_bbcode(form)
	right.add_child(info)
	var chosen := MetaProgress.codex_picks.has(selected.id)
	var cost := MetaProgress.research_cost(selected)
	var button := Button.new()
	button.custom_minimum_size.y = 40.0
	button.focus_mode = Control.FOCUS_NONE
	if chosen:
		button.text = "Remove from the next run"
	elif not MetaProgress.can_research(selected):
		button.text = "Mythicals can't be taken"
		button.disabled = true
	else:
		button.text = "Choose (%d capacity)" % cost
		button.disabled = used + cost > capacity
		button.mouse_entered.connect(func() -> void: bar.ghost = cost)
		button.mouse_exited.connect(func() -> void: bar.ghost = 0)
	button.pressed.connect(func() -> void:
		MetaProgress.toggle_research_pick(selected)
		panel.refresh())
	brass(button, "button")
	right.add_child(button)


static func _stats_line(monster: MonsterData) -> String:
	return MonsterInfo.stats_line_bbcode(monster)
