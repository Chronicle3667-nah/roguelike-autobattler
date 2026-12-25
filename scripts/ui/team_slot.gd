class_name TeamSlot
extends Control
## One slot of a TeamBoard: draws the monster (or an empty slot) with gold
## gear markers under it. Forwards hover, press and drag-and-drop to its board.

const GEAR_COLOR := Color("#f2c14e")

var unit: MonsterInstance
var board: TeamBoard
var row_color := Color("#41496a")
## Row title (FRONTLINE, BACKLINE, BENCH, LEADER), for the board kit.
var kind := ""
static var _kit_cache := {}
## Draws the sprite (with the mutation aura and badge when mutated).
var _icon: MonsterIcon


func setup(slot_unit: MonsterInstance, owner_board: TeamBoard, color: Color) -> void:
	unit = slot_unit
	board = owner_board
	row_color = color
	custom_minimum_size = Vector2.ONE * owner_board.slot_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	if unit and board.show_tooltips:
		RichTip.set_tip(self, MonsterInfo.describe_bb(unit.data, unit))
	modulate.a = 0.35 if unit and board.dimmed.is_valid() and board.dimmed.call(unit) else 1.0
	if unit:
		_icon = MonsterIcon.new()
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.monster = unit.data
		_icon.mutated = unit.is_mutated()
		add_child(_icon)
		_place_icon()
	mouse_entered.connect(func() -> void:
		if unit:
			board.unit_hovered.emit(unit))
	queue_redraw()


## Sprite area: 62% of the slot, a little above centre (room for gear marks).
func _place_icon() -> void:
	var side := size.x * 0.62 if size.x > 0.0 else custom_minimum_size.x * 0.62
	var slot_size := size if size.x > 0.0 else custom_minimum_size
	_icon.position = slot_size / 2.0 - Vector2(0, 3) - Vector2.ONE * side / 2.0
	_icon.size = Vector2.ONE * side


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _icon:
		_place_icon()


func _gui_input(event: InputEvent) -> void:
	if unit and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		board.unit_pressed.emit(unit)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if board and board.kit:
		draw_texture_rect(_kit_texture(), rect, false)
	else:
		draw_rect(rect, Color(0, 0, 0, 0.25))
		draw_rect(rect, Color(row_color, 0.8), false, 1.5)
	if unit == null:
		return
	for i in unit.gear.size():
		draw_rect(Rect2(size.x / 2.0 - 10 + i * 8, size.y - 7, 5, 4), GEAR_COLOR)
	if unit.is_leader:
		draw_circle(Vector2(6, 6), 3.0, GEAR_COLOR)


func _kit_texture() -> Texture2D:
	var element: GameEnums.Element = RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE
	var name: String = ActBanner.NAMES[element]
	var path := "res://Sprites/UI/fields/%s_slot.png" % name
	if kind == "BENCH":
		path = "res://Sprites/UI/arcane/x2/bench_slot.png"
	elif kind == "LEADER":
		var leader := RunState.roster.leader() if RunState.roster else null
		path = "res://Sprites/UI/arcane/x2/leader_%s.png" % ActBanner.NAMES[leader.data.element if leader else element]
	if not _kit_cache.has(path):
		_kit_cache[path] = load(path)
	return _kit_cache[path]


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


## Inspect-style hover text (RichTip) instead of plain words.
func _make_custom_tooltip(_for_text: String) -> Object:
	return RichTip.build(self)
