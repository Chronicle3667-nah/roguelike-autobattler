extends SceneTree
## Adds kit v2 (pinned notes, journal page) to the saved themes without a
## full rebuild: game_theme.tres has hand tweaks (v0.5 UI pass) that
## build_ui_theme.gd does not know about.
## Godot --headless --path . --script res://tools/apply_kit2.gd

const KIT2 := "res://Sprites/UI/kit_v2/"
const INK := Color("#231b17")


func _init() -> void:
	var game: Theme = load("res://resources/ui/game_theme.tres")
	game.set_type_variation(&"NoteButton", &"Button")
	_buttons(game, &"NoteButton", _note())
	game.set_type_variation(&"JournalPanel", &"PanelContainer")
	var page := StyleBoxTexture.new()
	page.texture = load(KIT2 + "journal_page_x2.png")
	page.texture_margin_left = 28.0
	page.texture_margin_right = 28.0
	page.texture_margin_top = 24.0
	page.texture_margin_bottom = 24.0
	page.set_content_margin_all(12.0)
	page.content_margin_left = 20.0
	page.content_margin_right = 20.0
	game.set_stylebox(&"panel", &"JournalPanel", page)
	print("game: ", error_string(ResourceSaver.save(game, game.resource_path)))
	var page_theme: Theme = load("res://resources/ui/page_theme.tres")
	_buttons(page_theme, &"Button", _note())
	print("page: ", error_string(ResourceSaver.save(page_theme, page_theme.resource_path)))
	quit()


func _note() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(KIT2 + "note_a_x2.png")
	box.texture_margin_left = 20.0
	box.texture_margin_right = 20.0
	box.texture_margin_top = 24.0
	box.texture_margin_bottom = 24.0
	box.set_content_margin_all(8.0)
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
