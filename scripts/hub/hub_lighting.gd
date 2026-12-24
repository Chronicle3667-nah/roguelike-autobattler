class_name HubLighting
extends RefCounted
## Shaders, cast shadows and glowing light pools of the village art pack
## (Chronicle 2026-12-24; shaders from "hub asset", shaders/hub and
## shaders/hub_indoor). Only with the art pack: F8's hand-drawn set keeps the
## flat time-of-day tint. One material of each kind is shared by everything
## that uses it, so a change of the time of day sets each once.

const SPRITE_LIT := preload("res://shaders/hub/hub_sprite_lit.gdshader")
const MID_HAZE := preload("res://shaders/hub/hub_mid_atmosphere.gdshader")
const CAST_SHADOW := preload("res://shaders/hub/hub_cast_shadow.gdshader")
const SCREEN_GRADE := preload("res://shaders/hub/hub_screen_grade.gdshader")
const ROOM_WALL := preload("res://shaders/hub_indoor/indoor_wall_depth.gdshader")
const ROOM_FURNITURE := preload("res://shaders/hub_indoor/indoor_furniture_lit.gdshader")
const ROOM_SHADOW := preload("res://shaders/hub_indoor/indoor_floor_shadow.gdshader")
const ROOM_GRADE := preload("res://shaders/hub_indoor/indoor_screen_grade.gdshader")
const MOODS := {&"afternoon": 0, &"midday": 1, &"dusk": 2}
const ROOM_THEMES := {&"builder_house": 0, &"library": 1, &"research_center": 2, &"summoner_altar": 3}
## How long a building's shadow is, as a share of its height (shorter at
## midday), and the props'.
const SHADOW_BUILDING := 0.19
const SHADOW_BUILDING_MIDDAY := 0.13
const SHADOW_LAMP := 0.16
const SHADOW_CRATE := 0.36
const SHADOW_SIGN := 0.28
const SHADOW_ROOM := 0.18

static var _street := {}


static func on() -> bool:
	return VillageArt.use_pack()


static func mood() -> int:
	return MOODS.get(VillageMood.current(), 0)


## The street's shared material of this kind (lit, lit_flat, mid, shadow,
## grade), set to the current time of day.
static func street(kind: StringName) -> ShaderMaterial:
	if _street.is_empty():
		_street[&"lit"] = _make(SPRITE_LIT)
		# The road is drawn tiled: no darkening at its "bottom".
		_street[&"lit_flat"] = _make(SPRITE_LIT, {"bottom_ao_strength": 0.0})
		_street[&"mid"] = _make(MID_HAZE)
		_street[&"shadow"] = _make(CAST_SHADOW)
		_street[&"grade"] = _make(SCREEN_GRADE)
	for material: ShaderMaterial in _street.values():
		material.set_shader_parameter("mood", mood())
	return _street[kind]


## A room's material of this kind (wall, furniture, shadow, grade).
static func room(kind: StringName, area_id: StringName) -> ShaderMaterial:
	var shader: Shader = {&"wall": ROOM_WALL, &"furniture": ROOM_FURNITURE, &"shadow": ROOM_SHADOW, &"grade": ROOM_GRADE}[kind]
	var params := {"room_theme": ROOM_THEMES.get(area_id, 0)}
	if kind == &"wall":
		params["v_frames"] = float(VillageArt.FRAMES)
	return _make(shader, params)


static func building_shadow() -> float:
	return SHADOW_BUILDING_MIDDAY if VillageMood.current() == &"midday" else SHADOW_BUILDING


static func _make(shader: Shader, params := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for key in params:
		material.set_shader_parameter(key, params[key])
	return material


## A flat additive light pool (glow.png squashed) of this colour at `at`.
static func pool(at: Vector2, color: Color, size := Vector2(2.6, 0.75)) -> Sprite2D:
	var glow := Sprite2D.new()
	glow.texture = VillageArt.pack("glow")
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	glow.position = at
	glow.scale = size
	glow.modulate = color
	return glow


## Draws `picture`'s cast shadow on `canvas`: flipped down onto the ground
## from its foot at `foot`, `length` of its height (a still picture; the
## shadow does not animate).
static func draw_shadow(canvas: CanvasItem, picture: Texture2D, foot: Vector2, length: float) -> void:
	if picture == null:
		return
	canvas.draw_set_transform(foot, 0.0, Vector2(1.0, -length))
	canvas.draw_texture(picture, Vector2(-picture.get_width() / 2.0, -picture.get_height()))
	canvas.draw_set_transform(Vector2.ZERO)
