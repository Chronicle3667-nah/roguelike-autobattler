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

## Menu state kept while the panel refreshes.
static var element_filter := ALL
static var class_filter := ALL
static var selected: MonsterData
static var selected_form: MonsterData


static func build(panel: AreaPanel) -> void:
	var seen := MetaProgress.seen_base_forms()
	var monsters := MetaProgress.codex_base_forms()
	var columns := panel.add_split(DETAIL_WIDTH)
	var left := columns[0]
	var right := columns[1]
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


## "CODEX · N seen" and the 10 / 25 / 50 milestones (✓ once claimed).
static func _milestone_track() -> Label:
	var balance := GameData.balance
	var parts: PackedStringArray = []
	for i in balance.codex_seen_milestones.size():
		var done := i < MetaProgress.codex_milestones_claimed
		parts.append("%s%d seen +%d ✦" % ["✓ " if done else "", balance.codex_seen_milestones[i], balance.codex_seen_rewards[i]])
	var label := Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = "CODEX · %d seen   ·   %s" % [MetaProgress.seen_monsters.size(), "   ·   ".join(parts)]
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
		button.theme_type_variation = &"GreenButton"
		button.disabled = used + cost > capacity
		button.mouse_entered.connect(func() -> void: bar.ghost = cost)
		button.mouse_exited.connect(func() -> void: bar.ghost = 0)
	button.pressed.connect(func() -> void:
		MetaProgress.toggle_research_pick(selected)
		panel.refresh())
	right.add_child(button)


static func _stats_line(monster: MonsterData) -> String:
	return MonsterInfo.stats_line_bbcode(monster)
