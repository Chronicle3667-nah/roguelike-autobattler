class_name GateCircle
extends Control
## The Gate's summoning circle (Chronicle 2026-12-24): glowing rings in the
## leader's element colour, rune dots turning around it, motes rising, and
## the leader floating over it.

const RX := 120.0
const RY := 34.0

var element: GameEnums.Element = GameEnums.Element.FIRE
var _icon: MonsterIcon
var _time := 0.0
var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


static func make(monster: MonsterData, new_element: GameEnums.Element) -> GateCircle:
	var circle := GateCircle.new()
	circle.element = new_element
	circle.custom_minimum_size = Vector2(320, 180)
	circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circle._icon = MonsterIcon.big(monster, 4)
	circle.add_child(circle._icon)
	return circle


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	_time += delta
	if _rng.randf() < delta * 14.0:
		var angle := _rng.randf() * TAU
		_motes.append({pos = _center() + Vector2(cos(angle) * RX * 0.8, sin(angle) * RY * 0.8), life = 1.6, max = 1.6})
	for mote in _motes:
		mote.life -= delta
		mote.pos.y -= delta * 34.0
	_motes = _motes.filter(func(m: Dictionary) -> bool: return m.life > 0.0)
	if _icon:
		var bob := sin(_time * 2.2) * 5.0
		_icon.position = (_center() - Vector2(_icon.custom_minimum_size.x / 2.0, _icon.custom_minimum_size.y - 18.0 - bob)).round()
		_icon.size = _icon.custom_minimum_size
	queue_redraw()


func _center() -> Vector2:
	return Vector2(size.x / 2.0, size.y - RY - 8.0)


func _draw() -> void:
	var colors: Array = ActBanner.FX[element]
	var main: Color = colors[0]
	var light: Color = colors[1]
	var center := _center()
	var pulse := 0.5 + 0.5 * sin(_time * 2.0)
	draw_set_transform(center, 0.0, Vector2(1.0, RY / RX))
	# Soft glow, then two inked rings.
	for i in 4:
		draw_circle(Vector2.ZERO, RX * (1.1 - i * 0.18), Color(main, 0.06 + pulse * 0.04))
	draw_arc(Vector2.ZERO, RX, 0, TAU, 64, Color(main, 0.9), 3.0)
	draw_arc(Vector2.ZERO, RX * 0.78, 0, TAU, 64, Color(light, 0.7), 2.0)
	# Rune dots turning between the rings.
	for i in 12:
		var a := _time * 0.6 + i * TAU / 12.0
		var at := Vector2(cos(a), sin(a)) * RX * 0.89
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), light if i % 3 == 0 else main)
	# An inner star.
	var star := PackedVector2Array()
	for i in 6:
		var a := -_time * 0.4 + i * TAU * 2.0 / 5.0
		star.append(Vector2(cos(a), sin(a)) * RX * 0.62)
	draw_polyline(star, Color(main, 0.55), 2.0)
	draw_set_transform(Vector2.ZERO)
	for mote in _motes:
		var t: float = mote.life / mote.max
		draw_rect(Rect2((mote.pos as Vector2).floor(), Vector2(2, 2)), Color(light, t))
