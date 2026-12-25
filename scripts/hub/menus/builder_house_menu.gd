class_name BuilderHouseMenu
extends RefCounted
## Builder House blueprint table (GDD Hub page): the village places from
## the shared StreetLayout as building cards (ruins while locked); picking a
## card shows its function and cost with the Rebuild button.
## GDD: each area costs more than the last (5, 8, 12, 15 in unlock order).

const DETAIL_WIDTH := 300.0
const CHALK := Color("#e8f1ff")
const CARD_SIZE := Vector2(150, 196)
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
	var title := _label("The village places, west to east. Grey cards are ruins, still locked. Pick one to see it.", 13)
	title.add_theme_color_override(&"font_color", Color(CHALK, 0.8))
	columns[0].add_child(title)
	# Building cards (Chronicle 2026-12-24): each shows the building as it
	# stands on the street; picking one shows it in the work order.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	columns[0].add_child(grid)
	for block in layout.places():
		grid.add_child(_card(panel, block))
	_detail(panel, columns[1])


## One building card: the building drawn by its own StreetFront (ruins with
## scaffolding while locked) on a blueprint panel in a wooden frame, the
## name on a parchment plate and its state under it.
static func _card(panel: AreaPanel, block: StreetBlock) -> Button:
	var built := MetaProgress.has_area(block.area_id)
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_NONE
	card.toggle_mode = true
	card.button_pressed = block.area_id == selected
	var base := "card_normal" if built else "card_ruin"
	for state in ["normal", "hover", "pressed"]:
		var name: String = base
		if state == "hover":
			name = "card_hover" if built else "card_ruin"
		elif state == "pressed":
			name = "card_selected"
		var frame := StyleBoxTexture.new()
		frame.texture = load("res://Sprites/UI/blueprint/%s.png" % name)
		frame.set_texture_margin_all(12.0)
		frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		card.add_theme_stylebox_override(state, frame)
	card.add_theme_stylebox_override(&"hover_pressed", card.get_theme_stylebox(&"pressed"))
	card.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	card.pressed.connect(func() -> void:
		selected = block.area_id
		panel.refresh())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_right = -12
	box.offset_top = 12
	box.offset_bottom = -10
	box.add_theme_constant_override(&"separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var picture := TextureRect.new()
	picture.texture = _building_texture(block)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not built:
		picture.modulate = Color(0.85, 0.85, 0.9)
	box.add_child(picture)
	var plate := PanelContainer.new()
	var parchment := StyleBoxTexture.new()
	parchment.texture = load("res://Sprites/UI/village/parchment.png")
	parchment.set_texture_margin_all(10.0)
	parchment.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	parchment.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	parchment.content_margin_left = 6.0
	parchment.content_margin_right = 6.0
	parchment.content_margin_top = 4.0
	parchment.content_margin_bottom = 4.0
	plate.add_theme_stylebox_override(&"panel", parchment)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(plate)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(lines)
	var name_label := _label(block.display_name, 12)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override(&"font_color", Color("#231814"))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(name_label)
	var state_label := _label("Built" if built else "Ruins", 10)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.add_theme_color_override(&"font_color", Color("#3f7a3a") if built else Color("#8a3a2a"))
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(state_label)
	return card


## The building as it stands on the street, rendered once by its own
## StreetFront into a transparent viewport (cached per area and state).
static var _pictures := {}


static func _building_texture(block: StreetBlock) -> Texture2D:
	var key := "%s_%s" % [block.area_id, MetaProgress.has_area(block.area_id)]
	if _pictures.has(key) and is_instance_valid(_pictures[key]):
		return (_pictures[key] as SubViewport).get_texture()
	var view := SubViewport.new()
	view.transparent_bg = true
	view.size = Vector2i(block.size + Vector2(60, 70))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var front := StreetFront.new()
	front.position = Vector2(view.size.x / 2.0, view.size.y - 6.0)
	view.add_child(front)
	front.setup(block)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(view)
	_pictures[key] = view
	return view.get_texture()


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
	# The building's picture instead of its name (Chronicle 2026-12-24).
	var picture := TextureRect.new()
	picture.texture = _building_texture(area)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size = Vector2(0, 170)
	picture.tooltip_text = area.display_name
	box.add_child(picture)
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
