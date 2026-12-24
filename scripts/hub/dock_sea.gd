class_name DockSea
extends Node2D
## The open sea around the dock at the street's east end (Chronicle
## 2026-12-24), behind the street and in front of the trees: water in the
## colour of the far lake for the time of day, a rocky shore where the
## meadow ends, and sparkles that drift.

const DEPTH := 420.0
## Just under the far lake's horizon (world y -330).
const TOP := -328.0
const GRASS := Color8(92, 138, 72)
const GRASS_TOP := Color8(112, 156, 84)
const ROCK := Color8(110, 100, 92)
const INK := Color8(40, 26, 22)

var start_x := 0.0
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var mood := VillageMood.current()
	var sea: Color = VillageMood.SEA[mood]
	var glint: Color = VillageMood.GLINT[mood]
	var tint: Color = VillageMood.TINT[mood]
	var x0 := start_x + 16.0
	draw_rect(Rect2(x0, TOP, 4000, DEPTH - TOP), sea)
	# Sparkles drifting on the water, on the 2 px grid.
	for i in 90:
		var x := x0 + fposmod(i * 197.0 + _time * (6.0 + i % 5), 1400.0)
		var y := TOP + 10.0 + fposmod(i * 83.0, DEPTH - TOP - 20.0)
		var on := sin(_time * 1.5 + i) > 0.2
		if on:
			draw_rect(Rect2(snappedf(x, 2.0), snappedf(y, 2.0), 2.0 * (2 + i % 3), 2), glint if i % 3 == 0 else sea.lightened(0.15))
	# A grassy headland where the meadow ends (it hides where the trees stop),
	# its rocky face sloping down into the water.
	var land := PackedVector2Array([Vector2(x0 - 120, DEPTH), Vector2(x0 - 120, -190), Vector2(x0 - 60, -238), Vector2(x0 + 24, -236), Vector2(x0 + 66, -176), Vector2(x0 + 104, -96), Vector2(x0 + 150, 0), Vector2(x0 + 150, DEPTH)])
	draw_colored_polygon(land, ROCK * tint)
	var grass := PackedVector2Array([Vector2(x0 - 120, -186), Vector2(x0 - 60, -238), Vector2(x0 + 24, -236), Vector2(x0 + 50, -200), Vector2(x0 - 10, -206), Vector2(x0 - 120, -150)])
	draw_colored_polygon(grass, GRASS * tint)
	draw_line(Vector2(x0 - 60, -236), Vector2(x0 + 24, -234), GRASS_TOP * tint, 2.0)
	draw_polyline(land.slice(1, 7), INK, 2.0)
	for rock in [Vector2(x0 + 30, -160), Vector2(x0 + 0, -120), Vector2(x0 + 62, -110), Vector2(x0 + 84, -56), Vector2(x0 + 40, -40)]:
		draw_rect(Rect2(rock, Vector2(24, 14)), ROCK.lightened(0.18) * tint)
		draw_rect(Rect2(rock, Vector2(24, 14)), INK, false, 2.0)
