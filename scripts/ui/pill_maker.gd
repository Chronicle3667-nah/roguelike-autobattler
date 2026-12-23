class_name PillMaker
extends RefCounted
## Pixel-art name tags (journal bookmarks) for Skill, Passive, Melee, Ranged and Ultimate lines:
## a round medallion holding the 16x16 icon and a bookmark ribbon
## with a V-notch tail and the text drawn in the game's own
## pixel font (Fonts/summoners_hand_glyphs.json, exported by
## tools/font/build_font.py). Each pill is built once, cached, and given a
## res:// path so RichTextLabel BBCode can show it: Readable.pill_bb().

const GLYPHS := "res://Fonts/summoners_hand_glyphs.json"
const CIRCLE := 22  # medallion diameter; the whole tag is this tall
const HEIGHT := CIRCLE
const RIBBON_TOP := 4
const RIBBON_H := 14
const MEDALLION_FACE := Color("#f3e7c9")
const TEXT_COLOR := Color("#fff4e0")

## Style -> fill color. Outline, highlight and shadow are derived from it.
const FILLS := {
	&"skill": Color("#b0267f"),
	&"passive": Color("#2f7a64"),
	&"melee": Color("#6a5541"),
	&"ranged": Color("#2f6ea8"),
	&"ultimate": Color("#b5841e"),
	&"team": Color("#6b4fa0"),
	&"mutation": Color("#7d3fc4"),
}

static var _glyphs: Dictionary = {}
static var _cache: Dictionary = {}


## Texture path for a pill; build it on first use.
## Size presets: the full name tag, and a small one that sits inside a line
## of text (pill kind "B" preview, Chronicle 2026-12-23).
const SIZES := {
	&"tag": {"circle": 22, "top": 4, "h": 14, "light": true, "rim": 2.0},
	&"inline": {"circle": 18, "top": 3, "h": 12, "light": false, "rim": 0.0},
}


static func path(style: StringName, text: String, icon_path := "", size := &"tag") -> String:
	return path_color(FILLS.get(style, FILLS[&"melee"]), text, icon_path, size)


## Same as path() with any fill color (row tags, greyed inactive tags).
static func path_color(fill: Color, text: String, icon_path := "", size := &"tag") -> String:
	var key := "%s|%s|%s|%s" % [fill.to_html(), text, icon_path, size]
	if _cache.has(key):
		return (_cache[key] as Texture2D).resource_path
	var texture := ImageTexture.create_from_image(_build(fill, text, icon_path, SIZES[size]))
	var res_path := "res://__pills/%d.tres" % key.hash()
	texture.take_over_path(res_path)
	_cache[key] = texture
	return res_path


static func _load_glyphs() -> void:
	if not _glyphs.is_empty():
		return
	var json := load(GLYPHS) as JSON
	if json:
		_glyphs = json.data


static func _text_width(text: String) -> int:
	var w := 0
	for ch in text:
		var g: Dictionary = _glyphs.get(ch, _glyphs.get("?", {"advance": 4}))
		w += int(g.get("advance", 4))
	return maxi(w - 1, 0)  # no spacing after the last letter


static func _build(fill: Color, text: String, icon_path: String, spec: Dictionary) -> Image:
	_load_glyphs()
	var icon := _icon_image(icon_path)
	var c: int = spec.circle if icon else 0
	var notch := 4 if spec.light else 3
	var text_left := (c + 3) if icon else 6
	var width := text_left + _text_width(text) + 5 + notch
	var img := Image.create_empty(width, spec.circle, false, Image.FORMAT_RGBA8)
	var outline := fill.darkened(0.55)
	var light := fill.lightened(0.28)
	var shade := fill.darkened(0.22)
	# Bookmark ribbon: flat top and bottom, V-notch tail on the right.
	var top: int = spec.top
	var bottom: int = top + spec.h - 1
	var mid := (top + bottom) / 2.0
	var half := (bottom - top) / 2.0
	var left := c / 2 if icon else 0
	for y in range(top, bottom + 1):
		var cut := int(round(notch * (1.0 - absf(y - mid) / half)))
		var right := width - 1 - cut
		for x in range(left, right + 1):
			var col := fill
			if y == top or y == bottom or x == right or (not icon and x == left):
				col = outline
			elif spec.light and y == top + 1:
				col = light
			elif y >= bottom - (2 if spec.light else 1):
				col = shade
			img.set_pixel(x, y, col)
	if icon:
		_draw_medallion(img, icon, fill, outline, light, shade, MEDALLION_FACE, c, spec.rim)
	_draw_text(img, text, text_left, top + (2 if spec.light else 1), TEXT_COLOR, outline)
	return img


## Round medallion: dark outline, colored rim lit at the top, parchment
## middle, the 16x16 icon on top.
static func _draw_medallion(img: Image, icon: Image, fill: Color, outline: Color, light: Color, shade: Color, face := MEDALLION_FACE, circle := CIRCLE, rim := 2.0) -> void:
	var r := circle / 2.0
	var center := Vector2(r - 0.5, r - 0.5)
	for y in circle:
		for x in circle:
			var d := Vector2(x, y).distance_to(center)
			if d > r:
				continue
			var col := face
			if d > r - 1.2:
				col = outline
			elif d > r - 1.2 - rim:
				col = light if y < r - 2 else (shade if y > r + 2 else fill)
			img.set_pixel(x, y, col)
	var o := (circle - 16) / 2
	img.blend_rect(icon, Rect2i(0, 0, 16, 16), Vector2i(o, o))


## Synergy badge (Chronicle 2026-12-23, pill kind "D"): the bookmark
## medallion in a trait's color, face tinted with that color so light icons
## (Avian's white feather) stay readable. Inactive = greyed and dimmed.
static func badge(color: Color, icon_path: String, active := true) -> Texture2D:
	var key := "badge|%s|%s|%s" % [color.to_html(), icon_path, active]
	if _cache.has(key):
		return _cache[key]
	var fill := color
	if not active:
		var grey := color.get_luminance()
		fill = Color(grey, grey, grey).lerp(Color("#6e6a7a"), 0.5)
	var img := Image.create_empty(CIRCLE, CIRCLE, false, Image.FORMAT_RGBA8)
	var icon := _icon_image(icon_path)
	if icon == null:
		icon = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	if not active:
		for y in 16:
			for x in 16:
				var c := icon.get_pixel(x, y)
				var l := c.get_luminance() * 0.75
				icon.set_pixel(x, y, Color(l, l, l, c.a))
	var face := fill.lerp(MEDALLION_FACE, 0.55 if active else 0.35)
	_draw_medallion(img, icon, fill, fill.darkened(0.55), fill.lightened(0.28), fill.darkened(0.22), face)
	var texture := ImageTexture.create_from_image(img)
	_cache[key] = texture
	return texture


static func _icon_image(icon_path: String) -> Image:
	if icon_path == "":
		return null
	var icon_tex := load(icon_path) as Texture2D
	if icon_tex == null:
		return null
	var icon := icon_tex.get_image()
	if icon.is_compressed():
		icon.decompress()
	icon.convert(Image.FORMAT_RGBA8)
	if icon.get_width() != 16:
		icon.resize(16, 16, Image.INTERPOLATE_NEAREST)
	return icon


## Pixel text with a 1 px drop shadow in the outline color.
static func _draw_text(img: Image, text: String, x0: int, y0: int, color: Color, shadow: Color) -> void:
	for pass_index in 2:
		var x := x0
		var dy := 1 if pass_index == 0 else 0
		var c := shadow if pass_index == 0 else color
		for ch in text:
			var g: Dictionary = _glyphs.get(ch, _glyphs.get("?", {"rows": [], "lp": 0, "advance": 4}))
			var gx := x - int(g.get("lp", 0))
			var rows: Array = g.get("rows", [])
			for r in rows.size():
				var row: String = rows[r]
				for cx in row.length():
					if row[cx] == "#":
						var px := gx + cx
						var py := y0 + r + dy
						if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
							img.set_pixel(px, py, c)
			x += int(g.get("advance", 4))
