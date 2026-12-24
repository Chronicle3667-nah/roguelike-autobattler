class_name VillageArt
extends RefCounted
## Which village art is shown (Chronicle 2026-12-24): the hand-drawn set, or
## the PixelLab trial (Sprites/Village/pixellab). A switch so the two can be
## compared; F8 in the village flips it. PixelLab pictures are at 1x and
## drawn at 2x like the rest; the backdrop is a single screen-sized picture.

const DIR := "res://Sprites/Village/pixellab/"
static var current := &"pixellab"
## Loaded once, outside _draw: a texture first loaded while drawing comes out
## as a white box in the Compatibility renderer.
static var _fronts := {}


static func use_pixellab() -> bool:
	return current == &"pixellab"


## The PixelLab front for a place, or null when there is none yet.
static func front(area_id: StringName) -> Texture2D:
	return _fronts.get(area_id)


## Loads the PixelLab front of a place, if there is one (call before drawing).
static func load_front(area_id: StringName) -> void:
	var path := DIR + "%s.png" % area_id
	if not _fronts.has(area_id) and ResourceLoader.exists(path):
		_fronts[area_id] = load(path)


static func backdrop() -> Texture2D:
	var path := DIR + "backdrop_%s.png" % VillageMood.current()
	if not ResourceLoader.exists(path):
		path = DIR + "backdrop_afternoon.png"
	return load(path)
