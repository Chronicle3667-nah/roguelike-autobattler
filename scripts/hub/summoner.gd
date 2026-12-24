class_name Summoner
extends Node2D
## The player's summoner on the side-view hub street (GDD Controls): A / D or
## ← / → to walk, hold Shift to run, no jumping. Stands on the ground line
## (y of its position). Placeholder figure until the 32x32 sprite exists.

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


func _draw() -> void:
	if sitting:
		_draw_sitting()
		return
	var bob := absf(sin(_step)) * 3.0
	var leg := sin(_step) * 6.0
	# Legs, robe, hood, staff (faces the walking direction).
	draw_line(Vector2(-6, -16), Vector2(-6 + leg, 0), Color(0.22, 0.17, 0.3), 6.0)
	draw_line(Vector2(6, -16), Vector2(6 - leg, 0), Color(0.22, 0.17, 0.3), 6.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -14 - bob), Vector2(16, -14 - bob), Vector2(9, -46 - bob), Vector2(-9, -46 - bob)]), Color(0.45, 0.3, 0.7))
	draw_circle(Vector2(0, -52 - bob), 11.0, Color(0.95, 0.82, 0.68))
	draw_colored_polygon(PackedVector2Array([Vector2(-13, -50 - bob), Vector2(0, -HEIGHT - 4 - bob), Vector2(13, -50 - bob)]), Color(0.38, 0.24, 0.6))
	draw_circle(Vector2(4 * facing, -52 - bob), 2.0, Color(0.1, 0.1, 0.15))
	draw_line(Vector2(18 * facing, -4), Vector2(18 * facing, -58 - bob), Color(0.5, 0.36, 0.2), 3.0)
	draw_circle(Vector2(18 * facing, -60 - bob), 5.0, Color(0.7, 0.65, 1.0))


## Seated on the bench, back to the viewer, looking out to sea.
func _draw_sitting() -> void:
	var seat := -18.0
	draw_colored_polygon(PackedVector2Array([Vector2(-16, seat), Vector2(16, seat), Vector2(9, seat - 30), Vector2(-9, seat - 30)]), Color(0.45, 0.3, 0.7))
	draw_circle(Vector2(0, seat - 36), 11.0, Color(0.38, 0.24, 0.6))
	draw_colored_polygon(PackedVector2Array([Vector2(-13, seat - 34), Vector2(0, seat - 52), Vector2(13, seat - 34)]), Color(0.38, 0.24, 0.6))
	draw_line(Vector2(20, seat + 14), Vector2(26, seat - 44), Color(0.5, 0.36, 0.2), 3.0)
	draw_circle(Vector2(26, seat - 46), 5.0, Color(0.7, 0.65, 1.0))
