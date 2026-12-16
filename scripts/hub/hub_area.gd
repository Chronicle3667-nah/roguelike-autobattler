class_name HubArea
extends Area2D
## A building in the hub village. The summoner walks into it and presses
## the interact key to open its menu. Drawn as a placeholder building.

## Room for the name above the building (wider than small buildings).
const LABEL_WIDTH := 260.0

@export var area_id: StringName
@export var display_name: String = ""
@export var size := Vector2(180, 120)
@export var color := Color(0.4, 0.35, 0.3)


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = size + Vector2(40, 40)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	MetaProgress.changed.connect(queue_redraw)


func is_unlocked() -> bool:
	return MetaProgress.has_area(area_id)


func _draw() -> void:
	var rect := Rect2(-size / 2.0, size)
	var unlocked := is_unlocked()
	draw_rect(rect, color if unlocked else color.darkened(0.6))
	draw_rect(rect, Color(0, 0, 0, 0.6), false, 3.0)
	var font := ThemeDB.fallback_font
	var label := display_name if unlocked else "%s (locked)" % display_name
	draw_string(font, Vector2(-LABEL_WIDTH / 2.0, -size.y / 2.0 - 8), label, HORIZONTAL_ALIGNMENT_CENTER, LABEL_WIDTH, 16, Color.WHITE)
