extends SceneTree
## Builds the game's UI theme (res://resources/ui/game_theme.tres) from the
## approved UI mockup colors (UIDraft.html). The project uses it as its
## default theme (Project Settings > GUI > Theme > Custom).
## Run: godot --headless --path . --script res://tools/build_ui_theme.gd
## Edit the colors here and run it again rather than editing the .tres by hand.

const OUTPUT := "res://resources/ui/game_theme.tres"

# Mockup palette.
const UI := Color("#1b1e2b")
const UI2 := Color("#252a3b")
const UI3 := Color("#30364b")
const LINE := Color("#41496a")
const TEXT := Color("#eef0f7")
const MUTED := Color("#9aa1b9")
const ACCENT := Color("#7c6cff")
const GOLD := Color("#f2c14e")
const GREEN := Color("#3fae5a")
const RED := Color("#c9483b")


func _initialize() -> void:
	var theme := Theme.new()
	theme.default_font_size = 15
	_panels(theme)
	_buttons(theme)
	_labels(theme)
	_bars(theme)
	_tabs(theme)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
	var error := ResourceSaver.save(theme, OUTPUT)
	print("Saved %s: %s" % [OUTPUT, error_string(error)])
	quit()


func _box(bg: Color, border := Color.TRANSPARENT, radius := 8, border_width := 1, margin := 8.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width if border.a > 0.0 else 0)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	box.anti_aliasing = true
	return box


func _panels(theme: Theme) -> void:
	var panel := _box(Color(UI, 0.96), LINE, 10, 1, 10.0)
	theme.set_stylebox(&"panel", &"PanelContainer", panel)
	theme.set_stylebox(&"panel", &"Panel", panel)
	# Top-center status pill.
	theme.set_type_variation(&"PillPanel", &"PanelContainer")
	var pill := _box(Color(UI, 0.92), LINE, 18, 1, 6.0)
	pill.content_margin_left = 18.0
	pill.content_margin_right = 18.0
	theme.set_stylebox(&"panel", &"PillPanel", pill)
	# Cards and slots inside panels.
	theme.set_type_variation(&"CardPanel", &"PanelContainer")
	theme.set_stylebox(&"panel", &"CardPanel", _box(UI2, LINE, 8, 1, 8.0))
	theme.set_type_variation(&"SlotPanel", &"PanelContainer")
	theme.set_stylebox(&"panel", &"SlotPanel", _box(Color(0, 0, 0, 0.25), Color(LINE, 0.7), 6, 1, 2.0))
	# Full-screen dim behind modal overlays.
	theme.set_type_variation(&"DimPanel", &"PanelContainer")
	theme.set_stylebox(&"panel", &"DimPanel", _box(Color(0.03, 0.04, 0.07, 0.7), Color.TRANSPARENT, 0, 0, 0.0))
	var tooltip := _box(Color(UI, 0.98), GOLD.darkened(0.2), 6, 1, 8.0)
	theme.set_stylebox(&"panel", &"TooltipPanel", tooltip)
	theme.set_color(&"font_color", &"TooltipLabel", TEXT)


func _button_set(theme: Theme, type: StringName, base: Color, font: Color) -> void:
	theme.set_stylebox(&"normal", type, _box(base, base.lightened(0.25), 7, 1, 8.0))
	theme.set_stylebox(&"hover", type, _box(base.lightened(0.12), base.lightened(0.45), 7, 1, 8.0))
	theme.set_stylebox(&"pressed", type, _box(base.darkened(0.15), base.lightened(0.45), 7, 1, 8.0))
	theme.set_stylebox(&"hover_pressed", type, _box(base.darkened(0.1), base.lightened(0.45), 7, 1, 8.0))
	theme.set_stylebox(&"disabled", type, _box(Color(base.darkened(0.45), 0.7), Color(base, 0.3), 7, 1, 8.0))
	theme.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, type, font)
	theme.set_color(&"font_disabled_color", type, Color(font, 0.4))


func _buttons(theme: Theme) -> void:
	_button_set(theme, &"Button", UI2, TEXT)
	theme.set_stylebox(&"normal", &"Button", _box(UI2, LINE, 7, 1, 8.0))
	theme.set_stylebox(&"hover", &"Button", _box(UI3, ACCENT, 7, 1, 8.0))
	theme.set_stylebox(&"pressed", &"Button", _box(ACCENT.darkened(0.35), ACCENT, 7, 1, 8.0))
	theme.set_stylebox(&"hover_pressed", &"Button", _box(ACCENT.darkened(0.25), ACCENT, 7, 1, 8.0))
	theme.set_stylebox(&"disabled", &"Button", _box(Color(UI, 0.8), Color(LINE, 0.5), 7, 1, 8.0))
	theme.set_color(&"font_disabled_color", &"Button", Color(MUTED, 0.6))
	for variation: StringName in [&"GoldButton", &"GreenButton", &"RedButton"]:
		theme.set_type_variation(variation, &"Button")
	_button_set(theme, &"GoldButton", GOLD, Color("#2a1f05"))
	_button_set(theme, &"GreenButton", GREEN, Color.WHITE)
	_button_set(theme, &"RedButton", RED, Color.WHITE)
	# Flat button for list rows and icons.
	theme.set_type_variation(&"FlatButton", &"Button")
	theme.set_stylebox(&"normal", &"FlatButton", _box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0, 4.0))
	theme.set_stylebox(&"hover", &"FlatButton", _box(Color(UI3, 0.8), Color.TRANSPARENT, 6, 0, 4.0))
	theme.set_stylebox(&"pressed", &"FlatButton", _box(Color(ACCENT, 0.35), ACCENT, 6, 1, 4.0))
	theme.set_stylebox(&"hover_pressed", &"FlatButton", _box(Color(ACCENT, 0.45), ACCENT, 6, 1, 4.0))
	theme.set_stylebox(&"disabled", &"FlatButton", _box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0, 4.0))
	# Small square slot buttons (backpack pieces).
	theme.set_type_variation(&"SlotButton", &"Button")
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var box: StyleBoxFlat = theme.get_stylebox(state, &"Button").duplicate()
		box.set_content_margin_all(2.0)
		theme.set_stylebox(state, &"SlotButton", box)
	var check := _box(Color.TRANSPARENT, Color.TRANSPARENT, 4, 0, 4.0)
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		theme.set_stylebox(state, &"CheckBox", check)
	theme.set_color(&"font_color", &"CheckBox", TEXT)


func _labels(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", TEXT)
	theme.set_type_variation(&"HeaderLabel", &"Label")
	theme.set_color(&"font_color", &"HeaderLabel", MUTED)
	theme.set_font_size(&"font_size", &"HeaderLabel", 12)
	theme.set_type_variation(&"MutedLabel", &"Label")
	theme.set_color(&"font_color", &"MutedLabel", MUTED)
	theme.set_font_size(&"font_size", &"MutedLabel", 13)
	theme.set_type_variation(&"TitleLabel", &"Label")
	theme.set_font_size(&"font_size", &"TitleLabel", 24)
	theme.set_type_variation(&"GoldLabel", &"Label")
	theme.set_color(&"font_color", &"GoldLabel", GOLD)
	theme.set_font_size(&"font_size", &"GoldLabel", 20)


func _bars(theme: Theme) -> void:
	theme.set_stylebox(&"background", &"ProgressBar", _box(UI3, Color.TRANSPARENT, 4, 0, 0.0))
	theme.set_stylebox(&"fill", &"ProgressBar", _box(ACCENT, Color.TRANSPARENT, 4, 0, 0.0))
	theme.set_color(&"font_color", &"ProgressBar", TEXT)
	theme.set_font_size(&"font_size", &"ProgressBar", 11)
	theme.set_type_variation(&"GoldBar", &"ProgressBar")
	theme.set_stylebox(&"fill", &"GoldBar", _box(GOLD, Color.TRANSPARENT, 4, 0, 0.0))
	theme.set_stylebox(&"slider", &"HSlider", _box(UI3, Color.TRANSPARENT, 3, 0, 2.0))
	theme.set_stylebox(&"grabber_area", &"HSlider", _box(ACCENT, Color.TRANSPARENT, 3, 0, 2.0))
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", _box(ACCENT.lightened(0.2), Color.TRANSPARENT, 3, 0, 2.0))
	theme.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())


func _tabs(theme: Theme) -> void:
	theme.set_stylebox(&"tab_selected", &"TabBar", _box(ACCENT.darkened(0.3), ACCENT, 6, 1, 6.0))
	theme.set_stylebox(&"tab_unselected", &"TabBar", _box(UI2, LINE, 6, 1, 6.0))
	theme.set_stylebox(&"tab_hovered", &"TabBar", _box(UI3, ACCENT, 6, 1, 6.0))
	theme.set_color(&"font_selected_color", &"TabBar", TEXT)
	theme.set_color(&"font_unselected_color", &"TabBar", MUTED)
	theme.set_color(&"font_hovered_color", &"TabBar", TEXT)
