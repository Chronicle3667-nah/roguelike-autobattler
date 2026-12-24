class_name VillageArt
extends RefCounted
## Which village art is shown (Chronicle 2026-12-24): the art pack
## (Sprites/Village/pack, from "hub asset", all at 2x pixels) or the older
## hand-drawn set (Sprites/Village/backdrop, tools/make_village_backdrop.py).
## F8 in the village flips between them. Pack pictures with an animated
## strip (Sprites/Village/pack/animated/<name>_anim.png) play it: 6 frames
## side by side at 8 frames a second.

const PACK := "res://Sprites/Village/pack/"
const HAND := "res://Sprites/Village/backdrop/"
const FRAMES := 6
const FPS := 8.0
## Pack pictures (without .png) that the village and the shore use.
const PACK_NAMES: Array[String] = [
	"far_afternoon", "far_midday", "far_dusk", "far_shore_afternoon", "far_shore_midday", "far_shore_dusk",
	"mid", "mid_fortress", "road", "road_edge", "lamp", "glow", "crate", "barrel", "shore_sign", "village_sign",
	"dock", "beach_backdrop", "builder_house", "npc_house_wide", "library", "npc_house_narrow",
	"research_center", "summoning_gate", "npc_house_tall", "summoner_altar", "blacksmith",
	"npc_house_square", "shop",
]
const HAND_NAMES: Array[String] = [
	"far_afternoon", "far_midday", "far_dusk", "mid", "road", "road_edge", "lamp", "glow", "crate",
	"barrel", "shore_sign", "village_sign", "dock",
]

static var current := &"pack"
## Loaded once, before anything draws: a texture first loaded while drawing
## comes out as a white box in the Compatibility renderer.
static var _pack := {}
static var _anims := {}
static var _hand := {}


static func use_pack() -> bool:
	return current == &"pack"


static func toggle() -> void:
	current = &"hand" if use_pack() else &"pack"


## Loads every picture once (safe to call again).
static func warm() -> void:
	if not _pack.is_empty():
		return
	for name in PACK_NAMES:
		_pack[name] = load(PACK + name + ".png")
		var strip := PACK + "animated/" + name + "_anim.png"
		if ResourceLoader.exists(strip):
			_anims[name] = load(strip)
	for name in HAND_NAMES:
		_hand[name] = load(HAND + name + ".png")


## A picture of the shown set, or null when that set has none by this name.
static func tex(name: String) -> Texture2D:
	warm()
	return (_pack if use_pack() else _hand).get(name)


## A pack picture whichever set is shown (null if missing).
static func pack(name: String) -> Texture2D:
	warm()
	return _pack.get(name)


## The animation frame everything plays now.
static func frame() -> int:
	return int(Time.get_ticks_msec() / 1000.0 * FPS) % FRAMES


## True if the shown set animates this picture.
static func animates(name: String) -> bool:
	warm()
	return use_pack() and _anims.has(name)


## Draws a picture (its animation frame, if it has one) with its top-left
## at `at`. Returns false if the shown set has no such picture.
static func draw(canvas: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> bool:
	if animates(name):
		var strip: Texture2D = _anims[name]
		var size := Vector2(strip.get_width() / float(FRAMES), strip.get_height())
		canvas.draw_texture_rect_region(strip, Rect2(at, size), Rect2(Vector2(size.x * frame(), 0), size), tint)
		return true
	var picture := tex(name)
	if picture == null:
		return false
	canvas.draw_texture(picture, at, tint)
	return true


## Size of a picture of the shown set (zero if missing).
static func size_of(name: String) -> Vector2:
	var picture := tex(name)
	return picture.get_size() if picture else Vector2.ZERO
