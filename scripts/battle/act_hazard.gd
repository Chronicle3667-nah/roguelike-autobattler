class_name ActHazard
extends Node2D
## Act hazards (Chronicle 2026-12-23, trial): the act's element brings one
## battlefield hazard. Every hazard is shown before it lands (warning time
## in the balance file), hits both teams the same way, and units of the
## act's element ignore it. No hazards before balance.hazard_first_act.
##   Fire    Eruption vents: a vent on each half erupts for % max HP.
##   Water   Rising tide: a wave over one team's frontline slows attacks.
##   Wind    Gusts: a gust down one row shortens ranged units' reach.
##   Earth   Rockfall: a boulder on each half, % max HP and a short stun.
##   Thunder Lightning: a strike on one unit, chaining to a neighbour.
## Added to the Arena below the monsters; the Arena ticks it while running.

const ROW_BAND := 44.0
const FIRE := Color("#ff8a32")
const WATER := Color("#7fd0f0")
const WIND := Color("#c8f5dc")
const EARTH := Color("#2a2018")
const THUNDER := Color("#ffe060")

var arena: Arena
var element: GameEnums.Element = GameEnums.Element.FIRE
var active := false
var _timer := 0.0
var _side := 0
## Pending and landed hazards: {kind, pos/row_y, warn, show, data...}.
var _marks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _time := 0.0


## Called before each wave. `act` is 0-based.
func setup(owner_arena: Arena, act_element: GameEnums.Element, act: int) -> void:
	arena = owner_arena
	element = act_element
	var balance := GameData.balance
	active = balance.hazards_enabled and act >= balance.hazard_first_act
	_marks.clear()
	_timer = _interval() * 0.6
	_side = _rng.randi() % 2
	_rng.randomize()
	queue_redraw()


func _interval() -> float:
	var b := GameData.balance
	match element:
		GameEnums.Element.FIRE: return b.vent_interval
		GameEnums.Element.WATER: return b.tide_interval
		GameEnums.Element.WIND: return b.gust_interval
		GameEnums.Element.EARTH: return b.rockfall_interval
		_: return b.lightning_interval


func tick(delta: float) -> void:
	_time += delta
	if active:
		_timer -= delta
		if _timer <= 0.0:
			_timer += _interval()
			_announce()
	for mark in _marks:
		if mark.warn > 0.0:
			mark.warn -= delta
			if mark.warn <= 0.0:
				_land(mark)
		else:
			mark.show -= delta
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m.warn > 0.0 or m.show > 0.0)
	if not _marks.is_empty() or active:
		queue_redraw()


func clear() -> void:
	_marks.clear()
	active = false
	queue_redraw()


# --- Choosing where ---

func _team_sign(team: GameEnums.Team) -> float:
	return 1.0 if team == GameEnums.Team.PLAYER else -1.0


## A slot spot on one team's half (front or back row, any of the six).
func _random_spot(team: GameEnums.Team) -> Vector2:
	var zone := GameEnums.Zone.FRONT if _rng.randi() % 2 == 0 else GameEnums.Zone.BACK
	return BoardLayout.slot_position(zone, _rng.randi() % Roster.FIELD_ROW_SIZE, team)


func _next_team() -> GameEnums.Team:
	_side = 1 - _side
	return GameEnums.Team.PLAYER if _side == 0 else GameEnums.Team.ENEMY


func _announce() -> void:
	var warn := GameData.balance.hazard_warning_seconds
	match element:
		GameEnums.Element.FIRE, GameEnums.Element.EARTH:
			for team in [GameEnums.Team.PLAYER, GameEnums.Team.ENEMY]:
				_marks.append({kind = element, pos = _random_spot(team), warn = warn, show = 0.6})
		GameEnums.Element.WATER:
			var team := _next_team()
			_marks.append({kind = element, row_y = BoardLayout.FRONT_Y * _team_sign(team), warn = warn, show = 0.9})
		GameEnums.Element.WIND:
			var team := _next_team()
			var row_y := (BoardLayout.FRONT_Y if _rng.randi() % 2 == 0 else BoardLayout.BACK_Y) * _team_sign(team)
			_marks.append({kind = element, row_y = row_y, warn = warn, show = 0.7})
		GameEnums.Element.THUNDER:
			var team := _next_team()
			var targets := _hit_targets(arena.allies_of(team))
			if targets.is_empty():
				return
			var target: BattleUnit = targets[_rng.randi() % targets.size()]
			_marks.append({kind = element, target = target, pos = target.position, warn = warn, show = 0.35, chain = PackedVector2Array()})


## Units a hazard can touch: alive, on the field, not of the act's element.
func _hit_targets(candidates: Array) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for unit: BattleUnit in candidates:
		if unit.alive and not unit.has_meta(&"benched") and not unit.is_diving() and unit.data.element != element:
			out.append(unit)
	return out


# --- Landing ---

func _land(mark: Dictionary) -> void:
	var b := GameData.balance
	match mark.kind:
		GameEnums.Element.FIRE:
			for unit in _hit_targets(arena.units):
				if unit.position.distance_to(mark.pos) <= b.vent_radius:
					_hurt(unit, b.vent_damage_percent)
			arena.spawn_burst(mark.pos, b.vent_radius, FIRE)
		GameEnums.Element.EARTH:
			for unit in _hit_targets(arena.units):
				if unit.position.distance_to(mark.pos) <= b.rockfall_radius:
					_hurt(unit, b.rockfall_damage_percent)
					unit.stun(b.rockfall_stun_seconds)
			arena.spawn_burst(mark.pos, b.rockfall_radius, Color("#b8a888"))
		GameEnums.Element.WATER:
			for unit in _hit_targets(arena.units):
				if absf(unit.position.y - mark.row_y) <= ROW_BAND:
					unit.add_buff(GameEnums.Stat.ATTACK_SPEED, b.tide_attack_speed_percent, b.tide_seconds)
					arena.show_text(unit.position, "Soaked", WATER, 10)
		GameEnums.Element.WIND:
			for unit in _hit_targets(arena.units):
				if absf(unit.position.y - mark.row_y) <= ROW_BAND and unit.row != GameEnums.Row.FRONT:
					unit.add_buff(GameEnums.Stat.RANGE, b.gust_range_percent, b.gust_seconds)
					arena.show_text(unit.position, "Gust", WIND, 10)
		GameEnums.Element.THUNDER:
			var target: BattleUnit = mark.target
			if not is_instance_valid(target) or not target.alive:
				return
			mark.pos = target.position
			var first := _hurt(target, b.lightning_damage_percent)
			var chain := PackedVector2Array([target.position])
			var best: BattleUnit = null
			for unit in _hit_targets(arena.allies_of(target.team)):
				if unit != target and unit.position.distance_to(target.position) <= b.lightning_chain_range:
					if best == null or unit.position.distance_to(target.position) < best.position.distance_to(target.position):
						best = unit
			if best and first > 0.0:
				best.take_damage(first * b.lightning_chain_percent / 100.0, null, BattleUnit.HitKind.EFFECT, 1.0)
				chain.append(best.position)
			mark.chain = chain


func _hurt(unit: BattleUnit, percent: float) -> float:
	return unit.take_damage(unit.max_hp * percent / 100.0, null, BattleUnit.HitKind.EFFECT, 1.0)


# --- Drawing ---

func _draw() -> void:
	var warning := GameData.balance.hazard_warning_seconds
	var b := GameData.balance
	if active and element == GameEnums.Element.THUNDER:
		_draw_pylons()
	for mark in _marks:
		var landed: bool = mark.warn <= 0.0
		var t: float = 1.0 - clampf(mark.warn / warning, 0.0, 1.0)  # 0 -> 1 while warning
		var blink := 0.55 + 0.45 * sin(_time * 14.0)
		match mark.kind:
			GameEnums.Element.FIRE:
				if not landed:
					draw_circle(mark.pos, b.vent_radius * (0.4 + 0.6 * t), Color(FIRE, 0.18 + 0.2 * t))
					draw_arc(mark.pos, b.vent_radius, 0, TAU, 24, Color(FIRE, 0.5 * blink), 2.0)
					_draw_cracks(mark.pos, b.vent_radius * t, Color(FIRE, 0.9))
				else:
					var a: float = mark.show / 0.6
					for i in 10:
						var ang: float = float(i) / 10.0 * TAU + mark.pos.x
						var d: float = (1.0 - a) * b.vent_radius * 1.2
						draw_rect(Rect2(mark.pos + Vector2(cos(ang), sin(ang)) * d - Vector2(0, (1.0 - a) * 20.0), Vector2(4, 4)), Color(FIRE if i % 2 else Color("#ffe48c"), a))
			GameEnums.Element.EARTH:
				var shadow_r: float = b.rockfall_radius * (0.35 + 0.65 * t)
				if not landed:
					draw_circle(mark.pos, shadow_r, Color(EARTH, 0.25 + 0.3 * t))
					draw_arc(mark.pos, b.rockfall_radius, 0, TAU, 24, Color(1, 0.9, 0.7, 0.35 * blink), 2.0)
					# The boulder drops in the last half of the warning.
					if t > 0.5:
						var fall: float = (t - 0.5) * 2.0
						var rock_pos: Vector2 = mark.pos - Vector2(0, (1.0 - fall) * 160.0)
						_draw_rock(rock_pos, 12.0, 1.0)
				else:
					_draw_rock(mark.pos, 12.0, mark.show / 0.6)
			GameEnums.Element.WATER:
				var band: Rect2 = Rect2(BoardLayout.FIELD_RECT.position.x, mark.row_y - ROW_BAND, BoardLayout.FIELD_RECT.size.x, ROW_BAND * 2.0)
				if not landed:
					draw_rect(band, Color(WATER, 0.08 + 0.1 * t * blink))
					draw_rect(band, Color(WATER, 0.5 * blink), false, 2.0)
				else:
					var a: float = mark.show / 0.9
					var x: float = band.position.x + band.size.x * (1.0 - a)
					draw_rect(Rect2(band.position, Vector2(x - band.position.x, band.size.y)), Color(WATER, 0.22 * a))
					for i in 6:
						draw_rect(Rect2(Vector2(x - 6.0, band.position.y + 6.0 + i * 13.0), Vector2(6, 4)), Color(1, 1, 1, 0.8 * a))
			GameEnums.Element.WIND:
				var band: Rect2 = Rect2(BoardLayout.FIELD_RECT.position.x, mark.row_y - ROW_BAND, BoardLayout.FIELD_RECT.size.x, ROW_BAND * 2.0)
				var a: float = (0.3 + 0.5 * t) if not landed else mark.show / 0.7
				if not landed:
					draw_rect(band, Color(WIND, 0.14 * blink), true)
				for i in 7:
					var speed := 260.0 if landed else 120.0
					var x := band.position.x + fmod(_time * speed + i * 97.0, band.size.x)
					var y := band.position.y + 8.0 + fmod(i * 23.0, band.size.y - 16.0)
					draw_rect(Rect2(Vector2(x, y), Vector2(24 if landed else 12, 2)), Color(WIND, minf(a * 1.4, 1.0)))
			GameEnums.Element.THUNDER:
				var target: BattleUnit = mark.target
				var at: Vector2 = mark.pos
				if not landed and is_instance_valid(target):
					at = target.position
					draw_arc(at, 22.0 + 6.0 * (1.0 - t), 0, TAU, 24, Color(THUNDER, 0.7 * blink), 2.0)
					draw_circle(at, 4.0 * t, Color(THUNDER, 0.6))
				elif landed:
					var a: float = mark.show / 0.35
					var top := at + Vector2(0, -240)
					var pts := PackedVector2Array([top])
					for i in range(1, 6):
						pts.append(top.lerp(at, i / 6.0) + Vector2((10.0 if i % 2 else -10.0), 0))
					pts.append(at)
					draw_polyline(pts, Color(THUNDER, a), 4.0)
					draw_polyline(pts, Color(1, 1, 0.9, a), 2.0)
					var chain: PackedVector2Array = mark.chain
					if chain.size() > 1:
						draw_line(chain[0], chain[1], Color(THUNDER, a), 2.0)


func _draw_cracks(center: Vector2, length: float, color: Color) -> void:
	for i in 5:
		var ang := float(i) / 5.0 * TAU + 0.4
		var mid := center + Vector2(cos(ang), sin(ang)) * length * 0.5 + Vector2(4, -3).rotated(ang)
		draw_polyline(PackedVector2Array([center, mid, center + Vector2(cos(ang), sin(ang)) * length]), color, 2.0)


func _draw_rock(at: Vector2, r: float, alpha: float) -> void:
	draw_circle(at, r, Color(0.14, 0.11, 0.09, alpha))
	draw_circle(at, r - 2.0, Color(0.5, 0.44, 0.36, alpha))
	draw_circle(at + Vector2(-3, -3), r * 0.45, Color(0.66, 0.6, 0.5, alpha))


## Two rune pylons at the field edges that glow while a strike charges.
func _draw_pylons() -> void:
	var charging := false
	for mark in _marks:
		if mark.kind == GameEnums.Element.THUNDER and mark.warn > 0.0:
			charging = true
	for x in [BoardLayout.FIELD_RECT.position.x + 14.0, BoardLayout.FIELD_RECT.end.x - 14.0]:
		var base := Vector2(x, 0)
		draw_rect(Rect2(base + Vector2(-7, -34), Vector2(14, 60)), Color(0.08, 0.08, 0.12))
		draw_rect(Rect2(base + Vector2(-5, -32), Vector2(10, 56)), Color(0.3, 0.32, 0.44))
		var glow := Color(THUNDER, 0.95) if charging and fmod(_time * 10.0, 1.0) < 0.6 else Color(0.5, 0.48, 0.3)
		draw_rect(Rect2(base + Vector2(-2, -24), Vector2(4, 4)), glow)
		draw_rect(Rect2(base + Vector2(-2, -12), Vector2(4, 4)), glow)
		draw_rect(Rect2(base + Vector2(-2, 0), Vector2(4, 4)), glow)
