class_name TeamSlot
extends Control
## One slot of a TeamBoard: draws the monster (or an empty slot) with gold
## gear markers under it. Forwards hover, press and drag-and-drop to its board.

const GEAR_COLOR := Color("#f2c14e")

var unit: MonsterInstance
var board: TeamBoard
var row_color := Color("#41496a")


func setup(slot_unit: MonsterInstance, owner_board: TeamBoard, color: Color) -> void:
	unit = slot_unit
	board = owner_board
	row_color = color
	custom_minimum_size = Vector2.ONE * owner_board.slot_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	if unit and board.show_tooltips:
		tooltip_text = MonsterInfo.describe(unit.data, unit)
	mouse_entered.connect(func() -> void:
		if unit:
			board.unit_hovered.emit(unit))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if unit and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		board.unit_pressed.emit(unit)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0, 0, 0, 0.25))
	draw_rect(rect, Color(row_color, 0.8), false, 1.5)
	if unit == null:
		return
	var center := size / 2.0 - Vector2(0, 3)
	var side := size.x * 0.62
	if unit.data.sprite:
		draw_texture_rect(unit.data.sprite, Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side), false)
	else:
		MonsterVisual.draw_placeholder(self, unit.data, center, side / 26.0)
	for i in unit.gear.size():
		draw_rect(Rect2(size.x / 2.0 - 10 + i * 8, size.y - 7, 5, 4), GEAR_COLOR)
	if unit.is_leader:
		draw_circle(Vector2(6, 6), 3.0, GEAR_COLOR)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if unit == null or not board.draggable:
		return null
	var preview := Label.new()
	preview.text = unit.data.display_name
	set_drag_preview(preview)
	return {"type": "unit", "unit": unit}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return unit != null and board.accept_drop.is_valid() and board.accept_drop.call(data, unit)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	board.on_drop.call(data, unit)
