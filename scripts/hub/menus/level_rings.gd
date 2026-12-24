class_name LevelRings
extends Control
## A perk's levels as gold rings on a Library book spine (Chronicle
## 2026-12-24): filled for owned levels, hollow for the rest.

const GOLD := Color("#f0cc6e")
const DARK := Color("#1a0e0c")
const RADIUS := 5.0
const GAP := 4.0

var level := 0
var levels := 1


func _ready() -> void:
	custom_minimum_size = Vector2(0, RADIUS * 2.0 + 4.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var step := RADIUS * 2.0 + GAP
	var start := size.x / 2.0 - (levels * step - GAP) / 2.0 + RADIUS
	for i in levels:
		var at := Vector2(start + i * step, size.y / 2.0)
		draw_circle(at, RADIUS + 1.0, DARK)
		if i < level:
			draw_circle(at, RADIUS, GOLD)
			draw_circle(at + Vector2(-1.5, -1.5), 1.5, Color(1, 1, 0.85))
		else:
			draw_arc(at, RADIUS - 1.0, 0.0, TAU, 16, GOLD, 2.0)
