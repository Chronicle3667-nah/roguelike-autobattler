class_name CampfireView
extends Control
## Rest node night camp (Chronicle 2026-12-23): the act's ground at night,
## lit by an animated campfire (flickering pixel flames, glow, rising
## sparks, a stone ring), fireflies in the dark, and the team sitting in a
## ring around the fire, playing their idle animation.

const FLAME := [Color("#c8321e"), Color("#f07828"), Color("#ffc850"), Color("#fff0b4")]
const NIGHT := Color(0.04, 0.05, 0.14, 0.62)
const STONE := Color("#5a5560")
const STONE_HI := Color("#8a8494")
const LOG := Color("#5a3418")
const LOG_HI := Color("#8a5a30")

var team: Array[MonsterInstance] = []:
	set(value):
		team = value
		_place_team()

var _time := 0.0
var _ground: Texture2D
var _sparks: Array[Dictionary] = []
var _flies: Array[Dictionary] = []
var _spark_timer := 0.0
var _rng := RandomNumberGenerator.new()
var _tokens: Array[MonsterToken] = []


func _ready() -> void:
	clip_contents = true
	_rng.randomize()
	var element: GameEnums.Element = RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE
	_ground = load("res://Sprites/UI/fields/%s_ground.png" % ActBanner.NAMES[element])
	for i in 14:
		_flies.append({pos = Vector2(_rng.randf(), _rng.randf()), seed = _rng.randf() * TAU})
	resized.connect(_place_team)
	_place_team()


func _fire_center() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.56)


## The team sits on an ellipse around the fire, back row first.
func _place_team() -> void:
	if not is_node_ready():
		return
	for token in _tokens:
		token.queue_free()
	_tokens.clear()
	var count := team.size()
	if count == 0 or size.x <= 0.0:
		return
	var center := _fire_center()
	var rx := minf(size.x * 0.32, 250.0)
	var ry := minf(size.y * 0.34, 120.0)
	for i in count:
		var angle := -PI / 2.0 + TAU * (i + 0.5) / count
		var token := MonsterToken.new()
		add_child(token)
		token.setup(team[i])
		token.refresh()
		token.position = center + Vector2(cos(angle) * rx, sin(angle) * ry)
		# Warm firelight on the side facing the fire.
		token.modulate = Color(1.0, 0.88, 0.76)
		token.z_index = 1 if sin(angle) > 0.0 else 0
		_tokens.append(token)


func _process(delta: float) -> void:
	_time += delta
	_spark_timer -= delta
	var center := _fire_center()
	while _spark_timer <= 0.0:
		_spark_timer += 0.09
		_sparks.append({pos = center + Vector2(_rng.randf_range(-10, 10), -18), vel = Vector2(_rng.randf_range(-10, 10), -_rng.randf_range(40, 80)), life = _rng.randf_range(0.8, 1.6)})
	for spark in _sparks:
		spark.life -= delta
		spark.pos += spark.vel * delta
		spark.pos.x += sin(_time * 4.0 + spark.vel.x) * 12.0 * delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.life > 0.0)
	queue_redraw()


func _draw() -> void:
	var center := _fire_center()
	# The act's ground with the fire at its middle, then the night.
	if _ground:
		draw_texture_rect(_ground, Rect2(center - Vector2(900, 800), Vector2(1800, 1700)), false)
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	# Firelight: warm rings that breathe.
	var flicker := sin(_time * 9.0) * 0.5 + sin(_time * 13.7) * 0.5
	for i in 6:
		var r := 300.0 - i * 45.0 + flicker * 6.0
		draw_set_transform(center, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.6, 0.25, 0.045 + i * 0.012))
	draw_set_transform(Vector2.ZERO)
	# Fireflies in the dark.
	for fly in _flies:
		var p := Vector2(fly.pos.x * size.x, fly.pos.y * size.y)
		p += Vector2(sin(_time * 0.7 + fly.seed) * 18.0, cos(_time * 0.9 + fly.seed) * 10.0)
		if p.distance_to(center) < 220.0:
			continue
		var a := clampf(sin(_time * 2.0 + fly.seed * 3.0), 0.0, 1.0)
		draw_rect(Rect2(p.floor(), Vector2(2, 2)), Color(0.85, 1.0, 0.5, a))
	# Stone ring and logs.
	for i in 9:
		var ang := TAU * i / 9.0
		var p := center + Vector2(cos(ang) * 34.0, sin(ang) * 16.0 + 6.0)
		draw_rect(Rect2((p - Vector2(6, 4)).floor(), Vector2(12, 8)), STONE)
		draw_rect(Rect2((p - Vector2(6, 4)).floor(), Vector2(12, 2)), STONE_HI)
	draw_line(center + Vector2(-26, 10), center + Vector2(24, 0), LOG, 8.0)
	draw_line(center + Vector2(-26, -2), center + Vector2(24, 10), LOG_HI, 8.0)
	# Flames: stacked pixel tongues that flicker.
	for layer in FLAME.size():
		var h := 64.0 - layer * 14.0
		var w := 26.0 - layer * 6.0
		var pts := PackedVector2Array()
		var steps := 6
		for s in steps + 1:
			var t := float(s) / steps
			var x := -w + 2.0 * w * t
			var tongue := (1.0 - absf(t - 0.5) * 2.0)
			var y := -h * tongue * (0.75 + 0.25 * sin(_time * (8.0 + layer) + s * 1.7))
			pts.append(center + Vector2(x, y + 4.0).floor())
		pts.append(center + Vector2(w, 6.0))
		pts.append(center + Vector2(-w, 6.0))
		draw_colored_polygon(pts, FLAME[layer])
	# Sparks.
	for spark in _sparks:
		var c: Color = FLAME[2] if spark.life > 0.6 else FLAME[1]
		c.a = clampf(spark.life, 0.0, 1.0)
		draw_rect(Rect2((spark.pos as Vector2).floor(), Vector2(2, 2)), c)
	# Dark edges fading into the night, then an ink frame.
	for i in 6:
		var inset := i * 8.0
		draw_rect(Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0), Color(0.02, 0.02, 0.06, 0.16), false, 8.0)
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), Color("#3b281c"), false, 3.0)
	draw_rect(Rect2(Vector2.ONE * 4.0, size - Vector2.ONE * 8.0), Color(0.83, 0.66, 0.27, 0.5), false, 1.0)
