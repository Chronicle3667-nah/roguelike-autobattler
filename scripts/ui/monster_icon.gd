class_name MonsterIcon
extends Control
## Draws a monster in UI: its sprite, or its coloured placeholder shape.
## A silhouette (unseen codex entry) draws the sprite blacked out; a mutated
## monster gets the purple aura around its sprite and the 🧬 badge.

const SILHOUETTE_COLOR := Color(0, 0, 0, 0.85)
const BADGE_SIZE := 12

var monster: MonsterData:
	set(value):
		monster = value
		_redraw()

## With no sprite loaded, draw a black silhouette instead of the placeholder.
var missing_as_silhouette := false
var silhouette := false:
	set(value):
		silhouette = value
		_redraw()

var mutated := false:
	set(value):
		mutated = value
		_redraw()

## The sprite is drawn by this child, behind the badge, so the aura
## material never touches the badge text.
var _sprite_canvas: Control


## A big sprite for comparison and detail panels: `pixel_scale` × the 32 px
## sprite (nearest filtering), centered by its visible pixels.
static func big(data: MonsterData, pixel_scale := 3) -> MonsterIcon:
	var icon := MonsterIcon.new()
	icon.monster = data
	icon.custom_minimum_size = Vector2.ONE * 32.0 * pixel_scale
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.missing_as_silhouette = true
	return icon


func _ready() -> void:
	_sprite_canvas = Control.new()
	_sprite_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sprite_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprite_canvas.show_behind_parent = true
	_sprite_canvas.draw.connect(_draw_sprite)
	add_child(_sprite_canvas, false, Node.INTERNAL_MODE_FRONT)
	_redraw()


func _redraw() -> void:
	queue_redraw()
	if _sprite_canvas:
		_sprite_canvas.queue_redraw()


func _sprite_rect() -> Rect2:
	var side := minf(size.x, size.y)
	return Rect2(size / 2.0 - Vector2(side, side) / 2.0, Vector2(side, side))


func _draw_sprite() -> void:
	if monster == null or monster.sprite == null:
		_sprite_canvas.material = null
		return
	var rect := MonsterVisual.centered_rect(monster.sprite, _sprite_rect())
	if mutated and not silhouette:
		if _sprite_canvas.material == null:
			_sprite_canvas.material = MutationMark.aura_material()
		_sprite_canvas.material.set_shader_parameter(&"vertex_per_texel", rect.size.x / monster.sprite.get_width())
	else:
		_sprite_canvas.material = null
	_sprite_canvas.draw_texture_rect(monster.sprite, rect, false, SILHOUETTE_COLOR if silhouette else Color.WHITE)


func _draw() -> void:
	if monster == null:
		return
	if monster.sprite == null:
		var side := minf(size.x, size.y)
		if missing_as_silhouette:
			# A dark round body with a head: "a monster, sprite not loaded".
			draw_circle(size / 2.0 + Vector2(0, side * 0.1), side * 0.3, SILHOUETTE_COLOR)
			draw_circle(size / 2.0 - Vector2(0, side * 0.22), side * 0.17, SILHOUETTE_COLOR)
		else:
			# Placeholder shapes are sized for a 32 px frame.
			MonsterVisual.draw_placeholder(self, monster, size / 2.0, side / 32.0)
	if mutated and not silhouette:
		MutationMark.draw_icon(self, _sprite_rect().position + Vector2(-2, BADGE_SIZE), BADGE_SIZE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_redraw()
