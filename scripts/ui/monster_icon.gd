class_name MonsterIcon
extends Control
## Draws a monster in UI: its sprite, or its coloured placeholder shape.

var monster: MonsterData:
	set(value):
		monster = value
		queue_redraw()


func _draw() -> void:
	if monster == null:
		return
	var side := minf(size.x, size.y)
	var center := size / 2.0
	if monster.sprite:
		var rect := Rect2(center - Vector2(side, side) / 2.0, Vector2(side, side))
		draw_texture_rect(monster.sprite, rect, false)
	else:
		# Placeholder shapes are sized for a 32 px frame.
		MonsterVisual.draw_placeholder(self, monster, center, side / 32.0)
