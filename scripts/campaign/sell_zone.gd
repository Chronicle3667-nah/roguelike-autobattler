class_name SellZone
extends PanelContainer
## Shop Sell basket (GDD Shop node), under the gear offers: a dashed red box.
## Drag in every monster (field or bench) and backpack gear piece you don't
## need; each shows as a tile (click to take it back out). Once something is
## in, a "Sell N for +X Gold?" prompt with Cancel / red Sell appears in the
## middle. Nothing sells until Sell is pressed. The leader is refused (GDD).

## Sell was pressed for everything in the basket.
signal sell_pressed
## The basket's contents changed (to dim pending monsters and gear).
signal contents_changed
## Something was refused, with the reason.
signal refused(reason: String)

const COLOR := Color("#e05a4f")
const DASH := 8.0
const GAP := 5.0
const TILE := Vector2(48, 48)

## Monsters waiting to be sold.
var units: Array[MonsterInstance] = []
## Backpack gear waiting to be sold, by backpack index.
var gear_indices: Array[int] = []
## Mutation items waiting to be sold, by index in RunState.items.
var item_indices: Array[int] = []
## Healing items waiting to be sold, by index in RunState.bag.
var bag_indices: Array[int] = []
## Gold for one entry: price_of_unit(unit) / price_of_gear(index).
var price_of_unit: Callable
var price_of_gear: Callable

var _hovering := false
var _hint: Label
var _tiles: HFlowContainer
var _prompt: VBoxContainer
var _prompt_label: Label


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 120)
	# A wooden sell crate with a coin slot (Chronicle 2026-12-24).
	var style := StyleBoxTexture.new()
	style.texture = load("res://Sprites/UI/shop/crate.png")
	style.set_texture_margin_all(16.0)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.set_content_margin_all(16)
	style.content_margin_top = 34
	add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_hint = Label.new()
	_hint.text = "SELL: drag a monster, gear or item here"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override(&"font_color", Color("#fae8b4"))
	_hint.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.7))
	_hint.add_theme_constant_override(&"outline_size", 4)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_hint)
	_tiles = HFlowContainer.new()
	_tiles.alignment = FlowContainer.ALIGNMENT_CENTER
	_tiles.add_theme_constant_override(&"h_separation", 4)
	_tiles.add_theme_constant_override(&"v_separation", 4)
	_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_tiles)
	# The prompt sits in the middle of the remaining space.
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(center)
	_prompt = VBoxContainer.new()
	_prompt.add_theme_constant_override(&"separation", 6)
	center.add_child(_prompt)
	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override(&"font_size", 16)
	_prompt_label.add_theme_color_override(&"font_color", Color("#ffd866"))
	_prompt_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	_prompt_label.add_theme_constant_override(&"outline_size", 4)
	_prompt.add_child(_prompt_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 10)
	_prompt.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(110, 36)
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(clear)
	buttons.add_child(cancel)
	var sell := Button.new()
	sell.text = "Sell"
	sell.theme_type_variation = &"RedButton"
	sell.custom_minimum_size = Vector2(110, 36)
	sell.focus_mode = Control.FOCUS_NONE
	sell.pressed.connect(sell_pressed.emit)
	buttons.add_child(sell)
	mouse_exited.connect(func() -> void:
		_hovering = false
		queue_redraw())
	_rebuild()


func is_empty() -> bool:
	return units.is_empty() and gear_indices.is_empty() and item_indices.is_empty() and bag_indices.is_empty()


func has_unit(unit: MonsterInstance) -> bool:
	return units.has(unit)


func has_gear(index: int) -> bool:
	return gear_indices.has(index)


func has_item(index: int) -> bool:
	return item_indices.has(index)


func has_bag_item(index: int) -> bool:
	return bag_indices.has(index)


func total_gold() -> int:
	var total := 0
	for unit in units:
		total += price_of_unit.call(unit)
	for index in gear_indices:
		total += price_of_gear.call(index)
	for index in bag_indices:
		total += RunState.bag_sell_price(RunState.bag[index])
	return total + item_indices.size() * GameData.balance.item_sell_price


## Empties the basket (Cancel, or after selling).
func clear() -> void:
	units.clear()
	gear_indices.clear()
	item_indices.clear()
	bag_indices.clear()
	_rebuild()


func _rebuild() -> void:
	for child in _tiles.get_children():
		child.queue_free()
	for unit in units:
		var tile := _tile(unit.data.display_name)
		var icon := MonsterIcon.new()
		icon.monster = unit.data
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(icon)
		tile.pressed.connect(func() -> void:
			units.erase(unit)
			_rebuild())
	for index in gear_indices:
		var piece := RunState.gear_inventory[index]
		var tile := _tile(piece.display_name)
		GearIcon.apply(tile, piece, 2)
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.pressed.connect(func() -> void:
			gear_indices.erase(index)
			_rebuild())
	for index in item_indices:
		var item := RunState.items[index]
		var tile := _tile(item.display_name)
		tile.text = item.display_name.get_slice(" ", item.display_name.get_slice_count(" ") - 1)
		tile.clip_text = true
		tile.add_theme_font_size_override(&"font_size", 10)
		tile.add_theme_color_override(&"font_color", MutationMark.COLOR)
		tile.pressed.connect(func() -> void:
			item_indices.erase(index)
			_rebuild())
	for index in bag_indices:
		var item := RunState.bag[index]
		var tile := _tile(item.display_name)
		tile.text = item.display_name.get_slice(" ", item.display_name.get_slice_count(" ") - 1)
		tile.clip_text = true
		tile.add_theme_font_size_override(&"font_size", 10)
		tile.add_theme_color_override(&"font_color", ItemBagFullDialog.COLOR)
		tile.pressed.connect(func() -> void:
			bag_indices.erase(index)
			_rebuild())
	var count := units.size() + gear_indices.size() + item_indices.size() + bag_indices.size()
	_prompt.visible = count > 0
	_tiles.visible = count > 0
	GoldText.apply(_prompt_label, "Sell %d for +%d{g}?" % [count, total_gold()] if count > 0 else "")
	contents_changed.emit()
	if count > 0:
		_reveal_prompt.call_deferred()


## The basket sits at the bottom of a scrolling column: scroll so the
## "Sell N for +X?" prompt and its buttons are in view without scrolling.
func _reveal_prompt() -> void:
	await get_tree().process_frame
	var node := get_parent()
	while node and not node is ScrollContainer:
		node = node.get_parent()
	if node and _prompt.visible:
		(node as ScrollContainer).ensure_control_visible(_prompt)


func _tile(tooltip: String) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = &"SlotButton"
	tile.custom_minimum_size = TILE
	tile.focus_mode = Control.FOCUS_NONE
	tile.tooltip_text = tooltip + " (click to take it back)"
	_tiles.add_child(tile)
	return tile


func _draw() -> void:
	# The coin slot on the lid, lit gold while something can be dropped in.
	var slot := Rect2(size.x / 2.0 - 36.0, 12.0, 72.0, 10.0)
	if _hovering:
		draw_rect(slot.grow(6), Color(1.0, 0.8, 0.3, 0.25))
		draw_rect(slot.grow(3), Color(1.0, 0.85, 0.4, 0.45))
	draw_rect(slot.grow(2), Color("#231814"))
	draw_rect(slot, Color("#ffd866") if _hovering else Color("#120c0a"))


func _dashed(from: Vector2, to: Vector2) -> void:
	var length := from.distance_to(to)
	var dir := (to - from) / length
	var at := 0.0
	while at < length:
		draw_line(from + dir * at, from + dir * minf(at + DASH, length), COLOR, 2.0)
		at += DASH + GAP


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok := _accepts(data)
	if _hovering != ok:
		_hovering = ok
		queue_redraw()
	return ok


func _accepts(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	match data.get("type"):
		"unit":
			return not data.unit.is_leader and not units.has(data.unit)
		"backpack_gear":
			return not gear_indices.has(data.index)
		"backpack_item":
			return not item_indices.has(data.index)
		"bag_item":
			return not bag_indices.has(data.index)
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_hovering = false
	queue_redraw()
	if data.type == "unit":
		units.append(data.unit)
	elif data.type == "backpack_item":
		item_indices.append(data.index)
	elif data.type == "bag_item":
		bag_indices.append(data.index)
	else:
		gear_indices.append(data.index)
	_rebuild()


func _notification(what: int) -> void:
	# A refused drag explains itself when released over the basket.
	if what == NOTIFICATION_DRAG_END and is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position()):
		var data: Variant = get_viewport().gui_get_drag_data()
		if data is Dictionary and data.get("type") == "unit" and data.unit.is_leader:
			refused.emit("The leader can't be sold.")
