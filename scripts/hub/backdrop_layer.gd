class_name BackdropLayer
extends Node2D
## One parallax layer behind (or in front of) the hub street (GDD Hub page,
## camera and layers). Draws one tile of `TILE` width; its Parallax2D parent
## repeats it. Art from VillageArt (the art pack or the hand-drawn set, 2x
## pixels). The far layer swaps its picture with the time of day
## (VillageMood); the hub tints the others. With the art pack the middle
## layer is the fortress wall (Chronicle 2026-12-24), animated.

enum Kind { FAR, MID, FOREGROUND }

const TILE := 1280.0

@export var kind: Kind = Kind.FAR

var _far: Texture2D
var _frame := -1
## Lamp glows (foreground only), additive and never tinted.
var _glows: Array[Sprite2D] = []
## Street lamps (foreground only), world x; set by the hub from the street
## layout so they stand in the gaps between buildings, never at a door.
var _lamps_x: Array[float] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	VillageArt.warm()
	apply_mood()


## Puts the street lamps (foreground layer) at these world x.
func set_lamps(xs: Array[float]) -> void:
	_lamps_x = xs
	for glow in _glows:
		glow.queue_free()
	_glows.clear()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for x in xs:
		var glow := Sprite2D.new()
		glow.material = additive
		glow.position = Vector2(x, -114)
		glow.scale = Vector2(1.6, 1.6)
		add_child(glow)
		_glows.append(glow)
	apply_mood()


func apply_mood() -> void:
	var mood := VillageMood.current()
	if kind == Kind.FAR:
		_far = VillageArt.tex("far_%s" % mood)
	for glow in _glows:
		glow.texture = VillageArt.tex("glow")
	for glow in _glows:
		glow.modulate.a = VillageMood.LAMPS[mood]
		glow.visible = glow.modulate.a > 0.0
	queue_redraw()


func _process(_delta: float) -> void:
	if kind == Kind.MID and VillageArt.animates(_mid_name()) and VillageArt.frame() != _frame:
		_frame = VillageArt.frame()
		queue_redraw()


func _mid_name() -> String:
	return "mid_fortress" if VillageArt.use_pack() else "mid"


func _draw() -> void:
	match kind:
		Kind.FAR:
			if _far:
				draw_texture(_far, Vector2(0, -1000))
		Kind.MID:
			VillageArt.draw(self, _mid_name(), Vector2(0, -320))
		Kind.FOREGROUND:
			_draw_foreground()


## Foreground: street lamps standing at the front of the street, in front of
## the summoner. The layer moves with the street (scroll 1, no repeat):
## faster, they slid past the buildings (Chronicle 2026-12-24).
func _draw_foreground() -> void:
	var lamp := VillageArt.tex("lamp")
	for x in _lamps_x:
		draw_texture(lamp, Vector2(x - lamp.get_width() / 2.0, -156))
