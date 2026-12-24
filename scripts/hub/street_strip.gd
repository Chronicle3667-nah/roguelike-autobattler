class_name StreetStrip
extends Control
## The whole hub street as one strip, west to east, drawn from the same
## StreetLayout as the street itself (GDD Hub: the minimap, the map and the
## Builder House share the list). Locked places are grey and dashed.
## Optional: the summoner's dot, names under places, clickable places.

signal place_clicked(block: StreetBlock)
signal tapped

const LOCKED := Color(0.4, 0.41, 0.46)
const GROUND := Color(0.42, 0.35, 0.27)

var layout: StreetLayout
## Summoner x on the street (< 0 = not shown).
var player_x := -1.0
## Area id drawn with a gold outline.
var selected: StringName = &""
var show_names := false
## Places are clickable (map, Builder House); otherwise any click taps.
var clickable := false
## Ink drawing on parchment (the village minimap; Chronicle 2026-12-24):
## places as small inked houses tinted with their colour, the street as an
## ink line and the summoner as the red map pin.
var ink := false
const INK := Color("#231814")
const PIN := preload("res://Sprites/UI/map/pin.png")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(queue_redraw)


func _scale() -> float:
	return size.x / layout.length()


## Top of the tallest front sits at this height from the bottom (names need
## room under the street when shown).
func _ground_y() -> float:
	return size.y - (TextScale.size(12) * 2.0 + 12.0 if show_names else 6.0)


func _block_rect(index: int) -> Rect2:
	var span: Vector2 = layout.spans()[index]
	var block := layout.blocks[index]
	var tallest := 0.0
	for each in layout.blocks:
		tallest = maxf(tallest, each.size.y)
	var height := block.size.y / tallest * (_ground_y() - 4.0)
	return Rect2(span.x * _scale(), _ground_y() - height, (span.y - span.x) * _scale(), height)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	accept_event()
	if not clickable:
		tapped.emit()
		return
	for i in layout.blocks.size():
		var block := layout.blocks[i]
		if block.is_place() and _block_rect(i).grow(4).has_point(event.position):
			place_clicked.emit(block)
			return


func _draw() -> void:
	if layout == null:
		return
	if ink:
		_draw_ink()
		return
	var font := get_theme_default_font()
	draw_rect(Rect2(0, _ground_y(), size.x, 4), GROUND)
	var place_index := 0
	for i in layout.blocks.size():
		var block := layout.blocks[i]
		var rect := _block_rect(i)
		var locked := block.is_place() and not MetaProgress.has_area(block.area_id)
		var color := LOCKED if locked else block.color
		if not block.is_place():
			color = color.darkened(0.25)
		draw_rect(rect, color)
		if locked:
			_dashed(rect, Color(0.8, 0.8, 0.85))
		if block.area_id != &"" and block.area_id == selected:
			draw_rect(rect.grow(2), Color("#f2c14e"), false, 3.0)
		if show_names and block.is_place():
			var label := block.display_name
			var text_size := TextScale.size(12)
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
			# Two rows of names, so neighbours never overlap.
			var at := Vector2(rect.get_center().x - width / 2.0, size.y - (text_size + 6.0 if place_index % 2 == 0 else 2.0))
			place_index += 1
			draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(0.75, 0.76, 0.8) if locked else Color.WHITE)
	if player_x >= 0.0:
		var at := Vector2(player_x * _scale(), _ground_y() - 5)
		draw_circle(at, 5.0, Color(0.85, 0.65, 1.0))
		draw_arc(at, 5.0, 0, TAU, 16, Color.BLACK, 1.5)


func _draw_ink() -> void:
	var paper := Color("#f0e2bf")
	var ground := _ground_y()
	draw_line(Vector2(0, ground + 1), Vector2(size.x, ground + 1), INK, 2.0)
	for i in layout.blocks.size():
		var block := layout.blocks[i]
		var rect := _block_rect(i)
		rect = Rect2(rect.position.x + 1, rect.position.y + 4, rect.size.x - 2, rect.size.y - 4).abs()
		if not block.is_place():
			# Plain houses: a faint ink outline.
			var faint := Color(INK, 0.35)
			draw_rect(rect, faint, false, 1.0)
			continue
		var locked := not MetaProgress.has_area(block.area_id)
		var roof := 5.0
		var body := Rect2(rect.position + Vector2(0, roof), rect.size - Vector2(0, roof))
		if locked:
			_dashed(body, Color(INK, 0.6))
		else:
			draw_rect(body, paper.lerp(block.color, 0.55))
			draw_rect(body, INK, false, 1.0)
			# A tiny door.
			var door := Rect2(body.get_center().x - 1.5, body.end.y - 5, 3, 5)
			draw_rect(door, INK)
		var peak := PackedVector2Array([body.position, Vector2(body.get_center().x, rect.position.y), Vector2(body.end.x, body.position.y)])
		if not locked:
			draw_colored_polygon(peak, block.color.darkened(0.35))
		draw_polyline(peak, Color(INK, 0.6) if locked else INK, 1.0)
		if block.area_id != &"" and block.area_id == selected:
			draw_rect(rect.grow(2), Color("#b4302a"), false, 2.0)
	if player_x >= 0.0:
		var pin_size := Vector2(PIN.get_size()) * 0.5
		var tip := Vector2(player_x * _scale(), ground + 1)
		draw_texture_rect(PIN, Rect2((tip - Vector2(pin_size.x / 2.0, pin_size.y - 1)).round(), pin_size), false)


func _dashed(rect: Rect2, color: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var length := from.distance_to(to)
		var at := 0.0
		while at < length:
			draw_line(from.lerp(to, at / length), from.lerp(to, minf(at + 4.0, length) / length), color, 1.0)
			at += 7.0
