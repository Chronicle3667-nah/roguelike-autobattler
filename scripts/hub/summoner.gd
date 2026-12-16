class_name Summoner
extends CharacterBody2D
## The player's summoner walking around the hub village (WASD or the
## on-screen joystick). Placeholder visual: a simple shape until art exists.

const SPEED := 220.0

var can_move := true
## point -> bool: where the summoner may stand (VillageMap.is_walkable).
var walkable: Callable = func(_point: Vector2) -> bool: return true


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = direction * SPEED if can_move else Vector2.ZERO
	var previous := position
	move_and_slide()
	if not walkable.call(position):
		# Slide along the shore: keep whichever axis still lands on land.
		var x_only := Vector2(position.x, previous.y)
		var y_only := Vector2(previous.x, position.y)
		if walkable.call(x_only):
			position = x_only
		elif walkable.call(y_only):
			position = y_only
		else:
			position = previous


func _draw() -> void:
	draw_circle(Vector2(0, -6), 10, Color(0.65, 0.45, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 16), Vector2(12, 16), Vector2(0, -2)]), Color(0.45, 0.3, 0.7))
