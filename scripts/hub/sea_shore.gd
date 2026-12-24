class_name SeaShore
extends Node2D
## The sea shore (Chronicle 2026-12-24): its own little place past the
## street's east end, reached by the signpost there with a fade. A sandy
## beach slopes from the meadow into the sea, a wooden pier runs out over
## the water with a bench at its end: sit there to change the village's
## time of day. The signpost on the left leads back to the village. Ground
## line y 0, like the street; art from tools/make_village_backdrop.py.

const WIDTH := 1400.0
## Where the pier picture starts, and the bench on it.
const PIER_X := 520.0
const BENCH_X := PIER_X + 430.0
const BACK_X := 70.0
const DIR := "res://Sprites/Village/backdrop/"
const MID := preload("res://Sprites/Village/backdrop/mid.png")
const ROAD := preload("res://Sprites/Village/backdrop/road.png")
const DOCK := preload("res://Sprites/Village/backdrop/dock.png")
const BACK_SIGN := preload("res://Sprites/Village/backdrop/village_sign.png")
const GLOW := preload("res://Sprites/Village/backdrop/glow.png")
const SAND := Color8(214, 190, 140)
const SAND_DARK := Color8(186, 160, 112)
const INK := Color8(40, 26, 22)
const TOP := -328.0
const DEPTH := 420.0

var _far: Texture2D
var _time := 0.0
var _glow: Sprite2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_glow = Sprite2D.new()
	_glow.texture = GLOW
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = additive
	_glow.position = Vector2(PIER_X + 612, -98)
	_glow.scale = Vector2(1.4, 1.4)
	add_child(_glow)
	apply_mood()


func apply_mood() -> void:
	_far = load(DIR + "far_%s.png" % VillageMood.current())
	_glow.modulate.a = VillageMood.LAMPS[VillageMood.current()]
	_glow.visible = _glow.modulate.a > 0.0
	queue_redraw()


func targets() -> Array[Dictionary]:
	return [
		{"x": position.x + BACK_X, "top": position.y - BACK_SIGN.get_height() - 8.0, "label": "Back to the village", "id": &"shore_leave", "reach": 80.0},
		{"x": position.x + BENCH_X, "top": position.y - 70.0, "label": "Sit and watch the sea", "id": &"dock", "reach": 70.0},
	]


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var mood := VillageMood.current()
	var tint: Color = VillageMood.TINT[mood]
	var sea: Color = VillageMood.SEA[mood]
	var glint: Color = VillageMood.GLINT[mood]
	# Far: sky, mountains and lake (its own picture per time of day).
	for x in [-1280.0, 0.0, 1280.0]:
		draw_texture(_far, Vector2(x, -1000))
	# The sea, from the lake's horizon down past the pier.
	draw_rect(Rect2(-200, TOP, WIDTH + 1600, DEPTH - TOP), sea)
	for i in 120:
		var x := -100.0 + fposmod(i * 197.0 + _time * (6.0 + i % 5), WIDTH + 1400.0)
		var y := TOP + 10.0 + fposmod(i * 83.0, DEPTH - TOP - 20.0)
		if sin(_time * 1.5 + i) > 0.2:
			draw_rect(Rect2(snappedf(x, 2.0), snappedf(y, 2.0), 2.0 * (2 + i % 3), 2), glint if i % 3 == 0 else sea.lightened(0.15))
	# The village's meadow and two trees on the left; the meadow slopes down
	# onto the beach past the last fence post.
	draw_texture_rect_region(MID, Rect2(-200, -320, 460, 320), Rect2(740, 0, 460, 320), tint)
	var slope := PackedVector2Array([Vector2(214, -100), Vector2(250, -100), Vector2(300, -70), Vector2(350, -40), Vector2(214, -40)])
	draw_colored_polygon(slope, Color8(76, 120, 64) * tint)
	draw_polyline(slope.slice(0, 4), INK, 2.0)
	draw_line(Vector2(214, -98), Vector2(250, -98), Color8(112, 156, 84) * tint, 2.0)
	draw_rect(Rect2(232, -82, 8, 44), Color8(150, 104, 62) * tint)
	draw_rect(Rect2(232, -82, 8, 44), INK, false, 2.0)
	# The beach: sand sloping from the meadow down into the water.
	var beach := PackedVector2Array([Vector2(-200, 0), Vector2(-200, -40), Vector2(300, -40), Vector2(380, -24), Vector2(470, -6), Vector2(PIER_X + 20, 6), Vector2(PIER_X + 120, 40), Vector2(PIER_X + 120, DEPTH), Vector2(-200, DEPTH)])
	draw_colored_polygon(beach, SAND * tint)
	draw_polyline(beach.slice(2, 7), INK, 2.0)
	for i in 40:
		var at := Vector2(fposmod(i * 61.0, PIER_X + 60.0) - 180.0, fposmod(i * 37.0, 300.0) + 10.0)
		draw_rect(Rect2(snappedf(at.x, 2.0), snappedf(at.y, 2.0), 4, 2), SAND_DARK * tint)
	# Wet sand line and foam where the waves reach.
	var foam := 4.0 + sin(_time * 1.2) * 4.0
	draw_line(Vector2(380, -24 + foam * 0.2), Vector2(PIER_X + 40, 12 + foam), Color(1, 1, 1, 0.6) * Color(tint, 1.0), 2.0)
	# The cobbled path from the village ends in the sand.
	draw_texture_rect(ROAD, Rect2(-200, 0, 300, 120), true, tint)
	# Shells and a starfish.
	draw_rect(Rect2(220, 30, 6, 4), Color8(240, 220, 210) * tint)
	draw_rect(Rect2(300, 70, 4, 4), Color8(230, 150, 120) * tint)
	# The pier, the boat and the lantern.
	draw_texture(DOCK, Vector2(PIER_X, -120), tint)
	draw_texture(BACK_SIGN, Vector2(BACK_X - BACK_SIGN.get_width() / 2.0, -BACK_SIGN.get_height()), tint)
