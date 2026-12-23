class_name MonsterVisual
extends Node2D
## Draws a monster in the world: its sprite (animated when it has
## SpriteFrames), or a coloured placeholder shape whose size grows with the
## evolution form. Monsters in the asset pack play its animation strips:
## `loop` for idle and walking, `play_once` for attacks and skills.
## Sprites face right; flip_h faces left. `aura` adds the
## purple mutation aura around a static sprite.

enum Shape { CIRCLE, SQUARE, TRIANGLE, DIAMOND, HEXAGON }

## Placeholder half-size in pixels for forms 1, 2 and 3.
const SHAPE_RADIUS_BY_FORM: Array[float] = [7.0, 9.5, 12.0]

var data: MonsterData
var flip_h := false:
	set(value):
		flip_h = value
		# The aura shader grows the quad from its UVs, so a static sprite is
		# mirrored by its scale instead of flip_h (which would flip the UVs).
		if _sprite:
			_sprite.scale.x = -1.0 if value else 1.0
		if _animated:
			_animated.flip_h = value
		if _strip:
			_strip.flip_h = value
			_place_strip()

var aura := false:
	set(value):
		aura = value
		if _sprite:
			_sprite.material = MutationMark.aura_material() if aura else null
		if _strip:
			_strip.material = MutationMark.strip_aura_material() if aura else null

## Freezes the animation (stunned units).
var hold := false

## Slowest walk animation, frames per second.
const MIN_MOVE_FPS := 6.0

var _sprite: Sprite2D
## Asset pack: the sprite showing the current strip, the strip's data and
## name, its speed, and the seconds played.
var _strip: Sprite2D
var _anim: Dictionary = {}
var _anim_key := ""
var _anim_fps := 10.0
var _anim_time := 0.0
var _once := false

## Per texture: offset (in texture pixels) that moves the visible pixels'
## centre onto the canvas centre. Sprites are drawn small at the bottom of
## their 32x32 canvas, so slots centre them by what is actually drawn.
static var _center_offsets: Dictionary = {}
var _animated: AnimatedSprite2D


func set_monster(monster: MonsterData) -> void:
	data = monster
	if _sprite:
		_sprite.queue_free()
		_sprite = null
	if _animated:
		_animated.queue_free()
		_animated = null
	if _strip:
		_strip.queue_free()
		_strip = null
		_once = false
	if not AssetPack.monster(monster.id).is_empty():
		_strip = Sprite2D.new()
		_strip.centered = false
		_strip.flip_h = flip_h
		_strip.material = MutationMark.strip_aura_material() if aura else null
		add_child(_strip)
		_place_strip()
		_anim_key = ""
		loop("idle")
	elif monster.sprite_frames:
		_animated = AnimatedSprite2D.new()
		_animated.sprite_frames = monster.sprite_frames
		_animated.flip_h = flip_h
		add_child(_animated)
		_animated.animation_finished.connect(_on_animation_finished)
		if _animated.sprite_frames.has_animation(&"idle"):
			_animated.play(&"idle")
	elif monster.sprite:
		_sprite = Sprite2D.new()
		_sprite.texture = monster.sprite
		_sprite.offset = center_offset(monster.sprite)
		_sprite.scale.x = -1.0 if flip_h else 1.0
		_sprite.material = MutationMark.aura_material() if aura else null
		add_child(_sprite)
	queue_redraw()


## True when the monster has asset pack animations.
func has_strips() -> bool:
	return _strip != null


## Loops a strip (idle, move) unless a one-shot is still playing.
func loop(key: String, fps := 0.0) -> void:
	if _strip == null or _once:
		return
	if _anim_key != key:
		_show_strip(key)
	_anim_fps = fps if fps > 0.0 else float(_anim.fps)


## Walk animation speed for a monster moving at `speed` world pixels per second.
func walk(speed: float) -> void:
	if _strip == null:
		return
	var anim := AssetPack.animation(data.id, "move")
	loop("move", maxf(anim.fps * speed / (anim.move_speed * AssetPack.PIXEL_SCALE), MIN_MOVE_FPS))


## Plays a strip once, then returns to idle.
func play_once(key: String, speed := 1.0) -> void:
	if _strip == null:
		return
	_show_strip(key)
	_anim_fps = _anim.fps * speed
	_once = true


## Cuts a one-shot short (its hit has landed and the unit walks on).
func stop_once() -> void:
	if _once:
		_once = false
		loop("idle")


func _show_strip(key: String) -> void:
	_anim = AssetPack.animation(data.id, key)
	_anim_key = key
	_anim_time = 0.0
	_strip.texture = AssetPack.texture(_anim.png)
	_strip.hframes = int(_anim.frames)
	_strip.frame = 0


## The pack measures each monster's centre inside its frame.
func _place_strip() -> void:
	var center: Array = AssetPack.monster(data.id).center
	_strip.offset = -Vector2(AssetPack.FRAME_SIZE - center[0] if flip_h else center[0], center[1])


func _process(delta: float) -> void:
	if _strip == null or hold:
		return
	_anim_time += delta
	var frame := int(_anim_time * _anim_fps)
	if _once and frame >= _strip.hframes:
		stop_once()
		return
	_strip.frame = frame % _strip.hframes


## Plays an attack animation if this monster has one. Returns false when the
## caller should fall back to a tween.
func play_animation(anim: StringName) -> bool:
	if _animated and _animated.sprite_frames.has_animation(anim):
		_animated.play(anim)
		return true
	return false


func _on_animation_finished() -> void:
	if _animated.sprite_frames.has_animation(&"idle"):
		_animated.play(&"idle")


func _draw() -> void:
	if data == null or data.sprite or data.sprite_frames or _strip:
		return
	draw_placeholder(self, data, Vector2.ZERO, 1.0)


static func center_offset(texture: Texture2D) -> Vector2:
	if not _center_offsets.has(texture):
		var offset := Vector2.ZERO
		var image := texture.get_image()
		if image:
			var used := image.get_used_rect()
			if used.has_area():
				offset = Vector2(image.get_size()) / 2.0 - (Vector2(used.position) + Vector2(used.size) / 2.0)
		_center_offsets[texture] = offset
	return _center_offsets[texture]


## `rect` (where the whole canvas would be drawn) moved so the sprite's
## visible pixels sit at its centre. Same scale; only the position changes.
static func centered_rect(texture: Texture2D, rect: Rect2) -> Rect2:
	return Rect2(rect.position + center_offset(texture) * rect.size.x / texture.get_width(), rect.size)


## Shared placeholder drawing, also used by UI icons.
static func draw_placeholder(canvas: CanvasItem, monster: MonsterData, center: Vector2, scale_factor: float) -> void:
	var radius: float = SHAPE_RADIUS_BY_FORM[clampi(monster.form - 1, 0, 2)] * scale_factor
	var color := monster.placeholder_color
	var outline := color.darkened(0.5)
	var points := _shape_points(monster.placeholder_shape, center, radius)
	if points.is_empty():
		canvas.draw_circle(center, radius, color)
		canvas.draw_arc(center, radius, 0.0, TAU, 24, outline, 1.5 * scale_factor)
		return
	canvas.draw_colored_polygon(points, color)
	var closed := points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, outline, 1.5 * scale_factor)


static func _shape_points(shape: Shape, center: Vector2, radius: float) -> PackedVector2Array:
	var sides := 0
	var rotation := 0.0
	match shape:
		Shape.SQUARE:
			sides = 4
			rotation = PI / 4.0
		Shape.TRIANGLE:
			sides = 3
			rotation = -PI / 2.0
		Shape.DIAMOND:
			sides = 4
		Shape.HEXAGON:
			sides = 6
		_:
			return PackedVector2Array()
	var points := PackedVector2Array()
	for i in sides:
		var angle := rotation + TAU * i / sides
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points
