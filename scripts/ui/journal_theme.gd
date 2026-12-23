class_name JournalTheme
extends RefCounted
## Ink-on-paper look for journal screens (event, run end; Chronicle
## 2026-12-23): set `JournalTheme.get_theme()` as a container's theme and its
## labels turn to ink, buttons to paper plates (page theme), card panels
## to paper cards. Fonts still come from the game theme.

const INK := Color("#231b17")
const AMBER := Color("#8a5a12")
const MUTED := Color("#6e5a3c")
const GREEN_INK := Color("#2e6b34")

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var page: Theme = load("res://resources/ui/page_theme.tres")
	_theme = Theme.new()
	_theme.merge_with(page)
	var none := Color(0, 0, 0, 0)
	for pair in [[&"Label", INK], [&"TitleLabel", INK], [&"HeaderLabel", AMBER], [&"MutedLabel", MUTED], [&"GoldLabel", AMBER]]:
		if pair[0] != &"Label":
			_theme.set_type_variation(pair[0], &"Label")
		_theme.set_color(&"font_color", pair[0], pair[1])
		_theme.set_color(&"font_outline_color", pair[0], none)
		_theme.set_constant(&"outline_size", pair[0], 0)
	_theme.set_color(&"default_color", &"RichTextLabel", INK)
	# Green and slot buttons on the same paper plate.
	for type in [&"GreenButton", &"SlotButton"]:
		_theme.set_type_variation(type, &"Button")
		for item in page.get_stylebox_list(&"Button"):
			_theme.set_stylebox(item, type, page.get_stylebox(item, &"Button"))
		for item in page.get_color_list(&"Button"):
			_theme.set_color(item, type, GREEN_INK if type == &"GreenButton" and item != &"font_disabled_color" else page.get_color(item, &"Button"))
	var card := StyleBoxTexture.new()
	card.texture = load("res://Sprites/UI/kit_mix/x2/card.png")
	card.set_texture_margin_all(18.0)
	card.set_content_margin_all(12.0)
	_theme.set_type_variation(&"CardPanel", &"PanelContainer")
	_theme.set_stylebox(&"panel", &"CardPanel", card)
	return _theme


static func page_box(side: String) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/map/page_%s.png" % side)
	box.set_texture_margin_all(24.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(30.0)
	return box


static func cover_box() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/map/journal_cover.png")
	box.set_texture_margin_all(20.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(14.0)
	return box
