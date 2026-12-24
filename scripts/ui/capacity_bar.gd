class_name CapacityBar
extends Control
## GDD capacity slot bar (Research Center and Blacksmith): one cell per point
## of capacity, filled as picks are chosen. A hovered pick shows as a ghost:
## green when it fits, red (spilling past the bar) when it won't.

const CELL_GAP := 3.0
const FILLED := Color("#7c6cff")
const EMPTY := Color("#30364b")
const GHOST_FITS := Color(0.43, 0.86, 0.55, 0.75)
const GHOST_TOO_BIG := Color(0.9, 0.3, 0.25, 0.8)

var used := 0
var capacity := 1
var ghost := 0:
	set(value):
		ghost = value
		queue_redraw()


func _ready() -> void:
	# Keep a taller size set before it enters the tree (bookmarks, iron bar).
	custom_minimum_size.y = maxf(custom_minimum_size.y, 18.0)


func set_values(used_amount: int, total: int) -> void:
	used = used_amount
	capacity = maxi(total, 1)
	queue_redraw()


## A heated iron bar (Blacksmith forge; Chronicle 2026-12-24): one rod
## that glows hotter along its length as capacity is used.
var heated := false
## Ribbon bookmarks, one per capacity point (Research Center study;
## Chronicle 2026-12-24).
var bookmarks := false
## Loaded up front: a texture first loaded inside _draw() can show blank
## until the next redraw on the Compatibility renderer.
const BOOKMARKS := {
	"empty": preload("res://Sprites/UI/study/bookmark_empty.png"),
	"full": preload("res://Sprites/UI/study/bookmark_full.png"),
	"ghost": preload("res://Sprites/UI/study/bookmark_ghost.png"),
	"over": preload("res://Sprites/UI/study/bookmark_over.png"),
}


func _draw() -> void:
	if heated:
		_draw_heated()
		return
	if bookmarks:
		_draw_bookmarks()
		return
	var cells := maxi(capacity, used + ghost)
	var cell_width := minf(28.0, (size.x - CELL_GAP * (cells - 1)) / cells)
	var fits := used + ghost <= capacity
	for i in cells:
		var rect := Rect2(i * (cell_width + CELL_GAP), 0, cell_width, size.y)
		var color := EMPTY
		if i < used:
			color = FILLED
		elif i < used + ghost:
			color = GHOST_FITS if fits else GHOST_TOO_BIG
		if i >= capacity:
			draw_rect(rect, color)
			draw_rect(rect, GHOST_TOO_BIG, false, 1.5)
		else:
			draw_rect(rect, color)


func _draw_heated() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color("#16100f"))
	var inner := rect.grow(-3.0)
	draw_rect(inner, Color("#3e3e46"))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2.0)), Color("#58585f"))
	var step := inner.size.x / capacity
	var hot := inner.size.x * minf(float(used) / capacity, 1.0)
	# Hot part: dull red at the cold end of the glow up to yellow-white.
	var parts := 24
	for i in parts:
		var x0 := hot * i / parts
		var t := float(i + 1) / parts
		var color := Color("#8c2a14").lerp(Color("#ff8a2a"), t).lerp(Color("#ffe08a"), maxf(0.0, t - 0.7) / 0.3)
		draw_rect(Rect2(inner.position.x + x0, inner.position.y, hot / parts + 0.5, inner.size.y), color)
	if used > 0:
		draw_rect(Rect2(inner.position.x, inner.position.y - 3.0, hot, 3.0), Color(1.0, 0.55, 0.15, 0.35))
	if ghost > 0:
		var fits := used + ghost <= capacity
		var end := minf(inner.size.x, step * (used + ghost))
		var ghost_rect := Rect2(inner.position.x + hot, inner.position.y, maxf(end - hot, 0.0), inner.size.y)
		draw_rect(ghost_rect, Color(1.0, 0.7, 0.3, 0.45) if fits else Color(0.9, 0.2, 0.15, 0.6))
		if not fits:
			draw_rect(rect, GHOST_TOO_BIG, false, 2.0)
	# Notches between capacity points.
	for i in range(1, capacity):
		var x := inner.position.x + step * i
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color("#16100f"), 2.0)


func _draw_bookmarks() -> void:
	var cells := maxi(capacity, used + ghost)
	var fits := used + ghost <= capacity
	var step := minf(BOOKMARKS.empty.get_width() + 6.0, size.x / cells)
	for i in cells:
		var state := "empty"
		if i < used:
			state = "full"
		elif i < used + ghost:
			state = "ghost" if fits else "over"
		draw_texture(BOOKMARKS[state], Vector2(i * step, 0))
