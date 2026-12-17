class_name CampfireView
extends Control
## Placeholder campfire scene for the Rest node: a flickering fire with the
## team sitting around it (shapes until art exists).

const FIRE_COLORS: Array[Color] = [Color("#e5533d"), Color("#f08c2e"), Color("#f2c14e")]
const ICON_SCALE := 1.8

var team: Array[MonsterInstance] = []
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x / 2.0, size.y * 0.55)
	# Glow and ground.
	for i in 4:
		draw_circle(center, 150.0 - i * 30.0, Color(0.95, 0.55, 0.2, 0.05 + i * 0.03))
	draw_set_transform(center, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 110.0, Color(0.2, 0.15, 0.1, 0.8))
	draw_set_transform(Vector2.ZERO)
	# Logs.
	draw_line(center + Vector2(-34, 14), center + Vector2(34, 0), Color("#6b4423"), 9.0)
	draw_line(center + Vector2(-34, 0), center + Vector2(34, 14), Color("#5a381c"), 9.0)
	# Flames: three flickering triangles.
	for i in FIRE_COLORS.size():
		var height := 70.0 - i * 18.0 + sin(_time * 7.0 + i) * 6.0
		var width := 30.0 - i * 7.0
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(-width, 4), center + Vector2(sin(_time * 5.0 + i) * 4.0, -height), center + Vector2(width, 4)]), FIRE_COLORS[i])
	# The team on a half circle behind and beside the fire.
	var count := team.size()
	for i in count:
		var angle := PI + PI * (i + 0.5) / count
		var spot := center + Vector2(cos(angle) * 200.0, sin(angle) * 130.0)
		var data := team[i].data
		if data.sprite:
			draw_texture_rect(data.sprite, MonsterVisual.centered_rect(data.sprite, Rect2(spot - Vector2(24, 24), Vector2(48, 48))), false)
		else:
			MonsterVisual.draw_placeholder(self, data, spot, ICON_SCALE)
