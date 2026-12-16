class_name Minimap
extends Control
## Top-right minimap of the hub village: the lake and island, the areas and
## the summoner's position.
## Tapping or clicking it opens the map (travel) menu.

signal tapped

var _areas: Array[HubArea] = []
var _summoner: Node2D
var _bounds := Rect2()


func setup(areas: Array[HubArea], summoner: Node2D, bounds: Rect2) -> void:
	_areas = areas
	_summoner = summoner
	_bounds = bounds
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		tapped.emit()
		accept_event()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _summoner == null:
		return
	var scale_factor := size / _bounds.size
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.2, 0.1, 0.85))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 1.0)
	var lake_center := (VillageMap.LAKE_CENTER - _bounds.position) * scale_factor
	var lake_scale := minf(scale_factor.x, scale_factor.y)
	draw_circle(lake_center, VillageMap.LAKE_RADIUS * lake_scale, VillageMap.WATER)
	draw_circle(lake_center, VillageMap.ISLAND_RADIUS * lake_scale, VillageMap.GRASS)
	for area in _areas:
		var rect := Rect2((area.position - area.size / 2.0 - _bounds.position) * scale_factor, area.size * scale_factor)
		draw_rect(rect, area.color if area.is_unlocked() else area.color.darkened(0.6))
	draw_circle((_summoner.position - _bounds.position) * scale_factor, 3.0, Color(0.85, 0.65, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(4, size.y - 4), "MAP [M]", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))
