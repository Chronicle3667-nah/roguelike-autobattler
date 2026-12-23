class_name FieldFx
extends Node2D
## Living battlefield (Chronicle 2026-12-23, trial): animated effects and props
## over the act's ground (tools/make_fields.py, tools/make_props.py).
##   Fire     magma drips down the canyon walls, pulsing pools, smoking
##            vents, rising embers and falling ash.
##   Water    light rays, swaying kelp and anemones, bubbles, fish schools,
##            drifting sea snow.
##   Wind     clouds drifting below the tower, birds, flags flapping,
##            wind streaks and leaves.
##   Earth    crystals pulsing and glinting, glowing mushrooms, spores.
##   Thunder  bolts and flashes in the storm below, glowing runes, bobbing
##            debris, rod sparks, rain.
## Everything sits on the 2-unit pixel grid of the ground. Back effects draw
## under the monsters; a front layer (rain, embers, streaks) draws over them.
## BoardView adds it as its first child and calls setup().

const PIXEL := 2.0
## Area the effects fill: wider than any camera view of the board.
const AREA := Rect2(-560, -500, 1120, 1080)
const PROPS_DIR := "res://Sprites/UI/fields/props/"
## Props per element: [sprite, board position of its bottom centre]. They sit
## in the margins beside the slot rows, clear of every slot and the field
## cap badge, on both sides of the field.
const PROPS := {
	GameEnums.Element.FIRE: [
		["vent", Vector2(-252, 40)], ["vent", Vector2(254, -160)], ["obsidian", Vector2(246, 64)],
		["obsidian", Vector2(-256, -56)], ["obsidian", Vector2(236, 262)], ["skull", Vector2(-242, 258)],
		["skull", Vector2(252, -252)], ["stump", Vector2(-246, -246)],
	],
	GameEnums.Element.WATER: [
		["chest", Vector2(-250, 262)], ["anchor", Vector2(258, -236)], ["clam", Vector2(242, 46)],
		["starfish", Vector2(-246, -42)], ["anemone", Vector2(254, 258)], ["anemone", Vector2(-252, -246)],
		["starfish", Vector2(250, -62)], ["clam", Vector2(-248, 40)],
	],
	GameEnums.Element.WIND: [
		["flagpole", Vector2(-258, -244)], ["flagpole", Vector2(258, -244)], ["flagpole", Vector2(-258, 262)],
		["flagpole", Vector2(258, 262)], ["barrel", Vector2(-250, 42)], ["crate", Vector2(250, 36)],
		["planter", Vector2(-250, -40)], ["barrel", Vector2(252, -56)],
	],
	GameEnums.Element.EARTH: [
		["mushroom", Vector2(-250, 42)], ["mushroom", Vector2(250, -246)], ["stalagmite", Vector2(256, 258)],
		["stalagmite", Vector2(-256, -246)], ["ore_rock", Vector2(246, -46)], ["crystal_small", Vector2(-246, 260)],
		["crystal_small", Vector2(250, 60)], ["mushroom", Vector2(-248, -44)],
	],
	GameEnums.Element.THUNDER: [
		["rune_stone", Vector2(-250, 44)], ["rune_stone", Vector2(250, -40)], ["rubble", Vector2(250, 258)],
		["statue_head", Vector2(-250, -246)], ["lightning_rod", Vector2(-256, 262)], ["lightning_rod", Vector2(256, -244)],
		["rubble", Vector2(-248, -48)], ["rubble", Vector2(248, 52)],
	],
}

var element: GameEnums.Element = GameEnums.Element.FIRE
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _back: Array[Dictionary] = []
var _front: Array[Dictionary] = []
var _spawn := {}
var _props: Array[Dictionary] = []
var _features := {}
var _bolt := PackedVector2Array()
var _bolt_life := 0.0
var _next_bolt := 2.0
var _flash := 0.0
var _front_layer := Node2D.new()


func _ready() -> void:
	_rng.randomize()
	_front_layer.z_index = 3
	_front_layer.draw.connect(_draw_front)
	add_child(_front_layer)


func setup(new_element: GameEnums.Element) -> void:
	element = new_element
	_back.clear()
	_front.clear()
	_spawn.clear()
	_props.clear()
	var file := FileAccess.open("res://Sprites/UI/fields/field_fx.json", FileAccess.READ)
	var all: Dictionary = JSON.parse_string(file.get_as_text()) if file else {}
	_features = all.get(ActBanner.NAMES[element], {})
	for entry: Array in PROPS[element]:
		var texture: Texture2D = load(PROPS_DIR + entry[0] + ".png")
		_props.append({name = entry[0], pos = entry[1], tex = texture, seed = _rng.randf() * TAU})
	# Start already alive: run the particles forward a few seconds.
	for i in 90:
		_step(1.0 / 30.0)


func _process(delta: float) -> void:
	_step(delta)
	queue_redraw()
	_front_layer.queue_redraw()


# --- simulation ---

func _step(delta: float) -> void:
	_time += delta
	match element:
		GameEnums.Element.FIRE:
			_emit(_front, &"ember", 26.0, delta, func() -> Dictionary:
				return _part(_rand_pos(true), Vector2(_rng.randf_range(-8, 8), -_rng.randf_range(24, 46)), _rng.randf_range(2.5, 4.5)))
			_emit(_front, &"ash", 6.0, delta, func() -> Dictionary:
				return _part(_rand_top(), Vector2(_rng.randf_range(4, 12), _rng.randf_range(10, 18)), 9.0))
			_emit(_back, &"smoke", 2.4, delta, func() -> Dictionary:
				var vent := _random_prop(&"vent")
				return _part(vent + Vector2(_rng.randf_range(-3, 3), -10), Vector2(_rng.randf_range(-3, 3), -16), 2.6))
		GameEnums.Element.WATER:
			_emit(_front, &"bubble", 9.0, delta, func() -> Dictionary:
				return _part(_rand_bottom(), Vector2(0, -_rng.randf_range(22, 40)), 14.0))
			_emit(_back, &"chest", 1.6, delta, func() -> Dictionary:
				var source := _random_prop(&"chest") if _rng.randf() < 0.6 else _random_prop(&"clam")
				return _part(source + Vector2(_rng.randf_range(-6, 6), -14), Vector2(0, -_rng.randf_range(18, 28)), 4.0))
			_emit(_front, &"snow", 8.0, delta, func() -> Dictionary:
				return _part(_rand_top(), Vector2(_rng.randf_range(-3, 3), _rng.randf_range(6, 12)), 16.0))
			_emit(_back, &"fish", 0.25, delta, func() -> Dictionary:
				var from_left := _rng.randf() < 0.5
				var y := _rng.randf_range(AREA.position.y + 60, AREA.end.y - 60)
				var x := AREA.position.x if from_left else AREA.end.x
				var p := _part(Vector2(x, y), Vector2(_rng.randf_range(30, 50) * (1 if from_left else -1), 0), AREA.size.x / 30.0)
				p.count = _rng.randi_range(3, 6)
				return p)
		GameEnums.Element.WIND:
			_emit(_back, &"cloud", 1.2, delta, func() -> Dictionary:
				var y := _rng.randf_range(AREA.position.y, AREA.end.y)
				var p := _part(Vector2(AREA.position.x - 60, y), Vector2(_rng.randf_range(18, 34), 0), (AREA.size.x + 120) / 18.0)
				p.size = _rng.randf_range(14, 30)
				return p)
			_emit(_back, &"bird", 0.18, delta, func() -> Dictionary:
				var y := _rng.randf_range(AREA.position.y + 40, AREA.end.y - 40)
				var p := _part(Vector2(AREA.position.x, y), Vector2(_rng.randf_range(50, 80), _rng.randf_range(-8, 8)), AREA.size.x / 50.0)
				p.count = _rng.randi_range(1, 4)
				return p)
			_emit(_front, &"streak", 5.0, delta, func() -> Dictionary:
				var p := _part(Vector2(AREA.position.x, _rng.randf_range(AREA.position.y, AREA.end.y)), Vector2(_rng.randf_range(260, 380), 0), AREA.size.x / 260.0)
				p.size = _rng.randf_range(20, 50)
				return p)
			_emit(_front, &"leaf", 3.0, delta, func() -> Dictionary:
				return _part(Vector2(AREA.position.x, _rng.randf_range(AREA.position.y, AREA.end.y)), Vector2(_rng.randf_range(70, 110), _rng.randf_range(-10, 20)), AREA.size.x / 70.0))
		GameEnums.Element.EARTH:
			_emit(_front, &"spore", 7.0, delta, func() -> Dictionary:
				return _part(_rand_pos(false), Vector2(_rng.randf_range(-4, 4), -_rng.randf_range(4, 10)), _rng.randf_range(5, 9)))
			_emit(_back, &"glint", 2.0, delta, func() -> Dictionary:
				var crystals: Array = _features.get("crystals", [])
				if crystals.is_empty():
					return _part(Vector2.ZERO, Vector2.ZERO, 0.0)
				var c: Dictionary = crystals[_rng.randi() % crystals.size()]
				return _part(Vector2(c.at[0], c.at[1]) + Vector2(_rng.randf_range(-6, 6), -c.size * 0.6), Vector2.ZERO, 0.6))
		GameEnums.Element.THUNDER:
			_emit(_front, &"rain", 60.0, delta, func() -> Dictionary:
				return _part(_rand_top(), Vector2(-60, 420), 2.6))
			_emit(_back, &"spark", 1.4, delta, func() -> Dictionary:
				var rod := _random_prop(&"lightning_rod")
				var p := _part(rod + Vector2(0, -50), Vector2.ZERO, 0.25)
				p.seed = _rng.randf() * 100.0
				return p)
			_next_bolt -= delta
			_bolt_life -= delta
			_flash = maxf(0.0, _flash - delta * 3.0)
			if _next_bolt <= 0.0:
				_make_bolt()
				_next_bolt = _rng.randf_range(1.6, 4.0)
	for list in [_back, _front]:
		for p: Dictionary in list:
			p.life -= delta
			p.pos += p.vel * delta
		list.assign(list.filter(func(p: Dictionary) -> bool: return p.life > 0.0))


func _emit(list: Array[Dictionary], key: StringName, rate: float, delta: float, make: Callable) -> void:
	_spawn[key] = _spawn.get(key, 0.0) + rate * delta
	while _spawn[key] >= 1.0:
		_spawn[key] -= 1.0
		var p: Dictionary = make.call()
		p.kind = key
		if p.max > 0.0:
			list.append(p)


func _part(pos: Vector2, vel: Vector2, life: float) -> Dictionary:
	return {pos = pos, vel = vel, life = life, max = life, seed = _rng.randf() * TAU, kind = &"", count = 1, size = 0.0}


func _rand_pos(_low: bool) -> Vector2:
	return Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), _rng.randf_range(AREA.position.y, AREA.end.y))


func _rand_top() -> Vector2:
	return Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), AREA.position.y + _rng.randf_range(0, AREA.size.y))


func _rand_bottom() -> Vector2:
	return Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), _rng.randf_range(AREA.position.y, AREA.end.y))


func _random_prop(name: StringName) -> Vector2:
	var list := _props.filter(func(p: Dictionary) -> bool: return p.name == String(name))
	if list.is_empty():
		return Vector2(0, AREA.end.y + 100)
	return list[_rng.randi() % list.size()].pos


func _make_bolt() -> void:
	# A bolt in the storm below the floating floor, never over the field.
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var x := side * _rng.randf_range(330, 520)
	var y := _rng.randf_range(AREA.position.y, AREA.end.y - 200)
	_bolt = PackedVector2Array([Vector2(x, y)])
	for i in _rng.randi_range(6, 10):
		x += _rng.randf_range(-16, 16)
		y += _rng.randf_range(14, 26)
		_bolt.append(Vector2(x, y))
	_bolt_life = 0.22
	_flash = 1.0


# --- drawing ---

func _px(at: Vector2, size: Vector2, color: Color, on: CanvasItem = self) -> void:
	on.draw_rect(Rect2((at / PIXEL).floor() * PIXEL, size), color)


func _draw() -> void:
	match element:
		GameEnums.Element.FIRE:
			_draw_fire_back()
		GameEnums.Element.WATER:
			_draw_water_back()
		GameEnums.Element.WIND:
			_draw_wind_back()
		GameEnums.Element.EARTH:
			_draw_earth_back()
		GameEnums.Element.THUNDER:
			_draw_thunder_back()
	_draw_props()


func _draw_props() -> void:
	for prop in _props:
		var tex: Texture2D = prop.tex
		var size := tex.get_size() * PIXEL
		var at: Vector2 = prop.pos - Vector2(size.x / 2.0, size.y)
		draw_texture_rect(tex, Rect2(at, size), false)
		_draw_prop_anim(prop, at, size)


func _draw_prop_anim(prop: Dictionary, at: Vector2, size: Vector2) -> void:
	var t: float = _time + prop.seed
	match prop.name:
		"vent":
			var glow := 0.5 + 0.5 * sin(t * 4.0)
			_px(at + Vector2(16, 6), Vector2(12, 4), Color("#ff8a32", 0.5 + 0.5 * glow))
			_px(at + Vector2(20, 6), Vector2(4, 2), Color("#ffe08a", glow))
		"clam":
			if fmod(t, 3.0) < 0.3:
				_px(at + Vector2(14, 12), Vector2(2, 2), Color.WHITE)
		"anemone":
			for k in 5:
				var base := at + Vector2(6 + k * 4, 6)
				for s in 5:
					var sway := sin(t * 2.0 + k + s * 0.5) * s * 1.2
					_px(base + Vector2(sway, -s * 3.0), Vector2(2, 3), Color("#f080b0") if s < 4 else Color("#ffd0e8"))
		"flagpole":
			var colors := [Color("#c84a4a"), Color("#e8c050")]
			for i in 10:
				var wave := sin(t * 7.0 - i * 0.7) * (1.0 + i * 0.35)
				for j in 6:
					_px(at + Vector2(8 + i * 3.0, 6 + j * 2.0 + wave), Vector2(3, 2), colors[0] if j != 2 else colors[1])
		"mushroom":
			var pulse := 0.5 + 0.5 * sin(t * 2.2)
			draw_circle(at + Vector2(size.x / 2.0, 8), 14.0, Color("#b070ff", 0.1 + 0.12 * pulse))
		"crystal_small", "ore_rock":
			var pulse := 0.5 + 0.5 * sin(t * 1.8)
			draw_circle(at + size / 2.0, 16.0, Color("#7ad0ff", 0.06 + 0.1 * pulse))
		"rune_stone":
			var pulse := 0.5 + 0.5 * sin(t * 2.5)
			var c := Color("#ffe060", 0.4 + 0.6 * pulse)
			for y in [8.0, 14.0, 20.0, 26.0]:
				_px(at + Vector2(8, y), Vector2(6 if int(y) % 12 == 8 else 4, 2), c)
			draw_circle(at + Vector2(size.x / 2.0, 18), 12.0, Color("#ffe060", 0.08 * pulse))


func _draw_fire_back() -> void:
	for s: Dictionary in _features.get("streams", []):
		var lip := Vector2(s.lip[0], s.lip[1])
		var foot := Vector2(s.foot[0], s.foot[1])
		var phase := fmod(lip.y * 0.37, 1.0)
		for k in 3:
			var f := fmod(_time * 0.45 + phase + k / 3.0, 1.0)
			var at := lip.lerp(foot, f) + Vector2(0, f * 10.0)
			_px(at - Vector2(2, 2), Vector2(4, 4), Color("#ffd070", 0.9))
			_px(at - Vector2(4, 0), Vector2(2, 2), Color("#ff8a32", 0.8))
		var pool := Vector2(s.pool[0], s.pool[1])
		var pulse := 0.5 + 0.5 * sin(_time * 2.0 + lip.y)
		draw_circle(pool, float(s.r) * 1.4, Color("#ff7a2e", 0.08 + 0.1 * pulse))
		_px(pool + Vector2(sin(_time * 1.3 + lip.y) * float(s.r) * 0.5, -2), Vector2(4, 2), Color("#ffe08a", pulse))
	for p in _back:
		if p.kind == &"smoke":
			var f: float = 1.0 - p.life / p.max
			draw_circle(p.pos, 4.0 + f * 10.0, Color(0.35, 0.3, 0.3, 0.35 * (1.0 - f)))


func _draw_water_back() -> void:
	# Light rays slanting down from the surface.
	for i in 5:
		var x := -500.0 + i * 240.0 + sin(_time * 0.2 + i) * 40.0
		var a := 0.05 + 0.03 * sin(_time * 0.6 + i * 1.7)
		draw_colored_polygon(PackedVector2Array([Vector2(x, AREA.position.y), Vector2(x + 60, AREA.position.y), Vector2(x + 260, AREA.end.y), Vector2(x + 140, AREA.end.y)]), Color("#bff0ff", a))
	for k: Dictionary in _features.get("kelp", []):
		var root := Vector2(k.root[0], k.root[1])
		var length: float = k.len
		var seed := root.x * 0.13
		for s in int(length / 6.0):
			var h := s * 6.0
			var sway := sin(_time * 1.2 + seed - h * 0.02) * h * 0.06
			var c := Color("#2f7a4a") if s % 4 else Color("#4ea062")
			_px(root + Vector2(sway, -h), Vector2(6, 6), c)
			if s % 5 == 2:
				_px(root + Vector2(sway + 6, -h), Vector2(6, 2), Color("#4ea062"))
	for p in _back:
		match p.kind:
			&"chest":
				_px(p.pos + Vector2(sin(_time * 4.0 + p.seed) * 2.0, 0), Vector2(4, 4), Color("#d8f6ff", 0.8))
			&"fish":
				var dir := signf(p.vel.x)
				for i in p.count:
					var at: Vector2 = p.pos + Vector2(-dir * i * 14.0, sin(p.seed + i * 1.3) * 12.0 + sin(_time * 3.0 + i) * 2.0)
					_px(at, Vector2(8, 4), Color("#9ad0e8", 0.75))
					_px(at + Vector2(-dir * 4.0 if dir > 0 else 8.0, 0), Vector2(2, 4), Color("#6aa8c8", 0.75))


func _tower_floor(at: Vector2) -> float:
	# Same octagon as make_fields.py wind(): < 1.0 is the tower.
	var u := absf(at.x) / 300.0
	var v := absf(at.y - 40.0) / 420.0
	return maxf(maxf(u, v), (u + v) * 0.68)


func _draw_wind_back() -> void:
	for p in _back:
		match p.kind:
			&"cloud":
				if _tower_floor(p.pos) < 1.12:
					continue
				var r: float = p.size
				for i in 3:
					var at: Vector2 = p.pos + Vector2((i - 1) * r * 0.8, sin(p.seed + i) * r * 0.2)
					if _tower_floor(at) > 1.1:
						draw_circle((at / PIXEL).floor() * PIXEL, r * (0.8 if i != 1 else 1.0), Color("#eef4fb", 0.55))
			&"bird":
				if _tower_floor(p.pos) < 1.1:
					continue
				for i in p.count:
					var at: Vector2 = p.pos + Vector2(-i * 16.0, (i % 2) * 8.0)
					var flap := 2.0 if sin(_time * 12.0 + i + p.seed) > 0 else -2.0
					_px(at + Vector2(-6, flap), Vector2(4, 2), Color("#3a4a6a"))
					_px(at + Vector2(-2, 0), Vector2(4, 2), Color("#3a4a6a"))
					_px(at + Vector2(2, flap), Vector2(4, 2), Color("#3a4a6a"))


func _draw_earth_back() -> void:
	for c: Dictionary in _features.get("crystals", []):
		var at := Vector2(c.at[0], c.at[1])
		var pulse := 0.5 + 0.5 * sin(_time * 1.5 + at.x * 0.05 + at.y * 0.03)
		var color := Color("#b07aff") if c.kind == 0 else Color("#6ae0e8")
		draw_circle(at + Vector2(0, -c.size * 0.4), float(c.size) * 1.3, Color(color, 0.05 + 0.1 * pulse))
	for p in _back:
		if p.kind == &"glint":
			var f: float = p.life / p.max
			var s := 2.0 + 6.0 * sin(f * PI)
			var col := Color(1, 1, 1, f)
			_px(p.pos - Vector2(s, 1), Vector2(s * 2.0, 2), col)
			_px(p.pos - Vector2(1, s), Vector2(2, s * 2.0), col)


func _draw_thunder_back() -> void:
	if _bolt_life > 0.0 and _bolt.size() > 1:
		draw_polyline(_bolt, Color("#c8b44a"), 6.0)
		draw_polyline(_bolt, Color("#fff4b0"), 3.0)
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var base := Vector2(side * (340.0 + (i % 3) * 60.0), -380.0 + i * 150.0)
		var at := base + Vector2(0, sin(_time * 1.2 + i * 1.7) * 6.0)
		_px(at, Vector2(16, 10), Color("#56546a"))
		_px(at, Vector2(16, 2), Color("#6c6a80"))
		_px(at + Vector2(0, 8), Vector2(16, 2), Color("#2e2c3c"))
	for circle in [[Vector2.ZERO, 40.0], [Vector2(-150, 0), 28.0], [Vector2(150, 0), 28.0]]:
		var pulse := 0.5 + 0.5 * sin(_time * 2.0 + circle[0].x * 0.02)
		draw_arc(circle[0], circle[1] - 5.0, 0.0, TAU, 32, Color("#ffe060", 0.15 + 0.25 * pulse), 4.0)
	for p in _back:
		if p.kind == &"spark":
			var rnd := RandomNumberGenerator.new()
			rnd.seed = int(p.seed * 1000.0) + int(_time * 20.0)
			var prev: Vector2 = p.pos
			for k in 3:
				var nxt := prev + Vector2(rnd.randf_range(-8, 8), rnd.randf_range(-8, 2))
				draw_line(prev, nxt, Color("#fff4b0"), 2.0)
				prev = nxt


func _draw_front() -> void:
	var on := _front_layer
	for p in _front:
		var f: float = p.life / p.max
		match p.kind:
			&"ember":
				var c := Color("#ffb050") if sin(_time * 10.0 + p.seed) > 0 else Color("#ff6a2a")
				_px(p.pos + Vector2(sin(_time * 2.0 + p.seed) * 4.0, 0), Vector2(2, 2), Color(c, clampf(f * 2.0, 0, 1)), on)
			&"ash":
				_px(p.pos + Vector2(sin(_time + p.seed) * 6.0, 0), Vector2(2, 2), Color(0.6, 0.55, 0.55, 0.5 * clampf(f * 3.0, 0, 1)), on)
			&"bubble":
				var at: Vector2 = p.pos + Vector2(sin(_time * 3.0 + p.seed) * 3.0, 0)
				_px(at, Vector2(4, 4), Color("#d8f6ff", 0.35), on)
				_px(at, Vector2(2, 2), Color("#ffffff", 0.7), on)
			&"snow":
				_px(p.pos, Vector2(2, 2), Color("#e0f4ff", 0.35 * clampf(f * 3.0, 0, 1)), on)
			&"streak":
				_px(p.pos, Vector2(p.size, 2), Color(1, 1, 1, 0.35), on)
			&"leaf":
				var at: Vector2 = p.pos + Vector2(0, sin(_time * 3.0 + p.seed) * 8.0)
				_px(at, Vector2(4, 2), Color("#7ac87a"), on)
				_px(at + Vector2(2, 2), Vector2(2, 2), Color("#4a9a5a"), on)
			&"spore":
				var c := Color("#c8a0ff") if fmod(p.seed, 2.0) < 1.0 else Color("#8af0f0")
				var a := clampf(sin(f * PI) * 1.2, 0, 1) * (0.6 + 0.4 * sin(_time * 4.0 + p.seed))
				_px(p.pos + Vector2(sin(_time * 1.5 + p.seed) * 6.0, 0), Vector2(2, 2), Color(c, a), on)
			&"rain":
				on.draw_line(p.pos, p.pos + Vector2(-2, 14), Color("#b8c4ff", 0.35), 2.0)
	if _flash > 0.0:
		on.draw_rect(AREA, Color(0.85, 0.85, 1.0, 0.12 * _flash))
