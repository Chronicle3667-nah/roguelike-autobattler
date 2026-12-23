class_name CampfireView
extends Control
## Rest node night camp (Chronicle 2026-12-23): the act's ground at night,
## lit by an animated campfire (flickering pixel flames, glow, rising
## sparks, a stone ring), fireflies in the dark, and the team sitting in a
## ring around the fire, playing their idle animation.

const FLAME := [Color("#c8321e"), Color("#f07828"), Color("#ffc850"), Color("#fff0b4")]
## Hand-drawn campfire (Chronicle 2026-12-23, tools/make_campfire.py).
const BASE := preload("res://Sprites/UI/camp/fire_base.png")
const FLAMES := preload("res://Sprites/UI/camp/flames.png")
const FRAMES := 8
const FPS := 10.0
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
var _smoke: Array[Dictionary] = []
var _smoke_timer := 0.0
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
		_sparks.append({pos = center + Vector2(_rng.randf_range(-14, 14), -30), vel = Vector2(_rng.randf_range(-10, 10), -_rng.randf_range(40, 80)), life = _rng.randf_range(0.8, 1.6)})
	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = 0.35
		_smoke.append({pos = center + Vector2(_rng.randf_range(-6, 6), -70), vel = Vector2(_rng.randf_range(4, 12), -_rng.randf_range(18, 28)), life = 2.6, max = 2.6})
	for puff in _smoke:
		puff.life -= delta
		puff.pos += puff.vel * delta
	_smoke = _smoke.filter(func(s: Dictionary) -> bool: return s.life > 0.0)
	# Firelight flickers on the team.
	var glow := 0.94 + sin(_time * 9.0) * 0.03 + sin(_time * 13.7) * 0.03
	for token in _tokens:
		token.modulate = Color(1.0, 0.88, 0.76) * glow
		token.modulate.a = 1.0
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
	# The campfire: stone ring and logs, the flame loop on top, smoke.
	draw_texture(BASE, (center - BASE.get_size() / 2.0 + Vector2(0, 6)).floor())
	var frame := int(_time * FPS) % FRAMES
	var fw := FLAMES.get_width() / float(FRAMES)
	var fh := float(FLAMES.get_height())
	var scale_y := 1.0 + flicker * 0.04
	var flame_rect := Rect2(center + Vector2(-fw / 2.0, -fh * scale_y + 10.0), Vector2(fw, fh * scale_y))
	draw_texture_rect_region(FLAMES, Rect2(flame_rect.position.round(), flame_rect.size.round()), Rect2(frame * fw, 0, fw, fh))
	# A bright core glow over the flames' base.
	draw_set_transform(center + Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 26.0 + flicker * 3.0, Color(1.0, 0.85, 0.45, 0.18))
	draw_set_transform(Vector2.ZERO)
	for puff in _smoke:
		var life: float = puff.life / puff.max
		var r: float = lerpf(12.0, 4.0, life)
		draw_circle((puff.pos as Vector2).floor(), r, Color(0.55, 0.52, 0.58, 0.22 * life))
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
