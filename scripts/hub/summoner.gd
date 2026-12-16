class_name Summoner
extends CharacterBody2D
## The player's summoner walking around the hub village (WASD).
## Placeholder visual: a simple shape until art exists.

const SPEED := 220.0

## Village bounds the summoner is kept inside.
var bounds := Rect2(0, 0, 1600, 1000)
var can_move := true


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = direction * SPEED if can_move else Vector2.ZERO
	move_and_slide()
	position = position.clamp(bounds.position, bounds.end)


func _draw() -> void:
	draw_circle(Vector2(0, -6), 10, Color(0.65, 0.45, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 16), Vector2(12, 16), Vector2(0, -2)]), Color(0.45, 0.3, 0.7))
