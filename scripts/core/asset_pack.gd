class_name AssetPack
extends RefCounted
## Looks up the monster animation and effect strips of the asset pack
## (Sprites/AssetPack) in resources/asset_pack/asset_pack.json.
##
## monsters: game monster id -> {slug, center, ult_name, anims}. An animation
## is {png, frames, fps, hit / release / trigger (frame numbers), move_speed,
## mode, start, peak, end (dashes), fx, fx_down, fx_frame, kind, radius}.
## effects: strip id -> {png, w, h, frames, fps, impact, ground}.

const DATA_PATH := "res://resources/asset_pack/asset_pack.json"
const ROOT := "res://Sprites/AssetPack/"
## Monster strips have square frames of this size.
const FRAME_SIZE := 96.0
## World pixels per pack pixel.
const PIXEL_SCALE := 2.0

static var _data: Dictionary = {}


static func _load() -> Dictionary:
	if _data.is_empty():
		_data = (load(DATA_PATH) as JSON).data
	return _data


## The pack entry of a monster form ({} when the pack does not have it).
static func monster(id: StringName) -> Dictionary:
	return _load().monsters.get(String(id), {})


## One animation of a monster. Leaders have a single attack, `atk`, used for
## both melee and ranged.
static func animation(id: StringName, key: String) -> Dictionary:
	var anims: Dictionary = monster(id).get("anims", {})
	if not anims.has(key) and (key == "melee" or key == "ranged"):
		key = "atk"
	return anims.get(key, {})


static func effect(id: String) -> Dictionary:
	return _load().effects.get(id, {})


static func texture(png: String) -> Texture2D:
	return load(ROOT + png)


## Element name used in shared strip ids ("fire_claw_slash_s2").
static func element_key(element: GameEnums.Element) -> String:
	return GameEnums.element_name(element).to_lower()


## Strip stage (1-3) that fits a monster's evolution form.
static func stage(monster_data: MonsterData) -> int:
	return clampi(monster_data.form, 1, 3)


static func seconds(anim: Dictionary) -> float:
	return anim.frames / float(anim.fps)


static func frame_time(anim: Dictionary, frame: float) -> float:
	return frame / float(anim.fps)


## When the blow lands: the hit frame, or the release frame for shots and
## casts without one.
static func hit_time(anim: Dictionary) -> float:
	return frame_time(anim, anim.get("hit", anim.get("release", 0.0)))
