class_name EffectLayer
extends Node2D
## Holds the asset pack effects of a battle. It is Arena's first child, so
## every effect draws below the monsters. Directional strips point up in the
## art; `aim` turns them.

const LOBE_COUNT := 7
const WAVE_WIDTH := 560.0
const WAVE_SPEED := 520.0


func clear() -> void:
	for child in get_children():
		child.queue_free()


## Plays a strip at a point. `for_seconds` loops it for that long.
func play(id: String, at: Vector2, scale_factor := AssetPack.PIXEL_SCALE, for_seconds := 0.0) -> PackEffect:
	var effect := PackEffect.create(id, scale_factor)
	effect.position = at
	if for_seconds > 0.0:
		effect.seconds = for_seconds
	add_child(effect)
	return effect


## Plays a strip that stays on a unit.
func attach(id: String, unit: BattleUnit, scale_factor := AssetPack.PIXEL_SCALE, for_seconds := 0.0) -> PackEffect:
	var effect := play(id, unit.position, scale_factor, for_seconds)
	effect.follow = unit
	return effect


## Plays a strip turned toward `aim`, centred on `at` (claws, bites).
func play_aimed(id: String, at: Vector2, aim: Vector2, scale_factor := AssetPack.PIXEL_SCALE) -> PackEffect:
	var effect := play(id, at, scale_factor)
	effect.rotation = aim.angle() + PI / 2.0
	return effect


## A cone: its narrow end stays at `from`, `reach` pixels long.
func play_cone(id: String, from: Vector2, aim: Vector2, reach: float, art_reach: float) -> void:
	var effect := play_aimed(id, from, aim, reach / art_reach)
	effect.offset.y = -effect.texture.get_height() / 2.0


## A line from `from` to `to`; long lines repeat the strip instead of
## stretching it.
func play_line(id: String, from: Vector2, to: Vector2) -> void:
	var length := maxf(from.distance_to(to), 1.0)
	var aim := (to - from) / length
	var strip_length: float = AssetPack.effect(id).h
	var copies := maxi(roundi(length / (strip_length * AssetPack.PIXEL_SCALE)), 1)
	for i in copies:
		var effect := play_aimed(id, from + aim * length * (i + 0.5) / copies, aim)
		effect.scale.y = length / copies / strip_length


## A leap: the arc starts at `from` and its landing ring sits on `to`.
func play_arc(id: String, from: Vector2, to: Vector2) -> void:
	var strip_height: float = AssetPack.effect(id).h
	# Rows of the art where the leap starts and lands.
	var start_row := strip_height - 14.0
	var land_row := 34.0
	var length := maxf(from.distance_to(to), 40.0)
	var effect := play_aimed(id, from, to - from)
	effect.offset.y = strip_height / 2.0 - start_row
	effect.scale = Vector2(clampf(length / (start_row - land_row), 1.4, AssetPack.PIXEL_SCALE), length / (start_row - land_row))


## A trail that grows behind a dashing unit.
func trail(anim: Dictionary, unit: BattleUnit, from: Vector2, aim: Vector2, for_seconds: float) -> void:
	var down: bool = anim.has("fx_down") and sin(aim.angle()) > 0.15
	var effect := PackEffect.create(anim.fx_down if down else anim.fx)
	effect.trail_down = down
	effect.trail_from = from
	effect.follow = unit
	effect.seconds = for_seconds
	add_child(effect)


## Tsunami: upright wave lobes (never turned) that sweep `distance` pixels.
func wave(from: Vector2, aim: Vector2, distance: float) -> void:
	var sideways := absf(aim.x) > 0.78
	var id := "tsunami_lobe_side" if sideways else ("tsunami_lobe_down" if aim.y > 0.05 else "tsunami_lobe_up")
	var lobes: Array[PackEffect] = []
	for i in LOBE_COUNT:
		var side := (i / float(LOBE_COUNT - 1) - 0.5) * WAVE_WIDTH * 0.84
		var lobe := PackEffect.create(id)
		lobe.position = from + aim.orthogonal() * side + aim * sin(i * 1.8) * 6.0
		lobe.flip_h = sideways and aim.x < 0.0
		lobe.seconds = distance / WAVE_SPEED
		lobe.elapsed = i / lobe.fps  # each lobe starts one frame later in the loop
		lobe.seconds += lobe.elapsed
		lobes.append(lobe)
	# Lower lobes draw in front.
	lobes.sort_custom(func(a: PackEffect, b: PackEffect) -> bool: return a.position.y < b.position.y)
	for lobe in lobes:
		add_child(lobe)
		lobe.create_tween().tween_property(lobe, "position", lobe.position + aim * distance, distance / WAVE_SPEED)
