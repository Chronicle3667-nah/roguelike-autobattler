class_name TouchControls
extends Control
## On-screen hub controls for touch screens (GDD mobile controls): a virtual
## joystick (bottom left) that drives the move_* actions, and Enter / Map
## buttons (bottom right) standing in for F and M.

signal interact_pressed
signal map_pressed

const STICK_RADIUS := 90.0
const KNOB_RADIUS := 38.0
## Distance from the bottom-left corner to the joystick centre.
const STICK_MARGIN := Vector2(150, 150)
const DEAD_ZONE := 0.15

var interact_button: Button
var map_button: Button

var _stick_index := -1
var _stick_vector := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	interact_button = _make_button("Enter", Vector2(-170, -150))
	interact_button.pressed.connect(interact_pressed.emit)
	map_button = _make_button("Map", Vector2(-300, -110))
	map_button.pressed.connect(map_pressed.emit)
	resized.connect(queue_redraw)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_release_stick())


func _make_button(text: String, offset_from_corner: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 24)
	button.custom_minimum_size = Vector2(110, 80)
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	button.offset_left = offset_from_corner.x
	button.offset_top = offset_from_corner.y
	button.offset_right = offset_from_corner.x + 110
	button.offset_bottom = offset_from_corner.y + 80
	button.modulate = Color(1, 1, 1, 0.85)
	add_child(button)
	return button


func _stick_center() -> Vector2:
	return Vector2(STICK_MARGIN.x, size.y - STICK_MARGIN.y)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _stick_index == -1 and event.position.distance_to(_stick_center()) <= STICK_RADIUS * 1.4:
			_stick_index = event.index
			_update_stick(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _stick_index:
			_release_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _stick_index:
		_update_stick(event.position)
		get_viewport().set_input_as_handled()


func _update_stick(touch_pos: Vector2) -> void:
	_stick_vector = ((touch_pos - _stick_center()) / STICK_RADIUS).limit_length(1.0)
	_apply(&"move_left", -_stick_vector.x)
	_apply(&"move_right", _stick_vector.x)
	_apply(&"move_up", -_stick_vector.y)
	_apply(&"move_down", _stick_vector.y)
	queue_redraw()


func _apply(action: StringName, amount: float) -> void:
	if amount > DEAD_ZONE:
		Input.action_press(action, amount)
	else:
		Input.action_release(action)


func _release_stick() -> void:
	_stick_index = -1
	_stick_vector = Vector2.ZERO
	for action in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	queue_redraw()


func _draw() -> void:
	var center := _stick_center()
	draw_circle(center, STICK_RADIUS, Color(0, 0, 0, 0.25))
	draw_arc(center, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
	draw_circle(center + _stick_vector * STICK_RADIUS, KNOB_RADIUS, Color(1, 1, 1, 0.55))
