class_name BackdropLayer
extends Node2D
## One parallax layer behind (or in front of) the hub street (GDD Hub page,
## camera and layers). Draws one tile of `TILE` width; its Parallax2D parent
## repeats it. Placeholder shapes until art exists.

enum Kind { FAR, MID, FOREGROUND }

const TILE := 1280.0

@export var kind: Kind = Kind.FAR


func _draw() -> void:
	match kind:
		Kind.FAR:
			_draw_far()
		Kind.MID:
			_draw_mid()
		Kind.FOREGROUND:
			_draw_foreground()


## Far: hills, the lake with the lighthouse and the fishing hut.
func _draw_far() -> void:
	draw_rect(Rect2(0, -1000, TILE, 640), Color(0.45, 0.62, 0.78))
	draw_rect(Rect2(0, -360, TILE, 210), Color(0.62, 0.74, 0.8))
	var hills := PackedVector2Array([Vector2(0, -260)])
	for i in 9:
		hills.append(Vector2(TILE * i / 8.0, -300 - (120 if i % 2 == 1 else 40)))
	hills.append(Vector2(TILE, -260))
	hills.append(Vector2(TILE, -150))
	hills.append(Vector2(0, -150))
	draw_colored_polygon(hills, Color(0.5, 0.62, 0.55))
	draw_rect(Rect2(0, -230, TILE, 90), Color(0.33, 0.52, 0.7))
	# Lighthouse and fishing hut on the far shore.
	draw_rect(Rect2(880, -360, 26, 130), Color(0.92, 0.89, 0.82))
	draw_rect(Rect2(876, -372, 34, 14), Color(0.75, 0.25, 0.22))
	draw_circle(Vector2(893, -378), 7.0, Color(1, 0.9, 0.5))
	draw_rect(Rect2(260, -262, 70, 40), Color(0.45, 0.33, 0.22))
	draw_colored_polygon(PackedVector2Array([Vector2(252, -262), Vector2(295, -292), Vector2(338, -262)]), Color(0.35, 0.25, 0.18))
	draw_rect(Rect2(330, -236, 60, 6), Color(0.45, 0.33, 0.22))


## Mid: trees and fences.
func _draw_mid() -> void:
	for i in 7:
		var x := 90.0 + i * 180.0 + (i % 3) * 25.0
		draw_rect(Rect2(x - 7, -130, 14, 80), Color(0.33, 0.24, 0.16))
		draw_circle(Vector2(x, -150), 46.0 + (i % 2) * 12.0, Color(0.27, 0.45, 0.3))
	for i in 32:
		draw_rect(Rect2(i * 40.0, -78, 6, 40), Color(0.5, 0.38, 0.24))
	draw_rect(Rect2(0, -70, TILE, 5), Color(0.5, 0.38, 0.24))
	draw_rect(Rect2(0, -52, TILE, 5), Color(0.5, 0.38, 0.24))
	draw_rect(Rect2(0, -40, TILE, 40), Color(0.3, 0.42, 0.26))


## Foreground props: lamps and crates in front of the street.
func _draw_foreground() -> void:
	for x in [150.0, 820.0]:
		draw_rect(Rect2(x - 4, -130, 8, 230), Color(0.15, 0.13, 0.12))
		draw_rect(Rect2(x - 14, -150, 28, 26), Color(0.2, 0.17, 0.15))
		draw_rect(Rect2(x - 9, -146, 18, 18), Color(1, 0.82, 0.45))
	for x in [470.0, 1100.0]:
		draw_rect(Rect2(x, 40, 54, 48), Color(0.52, 0.38, 0.22))
		draw_rect(Rect2(x, 40, 54, 48), Color(0, 0, 0, 0.45), false, 3.0)
		draw_line(Vector2(x, 40), Vector2(x + 54, 88), Color(0, 0, 0, 0.35), 3.0)
