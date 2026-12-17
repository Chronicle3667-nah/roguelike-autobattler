class_name Villager
extends Node2D
## A villager walking back and forth near an NPC house (GDD: decoration for
## now). Placeholder shape until art exists.

const SPEED := 40.0
const RANGE := 220.0

var home_x := 0.0
var _direction := 1.0


func _ready() -> void:
	position.x = home_x
	_direction = 1.0 if randf() < 0.5 else -1.0


func _process(delta: float) -> void:
	position.x += _direction * SPEED * delta
	if absf(position.x - home_x) > RANGE:
		_direction = -signf(position.x - home_x)
	queue_redraw()


func _draw() -> void:
	var bob := absf(sin(position.x * 0.08)) * 2.0
	draw_rect(Rect2(-9, -40 - bob, 18, 28), Color(0.55, 0.42, 0.3))
	draw_circle(Vector2(0, -48 - bob), 8.0, Color(0.92, 0.78, 0.62))
	draw_rect(Rect2(-8, -12, 6, 12), Color(0.25, 0.2, 0.18))
	draw_rect(Rect2(2, -12, 6, 12), Color(0.25, 0.2, 0.18))
