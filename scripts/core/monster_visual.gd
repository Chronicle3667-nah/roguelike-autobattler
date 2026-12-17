class_name MonsterVisual
extends Node2D
## Draws a monster in the world: its sprite (animated when it has
## SpriteFrames), or a coloured placeholder shape whose size grows with the
## evolution form. Sprites face right; flip_h faces left. `aura` adds the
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

var aura := false:
	set(value):
		aura = value
		if _sprite:
			_sprite.material = MutationMark.aura_material() if aura else null

var _sprite: Sprite2D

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
	if monster.sprite_frames:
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
	if data == null or data.sprite or data.sprite_frames:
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
