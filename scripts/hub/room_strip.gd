class_name RoomStrip
extends Control
## Indoor minimap (GDD Hub, "Every room"): the room as one strip, west to
## east, with a marker per station, the door and the summoner's dot.
## Clicking a station moves the summoner there (the hub fades to it).
## Hovering a marker shows the station's name.

signal station_clicked(station: Dictionary)

const FLOOR := Color(0.42, 0.35, 0.27)
const MARK := Color(0.95, 0.8, 0.4)

var room: HubRoom
## Summoner x in room space (< 0 = not shown).
var player_x := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(queue_redraw)


func _x(room_x: float) -> float:
	return 6.0 + room_x / room.width * (size.x - 12.0)


func _station_at(pos: Vector2) -> Dictionary:
	var best := {}
	var best_distance := 14.0
	for station in room.stations:
		var distance := absf(_x(station.x) - pos.x)
		if distance < best_distance:
			best_distance = distance
			best = station
	return best


func _gui_input(event: InputEvent) -> void:
	if room == null:
		return
	if event is InputEventMouseMotion:
		var station := _station_at(event.position)
		tooltip_text = station.label if not station.is_empty() else "Click a station to go there"
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		var station := _station_at(event.position)
		if not station.is_empty():
			station_clicked.emit(station)


func _draw() -> void:
	if room == null:
		return
	var ground := size.y - 6.0
	draw_rect(Rect2(4, 4, size.x - 8, ground - 4), Color(0.18, 0.15, 0.2))
	draw_rect(Rect2(4, ground, size.x - 8, 4), FLOOR)
	# Door.
	var door := _x(room.door_x)
	draw_rect(Rect2(door - 4, ground - 14, 8, 14), Color(0.08, 0.06, 0.04))
	for station in room.stations:
		var at := _x(station.x)
		draw_rect(Rect2(at - 5, ground - 18, 10, 18), MARK)
		draw_rect(Rect2(at - 5, ground - 18, 10, 18), Color(0, 0, 0, 0.6), false, 1.0)
	if player_x >= 0.0:
		var at := Vector2(_x(player_x), ground - 5)
		draw_circle(at, 5.0, Color(0.85, 0.65, 1.0))
		draw_arc(at, 5.0, 0, TAU, 16, Color.BLACK, 1.5)
