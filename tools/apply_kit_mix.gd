extends SceneTree
## Puts the kit "mix" pieces (tools/make_kit_mix.py) into the saved themes:
## monster cards and the parchment page (inspect panel, tooltips).
## Godot --headless --path . --script res://tools/apply_kit_mix.gd

const MIX := "res://Sprites/UI/kit_mix/x2/"
const INK := Color("#231b17")


func _init() -> void:
	var page_theme: Theme = load("res://resources/ui/page_theme.tres")
	var card := _box("card", 18.0, 6.0)
	card.content_margin_top = 8.0
	card.content_margin_bottom = 6.0
	_buttons(page_theme, &"Button", card)
	var page := _box("page", 28.0, 12.0)
	page_theme.set_stylebox(&"panel", &"PanelContainer", page)
	page_theme.set_stylebox(&"panel", &"Panel", page)
	print("page: ", error_string(ResourceSaver.save(page_theme, page_theme.resource_path)))
	var game: Theme = load("res://resources/ui/game_theme.tres")
	game.set_stylebox(&"panel", &"TooltipPanel", _box("page", 28.0, 12.0))
	print("game: ", error_string(ResourceSaver.save(game, game.resource_path)))
	quit()


func _box(piece: String, margin: float, content: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(MIX + piece + ".png")
	box.texture_margin_left = margin
	box.texture_margin_right = margin
	box.texture_margin_top = margin
	box.texture_margin_bottom = margin
	box.set_content_margin_all(content)
	box.content_margin_left = maxf(content, margin)
	box.content_margin_right = maxf(content, margin)
	return box


func _buttons(theme: Theme, type: StringName, box: StyleBoxTexture) -> void:
	theme.set_stylebox(&"normal", type, box)
	for pair in [[&"hover", 1.12], [&"pressed", 0.82], [&"hover_pressed", 0.9], [&"disabled", 0.6]]:
		var tinted := box.duplicate() as StyleBoxTexture
		tinted.modulate_color = Color(pair[1], pair[1], pair[1])
		theme.set_stylebox(pair[0], type, tinted)
	theme.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, type, INK)
