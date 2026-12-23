class_name UltimateCutscene
extends CanvasLayer
## Full-screen show of a leader's ultimate: dims the battle, slides in a
## banner with the leader and the ultimate's name, and plays the asset pack's
## cutscene strip with a flash and a shake. Arena freezes the battle meanwhile.

const DIM_ALPHA := 0.65
const FLASH_ALPHA := 0.7
const SHAKE_PIXELS := 6.0
const BANNER_SECONDS := 0.2
const HOLD_SECONDS := 0.2
## Frames of the strip with the flash and the shake.
const IMPACT_FRAMES: Array[int] = [4, 5]
## Battle speeds above this skip the cutscene (2x, and the balance bot's).
const MAX_SPEED := 1.5

@onready var _stage: Control = %Stage
@onready var _dim: ColorRect = %Dim
@onready var _strip: TextureRect = %Strip
@onready var _flash: ColorRect = %Flash
@onready var _banner: Control = %Banner
@onready var _portrait: TextureRect = %Portrait
@onready var _name_label: Label = %NameLabel


func _ready() -> void:
	hide()


func is_wanted() -> bool:
	return GameSettings.ultimate_cutscenes and Engine.time_scale < MAX_SPEED


## Plays the cutscene of `leader`'s ultimate; returns when it is over.
func play(leader: MonsterData, ultimate: SkillData) -> void:
	var anim := AssetPack.animation(leader.id, "ult")
	if anim.is_empty():
		return
	var strip := AssetPack.effect(anim.fx)
	var frame := AtlasTexture.new()
	frame.atlas = AssetPack.texture(strip.png)
	frame.region = Rect2(0, 0, strip.w, strip.h)
	_strip.texture = frame
	_strip.modulate.a = 0.0
	_portrait.texture = leader.sprite
	_name_label.text = ultimate.display_name
	_name_label.modulate = GameEnums.element_color(leader.element).lightened(0.4)
	_flash.color.a = 0.0
	_dim.color.a = 0.0
	show()

	# The banner slides in from the left and stops in the middle of the
	# screen while the battle dims (Chronicle); the strip plays behind it.
	var width := _stage.size.x
	_banner.position.x = -width
	var intro := create_tween().set_parallel()
	intro.tween_property(_dim, "color:a", DIM_ALPHA, BANNER_SECONDS)
	intro.tween_property(_banner, "position:x", 0.0, BANNER_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await intro.finished

	_strip.modulate.a = 1.0
	var show_frames := create_tween()
	for i in int(strip.frames):
		show_frames.tween_callback(_show_frame.bind(frame, i))
		show_frames.tween_interval(1.0 / strip.fps)
	show_frames.tween_interval(HOLD_SECONDS)
	await show_frames.finished

	_stage.position = Vector2.ZERO
	var outro := create_tween().set_parallel()
	outro.tween_property(_dim, "color:a", 0.0, BANNER_SECONDS)
	outro.tween_property(_strip, "modulate:a", 0.0, BANNER_SECONDS)
	outro.tween_property(_banner, "position:x", width, BANNER_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await outro.finished
	hide()


func _show_frame(frame: AtlasTexture, index: int) -> void:
	frame.region.position.x = index * frame.region.size.x
	_stage.position = Vector2.ZERO
	if not IMPACT_FRAMES.has(index):
		return
	_stage.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * SHAKE_PIXELS
	if index == IMPACT_FRAMES[0]:
		_flash.color.a = FLASH_ALPHA
		create_tween().tween_property(_flash, "color:a", 0.0, 0.2)
