class_name ActBanner
extends Control
## The battle top bar's act banner (Chronicle 2026-12-23): a ribbon drawn
## for the act's element (tools/make_banners.py) with a light animated
## element effect over the band: rising embers (Fire), bubbles and a running
## shimmer (Water), streaks (Wind), drifting moss and dust (Earth), sparks
## and a quick bolt now and then (Thunder). Add it as the first child of the
## bar's PanelContainer, then call setup().

const CAP := 52.0
const NAMES := {
	GameEnums.Element.FIRE: "fire",
	GameEnums.Element.WATER: "water",
	GameEnums.Element.WIND: "wind",
	GameEnums.Element.EARTH: "earth",
	GameEnums.Element.THUNDER: "thunder",
}
const TEXT := {
	GameEnums.Element.FIRE: Color("#ffe6b0"),
	GameEnums.Element.WATER: Color("#e4f6ff"),
	GameEnums.Element.WIND: Color("#eafff2"),
	GameEnums.Element.EARTH: Color("#f4e6c4"),
	GameEnums.Element.THUNDER: Color("#fff6c8"),
}
const FX := {
	GameEnums.Element.FIRE: [Color("#ff9632"), Color("#ffe48c")],
	GameEnums.Element.WATER: [Color("#6ecdf0"), Color("#e1faff")],
	GameEnums.Element.WIND: [Color("#a6ecc6"), Color("#ecfff2")],
	GameEnums.Element.EARTH: [Color("#709a3a"), Color("#bede76")],
	GameEnums.Element.THUNDER: [Color("#f8d03a"), Color("#fffac4")],
}

var element: GameEnums.Element = GameEnums.Element.FIRE
## When set, effects fill this local rect instead of the ribbon band (the
## Leader spot in the bench tray uses it).
var band_override := Rect2()
var _parts: Array[Dictionary] = []
var _spawn := 0.0
var _time := 0.0
var _bolt := 0.0
var _bolt_points := PackedVector2Array()
var _rng := RandomNumberGenerator.new()


## Styles `panel` as the element's banner and colors `label` to match.
func setup(panel: PanelContainer, label: Label, new_element: GameEnums.Element) -> void:
	element = new_element
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/banners/x2/%s.png" % NAMES[element])
	box.texture_margin_left = CAP
	box.texture_margin_right = CAP
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.content_margin_left = CAP
	box.content_margin_right = CAP
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override(&"panel", box)
	label.add_theme_color_override(&"font_color", TEXT[element])
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override(&"outline_size", 4)
	_parts.clear()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_rng.randomize()


## The band area the effects stay in. This control fills the panel's
## content rect, which already sits between the medallions; the ribbon's
## dark middle is local y 6..22.
func _band() -> Rect2:
	if band_override.size.x > 0.0:
		return band_override
	return Rect2(0.0, 6.0, size.x, 16.0)


func _process(delta: float) -> void:
	_time += delta
	var band := _band()
	_spawn -= delta
	var rate: float = {GameEnums.Element.FIRE: 0.12, GameEnums.Element.WATER: 0.3, GameEnums.Element.WIND: 0.18, GameEnums.Element.EARTH: 0.35, GameEnums.Element.THUNDER: 0.22}[element]
	while _spawn <= 0.0 and band.size.x > 0.0:
		_spawn += rate
		_parts.append(_new_part(band))
	for part in _parts:
		part.life -= delta
		part.pos += part.vel * delta
		if element == GameEnums.Element.EARTH:
			part.pos.x += sin(_time * 3.0 + part.seed) * 6.0 * delta
	_parts = _parts.filter(func(p: Dictionary) -> bool: return p.life > 0.0)
	if element == GameEnums.Element.THUNDER:
		_bolt -= delta
		if _bolt < -_rng.randf_range(1.6, 3.2):
			_make_bolt(band)
	queue_redraw()


func _new_part(band: Rect2) -> Dictionary:
	var x := _rng.randf_range(band.position.x, band.end.x)
	match element:
		GameEnums.Element.FIRE:
			return {pos = Vector2(x, band.end.y), vel = Vector2(_rng.randf_range(-4, 4), -_rng.randf_range(10, 18)), life = 1.4, max = 1.4, seed = _rng.randf() * 6.0}
		GameEnums.Element.WATER:
			return {pos = Vector2(x, band.end.y - 2.0), vel = Vector2(0, -_rng.randf_range(5, 9)), life = 2.2, max = 2.2, seed = _rng.randf() * 6.0}
		GameEnums.Element.WIND:
			return {pos = Vector2(band.position.x - 10.0, _rng.randf_range(band.position.y + 2.0, band.end.y - 2.0)), vel = Vector2(_rng.randf_range(70, 110), 0), life = band.size.x / 70.0, max = band.size.x / 70.0, seed = _rng.randf() * 6.0}
		GameEnums.Element.EARTH:
			return {pos = Vector2(x, band.position.y), vel = Vector2(0, _rng.randf_range(4, 8)), life = 2.6, max = 2.6, seed = _rng.randf() * 6.0}
		_:
			return {pos = Vector2(x, _rng.randf_range(band.position.y, band.end.y)), vel = Vector2.ZERO, life = 0.25, max = 0.25, seed = _rng.randf() * 6.0}


func _make_bolt(band: Rect2) -> void:
	_bolt = 0.18
	_bolt_points.clear()
	if band_override.size.x > 0.0:
		# Small spot (the Leader spot): a short spark along one edge, not a
		# bolt across the whole monster.
		var edge_y := band.position.y + (2.0 if _rng.randf() < 0.5 else band.size.y - 4.0)
		var sx := _rng.randf_range(band.position.x + 4.0, band.end.x - 22.0)
		for i in 4:
			_bolt_points.append(Vector2(sx + i * 5.0, edge_y + (2.0 if i % 2 else -2.0)))
		return
	var x := _rng.randf_range(band.position.x + 20.0, band.end.x - 60.0)
	var y := band.position.y + 2.0
	_bolt_points.append(Vector2(x, y))
	for i in 5:
		x += _rng.randf_range(6.0, 12.0)
		y = band.position.y + 1.0 + (band.size.y - 3.0) * float(i % 2 == 0)
		_bolt_points.append(Vector2(x, y))


func _draw() -> void:
	var colors: Array = FX[element]
	for part in _parts:
		var t: float = part.life / part.max
		var color: Color = colors[0] if fmod(_time * 8.0 + part.seed, 2.0) < 1.4 else colors[1]
		color.a = clampf(t * 1.6, 0.0, 1.0) * (0.9 if element != GameEnums.Element.WATER else 0.7)
		var at: Vector2 = (part.pos / 2.0).floor() * 2.0
		match element:
			GameEnums.Element.WIND:
				draw_rect(Rect2(at, Vector2(8, 2)), color)
			GameEnums.Element.WATER:
				draw_rect(Rect2(at, Vector2(2, 2)), color)
				draw_rect(Rect2(at + Vector2(-2, 2), Vector2(2, 2)), Color(color, color.a * 0.5))
			_:
				draw_rect(Rect2(at, Vector2(2, 2)), color)
	var band := _band()
	if element == GameEnums.Element.WATER and band.size.x > 0.0:
		# A shimmer running along the wave line.
		var sx := band.position.x + fmod(_time * 60.0, band.size.x)
		for i in 4:
			draw_rect(Rect2(Vector2(floorf((sx - i * 4.0) / 2.0) * 2.0, band.position.y + 4.0), Vector2(2, 2)), Color(colors[1], 0.7 - i * 0.15))
	if element == GameEnums.Element.THUNDER and _bolt > 0.0 and _bolt_points.size() > 1:
		draw_polyline(_bolt_points, Color(colors[0], 0.9), 2.0)
		draw_polyline(_bolt_points, Color(colors[1], 0.8), 1.0)
