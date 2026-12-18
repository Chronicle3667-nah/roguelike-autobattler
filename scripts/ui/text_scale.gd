class_name TextScale
extends RefCounted
## Settings › Display › Text size: one scale factor for all information
## text (panels, menus, cards, tooltips); text on the battle field keeps its
## size. It scales
## every font size in the project theme, every font size override on a
## Control (from scenes or code) and the sizes of text drawn in code that
## asks through size(). The pixel fonts stay crisp: nearest filtering, and
## only the steps below.

const STEPS: Array[float] = [1.0, 1.5]
const NAMES: Array[String] = ["Normal (100%)", "Large (150%)"]
## Pixel fonts -> native size (their pixel grid).
const FONTS := {"res://Fonts/romulus_pixel.tres": 16, "res://Fonts/alagard_pixel.tres": 16,
	"res://Fonts/summoners_hand_pixel.tres": 12, "res://Fonts/summoners_hand_title_pixel.tres": 24}
## Meta on a Control whose text never scales (text drawn on the field).
const FIXED := &"text_scale_fixed"
## Meta on a Control: override name -> [base size, size last set by this script].
const META := &"text_scale_base"

## Control types given an explicit body size, so they scale with the rest
## (a changed default_font_size alone does not reach controls that already
## looked it up).
const BODY_ITEMS := {
	&"Label": [&"font_size"], &"Button": [&"font_size"], &"CheckBox": [&"font_size"],
	&"CheckButton": [&"font_size"], &"OptionButton": [&"font_size"], &"MenuButton": [&"font_size"],
	&"LinkButton": [&"font_size"], &"LineEdit": [&"font_size"], &"TextEdit": [&"font_size"],
	&"RichTextLabel": [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size", &"mono_font_size"],
	&"TabBar": [&"font_size"], &"TabContainer": [&"font_size"], &"PopupMenu": [&"font_size", &"font_separator_size"],
	&"TooltipLabel": [&"font_size"], &"ProgressBar": [&"font_size"], &"ItemList": [&"font_size"], &"Tree": [&"font_size"],
}

static var factor := 1.0
static var _theme_base := {}
static var _watching := false


## Size the pixel font is drawn at by default (its fixed size).
const PIXEL_SIZE := 16

## A size for text drawn in code (draw_string, bbcode font_size). The pixel
## font draws a size like 13 or 20 at its nearest whole multiple of 16, so
## the step scales that drawn size: every text grows by the same amount.
static func size(base: int) -> int:
	if is_equal_approx(factor, 1.0):
		return base
	var drawn := maxi(1, roundi(float(base) / PIXEL_SIZE)) * PIXEL_SIZE
	return roundi(drawn * factor)


static func apply(new_factor: float, tree: SceneTree) -> void:
	factor = new_factor
	_scale_theme()
	# Whole-number steps draw the pixel fonts from their native bitmap at whole
	# multiples. 150% renders the outlines at the exact size instead (no
	# antialiasing): stretching the bitmap 1.5x made the same letter look
	# thick on one line and thin on the next, depending on where it landed.
	var whole := is_equal_approx(factor, roundf(factor))
	for path: String in FONTS:
		var font := load(path) as FontFile
		if font:
			font.fixed_size = FONTS[path] if whole else 0
			font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	if tree == null:
		return
	if not _watching:
		_watching = true
		tree.node_added.connect(func(node: Node) -> void:
			if node is Control:
				_scale_later.call_deferred(weakref(node)))
	for node in tree.root.find_children("*", "Control", true, false):
		_scale_overrides(node)


static func _scale_theme() -> void:
	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return
	if _theme_base.is_empty():
		_theme_base[""] = theme.default_font_size
		for type: StringName in BODY_ITEMS:
			for item: StringName in BODY_ITEMS[type]:
				if not theme.has_font_size(item, type):
					theme.set_font_size(item, type, theme.default_font_size)
		for type in theme.get_font_size_type_list():
			for item in theme.get_font_size_list(type):
				_theme_base["%s/%s" % [type, item]] = theme.get_font_size(item, type)
	theme.default_font_size = size(_theme_base[""])
	ThemeDB.fallback_font_size = size(_theme_base[""])
	for key: String in _theme_base:
		if key != "":
			var parts := key.split("/")
			theme.set_font_size(parts[1], parts[0], size(_theme_base[key]))


## Re-scales a Control's own font size overrides from their base sizes. An
## override changed by other code since the last pass becomes the new base.
## Deferred from node_added: the node may be freed by then (scene change).
static func _scale_later(ref: WeakRef) -> void:
	var node := ref.get_ref() as Control
	if node:
		_scale_overrides(node)


static func _scale_overrides(control: Control) -> void:
	if not is_instance_valid(control) or control.has_meta(FIXED):
		return
	var bases: Dictionary = control.get_meta(META, {})
	for property in control.get_property_list():
		var name: String = property.name
		if not name.begins_with("theme_override_font_sizes/"):
			continue
		var item := StringName(name.trim_prefix("theme_override_font_sizes/"))
		if not control.has_theme_font_size_override(item):
			continue
		var current := control.get_theme_font_size(item)
		var entry: Array = bases.get(item, [current, -1])
		if current != entry[1]:
			entry[0] = current
		entry[1] = size(entry[0])
		bases[item] = entry
		control.add_theme_font_size_override(item, entry[1])
	if not bases.is_empty():
		control.set_meta(META, bases)
