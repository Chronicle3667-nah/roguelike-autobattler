class_name BlacksmithMenu
extends RefCounted
## Blacksmith (GDD UI page, same layout as the Research Center): tier filter,
## gear grid by tier, and a detail panel with recipe and stats, the capacity
## slot bar (cost = tier) and the Take button. Taken gear comes into the
## next run for free; click a taken piece to put it back.

const ALL := -1
const GRID_HEIGHT := 400.0
const DETAIL_WIDTH := 360.0

static var tier_filter := ALL
static var selected: GearData


static func build(panel: AreaPanel) -> void:
	var capacity := MetaProgress.blacksmith_capacity()
	var used := MetaProgress.blacksmith_used()
	var columns := panel.add_split(DETAIL_WIDTH)
	var left := columns[0]
	var right := columns[1]
	var filters := HFlowContainer.new()
	for tier in [ALL, 1, 2, 3]:
		var button := Button.new()
		button.text = "All" if tier == ALL else "Tier %d" % tier
		button.toggle_mode = true
		button.button_pressed = tier == tier_filter
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void:
			tier_filter = tier
			panel.refresh())
		filters.add_child(button)
	left.add_child(filters)
	var capacity_label := Label.new()
	capacity_label.theme_type_variation = &"HeaderLabel"
	capacity_label.text = "CAPACITY %d / %d  ·  cost = tier" % [used, capacity]
	right.add_child(capacity_label)
	var bar := CapacityBar.new()
	right.add_child(bar)
	bar.set_values(used, capacity)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = GRID_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := VBoxContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for tier in [1, 2, 3]:
		if tier_filter != ALL and tier != tier_filter:
			continue
		var title := Label.new()
		title.text = "TIER %d" % tier
		title.theme_type_variation = &"HeaderLabel"
		grid.add_child(title)
		var row := HFlowContainer.new()
		grid.add_child(row)
		for piece in GameData.gear_of_tier(tier):
			var button := Button.new()
			button.text = piece.display_name
			GearIcon.apply(button, piece, 2)
			button.toggle_mode = true
			button.button_pressed = piece == selected
			button.focus_mode = Control.FOCUS_NONE
			button.add_theme_color_override(&"font_color", GearPanel.TIER_COLORS[tier - 1])
			button.pressed.connect(func() -> void:
				selected = piece
				panel.refresh())
			button.mouse_entered.connect(func() -> void: bar.ghost = piece.capacity_cost())
			button.mouse_exited.connect(func() -> void: bar.ghost = 0)
			row.add_child(button)
	if selected:
		_detail(panel, right, bar, used, capacity)
	_taken(panel, right)


static func _detail(panel: AreaPanel, right: VBoxContainer, bar: CapacityBar, used: int, capacity: int) -> void:
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.add_theme_font_size_override(&"normal_font_size", 13)
	var text := "[b]%s[/b]  [color=#9aa1b9]Tier %d[/color]\n%s\n%s" % [selected.display_name, selected.tier, MonsterInfo.stats_bbcode(selected), Readable.format(selected.description)]
	if not selected.recipe.is_empty() or selected.recipe_any_three_same:
		text += "\n[color=#9aa1b9]Recipe: %s[/color]" % MonsterInfo.recipe_text(selected)
	info.text = text
	var sprite := TextureRect.new()
	sprite.texture = GearIcon.texture(selected, 3)
	sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(sprite)
	right.add_child(info)
	var cost := selected.capacity_cost()
	var take := Button.new()
	take.text = "Take (%d capacity)" % cost
	take.theme_type_variation = &"GreenButton"
	take.custom_minimum_size.y = 40.0
	take.focus_mode = Control.FOCUS_NONE
	take.disabled = used + cost > capacity
	take.mouse_entered.connect(func() -> void: bar.ghost = cost)
	take.mouse_exited.connect(func() -> void: bar.ghost = 0)
	take.pressed.connect(func() -> void:
		MetaProgress.blacksmith_picks.append(selected.id)
		MetaProgress.save_progress()
		panel.refresh())
	right.add_child(take)


## Pieces taken for the next run; clicking one puts it back.
static func _taken(panel: AreaPanel, right: VBoxContainer) -> void:
	var picks := MetaProgress.blacksmith_picks
	if picks.is_empty():
		return
	var title := Label.new()
	title.text = "TAKING (click to put back)"
	title.theme_type_variation = &"HeaderLabel"
	right.add_child(title)
	var row := HFlowContainer.new()
	right.add_child(row)
	for i in picks.size():
		var piece := GameData.gear_by_id(picks[i])
		if piece == null:
			continue
		var button := Button.new()
		button.text = piece.display_name
		GearIcon.apply(button, piece, 2)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void:
			picks.remove_at(i)
			MetaProgress.save_progress()
			panel.refresh())
		row.add_child(button)
