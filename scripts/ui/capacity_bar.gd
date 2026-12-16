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
	custom_minimum_size.y = 18.0


func set_values(used_amount: int, total: int) -> void:
	used = used_amount
	capacity = maxi(total, 1)
	queue_redraw()


func _draw() -> void:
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
