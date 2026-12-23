extends SceneTree
## Adds the arcane summoner kit (tools/make_arcane.py) to game_theme.tres:
## ArcanePanel, ArcaneBox, ArcaneRowLit, ArcaneRowDim, ArcaneButton,
## ArcaneNodeButton, ArcaneTabBar.
## Godot --headless --path . --script res://tools/apply_arcane.gd

const DIR := "res://Sprites/UI/arcane/x2/"
const TEXT := Color("#e9e0ff")
const TEXT_DIM := Color("#9a93b8")


func _init() -> void:
	var game: Theme = load("res://resources/ui/game_theme.tres")
	_panel(game, &"ArcanePanel", _box("panel", 32.0, 16.0, true))
	_panel(game, &"ArcaneBox", _box("box", 12.0, 10.0))
	_panel(game, &"ArcaneRowLit", _box("row_lit", 8.0, 6.0))
	_panel(game, &"ArcaneRowDim", _box("row_dim", 8.0, 6.0))
	game.set_type_variation(&"ArcaneButton", &"Button")
	var plate := _box("button", 8.0, 8.0)
	plate.content_margin_left = 14.0
	plate.content_margin_right = 14.0
	_buttons(game, &"ArcaneButton", plate, plate)
	# Small icon buttons (battle speed, pause): thin padding.
	game.set_type_variation(&"ArcaneIconButton", &"Button")
	var small := _box("button", 8.0, 4.0)
	small.content_margin_left = 8.0
	small.content_margin_right = 8.0
	_buttons(game, &"ArcaneIconButton", small, small)
	game.set_type_variation(&"ArcaneNodeButton", &"Button")
	_buttons(game, &"ArcaneNodeButton", _box("node", 10.0, 6.0), _box("node_on", 10.0, 6.0))
	_panel(game, &"ArcaneTreeBox", _box("tree_frame", 16.0, 8.0))
	var rail := _box("strip", 10.0, 6.0)
	rail.content_margin_bottom = 10.0
	rail.content_margin_left = 6.0
	rail.content_margin_right = 6.0
	_panel(game, &"ArcaneRail", rail)
	for side in ["l", "r"]:
		var type := StringName("ArcaneArrow" + side.to_upper())
		game.set_type_variation(type, &"Button")
		var arrow := _box("arrow_" + side, 6.0, 0.0)
		_buttons(game, type, arrow, arrow)
	game.set_type_variation(&"ArcaneTabBar", &"TabBar")
	var on := _box("tab_on", 8.0, 6.0)
	on.content_margin_left = 12.0
	on.content_margin_right = 12.0
	var off := _box("tab_off", 8.0, 6.0)
	off.content_margin_left = 12.0
	off.content_margin_right = 12.0
	var hover := off.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.3, 1.3, 1.4)
	game.set_stylebox(&"tab_selected", &"ArcaneTabBar", on)
	game.set_stylebox(&"tab_unselected", &"ArcaneTabBar", off)
	game.set_stylebox(&"tab_hovered", &"ArcaneTabBar", hover)
	game.set_stylebox(&"tab_focus", &"ArcaneTabBar", StyleBoxEmpty.new())
	game.set_color(&"font_selected_color", &"ArcaneTabBar", TEXT)
	game.set_color(&"font_unselected_color", &"ArcaneTabBar", TEXT_DIM)
	game.set_color(&"font_hovered_color", &"ArcaneTabBar", TEXT)
	print("game: ", error_string(ResourceSaver.save(game, game.resource_path)))
	quit()


func _panel(theme: Theme, type: StringName, box: StyleBoxTexture) -> void:
	theme.set_type_variation(type, &"PanelContainer")
	theme.set_stylebox(&"panel", type, box)


func _box(piece: String, margin: float, content: float, tile := false) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(DIR + piece + ".png")
	box.set_texture_margin_all(margin)
	box.set_content_margin_all(content)
	if tile:
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return box


func _buttons(theme: Theme, type: StringName, box: StyleBoxTexture, on: StyleBoxTexture) -> void:
	theme.set_stylebox(&"normal", type, box)
	var hover := box.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.25, 1.25, 1.35)
	theme.set_stylebox(&"hover", type, hover)
	theme.set_stylebox(&"pressed", type, on)
	var hover_on := on.duplicate() as StyleBoxTexture
	hover_on.modulate_color = Color(1.15, 1.15, 1.2)
	theme.set_stylebox(&"hover_pressed", type, hover_on)
	var disabled := box.duplicate() as StyleBoxTexture
	disabled.modulate_color = Color(0.6, 0.6, 0.65)
	theme.set_stylebox(&"disabled", type, disabled)
	theme.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, type, TEXT)
	theme.set_color(&"font_disabled_color", type, TEXT_DIM)
