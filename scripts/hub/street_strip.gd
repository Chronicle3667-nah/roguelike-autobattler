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
## White line drawing on a blueprint (Builder House; Chronicle 2026-12-24):
## each place drawn as its own building outline, ruins faint and dashed.
var blueprint := false
const CHALK := Color("#e8f1ff")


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
	if blueprint:
		_draw_blueprint()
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


func _draw_blueprint() -> void:
	var font := get_theme_default_font()
	var ground := _ground_y()
	# Ground line with measuring ticks.
	draw_line(Vector2(0, ground), Vector2(size.x, ground), CHALK, 2.0)
	var tick := 0.0
	while tick < size.x:
		draw_line(Vector2(tick, ground), Vector2(tick, ground + 4.0), Color(CHALK, 0.6), 1.0)
		tick += 16.0
	var place_index := 0
	for i in layout.blocks.size():
		var block := layout.blocks[i]
		var rect := _block_rect(i)
		rect = Rect2(rect.position.x + 3, rect.position.y + 6, rect.size.x - 6, rect.size.y - 6).abs()
		if not block.is_place():
			# Plain houses: a faint outline with a gable.
			var faint := Color(CHALK, 0.25)
			var house := Rect2(rect.position + Vector2(0, 10), rect.size - Vector2(0, 10))
			draw_rect(house, faint, false, 1.0)
			draw_polyline(PackedVector2Array([house.position, Vector2(house.get_center().x, rect.position.y), Vector2(house.end.x, house.position.y)]), faint, 1.0)
			continue
		var locked := not MetaProgress.has_area(block.area_id)
		var chosen := block.area_id == selected
		var color := Color("#ffd866") if chosen else (Color(CHALK, 0.45) if locked else CHALK)
		_draw_building(block.area_id, rect, color, locked)
		if show_names:
			var label := block.display_name
			var text_size := TextScale.size(12)
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
			var at := Vector2(rect.get_center().x - width / 2.0, size.y - (text_size + 6.0 if place_index % 2 == 0 else 2.0))
			place_index += 1
			draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)


## One place as an outline in its own shape: walls, a roof that fits the
## building, a door, windows and a hanging sign.
func _draw_building(area: StringName, rect: Rect2, color: Color, dashed: bool) -> void:
	var roof := minf(rect.size.y * 0.3, 40.0)
	var body := Rect2(rect.position + Vector2(0, roof), rect.size - Vector2(0, roof))
	var lines: Array[PackedVector2Array] = []
	var top := rect.position.y
	var cx := body.get_center().x
	match area:
		MetaProgress.AREA_GATE:
			# A stone arch.
			var arch := PackedVector2Array()
			for k in 17:
				var a := PI + PI * k / 16.0
				arch.append(Vector2(cx + cos(a) * body.size.x * 0.5, body.position.y + sin(a) * roof))
			lines.append(arch)
			var inner := PackedVector2Array()
			for k in 17:
				var a := PI + PI * k / 16.0
				inner.append(Vector2(cx + cos(a) * body.size.x * 0.28, body.position.y + roof * 0.6 + sin(a) * roof * 0.6))
			inner.insert(0, Vector2(cx - body.size.x * 0.28, body.end.y))
			inner.append(Vector2(cx + body.size.x * 0.28, body.end.y))
			lines.append(inner)
		MetaProgress.AREA_SUMMONER_ALTAR, MetaProgress.AREA_LIBRARY:
			# A dome with a spire.
			var dome := PackedVector2Array()
			for k in 17:
				var a := PI + PI * k / 16.0
				dome.append(Vector2(cx + cos(a) * body.size.x * 0.5, body.position.y + sin(a) * roof * 0.9))
			lines.append(dome)
			lines.append(PackedVector2Array([Vector2(cx, body.position.y - roof * 0.9), Vector2(cx, top - 4)]))
		MetaProgress.AREA_RESEARCH_CENTER:
			# A tower with a pointed cap on the left side.
			var tower := Rect2(body.position.x, top + roof * 0.3, body.size.x * 0.34, body.end.y - top - roof * 0.3)
			lines.append(_box(tower))
			lines.append(PackedVector2Array([tower.position, Vector2(tower.get_center().x, top - 8), Vector2(tower.end.x, tower.position.y)]))
			lines.append(PackedVector2Array([Vector2(tower.end.x, body.position.y), Vector2(body.end.x, body.position.y + roof * 0.4)]))
		MetaProgress.AREA_BLACKSMITH:
			# A low shed roof and a chimney.
			lines.append(PackedVector2Array([Vector2(body.position.x - 4, body.position.y), Vector2(body.end.x + 4, body.position.y - roof * 0.6)]))
			var chimney := Rect2(body.end.x - body.size.x * 0.28, top, body.size.x * 0.14, roof * 0.6)
			lines.append(_box(chimney))
		MetaProgress.AREA_SHOP:
			# A gable roof and a scalloped awning.
			lines.append(PackedVector2Array([body.position, Vector2(cx, top), Vector2(body.end.x, body.position.y)]))
			var awning := PackedVector2Array([Vector2(body.position.x - 4, body.position.y + body.size.y * 0.4)])
			var steps := 6
			for k in steps:
				var x0 := body.position.x - 4 + (body.size.x + 8) * (k + 0.5) / steps
				awning.append(Vector2(x0, body.position.y + body.size.y * 0.4 + 6))
				awning.append(Vector2(body.position.x - 4 + (body.size.x + 8) * (k + 1.0) / steps, body.position.y + body.size.y * 0.4))
			lines.append(awning)
		_:
			# Builder House and others: a gable roof with a crane arm.
			lines.append(PackedVector2Array([body.position, Vector2(cx, top), Vector2(body.end.x, body.position.y)]))
			lines.append(PackedVector2Array([Vector2(body.end.x - 6, body.position.y + 4), Vector2(body.end.x - 6, top - 6), Vector2(body.end.x + 14, top - 6), Vector2(body.end.x + 14, top + 6)]))
	lines.append(_box(body))
	# Door and windows.
	var door := Rect2(cx - 6, body.end.y - 18, 12, 18)
	if area != MetaProgress.AREA_GATE:
		lines.append(_box(door))
		var wy := body.position.y + body.size.y * 0.3
		for wx in [body.position.x + body.size.x * 0.22, body.end.x - body.size.x * 0.22]:
			if body.size.y > 40:
				var win := Rect2(wx - 5, wy, 10, 10)
				lines.append(_box(win))
				lines.append(PackedVector2Array([Vector2(wx, wy), Vector2(wx, wy + 10)]))
	for line in lines:
		if dashed:
			for k in line.size() - 1:
				_dash_line(line[k], line[k + 1], color)
		else:
			draw_polyline(line, color, 1.5)


func _box(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position])


func _dash_line(from: Vector2, to: Vector2, color: Color) -> void:
	var length := from.distance_to(to)
	if length <= 0.0:
		return
	var at := 0.0
	while at < length:
		draw_line(from.lerp(to, at / length), from.lerp(to, minf(at + 4.0, length) / length), color, 1.5)
		at += 7.0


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
