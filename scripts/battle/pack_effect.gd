class_name PackEffect
extends Sprite2D
## Plays one effect strip of the asset pack, then frees itself. Strips drawn
## pointing up are turned toward their aim by EffectLayer.

## Seconds to play: one pass, or longer to loop.
var seconds := 0.0
var fps := 12.0
## The effect stays on this node (auras, shields).
var follow: Node2D
var follow_offset := Vector2.ZERO
## Dash trails: the strip stretches from the unit back toward this point.
var trail_from := Vector2.INF
## The trail strip that points down (moving toward the bottom).
var trail_down := false

## Seconds played so far (set it to start partway through the strip).
var elapsed := 0.0


static func create(id: String, scale_factor := AssetPack.PIXEL_SCALE) -> PackEffect:
	var data := AssetPack.effect(id)
	var effect := PackEffect.new()
	effect.texture = AssetPack.texture(data.png)
	effect.hframes = int(data.frames)
	effect.fps = data.fps
	effect.seconds = data.frames / float(data.fps)
	effect.scale = Vector2.ONE * scale_factor
	if data.has("ground"):
		# Stands on the ground: that row of the strip sits at the position.
		effect.offset.y = data.h / 2.0 - data.ground
	return effect


func _ready() -> void:
	_place()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= seconds or (follow and not is_instance_valid(follow)):
		queue_free()
		return
	frame = int(elapsed * fps) % hframes
	_place()


func _place() -> void:
	if follow == null or not is_instance_valid(follow):
		return
	if trail_from == Vector2.INF:
		position = follow.position + follow_offset
		return
	var travelled := follow.position - trail_from
	var strip_length := texture.get_height()
	var length := minf(travelled.length(), strip_length * AssetPack.PIXEL_SCALE)
	visible = length > 8.0
	if visible:
		var direction := travelled.normalized()
		position = follow.position - direction * length / 2.0
		rotation = direction.angle() + (-PI / 2.0 if trail_down else PI / 2.0)
		scale = Vector2(AssetPack.PIXEL_SCALE, length / strip_length)
