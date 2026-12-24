class_name DockSea
extends Node2D
## The open sea around the dock at the street's east end (Chronicle
## 2026-12-24). It sits behind the street and in front of the trees, and
## moves with the tree layer (the hub places it each frame), so the meadow,
## fence and trees end cleanly on a small grassy shore in a gap between two
## trees. x 0 is the water's edge. The water takes the colour of the far
## lake for the time of day, so above the meadow it joins the lake without
## a seam.

const DEPTH := 420.0
## Just under the far lake's horizon (world y -330).
const TOP := -328.0
const GRASS := Color8(92, 138, 72)
const GRASS_TOP := Color8(112, 156, 84)
const SAND := Color8(214, 190, 140)
const WOOD := Color8(150, 104, 62)
const INK := Color8(40, 26, 22)
## Where the shore sits in the tree layer's 1280 tile: a gap between trees.
const GAP_IN_TILE := 1196.0

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var mood := VillageMood.current()
	var sea: Color = VillageMood.SEA[mood]
	var glint: Color = VillageMood.GLINT[mood]
	var tint: Color = VillageMood.TINT[mood]
	draw_rect(Rect2(0, TOP, 5000, DEPTH - TOP), sea)
	draw_rect(Rect2(-200, 14, 200, DEPTH - 14), sea)
	# Sparkles drifting on the water, on the 2 px grid.
	for i in 110:
		var x := fposmod(i * 197.0 + _time * (6.0 + i % 5), 1800.0)
		var y := TOP + 10.0 + fposmod(i * 83.0, DEPTH - TOP - 20.0)
		if sin(_time * 1.5 + i) > 0.2:
			draw_rect(Rect2(snappedf(x, 2.0), snappedf(y, 2.0), 2.0 * (2 + i % 3), 2), glint if i % 3 == 0 else sea.lightened(0.15))
	# The meadow slopes down to a strip of sand at the water.
	# (Only the slope: left of it the tree layer's own meadow shows, and under
	# the street line it is water below the pier.)
	var land := PackedVector2Array([Vector2(-10, 14), Vector2(-10, -96), Vector2(30, -74), Vector2(70, -44), Vector2(110, -16), Vector2(150, 2), Vector2(150, 14)])
	draw_colored_polygon(land, GRASS * tint)
	var sand := PackedVector2Array([Vector2(-6, -96), Vector2(30, -74), Vector2(70, -44), Vector2(110, -16), Vector2(150, 2), Vector2(150, 14), Vector2(104, -6), Vector2(62, -34), Vector2(22, -62), Vector2(-10, -84)])
	draw_colored_polygon(sand, SAND * tint)
	draw_polyline(land.slice(1, 6), INK, 2.0)
	# The fence ends on a last post.
	draw_rect(Rect2(-18, -82, 8, 44), WOOD * tint)
	draw_rect(Rect2(-18, -82, 8, 44), INK, false, 2.0)
	# A few reeds and a rock at the waterline.
	for reed in [Vector2(86, -30), Vector2(94, -28), Vector2(126, -8)]:
		draw_line(reed, reed + Vector2(2, -18), Color8(70, 110, 60) * tint, 2.0)
	draw_rect(Rect2(40, -60, 20, 12), Color8(130, 120, 110) * tint)
	draw_rect(Rect2(40, -60, 20, 12), INK, false, 2.0)
