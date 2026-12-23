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
	# Summoner Gate (Chronicle 2026-12-23: "make the entire summoner gate menu this style").
	game.set_type_variation(&"MixPagePanel", &"PanelContainer")
	var bar_page := _box("page_plain", 28.0, 12.0)
	bar_page.content_margin_left = 20.0
	bar_page.content_margin_right = 20.0
	game.set_stylebox(&"panel", &"MixPagePanel", bar_page)
	game.set_type_variation(&"MixCardPanel", &"PanelContainer")
	game.set_stylebox(&"panel", &"MixCardPanel", _box("card", 18.0, 10.0))
	game.set_color(&"font_color", &"MixLabel", INK)
	game.set_type_variation(&"MixLabel", &"Label")
	game.set_type_variation(&"MixMutedLabel", &"Label")
	game.set_color(&"font_color", &"MixMutedLabel", Color("#6e5a3c"))
	game.set_type_variation(&"MixButton", &"Button")
	var plate := _box("button", 10.0, 6.0)
	plate.content_margin_left = 10.0
	plate.content_margin_right = 10.0
	_buttons(game, &"MixButton", plate)
	for pair in [[&"MixBar", &"ProgressBar"], [&"MixGoldBar", &"GoldBar"]]:
		game.set_type_variation(pair[0], &"ProgressBar")
		game.set_stylebox(&"background", pair[0], _box("trough", 6.0, 0.0))
		game.set_stylebox(&"fill", pair[0], game.get_stylebox(&"fill", pair[1]))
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
