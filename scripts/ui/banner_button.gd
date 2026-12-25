class_name BannerButton
extends RefCounted
## Cloth banner buttons in the act's element colours (Chronicle 2026-12-23,
## tools/make_button_banners.py): Battle uses the big banner, Upgrade the
## small one.

const CAP := 16.0


## Styles `button` as the element's cloth banner.
static func apply(button: Button, element: GameEnums.Element, big: bool = true) -> void:
	var name: String = ActBanner.NAMES[element]
	var size := "big" if big else "small"
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxTexture.new()
		box.texture = load("res://Sprites/UI/banners/button/%s_%s_%s.png" % [name, size, state])
		box.texture_margin_left = CAP
		box.texture_margin_right = CAP
		box.texture_margin_top = 8.0 if big else 6.0
		box.texture_margin_bottom = 10.0 if big else 8.0
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		box.content_margin_left = CAP + 4.0
		box.content_margin_right = CAP + 4.0
		var sink := 2.0 if state == "pressed" else 0.0
		box.content_margin_top = (4.0 if big else 2.0) + sink
		box.content_margin_bottom = (8.0 if big else 6.0) - sink
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override(&"hover_pressed", button.get_theme_stylebox(&"pressed"))
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	var text: Color = ActBanner.TEXT[element]
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(key, text)
	button.add_theme_color_override(&"font_disabled_color", Color("#c8c4cc"))
	button.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.7))
	button.add_theme_constant_override(&"outline_size", 4)
	for key in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color", &"icon_focus_color"]:
		button.add_theme_color_override(key, Color.WHITE)
