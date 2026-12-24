class_name FieldFx
extends Node2D
## Living battlefield: animated effects and props over the act's ground
## (tools/make_fields.py, tools/make_props.py). Stage redesign from the
## Battle stage art reference sheet (Chronicle 2026-12-24):
##   Fire     magma raft (Chronicle 2026-12-24): the field is a basalt slab
##            sliding down a magma river from the volcano. The river, banks,
##            smoking cones and burnt trees scroll past under it, lava churns
##            round the raft, steam vents smoke, embers rise and ash falls.
##   Earth    crystal mine: crystals pulsing and glinting, flickering mine
##            lanterns, floating dust.
##   Wind     giant airship (Chronicle 2026-12-24): the field is the deck of a
##            huge airship flying up through the sky. The sky, clouds and
##            islands far below scroll past under it, airships and birds fly
##            by, propellers and windmill vanes spin, pennants wave, wind
##            streaks and leaves rush past the deck.
##   Thunder  flying temple platform (Chronicle 2026-12-24): the plaza of the
##            thunder temple flying up through the storm. Storm clouds and the
##            temple remains on them scroll past under it, cloud wisps stream
##            by, bolts and crackles flash below, the emblem glows, the iron
##            rods spark, heavy rain, lightning flashes.
##   Water    storm-tossed ship (Chronicle 2026-12-24): the field is a ship
##            ploughing up through a stormy sea. The sea, rocks, lighthouse
##            and wreck scroll past under it, with a bow wave and wake; rain,
##            sea spray, swaying kraken tentacles, swinging lanterns, the
##            lighthouse beam and lightning.
## Fire, Wind, Thunder and Water grounds are see-through round the ship: an under layer
## (z -1, below the ground) draws the scrolling <element>_scroll.png and
## whatever passes below the ship.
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
		["vent", Vector2(-286, -236)], ["obsidian_shard", Vector2(286, -236)], ["skull", Vector2(-286, 52)],
		["burnt_tree", Vector2(288, 40)], ["obsidian_shard", Vector2(-284, -40)], ["vent", Vector2(286, -46)],
		["burnt_tree", Vector2(-288, 268)], ["skull", Vector2(286, 268)],
	],
	GameEnums.Element.EARTH: [
		["crystal_cluster", Vector2(-284, -236)], ["lantern_post", Vector2(290, -226)], ["cracked_boulder", Vector2(-284, 46)],
		["crystal_cluster", Vector2(286, 50)], ["lantern_post", Vector2(-290, -24)], ["mine_cart", Vector2(286, -40)],
		["cracked_boulder", Vector2(288, 268)], ["crystal_cluster", Vector2(-286, 270)],
	],
	GameEnums.Element.WIND: [
		# Mirrored pairs down the two rails, bow to stern.
		["crate_stack", Vector2(-288, -222)], ["crate_stack", Vector2(288, -222)],
		["gas_tanks", Vector2(-288, -40)], ["gas_tanks", Vector2(288, -40)],
		["barrel_pair", Vector2(-288, 52)], ["barrel_pair", Vector2(288, 52)],
		["sandbags", Vector2(-288, 276)], ["sandbags", Vector2(288, 276)],
	],
	GameEnums.Element.THUNDER: [
		["iron_rod", Vector2(-282, -214)], ["bolt_stone", Vector2(286, -40)], ["column_drum", Vector2(-280, 50)],
		["tower_stump", Vector2(284, 50)], ["bolt_stone", Vector2(-282, -30)], ["column_drum", Vector2(286, 270)],
		["iron_rod", Vector2(288, -214)], ["column_drum", Vector2(-280, 270)],
	],
	GameEnums.Element.WATER: [
		# Mirrored pairs down the two rails, bow to stern; a tentacle over each rail.
		["cannonballs", Vector2(-288, -224)], ["cannonballs", Vector2(288, -224)],
		["grain_sacks", Vector2(-288, -40)], ["grain_sacks", Vector2(288, -40)],
		["barrel_pair", Vector2(-288, 56)], ["barrel_pair", Vector2(288, 56)],
		["cask_rack", Vector2(-288, 270)], ["cask_rack", Vector2(288, 270)],
		["kraken_tentacle", Vector2(-324, 160)], ["kraken_tentacle", Vector2(324, 160)],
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
var _airship: Texture2D
var _front_layer := Node2D.new()
## Below the ground (Wind, Water): the scrolling sky or sea and what passes
## under the ship.
var _under_layer := Node2D.new()
var _low: Array[Dictionary] = []
var _scroll_tex: Texture2D
## Board units a second the sky or sea scrolls down (the ship flies or sails
## up the screen, towards the enemy side).
const SCROLL_SPEED := {
	GameEnums.Element.FIRE: 46.0, GameEnums.Element.WIND: 90.0,
	GameEnums.Element.THUNDER: 70.0, GameEnums.Element.WATER: 40.0,
}
## Height of a scroll tile on the board (800 art px at 2x).
const SCROLL_TILE := 1600.0


func _ready() -> void:
	_rng.randomize()
	_front_layer.z_index = 3
	_front_layer.draw.connect(_draw_front)
	add_child(_front_layer)
	_under_layer.z_index = -1
	_under_layer.draw.connect(_draw_under)
	add_child(_under_layer)


func setup(new_element: GameEnums.Element) -> void:
	element = new_element
	_back.clear()
	_front.clear()
	_low.clear()
	_spawn.clear()
	_props.clear()
	var file := FileAccess.open("res://Sprites/UI/fields/field_fx.json", FileAccess.READ)
	var all: Dictionary = JSON.parse_string(file.get_as_text()) if file else {}
	_features = all.get(ActBanner.NAMES[element], {})
	for entry: Array in PROPS[element]:
		var texture: Texture2D = load(PROPS_DIR + entry[0] + ".png")
		_props.append({name = entry[0], pos = entry[1], tex = texture, seed = _rng.randf() * TAU})
	_airship = load(PROPS_DIR + "airship.png") if element == GameEnums.Element.WIND else null
	var scroll_path := "res://Sprites/UI/fields/%s_scroll.png" % ActBanner.NAMES[element]
	_scroll_tex = load(scroll_path) if SCROLL_SPEED.has(element) and ResourceLoader.exists(scroll_path) else null
	# Start already alive: run the particles forward a few seconds.
	for i in 150:
		_step(1.0 / 30.0)


func _process(delta: float) -> void:
	_step(delta)
	queue_redraw()
	_front_layer.queue_redraw()
	if _scroll_tex:
		_under_layer.queue_redraw()


# --- stage shapes (same as tools/make_fields.py) ---

## Half the hull's width at a board height (tools/make_fields.py
## hull_half_width): bow at the top, rounded stern at the bottom.
func _hull_half(y: float) -> float:
	match element:
		GameEnums.Element.FIRE:
			# The basalt raft: a rounded slab (make_fields.py RAFT).
			var v := absf(y - 35.0) / 435.0
			return 0.0 if v >= 1.0 else 340.0 * pow(1.0 - pow(v, 6), 1.0 / 6.0)
		GameEnums.Element.THUNDER:
			# The octagonal sanctum floor (make_fields.py thunder()).
			var v := absf(y - 30.0)
			return clampf(minf(370.0, 370.0 + 430.0 - 190.0 - v), 0.0, 370.0) if v < 430.0 else 0.0
	var bow := -600.0 if element == GameEnums.Element.WATER else -620.0
	var stern := 470.0 if element == GameEnums.Element.WATER else 480.0
	var stern_len := 90.0 if element == GameEnums.Element.WATER else 110.0
	if y < bow + 300.0:
		return 330.0 * sqrt(clampf((y - bow) / 300.0, 0.0, 1.0))
	if y > stern:
		return 330.0 * sqrt(clampf(1.0 - pow((y - stern) / stern_len, 2), 0.0, 1.0))
	return 330.0


func _on_ship(at: Vector2, pad := 0.0) -> bool:
	return absf(at.x) < _hull_half(at.y) + pad


## How far the scroll tile has moved, snapped to the pixel grid.
func _scroll() -> float:
	return floorf(fmod(_time * SCROLL_SPEED.get(element, 0.0), SCROLL_TILE) / PIXEL) * PIXEL


## Where a point of the scroll tile (board coords, tile y -800..800) is now,
## for every copy of the tile on screen.
func _scrolled(base: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in [-1, 0, 1]:
		var at: Vector2 = base + Vector2(0, _scroll() + k * SCROLL_TILE)
		if at.y > BoardView.GROUND_RECT.position.y - 200 and at.y < BoardView.GROUND_RECT.end.y + 200:
			out.append(at)
	return out


## Thunder: on the temple plaza.
func _on_plaza(at: Vector2) -> bool:
	return absf(at.x) < _hull_half(at.y) + 10.0


# --- simulation ---

func _step(delta: float) -> void:
	_time += delta
	match element:
		GameEnums.Element.FIRE:
			_emit(_front, &"ember", 26.0, delta, func() -> Dictionary:
				return _part(_rand_pos(), Vector2(_rng.randf_range(-8, 8), -_rng.randf_range(24, 46)), _rng.randf_range(2.5, 4.5)))
			_emit(_front, &"ash", 7.0, delta, func() -> Dictionary:
				return _part(_rand_pos(), Vector2(_rng.randf_range(4, 12), _rng.randf_range(10, 18)), 9.0))
			# Smoke from the volcano cones on the banks, drifting back with
			# the river, and from the steam vents on the raft.
			_emit(_low, &"smoke", 3.0, delta, func() -> Dictionary:
				var from := _smoke_source()
				var p := _part(from + Vector2(_rng.randf_range(-4, 4), 0), Vector2(_rng.randf_range(2, 8), SCROLL_SPEED[element] - _rng.randf_range(10, 18)), 3.4)
				p.size = 5.0
				return p)
			_emit(_back, &"smoke", 1.2, delta, func() -> Dictionary:
				var vent := _random_prop(&"vent")
				return _part(vent + Vector2(_rng.randf_range(-3, 3), -10), Vector2(_rng.randf_range(-3, 3), -16), 2.6))
			_emit(_low, &"bubble", 4.0, delta, func() -> Dictionary:
				var at := Vector2(_rng.randf_range(-460, 460), _rng.randf_range(AREA.position.y, AREA.end.y))
				if _on_ship(at, 10.0):
					return _part(Vector2.ZERO, Vector2.ZERO, 0.0)
				return _part(at, Vector2(0, SCROLL_SPEED[element]), 0.7))
		GameEnums.Element.EARTH:
			_emit(_front, &"dust", 8.0, delta, func() -> Dictionary:
				return _part(_rand_pos(), Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-3, 5)), _rng.randf_range(5, 9)))
			_emit(_back, &"glint", 2.4, delta, func() -> Dictionary:
				var spots: Array[Vector2] = []
				for c: Dictionary in _features.get("crystals", []):
					spots.append(Vector2(c.at[0], c.at[1]))
				for prop in _props:
					if prop.name == "crystal_cluster":
						spots.append(prop.pos + Vector2(0, -36))
				if spots.is_empty():
					return _part(Vector2.ZERO, Vector2.ZERO, 0.0)
				return _part(spots[_rng.randi() % spots.size()] + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-14, 6)), Vector2.ZERO, 0.6))
		GameEnums.Element.WIND:
			_emit(_low, &"cloud", 2.0, delta, func() -> Dictionary:
				var x := _rng.randf_range(AREA.position.x - 100, AREA.end.x + 100)
				var p := _part(Vector2(x, AREA.position.y - 80), Vector2(_rng.randf_range(-6, 6), _rng.randf_range(120, 160)), (AREA.size.y + 160) / 120.0)
				p.size = _rng.randf_range(14, 30)
				return p)
			_emit(_low, &"airship", 0.06, delta, func() -> Dictionary:
				var left := _rng.randf() < 0.5
				var y := _rng.randf_range(AREA.position.y + 60, AREA.end.y - 60)
				var p := _part(Vector2(AREA.position.x - 80 if left else AREA.end.x + 80, y), Vector2(_rng.randf_range(16, 26) * (1 if left else -1), 0), (AREA.size.x + 160) / 16.0)
				return p)
			_emit(_low, &"bird", 0.25, delta, func() -> Dictionary:
				var y := _rng.randf_range(AREA.position.y + 40, AREA.end.y - 40)
				var p := _part(Vector2(AREA.position.x, y), Vector2(_rng.randf_range(50, 80), _rng.randf_range(40, 70)), AREA.size.x / 50.0)
				p.count = _rng.randi_range(1, 4)
				return p)
			# Wind rushing past the deck from bow to stern.
			_emit(_front, &"streak", 7.0, delta, func() -> Dictionary:
				var p := _part(Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), AREA.position.y), Vector2(_rng.randf_range(-10, 10), _rng.randf_range(420, 560)), AREA.size.y / 420.0)
				p.size = _rng.randf_range(20, 50)
				return p)
			_emit(_front, &"leaf", 2.5, delta, func() -> Dictionary:
				return _part(Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), AREA.position.y), Vector2(_rng.randf_range(-30, 30), _rng.randf_range(150, 220)), AREA.size.y / 150.0))
		GameEnums.Element.THUNDER:
			_emit(_front, &"rain", 80.0, delta, func() -> Dictionary:
				return _part(_rand_pos(), Vector2(-70, 460), 2.4))
			_emit(_back, &"spark", 1.6, delta, func() -> Dictionary:
				var rod := _random_prop(&"iron_rod")
				var p := _part(rod + Vector2(0, -102), Vector2.ZERO, 0.25)
				p.seed = _rng.randf() * 100.0
				return p)
			_emit(_low, &"crackle", 2.0, delta, func() -> Dictionary:
				var at := _rand_pos()
				if _on_plaza(at):
					return _part(Vector2.ZERO, Vector2.ZERO, 0.0)
				var p := _part(at, Vector2(0, SCROLL_SPEED[element]), 0.2)
				p.seed = _rng.randf() * 100.0
				return p)
			_emit(_low, &"wisp", 3.0, delta, func() -> Dictionary:
				var x := _rng.randf_range(AREA.position.x - 100, AREA.end.x + 100)
				var p := _part(Vector2(x, AREA.position.y - 80), Vector2(_rng.randf_range(-6, 6), SCROLL_SPEED[element] * _rng.randf_range(1.3, 1.8)), (AREA.size.y + 160) / (SCROLL_SPEED[element] * 1.3))
				p.size = _rng.randf_range(16, 34)
				return p)
			_bolts(delta, func(at: Vector2) -> bool: return not _on_plaza(at))
		GameEnums.Element.WATER:
			_emit(_front, &"rain", 70.0, delta, func() -> Dictionary:
				return _part(_rand_pos(), Vector2(-120, 440), 2.4))
			_emit(_front, &"spray", 10.0, delta, func() -> Dictionary:
				# Mostly over the bow as it cuts into the waves, some along the sides.
				var side := -1.0 if _rng.randf() < 0.5 else 1.0
				var y := _rng.randf_range(-560, -380) if _rng.randf() < 0.55 else _rng.randf_range(-300, 460)
				return _part(Vector2(side * (_hull_half(y) + 4.0), y), Vector2(-side * _rng.randf_range(20, 70), _rng.randf_range(-60, 20)), 0.9))
			_emit(_low, &"foam", 8.0, delta, func() -> Dictionary:
				var p := _part(Vector2(_rng.randf_range(AREA.position.x - 100, AREA.end.x + 100), AREA.position.y - 60), Vector2(_rng.randf_range(-6, 6), SCROLL_SPEED[element] * _rng.randf_range(1.0, 1.3)), (AREA.size.y + 120) / 40.0)
				p.size = _rng.randf_range(10, 26)
				return p)
			_bolts(delta, func(at: Vector2) -> bool: return not _on_ship(at, 40.0))
	for list in [_back, _front, _low]:
		for p: Dictionary in list:
			p.life -= delta
			p.pos += p.vel * delta
		list.assign(list.filter(func(p: Dictionary) -> bool: return p.life > 0.0))


func _bolts(delta: float, allowed: Callable) -> void:
	_next_bolt -= delta
	_bolt_life -= delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	if _next_bolt <= 0.0:
		_make_bolt(allowed)
		_next_bolt = _rng.randf_range(2.0, 5.0)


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


func _rand_pos() -> Vector2:
	return Vector2(_rng.randf_range(AREA.position.x, AREA.end.x), _rng.randf_range(AREA.position.y, AREA.end.y))


func _random_prop(name: StringName) -> Vector2:
	var list := _props.filter(func(p: Dictionary) -> bool: return p.name == String(name))
	if list.is_empty():
		return Vector2(0, AREA.end.y + 100)
	return list[_rng.randi() % list.size()].pos


## Fire smoke rises from the craters on the ground and the small volcanoes.
func _smoke_source() -> Vector2:
	var spots: Array[Vector2] = []
	for c: Dictionary in _features.get("cones", []):
		spots.append_array(_scrolled(Vector2(c.at[0], c.at[1])))
	if spots.is_empty():
		return Vector2(0, AREA.end.y + 400)
	return spots[_rng.randi() % spots.size()]


func _make_bolt(allowed: Callable) -> void:
	# A bolt in the storm, never over the field.
	for attempt in 8:
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var x := side * _rng.randf_range(380, 540)
		var y := _rng.randf_range(AREA.position.y, AREA.end.y - 220)
		if not allowed.call(Vector2(x, y)):
			continue
		_bolt = PackedVector2Array([Vector2(x, y)])
		for i in _rng.randi_range(6, 10):
			x += _rng.randf_range(-16, 16)
			y += _rng.randf_range(14, 26)
			_bolt.append(Vector2(x, y))
		_bolt_life = 0.22
		_flash = 1.0
		return


# --- drawing ---

func _px(at: Vector2, size: Vector2, color: Color, on: CanvasItem = self) -> void:
	on.draw_rect(Rect2((at / PIXEL).floor() * PIXEL, size), color)


func _draw() -> void:
	match element:
		GameEnums.Element.FIRE:
			_draw_fire_back()
		GameEnums.Element.EARTH:
			_draw_earth_back()
		GameEnums.Element.WIND:
			_draw_wind_back()
		GameEnums.Element.THUNDER:
			_draw_thunder_back()
		GameEnums.Element.WATER:
			_draw_water_back()
	_draw_props()


func _draw_props() -> void:
	for prop in _props:
		var tex: Texture2D = prop.tex
		var size := tex.get_size() * PIXEL
		var t: float = _time + prop.seed
		match prop.name:
			"kraken_tentacle":
				# Sways from its foot in the foam.
				var mirror := Vector2(-1.0 if prop.pos.x > 0.0 else 1.0, 1.0)
				draw_set_transform(prop.pos, sin(t * 1.3) * 0.12 * mirror.x, mirror)
				draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, -size.y), size), false)
				draw_set_transform(Vector2.ZERO)
				continue
		if _ship_deck() and prop.pos.x > 0.0:
			# The decks are laid out in mirrored pairs: the starboard copy is
			# flipped so the two rails read as one symmetrical ship.
			draw_set_transform(prop.pos, 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, -size.y), size), false)
			draw_set_transform(Vector2.ZERO)
			continue
		var at: Vector2 = prop.pos - Vector2(size.x / 2.0, size.y)
		draw_texture_rect(tex, Rect2(at, size), false)
		_draw_prop_anim(prop, at, size)


func _ship_deck() -> bool:
	return element == GameEnums.Element.WIND or element == GameEnums.Element.WATER


func _draw_prop_anim(prop: Dictionary, at: Vector2, size: Vector2) -> void:
	var t: float = _time + prop.seed
	match prop.name:
		"volcano_small":
			var glow := 0.5 + 0.5 * sin(t * 3.0)
			_px(at + Vector2(26, 8), Vector2(12, 4), Color("#ffb050", 0.4 + 0.6 * glow))
			draw_circle(at + Vector2(size.x / 2.0, 10), 14.0, Color("#ff7a1e", 0.08 + 0.1 * glow))
		"lava_pool":
			var glow := 0.5 + 0.5 * sin(t * 2.0)
			draw_circle(at + Vector2(size.x / 2.0, 26), 30.0, Color("#ff7a1e", 0.06 + 0.1 * glow))
			_px(at + Vector2(24 + sin(t * 1.3) * 10.0, 24), Vector2(6, 2), Color("#ffe08a", glow))
		"burnt_tree":
			var glow := 0.5 + 0.5 * sin(t * 5.0) * sin(t * 1.7)
			_px(at + Vector2(24, 58), Vector2(2, 8), Color("#ffb050", glow))
			draw_circle(at + Vector2(26, 66), 10.0, Color("#ff7a1e", 0.1 * glow))
		"obsidian_shard":
			if fmod(t, 4.0) < 0.25:
				_px(at + Vector2(18, 10), Vector2(2, 6), Color.WHITE)
				_px(at + Vector2(16, 12), Vector2(6, 2), Color.WHITE)
		"crystal_cluster":
			var pulse := 0.5 + 0.5 * sin(t * 1.6)
			draw_circle(at + Vector2(size.x / 2.0, size.y * 0.45), 30.0, Color("#b482ff", 0.06 + 0.1 * pulse))
		"lantern_post":
			var flick := 0.75 + 0.25 * sin(t * 9.0) * sin(t * 3.3)
			draw_circle(at + Vector2(32, 34), 26.0, Color("#ffc860", 0.12 * flick))
			_px(at + Vector2(30, 30), Vector2(6, 8), Color("#fff4b8", flick))
		"windmill_post":
			_draw_sails(at + Vector2(size.x / 2.0, 22), 22.0, t * 2.2)
		"pennant_pole":
			for i in 9:
				var wave := sin(t * 7.0 - i * 0.7) * (0.5 + i * 0.3)
				var h := 12.0 - i * 1.2
				_px(at + Vector2(10 + i * 3.0, 8 + (12.0 - h) / 2.0 + wave), Vector2(3, maxf(2.0, h)), Color("#4a86d2") if i % 3 else Color("#e8f0fa"))
		"bolt_stone":
			var pulse := 0.5 + 0.5 * sin(t * 2.5)
			draw_circle(at + Vector2(22, 34), 22.0, Color("#ffe650", 0.06 + 0.12 * pulse))
			_px(at + Vector2(22, 20), Vector2(4, 2), Color("#fff4b0", pulse))
		"iron_rod":
			var pulse := 0.5 + 0.5 * sin(t * 6.0)
			draw_circle(at + Vector2(15, 2), 8.0, Color("#ffe650", 0.2 + 0.3 * pulse))
		"ship_lantern":
			var swing := sin(t * 1.8) * 2.0
			var flick := 0.75 + 0.25 * sin(t * 8.0) * sin(t * 2.7)
			draw_circle(at + Vector2(size.x / 2.0 + swing, 14), 30.0, Color("#ffd878", 0.12 * flick))
			_px(at + Vector2(14 + swing, 10), Vector2(6, 10), Color("#fff4c8", flick))


func _draw_sails(hub: Vector2, length: float, angle: float, on: CanvasItem = self) -> void:
	for k in 4:
		var a := angle + k * TAU / 4.0
		var dir := Vector2.from_angle(a)
		var side := dir.orthogonal()
		var tip := hub + dir * length
		on.draw_line(hub, tip, Color("#5a3a24"), 2.0)
		on.draw_colored_polygon(PackedVector2Array([hub + dir * 6.0, tip, tip + side * 7.0, hub + dir * 6.0 + side * 7.0]), Color("#f2ebda"))
		on.draw_polyline(PackedVector2Array([hub + dir * 6.0, tip, tip + side * 7.0, hub + dir * 6.0 + side * 7.0, hub + dir * 6.0]), Color("#281a16"), 1.0)
	on.draw_rect(Rect2(hub - Vector2(3, 3), Vector2(6, 6)), Color("#46967a"))


func _draw_fire_back() -> void:
	# The raft's hot underside glows through its rim.
	var pulse := 0.5 + 0.5 * sin(_time * 1.6)
	for p in _back:
		if p.kind == &"smoke":
			var f: float = 1.0 - p.life / p.max
			draw_circle(p.pos, 4.0 + f * 10.0, Color(0.42, 0.38, 0.36, 0.35 * (1.0 - f)))
	for y in range(-380, 460, 60):
		for side in [-1.0, 1.0]:
			draw_circle(Vector2(side * (_hull_half(y) - 6.0), y), 16.0, Color("#ff7a1e", 0.05 + 0.06 * pulse))


func _draw_earth_back() -> void:
	for c: Dictionary in _features.get("crystals", []):
		var at := Vector2(c.at[0], c.at[1])
		var pulse := 0.5 + 0.5 * sin(_time * 1.5 + at.x * 0.05 + at.y * 0.03)
		var color := Color("#b482ff") if c.kind == 0 else Color("#5ef0d2")
		draw_circle(at, float(c.size) * 1.4, Color(color, 0.05 + 0.1 * pulse))
	for p in _back:
		if p.kind == &"glint":
			var f: float = p.life / p.max
			var s := 2.0 + 6.0 * sin(f * PI)
			var col := Color(1, 1, 1, f)
			_px(p.pos - Vector2(s, 1), Vector2(s * 2.0, 2), col)
			_px(p.pos - Vector2(1, s), Vector2(2, s * 2.0), col)


func _draw_wind_back() -> void:
	# Propellers on the outriggers, seen from above: a blur disc and blades.
	for at_arr: Array in _features.get("props", []):
		var at := Vector2(at_arr[0], at_arr[1])
		draw_circle(at, 16.0, Color("#e8f0fa", 0.25))
		var w := 32.0 * absf(cos(_time * 22.0 + at.y))
		draw_rect(Rect2(at - Vector2(w / 2.0, 2), Vector2(maxf(w, 2.0), 4)), Color("#5a3a24"))
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color("#ffc860"))


## Under the ground: the scrolling sky or sea, and everything passing below
## the ship.
func _draw_under() -> void:
	if _scroll_tex == null:
		return
	var on := _under_layer
	var rect := BoardView.GROUND_RECT
	for k in [-1, 0, 1]:
		var y: float = rect.position.y + _scroll() + k * SCROLL_TILE
		if y < rect.end.y and y + SCROLL_TILE > rect.position.y:
			on.draw_texture_rect(_scroll_tex, Rect2(rect.position.x, y, rect.size.x, SCROLL_TILE), false)
	match element:
		GameEnums.Element.WIND:
			for mill_at in _scrolled(Vector2(_features.get("mill", [0, 9999])[0], _features.get("mill", [0, 9999])[1])):
				_draw_sails(mill_at, 44.0, _time * 1.6, on)
			for p in _low:
				match p.kind:
					&"cloud":
						var r: float = p.size
						for i in 3:
							var at: Vector2 = p.pos + Vector2((i - 1) * r * 0.8, sin(p.seed + i) * r * 0.2)
							on.draw_circle((at / PIXEL).floor() * PIXEL, r * (0.8 if i != 1 else 1.0), Color("#eef4fb", 0.55))
					&"airship":
						if _airship == null:
							continue
						var size := _airship.get_size() * PIXEL
						var bob := roundf(sin(_time * 1.1 + p.seed) * 2.0) * PIXEL
						var at: Vector2 = ((p.pos - size / 2.0) / PIXEL).floor() * PIXEL + Vector2(0, bob)
						# The sprite faces left; flip it when it sails right.
						var r2 := Rect2(at + Vector2(size.x, 0), Vector2(-size.x, size.y)) if p.vel.x > 0 else Rect2(at, size)
						on.draw_texture_rect(_airship, r2, false)
					&"bird":
						for i in p.count:
							var at: Vector2 = p.pos + Vector2(-i * 16.0, (i % 2) * 8.0)
							var flap := 2.0 if sin(_time * 12.0 + i + p.seed) > 0 else -2.0
							_px(at + Vector2(-6, flap), Vector2(4, 2), Color("#3a4a6a"), on)
							_px(at + Vector2(-2, 0), Vector2(4, 2), Color("#3a4a6a"), on)
							_px(at + Vector2(2, flap), Vector2(4, 2), Color("#3a4a6a"), on)
		GameEnums.Element.FIRE:
			for c: Dictionary in _features.get("cones", []):
				for at in _scrolled(Vector2(c.at[0], c.at[1])):
					on.draw_circle(at, float(c.r) * 0.3, Color("#ffb050", 0.15 + 0.25 * (0.5 + 0.5 * sin(_time * 2.2 + at.x))))
			for p in _low:
				var f: float = 1.0 - p.life / p.max
				match p.kind:
					&"bubble":
						on.draw_arc(p.pos, 2.0 + f * 5.0, 0.0, TAU, 8, Color("#ffd25a", 1.0 - f), 2.0)
					&"smoke":
						on.draw_circle(p.pos, 6.0 + f * 16.0, Color(0.42, 0.38, 0.36, 0.4 * (1.0 - f)))
			_draw_wake(on, Color("#ffe08a"), Color("#ff8a32"), false)
		GameEnums.Element.THUNDER:
			for p in _low:
				match p.kind:
					&"wisp":
						var r: float = p.size
						for i in 3:
							var at: Vector2 = p.pos + Vector2((i - 1) * r * 0.8, sin(p.seed + i) * r * 0.25)
							on.draw_circle((at / PIXEL).floor() * PIXEL, r * (0.8 if i != 1 else 1.0), Color("#8a84b4", 0.35))
					&"crackle":
						var rnd := RandomNumberGenerator.new()
						rnd.seed = int(p.seed * 1000.0) + int(_time * 20.0)
						var prev: Vector2 = p.pos
						for k in 4:
							var nxt := prev + Vector2(rnd.randf_range(-10, 10), rnd.randf_range(-10, 4))
							on.draw_line(prev, nxt, Color("#ffe650", 0.8), 2.0)
							prev = nxt
			_draw_wake(on, Color("#8a84b4", 0.8), Color("#4a4672", 0.8), false)
			if _bolt_life > 0.0 and _bolt.size() > 1:
				on.draw_polyline(_bolt, Color("#c8b44a"), 6.0)
				on.draw_polyline(_bolt, Color("#fff4b0"), 3.0)
		GameEnums.Element.WATER:
			for p in _low:
				if p.kind == &"foam":
					var f: float = p.life / p.max
					_px(p.pos, Vector2(p.size, 2), Color("#e8f2f6", 0.3 * minf(1.0, f * 4.0)), on)
					_px(p.pos + Vector2(4, 2), Vector2(p.size * 0.6, 2), Color("#a8c8d8", 0.25 * minf(1.0, f * 4.0)), on)
			_draw_wake(on, Color("#e8f2f6"), Color("#a8c8d8"), true)
			if _bolt_life > 0.0 and _bolt.size() > 1:
				on.draw_polyline(_bolt, Color("#c8b44a"), 6.0)
				on.draw_polyline(_bolt, Color("#fff4b0"), 3.0)


## Bow wave, foam (or bright lava, or cloud) streaming along the hull and
## the wake behind the stern. The pattern moves with the scroll so the
## ship reads as moving. bow_wave: a pointed ship (wider foam at the bow).
func _draw_wake(on: CanvasItem, main: Color, soft: Color, bow_wave: bool) -> void:
	var off := _scroll()
	var step := 8.0
	var y := -620.0
	while y < 1000.0:
		var world := floorf((y - off) / step)
		var n := sin(world * 1.7) + sin(world * 0.63 + 1.3)
		var hw := _hull_half(minf(y, 560.0))
		if hw <= 0.0 and y < 0.0:
			y += step
			continue
		for side in [-1.0, 1.0]:
			if y < 560.0 and hw > 0.0:
				# Along the hull: wider and whiter towards the bow.
				var bow := clampf((-250.0 - y) / 350.0, 0.0, 1.0) if bow_wave else 0.0
				var w := 6.0 + bow * 18.0 + maxf(n, 0.0) * 8.0
				_px(Vector2(side * (hw + 2.0) + (0.0 if side > 0 else -w), y), Vector2(w, step), Color(main, main.a * (0.75 if n > -0.4 else 0.45)), on)
			elif y >= 440.0:
				# The wake: two foam lines spreading out behind the stern.
				var spread := 120.0 + (y - 560.0) * 0.45
				if n > -0.6:
					_px(Vector2(side * spread - 6.0, y), Vector2(12, step), Color(main, main.a * 0.6), on)
				if n > 0.4:
					_px(Vector2(side * spread * 0.4, y), Vector2(16, step), Color(soft, soft.a * 0.45), on)
		y += step


func _draw_thunder_back() -> void:
	# The gold bolt emblem in the middle strip glows.
	var pulse := 0.5 + 0.5 * sin(_time * 2.0)
	draw_circle(Vector2.ZERO, 64.0, Color("#ffe650", 0.04 + 0.08 * pulse))
	for p in _back:
		if p.kind == &"spark":
			var rnd := RandomNumberGenerator.new()
			rnd.seed = int(p.seed * 1000.0) + int(_time * 20.0)
			var prev: Vector2 = p.pos
			for k in 3:
				var nxt := prev + Vector2(rnd.randf_range(-10, 10), rnd.randf_range(-10, 4))
				draw_line(prev, nxt, Color("#fff4b0"), 2.0)
				prev = nxt


func _draw_water_back() -> void:
	# The lighthouse passing by sweeps its beam over the deck.
	var lh: Array = _features.get("lighthouse", [])
	if lh.size() == 2:
		for at in _scrolled(Vector2(lh[0], lh[1])):
			var a := _time * 0.8
			var reach := 700.0
			draw_colored_polygon(PackedVector2Array([at, at + Vector2.from_angle(a - 0.12) * reach, at + Vector2.from_angle(a + 0.12) * reach]), Color("#fff4c8", 0.09))
			draw_circle(at, 18.0, Color("#ffd878", 0.25 + 0.15 * sin(_time * 3.0)))


func _draw_front() -> void:
	var on := _front_layer
	for p in _front:
		var f: float = p.life / p.max
		match p.kind:
			&"ember":
				var c := Color("#ffb050") if sin(_time * 10.0 + p.seed) > 0 else Color("#ff6a2a")
				_px(p.pos + Vector2(sin(_time * 2.0 + p.seed) * 4.0, 0), Vector2(2, 2), Color(c, clampf(f * 2.0, 0, 1)), on)
			&"ash":
				_px(p.pos + Vector2(sin(_time + p.seed) * 6.0, 0), Vector2(2, 2), Color(0.7, 0.66, 0.63, 0.5 * clampf(f * 3.0, 0, 1)), on)
			&"dust":
				var a := clampf(sin(f * PI) * 1.2, 0, 1) * 0.5
				_px(p.pos + Vector2(sin(_time * 1.5 + p.seed) * 6.0, 0), Vector2(2, 2), Color(0.85, 0.8, 0.95, a), on)
			&"streak":
				_px(p.pos, Vector2(2, p.size), Color(1, 1, 1, 0.3), on)
			&"leaf":
				var at: Vector2 = p.pos + Vector2(0, sin(_time * 3.0 + p.seed) * 8.0)
				_px(at, Vector2(4, 2), Color("#7ac87a"), on)
				_px(at + Vector2(2, 2), Vector2(2, 2), Color("#4a9a5a"), on)
			&"rain":
				on.draw_line(p.pos, p.pos + Vector2(-3, 16), Color("#b8c4ff", 0.35), 2.0)
			&"spray":
				var a := clampf(f * 1.5, 0, 1) * 0.8
				_px(p.pos, Vector2(4, 4), Color("#e8f2f6", a), on)
				_px(p.pos + Vector2(6, 4), Vector2(2, 2), Color("#ffffff", a), on)
	if _flash > 0.0:
		on.draw_rect(AREA, Color(0.85, 0.85, 1.0, 0.14 * _flash))
