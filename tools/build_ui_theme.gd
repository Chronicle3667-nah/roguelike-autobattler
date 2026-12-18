extends SceneTree
## Builds the game's UI theme (res://resources/ui/game_theme.tres) from the
## approved UI mockup colors (UIDraft.html). The project uses it as its
## default theme (Project Settings > GUI > Theme > Custom).
## Run: godot --headless --path . --script res://tools/build_ui_theme.gd
## Edit the colors here and run it again rather than editing the .tres by hand.

const OUTPUT := "res://resources/ui/game_theme.tres"
## Sub-theme for parchment surfaces (Gate cards, inspect panel, tooltips):
## set a Control's theme to it and its children get dark ink text.
const PAGE_OUTPUT := "res://resources/ui/page_theme.tres"
## Stone & Seal frame kit (PixelLab, 2026-12-17), pre-scaled 2x so UI pixels
## match monster pixels. Set USE_KIT = false to go back to flat boxes.
const KIT := "res://Sprites/UI/kit_v1/x2/"
const USE_KIT := true
## Pixel fonts by Pix3M (CC BY, see Fonts/CREDITS.txt): Romulus for body text,
## Alagard for titles. Both sit on a 16 px grid; sizes are whole multiples of
## it so letters stay crisp. Summoner's Hand fonts are fallbacks for symbols
## (arrows, stars, dashes) the Pix3M fonts lack.
const USE_FONT := true
const BODY_FONT := "res://Fonts/romulus.ttf"
const TITLE_FONT := "res://Fonts/alagard.ttf"
const BODY_FALLBACK := "res://Fonts/summoners_hand.ttf"
const TITLE_FALLBACK := "res://Fonts/summoners_hand_title.ttf"
const BODY_SIZE := 16
const TITLE_SIZE := 16

# Stone & Seal palette (GDD UI theme).
const INK := Color("#231b17")
const SEPIA := Color("#6b5440")
const PARCHMENT_TEXT := Color("#efe6cf")
const STONE_GOLD := Color("#d4a845")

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
	if USE_FONT:
		_fonts(theme)
	if USE_KIT:
		_kit(theme)
		var page := _page_theme()
		print("Saved %s: %s" % [PAGE_OUTPUT, error_string(ResourceSaver.save(page, PAGE_OUTPUT))])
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


## 9-slice box from a kit piece. Margins are in (2x) texture pixels.
func _tex(piece: String, margin: float, content := 10.0, margin_y := -1.0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(KIT + piece + ".png")
	var my := margin if margin_y < 0.0 else margin_y
	box.texture_margin_left = margin
	box.texture_margin_right = margin
	box.texture_margin_top = my
	box.texture_margin_bottom = my
	box.set_content_margin_all(content)
	box.content_margin_left = maxf(content, margin)
	box.content_margin_right = maxf(content, margin)
	return box


func _plaque(color: String) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/buttons/plaque_%s.png" % color)
	box.set_texture_margin_all(8.0)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 8.0
	return box


func _tinted(box: StyleBoxTexture, tint: Color) -> StyleBoxTexture:
	var copy: StyleBoxTexture = box.duplicate()
	copy.modulate_color = tint
	return copy


func _texture_buttons(theme: Theme, type: StringName, box: StyleBoxTexture, font: Color) -> void:
	theme.set_stylebox(&"normal", type, box)
	theme.set_stylebox(&"hover", type, _tinted(box, Color(1.18, 1.18, 1.18)))
	theme.set_stylebox(&"pressed", type, _tinted(box, Color(0.8, 0.8, 0.8)))
	theme.set_stylebox(&"hover_pressed", type, _tinted(box, Color(0.9, 0.9, 0.9)))
	theme.set_stylebox(&"disabled", type, _tinted(box, Color(0.55, 0.55, 0.55, 0.7)))
	theme.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, type, font)
	theme.set_color(&"font_disabled_color", type, Color(font, 0.45))


## Swaps the flat boxes for the Stone & Seal kit pieces.
func _kit(theme: Theme) -> void:
	var window := _tex("window", 28.0, 14.0)
	window.content_margin_top = 18.0
	window.content_margin_bottom = 12.0
	theme.set_stylebox(&"panel", &"PanelContainer", window)
	theme.set_stylebox(&"panel", &"Panel", window)
	theme.set_stylebox(&"panel", &"PillPanel", _tex("banner", 24.0, 8.0, 20.0))
	theme.set_stylebox(&"panel", &"CardPanel", _tex("tooltip", 20.0, 10.0, 16.0))
	theme.set_stylebox(&"panel", &"SlotPanel", _tex("slot", 14.0, 4.0))
	theme.set_stylebox(&"panel", &"TooltipPanel", _tex("page", 28.0, 12.0))
	theme.set_color(&"font_color", &"TooltipLabel", INK)
	_texture_buttons(theme, &"Button", _tex("button_square", 12.0, 8.0), PARCHMENT_TEXT)
	# Main action buttons: plaque style from tools/make_buttons.py (wax seal dropped).
	_texture_buttons(theme, &"GreenButton", _plaque("green"), Color.WHITE)
	_texture_buttons(theme, &"GoldButton", _plaque("bronze"), Color("#fff1df"))
	_texture_buttons(theme, &"RedButton", _plaque("red"), Color("#fff1df"))
	var slot := _tex("slot", 14.0, 2.0)
	_texture_buttons(theme, &"SlotButton", slot, PARCHMENT_TEXT)
	var bar_bg := _tex("bar_plain", 8.0, 0.0)
	theme.set_stylebox(&"background", &"ProgressBar", bar_bg)
	theme.set_stylebox(&"background", &"GoldBar", _tex("bar_gold", 8.0, 0.0))
	theme.set_color(&"font_color", &"HeaderLabel", STONE_GOLD)
	theme.set_color(&"font_color", &"Label", PARCHMENT_TEXT)


## Parchment sub-theme: page frame, Gate-card buttons and dark ink text.
func _page_theme() -> Theme:
	var page := Theme.new()
	var frame := _tex("page", 28.0, 12.0)
	page.set_stylebox(&"panel", &"PanelContainer", frame)
	page.set_stylebox(&"panel", &"Panel", frame)
	var card := _tex("card", 18.0, 6.0)
	card.content_margin_top = 8.0
	card.content_margin_bottom = 6.0
	_texture_buttons(page, &"Button", card, INK)
	page.set_color(&"font_color", &"Label", INK)
	page.set_type_variation(&"MutedLabel", &"Label")
	page.set_color(&"font_color", &"MutedLabel", SEPIA)
	page.set_type_variation(&"HeaderLabel", &"Label")
	page.set_color(&"font_color", &"HeaderLabel", Color("#8a6424"))
	page.set_color(&"default_color", &"RichTextLabel", INK)
	return page


## Pixel fonts: body everywhere, title font for big headings and gold numbers.
func _fonts(theme: Theme) -> void:
	var body_fallback := _pixel_font(BODY_FALLBACK, 12)
	var body := _pixel_font(BODY_FONT, BODY_SIZE, [body_fallback])
	var title := _pixel_font(TITLE_FONT, TITLE_SIZE, [body, _pixel_font(TITLE_FALLBACK, 24)])
	theme.default_font = body
	theme.default_font_size = BODY_SIZE
	for type: StringName in [&"HeaderLabel", &"MutedLabel", &"ProgressBar"]:
		theme.set_font_size(&"font_size", type, BODY_SIZE)
	for type: StringName in [&"TitleLabel", &"GoldLabel"]:
		theme.set_font(&"font", type, title)
		theme.set_font_size(&"font_size", type, TITLE_SIZE)


## Copy of a font that always renders on its pixel grid: any requested size is
## drawn at the nearest whole multiple of the native size (13 -> 12, 26 -> 24).
func _pixel_font(path: String, native_size: int, fallbacks: Array[Font] = []) -> FontFile:
	var font: FontFile = (load(path) as FontFile).duplicate(true)
	font.fallbacks = fallbacks
	font.fixed_size = native_size
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.hinting = TextServer.HINTING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var out := path.get_basename() + "_pixel.tres"
	print("Saved %s: %s" % [out, error_string(ResourceSaver.save(font, out))])
	return load(out)
