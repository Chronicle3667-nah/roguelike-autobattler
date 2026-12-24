class_name BlacksmithMenu
extends RefCounted
## Blacksmith (GDD UI page, same layout as the Research Center): tier filter,
## gear grid by tier, and a detail panel with recipe and stats, the capacity
## bar (cost = tier) and the Take button. Taken gear comes into the next run
## for free; click a taken piece to put it back.
## Forge look (Chronicle 2026-12-24, tools/make_forge_ui.py): brick wall
## window in an iron frame, iron plate tabs, gear as slots on wooden racks,
## the selected piece as a paper card, capacity as a heated iron bar. Close
## stays: on touch screens it is the only way out (Escape on keyboards).

const ALL := -1
const GRID_HEIGHT := 440.0
const DETAIL_WIDTH := 330.0
const SLOT := Vector2(52, 52)
const CREAM := Color("#fae8b4")
const EMBER := Color("#ffa040")
const DIR := "res://Sprites/UI/forge/"
const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")

static var tier_filter := ALL
static var selected: GearData


static func build(panel: AreaPanel) -> void:
	_style_window(panel)
	var capacity := MetaProgress.blacksmith_capacity()
	var used := MetaProgress.blacksmith_used()
	var columns := panel.add_split(DETAIL_WIDTH)
	var left := columns[0]
	var right := columns[1]
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override(&"separation", 6)
	for tier in [ALL, 1, 2, 3]:
		var button := Button.new()
		button.text = "All" if tier == ALL else "Tier %d" % tier
		button.toggle_mode = true
		button.button_pressed = tier == tier_filter
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(84, 32)
		iron(button)
		button.pressed.connect(func() -> void:
			tier_filter = tier
			panel.refresh())
		filters.add_child(button)
	left.add_child(filters)
	var capacity_label := _header("CAPACITY %d / %d  ·  cost = tier" % [used, capacity])
	right.add_child(capacity_label)
	var bar := CapacityBar.new()
	bar.heated = true
	bar.custom_minimum_size.y = 22.0
	right.add_child(bar)
	bar.set_values(used, capacity)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = GRID_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := VBoxContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"separation", 6)
	scroll.add_child(grid)
	for tier in [1, 2, 3]:
		if tier_filter != ALL and tier != tier_filter:
			continue
		grid.add_child(_header("TIER %d" % tier))
		var row := _rack(grid)
		for piece in GameData.gear_of_tier(tier):
			var button := _slot(piece)
			button.toggle_mode = true
			button.button_pressed = piece == selected
			button.pressed.connect(func() -> void:
				selected = piece
				panel.refresh())
			button.mouse_entered.connect(func() -> void: bar.ghost = piece.capacity_cost())
			button.mouse_exited.connect(func() -> void: bar.ghost = 0)
			row.add_child(button)
	if selected:
		_detail(panel, right, bar, used, capacity)
	else:
		var hint := _header("Pick a piece on the racks to see it here.")
		hint.add_theme_color_override(&"font_color", Color(CREAM, 0.7))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(hint)
	_taken(panel, right)


static func _style_window(panel: AreaPanel) -> void:
	var box := StyleBoxTexture.new()
	box.texture = load(DIR + "frame.png")
	box.set_texture_margin_all(32.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(34.0)
	box.content_margin_bottom = 30.0
	panel.set_box(box)
	iron(panel.close_button())


## Iron plate look for a button (tabs, Take, Close).
static func iron(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var plate := StyleBoxTexture.new()
		plate.texture = load(DIR + "plate_%s.png" % state)
		plate.set_texture_margin_all(10.0)
		plate.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		plate.content_margin_left = 12.0
		plate.content_margin_right = 12.0
		plate.content_margin_top = 4.0
		plate.content_margin_bottom = 6.0
		button.add_theme_stylebox_override(state, plate)
	button.add_theme_stylebox_override(&"hover_pressed", button.get_theme_stylebox(&"pressed"))
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	button.add_theme_color_override(&"font_color", CREAM)
	button.add_theme_color_override(&"font_hover_color", Color.WHITE)
	button.add_theme_color_override(&"font_pressed_color", EMBER)
	button.add_theme_color_override(&"font_hover_pressed_color", EMBER)


static func _header(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"HeaderLabel"
	label.add_theme_color_override(&"font_color", EMBER)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override(&"outline_size", 4)
	return label


## A wooden weapon rack strip holding a row of slots.
static func _rack(parent: Control) -> HFlowContainer:
	var rack := PanelContainer.new()
	var wood := StyleBoxTexture.new()
	wood.texture = load(DIR + "rack.png")
	wood.set_texture_margin_all(10.0)
	wood.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	wood.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	wood.set_content_margin_all(10.0)
	rack.add_theme_stylebox_override(&"panel", wood)
	parent.add_child(rack)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 6)
	row.add_theme_constant_override(&"v_separation", 6)
	rack.add_child(row)
	return row


## A square rack slot: the piece's picture, a tier pip, the name on hover.
static func _slot(piece: GearData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT
	button.focus_mode = Control.FOCUS_NONE
	button.icon = GearIcon.texture(piece, 2)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxTexture.new()
		box.texture = load(DIR + "slot_%s.png" % state)
		box.set_texture_margin_all(8.0)
		box.set_content_margin_all(6.0)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override(&"hover_pressed", button.get_theme_stylebox(&"pressed"))
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	RichTip.set_tip(button, MonsterInfo.describe_gear_bb(piece))
	var pip := ColorRect.new()
	pip.color = GearPanel.TIER_COLORS[piece.tier - 1]
	pip.size = Vector2(6, 6)
	pip.position = Vector2(SLOT.x - 11, 5)
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(pip)
	return button


static func _detail(panel: AreaPanel, right: VBoxContainer, bar: CapacityBar, used: int, capacity: int) -> void:
	var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
	card.custom_minimum_size = Vector2(170, 210)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.focus_mode = Control.FOCUS_NONE
	right.add_child(card)
	card.set_gear(selected)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.add_theme_font_size_override(&"normal_font_size", 13)
	info.add_theme_color_override(&"default_color", CREAM)
	var text := Readable.format(selected.description)
	if not selected.recipe.is_empty() or selected.recipe_any_three_same:
		text += "\n[color=#ffa040]Recipe:[/color] %s" % MonsterInfo.recipe_text(selected)
	info.text = "[center]%s[/center]" % text
	right.add_child(info)
	var cost := selected.capacity_cost()
	var take := Button.new()
	take.text = "Take (%d capacity)" % cost
	take.custom_minimum_size = Vector2(200, 40)
	take.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	take.focus_mode = Control.FOCUS_NONE
	iron(take)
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
	right.add_child(_header("TAKING (click to put back)"))
	var row := _rack(right)
	for i in picks.size():
		var piece := GameData.gear_by_id(picks[i])
		if piece == null:
			continue
		var button := _slot(piece)
		button.pressed.connect(func() -> void:
			picks.remove_at(i)
			MetaProgress.save_progress()
			panel.refresh())
		row.add_child(button)
