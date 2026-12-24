class_name InkPictures
extends RefCounted
## Each street building as a small ink drawing on parchment, for the village
## map and the minimap (Chronicle 2026-12-24: "a mini ink version of the
## actual building"). The building's own StreetFront is rendered once into
## a transparent viewport, shrunk, then traced: outlines and colour edges in
## ink, the rest a light wash of its colour on paper. Cached per block and
## built state; strips in the "ink_strips" group redraw when one is ready.

const SCALE := 0.4
const INK := Color("#231814")
const PAPER := Color("#f0e2bf")
const EDGE := 0.22

static var _cache := {}


## The ink picture of `block`, or null while it is still being drawn.
static func texture(block: StreetBlock) -> Texture2D:
	var key := _key(block)
	if _cache.has(key):
		return _cache[key]
	_cache[key] = null
	_render(block, key)
	return null


static func _key(block: StreetBlock) -> String:
	var built := not block.is_place() or MetaProgress.has_area(block.area_id)
	return "%d_%s" % [block.get_instance_id(), built]


static func _render(block: StreetBlock, key: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var view := SubViewport.new()
	view.transparent_bg = true
	view.size = Vector2i(block.size + Vector2(80, 90))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var front := StreetFront.new()
	front.position = Vector2(view.size.x / 2.0, view.size.y - 4.0)
	view.add_child(front)
	front.setup(block)
	tree.root.add_child.call_deferred(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	var used := image.get_used_rect()
	if used.size.x <= 0:
		return
	image = image.get_region(used)
	image.resize(maxi(1, roundi(image.get_width() * SCALE)), maxi(1, roundi(image.get_height() * SCALE)), Image.INTERPOLATE_BILINEAR)
	_cache[key] = ImageTexture.create_from_image(_trace(image))
	tree.call_group(&"ink_strips", &"queue_redraw")


static func _trace(source: Image) -> Image:
	var w := source.get_width()
	var h := source.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := source.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var edge := false
			for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + offset
				if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
					edge = true
					break
				var other := source.get_pixel(n.x, n.y)
				if other.a < 0.5 or (offset.x + offset.y > 0 and _distance(c, other) > EDGE):
					edge = true
					break
			if edge:
				out.set_pixel(x, y, INK)
			else:
				var wash := PAPER.lerp(Color(c, 1.0), 0.4)
				out.set_pixel(x, y, wash.darkened((1.0 - c.get_luminance()) * 0.25))
	return out


static func _distance(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
