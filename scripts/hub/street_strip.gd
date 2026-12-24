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
	add_to_group(&"ink_strips")
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(queue_redraw)


func _scale() -> float:
	return size.x / layout.length()


## Top of the tallest front sits at this height from the bottom (names need
## room under the street when shown).
func _ground_y() -> float:
	# Names in two alternating rows, plus a "Ruins" line under a name.
	return size.y - (TextScale.size(12) * 3.0 + 14.0 if show_names else 6.0)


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


## Ink drawing on parchment: every building as a mini ink drawing of itself
## (InkPictures), ruins faded, the street as an ink line, the summoner as the
## red map pin and, on the map, the names in ink with "Ruins" under locked
## places.
func _draw_ink() -> void:
	var ground := _ground_y()
	var font := get_theme_default_font()
	var text_size := TextScale.size(12)
	draw_line(Vector2(0, ground + 1), Vector2(size.x, ground + 1), INK, 2.0)
	var place_index := 0
	for i in layout.blocks.size():
		var block := layout.blocks[i]
		var rect := _block_rect(i)
		var locked := block.is_place() and not MetaProgress.has_area(block.area_id)
		var picture := InkPictures.texture(block)
		if picture:
			var picture_size := Vector2(picture.get_size())
			# A little wider than its span (signs stick out), never above the top.
			var fit := minf(rect.size.x * 1.15 / picture_size.x, (ground - 2.0) / picture_size.y)
			var drawn := picture_size * fit
			var at := Vector2(rect.get_center().x - drawn.x / 2.0, ground - drawn.y)
			var tint := Color(1, 1, 1, 0.5 if locked else (1.0 if block.is_place() else 0.75))
			draw_texture_rect(picture, Rect2(at.round(), drawn.round()), false, tint)
		if block.area_id != &"" and block.area_id == selected:
			draw_rect(rect.grow(2), Color("#b4302a"), false, 2.0)
		if show_names and block.is_place():
			var label := block.display_name
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
			var row := place_index % 2
			place_index += 1
			var y := ground + 6.0 + text_size * (row + 1)
			draw_string(font, Vector2(rect.get_center().x - width / 2.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(INK, 0.6) if locked else INK)
			if locked:
				var ruins := "Ruins"
				var ruins_width := font.get_string_size(ruins, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size - 2).x
				draw_string(font, Vector2(rect.get_center().x - ruins_width / 2.0, y + text_size), ruins, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size - 2, Color("#8a2a22"))
	_draw_ink_dock(ground)
	if player_x >= 0.0:
		var pin_size := Vector2(PIN.get_size()) * (1.0 if show_names else 0.5)
		var tip := Vector2(player_x * _scale(), ground + 1)
		draw_texture_rect(PIN, Rect2((tip - Vector2(pin_size.x / 2.0, pin_size.y - 1)).round(), pin_size), false)


## The sea dock at the street's end: a pier on posts, a bench, waves.
func _draw_ink_dock(ground: float) -> void:
	var from := layout.dock_start() * _scale()
	var to := size.x
	var faint := Color(INK, 0.55)
	# erase the street line over the water with paper, then the pier deck
	draw_rect(Rect2(from + 2, ground - 1, to - from, 4), Color("#f0e2bf"))
	draw_line(Vector2(from + 4, ground - 2), Vector2(to - 2, ground - 2), INK, 2.0)
	var post := from + 10.0
	while post < to - 2:
		draw_line(Vector2(post, ground - 2), Vector2(post, ground + 4), INK, 1.0)
		post += maxf(6.0, (to - from) / 6.0)
	var bench := (layout.dock_start() + HubStreet.BENCH_X) * _scale()
	draw_line(Vector2(bench - 4, ground - 5), Vector2(bench + 4, ground - 5), INK, 1.0)
	# little waves
	var wave := from + 6.0
	while wave < to - 4:
		draw_arc(Vector2(wave, ground + 3), 2.0, PI, TAU, 4, faint, 1.0)
		wave += 8.0
	if show_names:
		var font := get_theme_default_font()
		var text_size := TextScale.size(12)
		var label := "Sea dock"
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		draw_string(font, Vector2((from + to) / 2.0 - width / 2.0, ground + 6.0 + text_size), label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, INK)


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
