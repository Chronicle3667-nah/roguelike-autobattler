class_name BackdropLayer
extends Node2D
## One parallax layer behind (or in front of) the hub street (GDD Hub page,
## camera and layers). Draws one tile of `TILE` width; its Parallax2D parent
## repeats it. Art: tools/make_village_backdrop.py (2x pixels). The far
## layer swaps its picture with the time of day (VillageMood); the hub tints
## the others.

enum Kind { FAR, MID, FOREGROUND }

const TILE := 1280.0
const DIR := "res://Sprites/Village/backdrop/"
const MID := preload("res://Sprites/Village/backdrop/mid.png")
const LAMP := preload("res://Sprites/Village/backdrop/lamp.png")
const CRATE := preload("res://Sprites/Village/backdrop/crate.png")
const BARREL := preload("res://Sprites/Village/backdrop/barrel.png")
const GLOW := preload("res://Sprites/Village/backdrop/glow.png")
const LAMPS_X: Array[float] = [150.0, 820.0]

@export var kind: Kind = Kind.FAR

var _far: Texture2D
## Lamp glows (foreground only), additive and never tinted.
var _glows: Array[Sprite2D] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if kind == Kind.FOREGROUND:
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		for x in LAMPS_X:
			var glow := Sprite2D.new()
			glow.texture = GLOW
			glow.material = additive
			glow.position = Vector2(x, -114)
			glow.scale = Vector2(1.6, 1.6)
			add_child(glow)
			_glows.append(glow)
	apply_mood()


func apply_mood() -> void:
	var mood := VillageMood.current()
	if kind == Kind.FAR:
		_far = load(DIR + "far_%s.png" % mood)
	for glow in _glows:
		glow.modulate.a = VillageMood.LAMPS[mood]
		glow.visible = glow.modulate.a > 0.0
	queue_redraw()


func _draw() -> void:
	match kind:
		Kind.FAR:
			if _far:
				draw_texture(_far, Vector2(0, -1000))
		Kind.MID:
			draw_texture(MID, Vector2(0, -320))
		Kind.FOREGROUND:
			_draw_foreground()


## Foreground props: lamps, crates and a barrel in front of the street.
func _draw_foreground() -> void:
	for x in LAMPS_X:
		draw_texture(LAMP, Vector2(x - LAMP.get_width() / 2.0, -156))
	for x in [470.0, 1100.0]:
		draw_texture(CRATE, Vector2(x, 40))
	draw_texture(BARREL, Vector2(530, 44))
