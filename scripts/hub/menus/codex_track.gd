class_name CodexTrack
extends Control
## The Research Center's "seen" bar (Chronicle 2026-12-24): a brass track
## filling with ink-red as monsters are seen, up to the last milestone, with
## a wax seal at each milestone (pressed once reached) and its count and
## Essence reward under it.

const SEAL_ON := preload("res://Sprites/UI/study/seal_on.png")
const SEAL_OFF := preload("res://Sprites/UI/study/seal_off.png")
const ESSENCE := preload("res://Sprites/UI/icons/essence.png")
const INK := Color("#231814")
const TRACK_Y := 16.0
const PAD := 14.0

var seen := 0
var milestones: Array = []
var rewards: Array = []
var claimed := 0


func _ready() -> void:
	custom_minimum_size.y = 58.0


func _draw() -> void:
	if milestones.is_empty():
		return
	var font := get_theme_default_font()
	var text_size := TextScale.size(12)
	var top: float = milestones[-1]
	var width := size.x - PAD * 2.0
	var track := Rect2(PAD, TRACK_Y - 4.0, width, 8.0)
	draw_rect(track.grow(1.0), INK)
	draw_rect(track, Color("#d8c39a"))
	var fill := clampf(float(seen) / top, 0.0, 1.0)
	draw_rect(Rect2(track.position, Vector2(width * fill, track.size.y)), Color("#a8322c"))
	draw_rect(Rect2(track.position, Vector2(width * fill, 2.0)), Color("#d85a4c"))
	for i in milestones.size():
		var x := PAD + width * float(milestones[i]) / top
		var done := i < claimed
		var seal: Texture2D = SEAL_ON if done else SEAL_OFF
		draw_texture(seal, Vector2(x, TRACK_Y) - seal.get_size() / 2.0)
		var label := "%d" % milestones[i]
		var reward := "+%d" % rewards[i]
		var color := INK if done else Color(INK, 0.55)
		var label_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var reward_w := font.get_string_size(reward, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var icon_size := ESSENCE.get_size() * (text_size / ESSENCE.get_size().y)
		var total := label_w + 6.0 + icon_size.x + 2.0 + reward_w
		var x0 := clampf(x - total / 2.0, 0.0, size.x - total)
		var base := TRACK_Y + 12.0 + text_size
		draw_string(font, Vector2(x0, base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
		draw_texture_rect(ESSENCE, Rect2(Vector2(x0 + label_w + 6.0, base - icon_size.y + 2.0), icon_size), false, Color(1, 1, 1, 1.0 if done else 0.55))
		draw_string(font, Vector2(x0 + label_w + 8.0 + icon_size.x, base), reward, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
