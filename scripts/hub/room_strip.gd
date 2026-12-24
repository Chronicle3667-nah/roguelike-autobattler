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
	# Ink on the parchment minimap (Chronicle 2026-12-24): the room's floor
	# line, an arched door, stations as small inked stands, the red pin.
	var ink := Color("#231814")
	var ground := size.y - 6.0
	draw_line(Vector2(4, ground + 1), Vector2(size.x - 4, ground + 1), ink, 2.0)
	var door := _x(room.door_x)
	draw_rect(Rect2(door - 4, ground - 12, 8, 12), Color("#6e5a3c"))
	draw_circle(Vector2(door, ground - 12), 4.0, Color("#6e5a3c"))
	for station in room.stations:
		var at := _x(station.x)
		var stand := Rect2(at - 5, ground - 16, 10, 16)
		draw_rect(stand, Color("#e0b85a"))
		draw_rect(stand, ink, false, 1.0)
	if player_x >= 0.0:
		var pin := StreetStrip.PIN
		var pin_size := Vector2(pin.get_size()) * 0.5
		var tip := Vector2(_x(player_x), ground + 1)
		draw_texture_rect(pin, Rect2((tip - Vector2(pin_size.x / 2.0, pin_size.y - 1)).round(), pin_size), false)
