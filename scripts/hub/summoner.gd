class_name Summoner
extends Node2D
## The player's summoner on the side-view hub street (GDD Controls): A / D or
## ← / → to walk, hold Shift to run, no jumping. Stands on the ground line
## (y of its position). Sprite: short blue hooded robe, tome at the waist.

## Hub speeds (Chronicle, 2026-12-18: faster than the first 90 / 180).
const WALK_SPEED := 130.0
const RUN_SPEED := 260.0
## Drawn height (buildings are at least about 4× this).
const HEIGHT := 64.0

var can_move := true
## Walking range in x (the street, or the room the summoner is in).
var min_x := 0.0
var max_x := 1000.0
## 1 facing east, -1 facing west.
var facing := 1.0
## Horizontal speed this frame (for the camera look-ahead).
var speed := 0.0

var _step := 0.0
## Sitting on the dock bench; stands up on the next step.
var sitting := false


func _process(delta: float) -> void:
	var direction := Input.get_axis(&"move_left", &"move_right") if can_move else 0.0
	speed = direction * (RUN_SPEED if Input.is_action_pressed(&"run") else WALK_SPEED)
	if direction != 0.0:
		sitting = false
		facing = signf(direction)
		_step += delta * absf(speed) * 0.12
	else:
		_step = 0.0
	position.x = clampf(position.x + speed * delta, min_x, max_x)
	queue_redraw()


## Sprite strips (tools/make_characters.py): 48 x 48 art px frames shown
## at 2x, feet on the bottom row, facing right.
const ART := "res://Sprites/Characters/"
const SCALE := 2.0
const IDLE_FPS := 8.0
static var _idle: Texture2D
static var _walk: Texture2D
static var _sit: Texture2D
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _idle == null:
		_idle = load(ART + "summoner_idle.png")
		_walk = load(ART + "summoner_walk.png")
		_sit = load(ART + "summoner_sit.png")


func _draw() -> void:
	_time += get_process_delta_time()
	var size := 48.0 * SCALE
	# Soft floor shadow.
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 22.0 if not sitting else 0.0, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO)
	var sheet := _idle
	var frame := int(_time * IDLE_FPS) % 6
	if sitting:
		sheet = _sit
	elif speed != 0.0:
		# The walk strip has 8 frames; _step advances with distance walked.
		sheet = _walk
		frame = int(_step * 8.0 / TAU) % 8
	draw_texture_rect_region(sheet, Rect2(Vector2(-size / 2.0 * facing, -size), Vector2(size * facing, size)), Rect2(48.0 * frame, 0, 48, 48))
