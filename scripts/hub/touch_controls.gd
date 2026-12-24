class_name TouchControls
extends Control
## On-screen hub controls for touch screens (GDD Controls, hub mobile): ◀ ▶
## bottom left, Run (hold) next to Interact bottom right. The buttons press
## the same input actions as the keyboard. The map opens from the minimap.
## Village look (Chronicle 2026-12-24, tools/make_village_map_ui.py): round
## wooden buttons with carved arrows, Run and Interact as wooden signs with
## burnt-in letters.

signal interact_pressed

const BUTTON_SIZE := Vector2(80, 80)
const MARGIN := 24.0
const DIR := "res://Sprites/UI/village_map/"
const BURNT := Color("#2a160c")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_button("", &"move_left", Vector2(MARGIN, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_LEFT)
	_hold_button("", &"move_right", Vector2(MARGIN * 1.5 + BUTTON_SIZE.x, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_LEFT)
	_hold_button("Run", &"run", Vector2(-MARGIN * 1.5 - BUTTON_SIZE.x * 2.6, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_RIGHT)
	var interact := _button("F\nInteract", Vector2(-MARGIN - BUTTON_SIZE.x * 1.3, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_RIGHT, 1.3)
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
	button.modulate = Color(1, 1, 1, 0.9)
	_sign(button)
	add_child(button)
	return button


## Wooden sign look with burnt letters.
func _sign(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var board := StyleBoxTexture.new()
		board.texture = load(DIR + ("sign_pressed.png" if state.contains("pressed") else "sign_normal.png"))
		board.set_texture_margin_all(12.0)
		board.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		board.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		button.add_theme_stylebox_override(state, board)
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(key, BURNT)
	button.add_theme_constant_override(&"outline_size", 0)


## Round wooden button with a carved arrow.
func _round(button: Button, arrow: String) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var wood := StyleBoxTexture.new()
		wood.texture = load(DIR + ("round_pressed.png" if state.contains("pressed") else "round_normal.png"))
		button.add_theme_stylebox_override(state, wood)
	button.icon = load(DIR + "arrow_%s.png" % arrow)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


## A button that holds an input action while pressed (walk, run).
func _hold_button(text: String, action: StringName, offset: Vector2, preset: Control.LayoutPreset) -> void:
	var button := _button(text, offset, preset, 1.3 if action == &"run" else 1.0)
	if action == &"move_left":
		_round(button, "left")
	elif action == &"move_right":
		_round(button, "right")
	button.button_down.connect(Input.action_press.bind(action))
	button.button_up.connect(Input.action_release.bind(action))
