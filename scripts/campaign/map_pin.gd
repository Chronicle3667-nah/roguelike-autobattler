class_name MapPin
extends Control
## The player's marker on the campaign map (Chronicle 2026-12-23): a map pin
## in the leader's element colour with the leader's face in its window
## (tools/make_map.py draws the pins). Its tip sits on the position; it
## bobs gently above a small shadow.

const WINDOW_CENTER := Vector2(26, 26)
const FACE_PIXELS := 16
const TIP := Vector2(26, 70)

var _pin: Texture2D
var _face: Texture2D
var _time := 0.0


func setup(monster: MonsterData, element: GameEnums.Element) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin = load("res://Sprites/UI/map/pin_%s.png" % ActBanner.NAMES[element])
	_face = face_texture(monster.sprite) if monster and monster.sprite else null
	queue_redraw()


## The sprite cropped to a circle, FACE_PIXELS across (drawn at 2x).
static func face_texture(sprite: Texture2D) -> Texture2D:
	var src := sprite.get_image()
	if src == null:
		return null
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var used := src.get_used_rect()
	if not used.has_area():
		return null
	# The head: the top of the sprite at its own pixel size.
	var side := FACE_PIXELS
	var corner := Vector2(used.position.x + used.size.x / 2.0 - side / 2.0, used.position.y - 1)
	var out := Image.create(FACE_PIXELS, FACE_PIXELS, false, Image.FORMAT_RGBA8)
	var half := FACE_PIXELS / 2.0
	for y in FACE_PIXELS:
		for x in FACE_PIXELS:
			if Vector2(x + 0.5 - half, y + 0.5 - half).length() > half:
				continue
			var sx := int(corner.x + (x + 0.5) * side / FACE_PIXELS)
			var sy := int(corner.y + (y + 0.5) * side / FACE_PIXELS)
			if sx >= 0 and sy >= 0 and sx < src.get_width() and sy < src.get_height():
				out.set_pixel(x, y, src.get_pixel(sx, sy))
	return ImageTexture.create_from_image(out)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _pin == null:
		return
	var bob := sin(_time * 2.4) * 3.0 - 3.0
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 12.0 + bob * 0.6, Color(0.15, 0.08, 0.04, 0.35))
	draw_set_transform(Vector2(0, bob))
	var origin := -TIP
	draw_texture(_pin, origin)
	if _face:
		draw_texture_rect(_face, Rect2(origin + WINDOW_CENTER - Vector2.ONE * FACE_PIXELS, Vector2.ONE * FACE_PIXELS * 2.0), false)
