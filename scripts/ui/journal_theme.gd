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
const RED_INK := Color("#8e2a22")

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
	# Green, gold, red and slot buttons on the same paper plate, with
	# coloured ink for the kind.
	var inks := {&"GreenButton": GREEN_INK, &"GoldButton": AMBER, &"RedButton": RED_INK}
	for type in [&"GreenButton", &"SlotButton", &"GoldButton", &"RedButton", &"ArcaneButton"]:
		_theme.set_type_variation(type, &"Button")
		for item in page.get_stylebox_list(&"Button"):
			_theme.set_stylebox(item, type, page.get_stylebox(item, &"Button"))
		for item in page.get_color_list(&"Button"):
			var ink: Color = inks.get(type, page.get_color(item, &"Button"))
			_theme.set_color(item, type, page.get_color(item, &"Button") if item == &"font_disabled_color" else ink)
		_theme.set_color(&"font_outline_color", type, none)
		_theme.set_constant(&"outline_size", type, 0)
	# Form controls (pause menu) in ink.
	for type in [&"CheckBox", &"CheckButton", &"OptionButton", &"TabBar", &"TabContainer", &"LineEdit"]:
		for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color", &"font_selected_color", &"font_unselected_color"]:
			_theme.set_color(item, type, INK if item != &"font_unselected_color" else MUTED)
		_theme.set_color(&"font_outline_color", type, none)
		_theme.set_constant(&"outline_size", type, 0)
	for item in page.get_stylebox_list(&"Button"):
		_theme.set_stylebox(item, &"OptionButton", page.get_stylebox(item, &"Button"))
	# Paper tabs: the open one light with an ink edge, the rest darker.
	var tab_on := StyleBoxFlat.new()
	tab_on.bg_color = Color("#f6ead0")
	tab_on.border_color = INK
	tab_on.set_border_width_all(2)
	tab_on.border_width_bottom = 0
	tab_on.content_margin_left = 8.0
	tab_on.content_margin_right = 8.0
	tab_on.content_margin_top = 4.0
	tab_on.content_margin_bottom = 4.0
	var tab_off := tab_on.duplicate() as StyleBoxFlat
	tab_off.bg_color = Color("#d2bc8e")
	tab_off.border_color = MUTED
	tab_off.border_width_bottom = 2
	for type in [&"TabContainer", &"TabBar"]:
		_theme.set_stylebox(&"tab_selected", type, tab_on)
		_theme.set_stylebox(&"tab_hovered", type, tab_on)
		_theme.set_stylebox(&"tab_unselected", type, tab_off)
	_theme.set_stylebox(&"panel", &"TabContainer", StyleBoxEmpty.new())
	var card := StyleBoxTexture.new()
	card.texture = load("res://Sprites/UI/kit_mix/x2/card.png")
	card.set_texture_margin_all(18.0)
	card.set_content_margin_all(12.0)
	_theme.set_type_variation(&"CardPanel", &"PanelContainer")
	_theme.set_stylebox(&"panel", &"CardPanel", card)
	return _theme


## A pop-up panel on paper with ink text (Chronicle 2026-12-23).
static func paper(panel: Control) -> void:
	panel.theme = get_theme()
	if panel is PanelContainer:
		var box := StyleBoxTexture.new()
		box.texture = load("res://Sprites/UI/kit_mix/x2/page.png")
		box.set_texture_margin_all(28.0)
		box.set_content_margin_all(26.0)
		panel.add_theme_stylebox_override(&"panel", box)


## Light text colours set on labels and buttons under `root` (tier names,
## item names) turned to a darker ink of the same hue, for paper.
static func ink_colors(root: Node) -> void:
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		for key in [&"font_color", &"default_color"]:
			if control.has_theme_color_override(key):
				var color := control.get_theme_color(key)
				if color.get_luminance() > 0.5:
					control.add_theme_color_override(key, color.darkened(0.55))
		if control is RichTextLabel:
			(control as RichTextLabel).text = Readable.on_parchment((control as RichTextLabel).text)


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
