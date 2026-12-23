extends SceneTree
## Adds the worn leather backpack styles (tools/make_leather.py) to
## game_theme.tres: LeatherPanel, LeatherSlot(+Button), LeatherHealSlot(+Button),
## LeatherButton. Godot --headless --path . --script res://tools/apply_leather.gd

const DIR := "res://Sprites/UI/leather/x2/"
const THREAD := Color("#decb98")


func _init() -> void:
	var game: Theme = load("res://resources/ui/game_theme.tres")
	game.set_type_variation(&"LeatherPanel", &"PanelContainer")
	var panel := _box("panel", 16.0, 12.0)
	panel.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	panel.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	game.set_stylebox(&"panel", &"LeatherPanel", panel)
	game.set_color(&"font_color", &"LeatherLabel", THREAD)
	game.set_type_variation(&"LeatherLabel", &"Label")
	for pair in [[&"LeatherSlot", "slot"], [&"LeatherHealSlot", "slot_heal"]]:
		game.set_type_variation(pair[0], &"PanelContainer")
		game.set_stylebox(&"panel", pair[0], _box(pair[1], 12.0, 4.0))
		var button_type := StringName(String(pair[0]) + "Button")
		game.set_type_variation(button_type, &"Button")
		_buttons(game, button_type, _box(pair[1], 12.0, 4.0))
	# Wide gear chips with a name (Team & backpack): more side padding so the
	# name clears the stitching.
	game.set_type_variation(&"LeatherChipButton", &"Button")
	var chip := _box("slot", 12.0, 4.0)
	chip.content_margin_left = 12.0
	chip.content_margin_right = 14.0
	_buttons(game, &"LeatherChipButton", chip)
	game.set_type_variation(&"LeatherButton", &"Button")
	var plate := _box("button", 10.0, 6.0)
	plate.content_margin_left = 12.0
	plate.content_margin_right = 12.0
	plate.content_margin_top = 8.0
	_buttons(game, &"LeatherButton", plate)
	print("game: ", error_string(ResourceSaver.save(game, game.resource_path)))
	quit()


func _box(piece: String, margin: float, content: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(DIR + piece + ".png")
	box.set_texture_margin_all(margin)
	box.set_content_margin_all(content)
	return box


func _buttons(theme: Theme, type: StringName, box: StyleBoxTexture) -> void:
	theme.set_stylebox(&"normal", type, box)
	for pair in [[&"hover", 1.2], [&"pressed", 0.8], [&"hover_pressed", 0.9], [&"disabled", 0.6]]:
		var tinted := box.duplicate() as StyleBoxTexture
		tinted.modulate_color = Color(pair[1], pair[1], pair[1])
		theme.set_stylebox(pair[0], type, tinted)
	theme.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, type, THREAD)
