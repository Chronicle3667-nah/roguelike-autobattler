class_name TouchControls
extends Control
## On-screen hub controls for touch screens (GDD Controls, hub mobile): ◀ ▶
## bottom left, Run (hold) next to Interact bottom right. The buttons press
## the same input actions as the keyboard. The map opens from the minimap.
## Village look (Chronicle 2026-12-24, tools/make_village_map_ui.py): round
## wooden buttons with carved arrows; Run and Interact as round buttons
## with a boot and a hand icon and their name underneath.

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
	_hold_button("", &"run", Vector2(-MARGIN * 1.5 - BUTTON_SIZE.x * 2.0, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_RIGHT)
	var interact := _button("", Vector2(-MARGIN - BUTTON_SIZE.x, -MARGIN - BUTTON_SIZE.y), Control.PRESET_BOTTOM_RIGHT)
	_medallion(interact, "interact", "Interact")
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


## Run and Interact: round buttons with an icon and a small name under
## them. "wood" = carved like the arrows, "brass" = brass-rimmed medallion.
static var medallion_style := "brass"


func _medallion(button: Button, id: String, caption: String) -> void:
	var brass := medallion_style == "brass"
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := StyleBoxTexture.new()
		var kind := "brass" if brass else "round"
		box.texture = load(DIR + "%s_%s.png" % [kind, "pressed" if state.contains("pressed") else "normal"])
		button.add_theme_stylebox_override(state, box)
	button.icon = load(DIR + "icon_%s%s.png" % [id, "_light" if brass else ""])
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", 14)
	label.add_theme_color_override(&"font_color", Color("#fae8b4"))
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override(&"outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	# Just under the button, in the screen margin.
	label.offset_top = 0.0
	label.offset_bottom = 16.0
	button.add_child(label)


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
	var button := _button(text, offset, preset)
	if action == &"run":
		_medallion(button, "run", "Run")
	elif action == &"move_left":
		_round(button, "left")
	elif action == &"move_right":
		_round(button, "right")
	button.button_down.connect(Input.action_press.bind(action))
	button.button_up.connect(Input.action_release.bind(action))
