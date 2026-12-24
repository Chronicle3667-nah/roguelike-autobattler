class_name BuilderHouseMenu
extends RefCounted
## Builder House blueprint table (GDD Hub page): the village street from
## the shared StreetLayout, locked places drawn as dashed ruins; clicking a
## place shows its function and cost with a Rebuild button.
## GDD: each area costs more than the last (5, 8, 12, 15 in unlock order).

const PLAN_SIZE := Vector2(620, 220)
const DETAIL_WIDTH := 300.0
const CHALK := Color("#e8f1ff")
## GDD Hub page, Areas table.
const AREA_FUNCTIONS := {
	MetaProgress.AREA_LIBRARY: "Unlock perks that help in the next run, including max lives, Blacksmith capacity and free mutation rerolls.",
	MetaProgress.AREA_BUILDER_HOUSE: "Unlock other areas of the hub.",
	MetaProgress.AREA_RESEARCH_CENTER: "View the monster codex and pick base-form monsters to bring into the next run, up to a capacity.",
	MetaProgress.AREA_BLACKSMITH: "Bring gear into the next run, up to a capacity. Free: costs no Summoner Essence.",
	MetaProgress.AREA_SHOP: "Buy items for the next run with Summoner Essence.",
	MetaProgress.AREA_SUMMONER_ALTAR: "Spend Summoner Essence to unlock new leaders.",
	MetaProgress.AREA_GATE: "Start a run.",
}

## The street (set by the hub scene) and the clicked place.
static var layout: StreetLayout
static var selected: StringName = &""


static func build(panel: AreaPanel) -> void:
	_style_window(panel)
	panel.set_corner_sign("Essence %d" % MetaProgress.essence, load("res://Sprites/UI/icons/essence.png"))
	if selected == &"":
		selected = _first_locked()
	var columns := panel.add_split(DETAIL_WIDTH)
	var title := _label("The village street (west → east). Dashed = ruins, still locked. Click one to see it.", 13)
	title.add_theme_color_override(&"font_color", Color(CHALK, 0.8))
	columns[0].add_child(title)
	var plan := StreetStrip.new()
	plan.layout = layout
	plan.blueprint = true
	plan.custom_minimum_size = PLAN_SIZE
	plan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plan.show_names = true
	plan.clickable = true
	plan.selected = selected
	plan.place_clicked.connect(func(block: StreetBlock) -> void:
		selected = block.area_id
		panel.refresh())
	columns[0].add_child(plan)
	var note := _label("Locked places stand on the street as ruins with a sign. Rebuilding one plays a short build animation the first time you walk past it.", 13)
	note.add_theme_color_override(&"font_color", Color(CHALK, 0.7))
	columns[0].add_child(note)
	_detail(panel, columns[1])


## Blueprint table look (Chronicle 2026-12-24, tools/make_blueprint_ui.py):
## a wooden table frame around a blue blueprint sheet.
static func _style_window(panel: AreaPanel) -> void:
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/blueprint/table.png")
	box.set_texture_margin_all(32.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(36.0)
	box.content_margin_bottom = 30.0
	panel.set_box(box)
	BlacksmithMenu.iron(panel.close_button())


static func _first_locked() -> StringName:
	for block in layout.places():
		if not MetaProgress.has_area(block.area_id):
			return block.area_id
	return MetaProgress.AREA_BUILDER_HOUSE


## Name, function, cost and the Build button of the clicked area.
## The clicked area on a paper work order pinned to the table: name,
## function, cost and the wooden Rebuild button.
static func _detail(panel: AreaPanel, right: VBoxContainer) -> void:
	var area := layout.place(selected)
	var order := PanelContainer.new()
	JournalTheme.paper(order)
	order.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(order)
	var pin := TextureRect.new()
	pin.texture = load("res://Sprites/UI/blueprint/pin.png")
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# On a label, not the container, so it keeps its size.
	pin.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pin.position = Vector2(-7, -30)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	order.add_child(box)
	if area == null:
		box.add_child(_label("Click a place on the street.", 14, &"MutedLabel"))
		return
	var unlocked := MetaProgress.has_area(area.area_id)
	var status := _label("WORK ORDER · BUILT" if unlocked else "WORK ORDER · RUINS", 12, &"HeaderLabel")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status)
	status.add_child(pin)
	var name := _label(area.display_name, 20)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name)
	box.add_child(_label(AREA_FUNCTIONS.get(area.area_id, ""), 14))
	var cost := MetaProgress.next_area_cost()
	if not unlocked:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		var crystal := TextureRect.new()
		crystal.texture = load("res://Sprites/UI/icons/essence.png")
		crystal.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(crystal)
		var price := _label("Cost: %d Summoner Essence" % cost, 14, &"HeaderLabel")
		price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(price)
		box.add_child(row)
		box.add_child(_label("Each area costs more than the last.", 12, &"MutedLabel"))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	JournalTheme.ink_colors(order)
	if unlocked:
		return
	var button := Button.new()
	button.text = "Rebuild · %d" % cost
	button.icon = load("res://Sprites/UI/blueprint/hammer.png")
	button.custom_minimum_size = Vector2(0, 44)
	button.focus_mode = Control.FOCUS_NONE
	_plank(button)
	button.disabled = MetaProgress.essence < cost
	button.pressed.connect(func() -> void:
		MetaProgress.unlock_area(area.area_id)
		panel.refresh())
	box.add_child(button)


## The shop's wooden plank button look.
static func _plank(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var plank := StyleBoxTexture.new()
		plank.texture = load("res://Sprites/UI/shop/plank_%s.png" % state)
		plank.set_texture_margin_all(12.0)
		plank.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		plank.content_margin_left = 14.0
		plank.content_margin_right = 14.0
		plank.content_margin_top = 6.0 + (2.0 if state == "pressed" else 0.0)
		plank.content_margin_bottom = 10.0 - (2.0 if state == "pressed" else 0.0)
		button.add_theme_stylebox_override(state, plank)
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"]:
		button.add_theme_color_override(key, Color("#fae8b4"))
	button.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
	button.add_theme_constant_override(&"outline_size", 4)


static func _label(text: String, font_size: int, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	if variation != &"":
		label.theme_type_variation = variation
	return label
