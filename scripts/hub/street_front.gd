class_name StreetFront
extends Node2D
## One building front on the hub street, standing on the ground line (y 0),
## centred on its x. Drawn from the village art pack (its block's `art`
## picture, animated where the pack has a strip); the hand-drawn set
## (VillageArt, F8) keeps the old shape drawing. Locked places show ruins
## with scaffolding and a sign either way.

const OUTLINE := Color(0, 0, 0, 0.45)
const WINDOW_LIT := Color(1.0, 0.82, 0.42)
const RUIN := Color(0.36, 0.37, 0.4)
const WOOD := Color(0.45, 0.31, 0.18)
const SIGN_TEXT := Color(0.16, 0.11, 0.06)
## Door of an indoor front.
const DOOR_SIZE := Vector2(64, 104)
## How far from a target the summoner can interact with it.
const REACH := 56.0
const REBUILD_SECONDS := 1.6

var block: StreetBlock
## 0..1 while the rebuild animation plays (1 = standing).
var _built := 1.0
var _dust: Array[Vector2] = []
var _frame := -1


func setup(street_block: StreetBlock) -> void:
	block = street_block
	VillageArt.warm()
	MetaProgress.changed.connect(queue_redraw)
	queue_redraw()


func is_unlocked() -> bool:
	return not block.is_place() or MetaProgress.has_area(block.area_id)


## What the summoner can interact with here: [{x, top, label, id}] in world
## coordinates. `id` is "door", "station" or "sign".
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not block.is_place():
		return result
	if not is_unlocked():
		result.append({"x": position.x + _sign_x(), "top": position.y - 152.0, "label": "Read the sign", "id": &"sign", "reach": REACH})
	elif block.is_indoor():
		result.append({"x": position.x, "top": position.y - DOOR_SIZE.y - 24.0, "label": "Enter %s" % block.display_name, "id": &"door", "reach": REACH})
	else:
		var verb := "Start a run" if block.kind == StreetBlock.Kind.GATE else "Use %s" % block.display_name
		result.append({"x": position.x, "top": position.y - block.size.y * 0.55, "label": verb, "id": &"station", "reach": block.size.x * 0.4})
	return result


## GDD: after building, a short rebuild animation plays the first time the
## summoner walks past.
func play_rebuild() -> void:
	_built = 0.0
	_dust.clear()
	for i in 10:
		_dust.append(Vector2(randf_range(-block.size.x / 2.0, block.size.x / 2.0), randf_range(-30.0, 0.0)))
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		_built = value
		queue_redraw(), 0.0, 1.0, REBUILD_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	# Animated fronts redraw when their frame changes.
	if VillageArt.animates(block.art) and is_unlocked() and VillageArt.frame() != _frame:
		_frame = VillageArt.frame()
		queue_redraw()


func _sign_x() -> float:
	return block.size.x / 2.0 - 30.0


func _draw() -> void:
	if not is_unlocked():
		_draw_ruins()
		return
	# Rebuild: the front grows up out of the ground in a dust cloud.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, maxf(_built, 0.01)))
	var art_size := VillageArt.size_of(block.art) if VillageArt.use_pack() else Vector2.ZERO
	if art_size != Vector2.ZERO:
		# Art pack: drawn 1:1 (already 2x pixels), standing on the street.
		VillageArt.draw(self, block.art, Vector2(-art_size.x / 2.0, -art_size.y))
		_draw_dust()
		return
	match block.kind:
		StreetBlock.Kind.INDOOR:
			_draw_indoor()
		StreetBlock.Kind.OUTDOOR:
			if block.area_id == MetaProgress.AREA_BLACKSMITH:
				_draw_forge()
			else:
				_draw_stall()
		StreetBlock.Kind.GATE:
			_draw_gate()
		StreetBlock.Kind.HOUSE:
			_draw_house()
	_draw_dust()


func _draw_dust() -> void:
	draw_set_transform(Vector2.ZERO)
	if _built < 1.0:
		for puff in _dust:
			draw_circle(puff, 26.0 * (1.0 - _built) + 4.0, Color(0.85, 0.78, 0.65, 0.7 * (1.0 - _built)))


func _body(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
	draw_rect(rect, OUTLINE, false, 3.0)


func _roof(left: float, right: float, base: float, height: float, color: Color) -> void:
	var points := PackedVector2Array([Vector2(left - 16, base), Vector2((left + right) / 2.0, base - height), Vector2(right + 16, base)])
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, OUTLINE, 3.0)


func _windows(rect: Rect2, columns: int, rows: int, lit := true) -> void:
	var cell := Vector2(rect.size.x / columns, rect.size.y / rows)
	for c in columns:
		for r in rows:
			var window := Rect2(rect.position + cell * Vector2(c, r) + cell * 0.25, cell * 0.5)
			draw_rect(window, WINDOW_LIT if lit and (c + r) % 3 != 1 else Color(0.15, 0.17, 0.22))
			draw_rect(window, OUTLINE, false, 2.0)


## The game's pixel font (it draws at 12 px or whole multiples).
static func pixel_font() -> Font:
	var theme := ThemeDB.get_project_theme()
	return theme.default_font if theme and theme.default_font else ThemeDB.fallback_font


## Wooden name plank centred at `at`.
func _plank(at: Vector2, text: String, font_size := 12) -> void:
	var font := pixel_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 24.0
	var height := font_size + 16.0
	var rect := Rect2(at - Vector2(width / 2.0, height / 2.0), Vector2(width, height))
	draw_rect(rect, Color(0.78, 0.62, 0.38))
	draw_rect(rect, OUTLINE, false, 2.0)
	draw_string(font, Vector2(rect.position.x + 12, at.y + font_size * 0.4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, SIGN_TEXT)


func _draw_indoor() -> void:
	var w := block.size.x
	var h := block.size.y * 0.72
	var body := Rect2(-w / 2.0, -h, w, h)
	_body(body, block.color)
	_roof(-w / 2.0, w / 2.0, -h, block.size.y - h, block.color.darkened(0.35))
	_windows(Rect2(-w / 2.0 + 12, -h + 16, w * 0.3, h - 140), 1, 2)
	_windows(Rect2(w / 2.0 - 12 - w * 0.3, -h + 16, w * 0.3, h - 140), 1, 2)
	# The door the summoner walks in through.
	var door := Rect2(-DOOR_SIZE.x / 2.0, -DOOR_SIZE.y, DOOR_SIZE.x, DOOR_SIZE.y)
	draw_rect(door, Color(0.16, 0.1, 0.07))
	draw_circle(Vector2(0, -DOOR_SIZE.y), DOOR_SIZE.x / 2.0, Color(0.16, 0.1, 0.07))
	draw_circle(Vector2(DOOR_SIZE.x / 2.0 - 12, -DOOR_SIZE.y / 2.0), 4.0, Color(0.9, 0.75, 0.3))
	_plank(Vector2(0, -DOOR_SIZE.y - DOOR_SIZE.x / 2.0 - 30), block.display_name, 24)


func _draw_forge() -> void:
	var w := block.size.x
	var h := block.size.y
	# Lean-to roof on two posts over a stone forge and an anvil.
	draw_rect(Rect2(-w / 2.0 + 10, -h * 0.75, 12, h * 0.75), WOOD)
	draw_rect(Rect2(w / 2.0 - 22, -h * 0.75, 12, h * 0.75), WOOD)
	draw_colored_polygon(PackedVector2Array([Vector2(-w / 2.0 - 10, -h * 0.72), Vector2(w / 2.0 + 10, -h * 0.85), Vector2(w / 2.0 + 10, -h * 0.75), Vector2(-w / 2.0 - 10, -h * 0.62)]), block.color.darkened(0.3))
	var forge := Rect2(-w / 2.0 + 30, -h * 0.45, w * 0.42, h * 0.45)
	_body(forge, Color(0.4, 0.38, 0.38))
	draw_rect(Rect2(forge.position + Vector2(16, 24), Vector2(forge.size.x - 32, 34)), Color(1.0, 0.5, 0.15))
	draw_rect(Rect2(forge.position.x + forge.size.x * 0.6, -h, 26, h * 0.55), Color(0.32, 0.3, 0.3))
	_body(Rect2(w * 0.08, -54, 80, 22), Color(0.25, 0.25, 0.28))
	draw_rect(Rect2(w * 0.08 + 24, -32, 32, 32), Color(0.2, 0.2, 0.22))
	_plank(Vector2(0, -h * 0.9 + 30), block.display_name, 12)


func _draw_stall() -> void:
	var w := block.size.x
	var h := block.size.y
	draw_rect(Rect2(-w / 2.0 + 10, -h * 0.7, 10, h * 0.7), WOOD)
	draw_rect(Rect2(w / 2.0 - 20, -h * 0.7, 10, h * 0.7), WOOD)
	# Striped awning.
	var stripes := 7
	for i in stripes:
		var x := -w / 2.0 + w * i / stripes
		draw_rect(Rect2(x, -h * 0.82, w / stripes, 40), Color(0.85, 0.3, 0.25) if i % 2 == 0 else Color(0.95, 0.9, 0.8))
	draw_rect(Rect2(-w / 2.0, -h * 0.82, w, 40), OUTLINE, false, 3.0)
	_body(Rect2(-w / 2.0 + 6, -h * 0.34, w - 12, h * 0.34), block.color)
	for i in 4:
		draw_circle(Vector2(-w / 2.0 + 40 + i * 56, -h * 0.34 - 12), 12.0, [Color(0.8, 0.3, 0.3), Color(0.4, 0.7, 0.35), Color(0.9, 0.75, 0.3), Color(0.45, 0.5, 0.85)][i])
	_plank(Vector2(0, -h * 0.82 - 26), block.display_name, 12)


func _draw_gate() -> void:
	var w := block.size.x
	var h := block.size.y
	var pillar := 40.0
	_body(Rect2(-w / 2.0 + 20, -h * 0.85, pillar, h * 0.85), block.color)
	_body(Rect2(w / 2.0 - 20 - pillar, -h * 0.85, pillar, h * 0.85), block.color)
	_body(Rect2(-w / 2.0, -h, w, 34), block.color.darkened(0.2))
	_body(Rect2(-w / 2.0 + 30, -h * 0.82, w - 60, 20), block.color)
	# The glowing summoning portal between the pillars.
	var portal := Rect2(-w / 2.0 + 20 + pillar + 10, -h * 0.75, w - 2 * (20 + pillar + 10), h * 0.75)
	draw_rect(portal, Color(0.55, 0.5, 1.0, 0.35))
	draw_rect(portal.grow(-14), Color(0.7, 0.65, 1.0, 0.35))
	_plank(Vector2(0, -h - 26), block.display_name, 24)


func _draw_house() -> void:
	var w := block.size.x
	var h := block.size.y * 0.7
	_body(Rect2(-w / 2.0, -h, w, h), block.color)
	_roof(-w / 2.0, w / 2.0, -h, block.size.y - h, block.color.darkened(0.4))
	_windows(Rect2(-w / 2.0 + 8, -h + 10, w - 16, h - 80), maxi(1, int(w / 80.0)), maxi(1, int((h - 80) / 70.0)))
	draw_rect(Rect2(-20, -64, 40, 64), Color(0.3, 0.2, 0.12))


## Locked place: broken walls, scaffolding and the rebuild sign.
func _draw_ruins() -> void:
	var w := block.size.x
	var h := block.size.y * 0.55
	draw_colored_polygon(PackedVector2Array([Vector2(-w / 2.0, 0), Vector2(-w / 2.0, -h), Vector2(-w * 0.3, -h * 0.75), Vector2(-w * 0.15, -h * 0.95), Vector2(0, -h * 0.45), Vector2(w * 0.2, -h * 0.6), Vector2(w * 0.35, -h * 0.3), Vector2(w / 2.0, -h * 0.5), Vector2(w / 2.0, 0)]), RUIN)
	for i in 6:
		draw_rect(Rect2(-w / 2.0 + 20 + i * w / 7.0, -18 - (i % 3) * 8, 28, 18), RUIN.darkened(0.2))
	# Scaffolding.
	for x in [-w * 0.4, -w * 0.1, w * 0.2]:
		draw_line(Vector2(x, 0), Vector2(x, -block.size.y * 0.8), WOOD, 6.0)
	for y in [-block.size.y * 0.3, -block.size.y * 0.55, -block.size.y * 0.78]:
		draw_line(Vector2(-w * 0.45, y), Vector2(w * 0.25, y), WOOD, 5.0)
	draw_line(Vector2(-w * 0.4, -block.size.y * 0.3), Vector2(-w * 0.1, -block.size.y * 0.55), WOOD, 4.0)
	# Sign post: "Rebuild at the Builder House · cost".
	var x := _sign_x()
	draw_line(Vector2(x, 0), Vector2(x, -70), WOOD, 6.0)
	_plank(Vector2(x - 60, -96), "Rebuild at the Builder House · ✦ %d" % MetaProgress.next_area_cost(), 12)
	_plank(Vector2(x - 60, -132), block.display_name + " (ruins)", 12)
