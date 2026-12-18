extends CanvasLayer
## Touch-screen helpers (GDD mobile controls).
## Long-press anything that shows a tooltip or a hover preview on desktop to
## see it on a phone. The tooltip stays until the next touch. A long-press
## does not also count as a tap, so holding a button only shows its info.
## Does nothing on devices without a touch screen.

const LONG_PRESS_TIME := 0.45
## Finger movement (pixels) that cancels a long-press (it becomes a drag).
const MOVE_TOLERANCE := 14.0
const MAX_WIDTH := 420.0

var _touching := false
var _touch_index := -1
var _touch_pos := Vector2.ZERO
var _held := 0.0
var _fired := false
var _hover_target: Control
var _panel: PanelContainer
var _label: Label
var _rich: Control


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	style.border_color = Color(0.85, 0.75, 0.45)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override(&"panel", style)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 160
	_label.add_theme_font_size_override(&"font_size", 15)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	add_child(_panel)
	_panel.hide()


static func is_touch() -> bool:
	# The project setting lets touch controls be tried on desktop with the mouse.
	return DisplayServer.is_touchscreen_available() \
		or ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_dismiss()
			_touching = true
			_touch_index = event.index
			_touch_pos = event.position
			_held = 0.0
			_fired = false
		elif event.index == _touch_index:
			_touching = false
			if _fired:
				# Buttons also react to the touch release itself.
				get_viewport().set_input_as_handled()
			# Clear after this frame's events, in case something else (e.g. a
			# gear drag on the board) already took the matching mouse release.
			set_deferred(&"_fired", false)
	elif event is InputEventScreenDrag and _touching and event.index == _touch_index:
		if event.position.distance_to(_touch_pos) > MOVE_TOLERANCE:
			_touching = false
	elif event is InputEventMouseButton and _fired and not event.pressed and event.position.x > -9000:
		# The tap that the long-press replaced: move the pointer off the pressed
		# control first so the release does not count as a click. (_fired is
		# cleared by the touch release that follows.)
		var away := InputEventMouseMotion.new()
		away.position = Vector2(-10000, -10000)
		away.global_position = away.position
		away.button_mask = MOUSE_BUTTON_MASK_LEFT
		var release: InputEventMouseButton = event.duplicate()
		release.position = away.position
		release.global_position = away.position
		get_viewport().set_input_as_handled()
		_push_away.call_deferred(away, release)


func _push_away(away: InputEventMouseMotion, release: InputEventMouseButton) -> void:
	get_viewport().push_input(away)
	get_viewport().push_input(release)


func _process(delta: float) -> void:
	if not _touching or _fired:
		return
	_held += delta
	if _held >= LONG_PRESS_TIME:
		_long_press(_touch_pos)


func _long_press(pos: Vector2) -> void:
	var target := _find_target(pos)
	if target == null:
		return
	_fired = true
	if not target.get_signal_connection_list(&"mouse_entered").is_empty():
		_hover_target = target
		target.mouse_entered.emit()
	if target.tooltip_text != "":
		_show_tooltip(target.tooltip_text, pos, target)


func _dismiss() -> void:
	_panel.hide()
	if is_instance_valid(_hover_target):
		_hover_target.mouse_exited.emit()
	_hover_target = null


## The smallest visible control under the point that has a tooltip or a hover
## preview (smallest = most specific, e.g. a button inside a panel).
func _find_target(pos: Vector2) -> Control:
	var best: Control = null
	var best_area := INF
	for node in get_tree().root.find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or not control.is_visible_in_tree() or control == _panel or control == _label:
			continue
		if control.tooltip_text == "" and control.get_signal_connection_list(&"mouse_entered").is_empty():
			continue
		var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
		if not rect.has_point(pos):
			continue
		var area := rect.size.x * rect.size.y
		if area < best_area:
			best_area = area
			best = control
	return best


func _show_tooltip(text: String, pos: Vector2, target: Control = null) -> void:
	# Inspect-style rich text (RichTip) where the control has it.
	if is_instance_valid(_rich):
		_rich.queue_free()
	_rich = RichTip.build(target) if target else null
	_label.visible = _rich == null
	if _rich:
		_rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(_rich)
	_label.text = text
	_label.custom_minimum_size.x = 0
	_panel.reset_size()
	var font := _label.get_theme_font(&"font")
	var longest := 0.0
	for line in text.split("\n"):
		longest = maxf(longest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	_label.custom_minimum_size.x = clampf(longest, 160.0, MAX_WIDTH)
	_panel.show()
	_panel.reset_size()
	await get_tree().process_frame
	var view := get_viewport().get_visible_rect().size
	var size := _panel.size
	# Above the finger when there is room, otherwise below; kept on screen.
	var at := pos + Vector2(-size.x / 2.0, -size.y - 40.0)
	if at.y < 4.0:
		at.y = pos.y + 40.0
	at.x = clampf(at.x, 4.0, view.x - size.x - 4.0)
	at.y = clampf(at.y, 4.0, view.y - size.y - 4.0)
	_panel.position = at
