class_name TouchControls
extends Control
## On-screen hub controls for touch screens (GDD Controls, hub mobile): ◀ ▶
## bottom left, Run (hold) next to Interact bottom right. The buttons press
## the same input actions as the keyboard. The map opens from the minimap.

signal interact_pressed

const BUTTON_SIZE := Vector2(80, 80)
const MARGIN := 24.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_button("◀", &"move_left", Vector2(MARGIN, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_LEFT)
	_hold_button("▶", &"move_right", Vector2(MARGIN * 1.5 + BUTTON_SIZE.x, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_LEFT)
	_hold_button("Run", &"run", Vector2(-MARGIN * 1.5 - BUTTON_SIZE.x * 2.3, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_RIGHT)
	var interact := _button("F\nInteract", Vector2(-MARGIN - BUTTON_SIZE.x * 1.3, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_RIGHT, 1.3)
	interact.theme_type_variation = &"GreenButton"
	interact.pressed.connect(interact_pressed.emit)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			for action in [&"move_left", &"move_right", &"run"]:
				Input.action_release(action))


func _button(text: String, offset: Vector2, preset: Control.LayoutPreset, width_scale := 1.0) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 24)
	button.set_anchors_preset(preset)
	var size_px := Vector2(BUTTON_SIZE.x * width_scale, BUTTON_SIZE.y)
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + size_px.x
	button.offset_bottom = offset.y + size_px.y
	button.modulate = Color(1, 1, 1, 0.85)
	add_child(button)
	return button


## A button that holds an input action while pressed (walk, run).
func _hold_button(text: String, action: StringName, offset: Vector2, preset: Control.LayoutPreset) -> void:
	var button := _button(text, offset, preset, 1.3 if action == &"run" else 1.0)
	button.button_down.connect(Input.action_press.bind(action))
	button.button_up.connect(Input.action_release.bind(action))
