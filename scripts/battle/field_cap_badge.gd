class_name FieldCapBadge
extends Node2D
## Field cap counter on the field itself (like other autobattlers), in the
## left margin between the player's two rows, during Preparation: "count / cap" in big pixel digits. Green with room, gold
## when exactly full, red if over. Flashes red with a small shake when a
## drag is refused, and pulses with "+N" when the leader's level raises the
## cap. Placeholder drawing until a UI asset exists.

const SIZE := Vector2(52, 58)
const ROOM_COLOR := Color("#5fd35f")
const FULL_COLOR := Color("#f2c14e")
const OVER_COLOR := Color("#e05050")
const DIGIT_SIZE := 24

var count := 0
var cap := 0
## 0..1, the red flash after a refused drag.
var _flash := 0.0
## 0..1, the pulse after the cap went up, and by how much.
var _pulse := 0.0
var _gain := 0
var _shown := false


## Updates the numbers; a higher cap than last time pulses "+N".
func set_counts(new_count: int, new_cap: int) -> void:
	if _shown and new_cap > cap:
		_gain = new_cap - cap
		_pulse = 1.0
		var tween := create_tween()
		tween.tween_method(_set_pulse, 1.0, 0.0, 1.2)
	count = new_count
	cap = new_cap
	_shown = true
	queue_redraw()


## A bench monster was dragged while the field is full.
func flash_full() -> void:
	var tween := create_tween()
	tween.tween_method(_set_flash, 1.0, 0.0, 0.6)
	var home := position
	var shake := create_tween()
	for offset in [6.0, -6.0, 4.0, -4.0, 0.0]:
		shake.tween_property(self, "position", home + Vector2(offset, 0), 0.04)


func is_full() -> bool:
	return count >= cap


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _set_pulse(value: float) -> void:
	_pulse = value
	queue_redraw()


func _color() -> Color:
	if count > cap:
		return OVER_COLOR
	return FULL_COLOR if count == cap else ROOM_COLOR


func _draw() -> void:
	var color := _color().lerp(OVER_COLOR, _flash)
	var grow := 1.0 + 0.15 * _pulse
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(grow, grow))
	var rect := Rect2(-SIZE / 2.0, SIZE)
	draw_rect(rect, Color(0.08, 0.07, 0.1, 0.85))
	draw_rect(rect, color, false, 3.0)
	if _flash > 0.0:
		draw_rect(rect, Color(OVER_COLOR, 0.35 * _flash))
	var font := StreetFront.pixel_font()
	# Two-figure "team" glyph above the numbers.
	var icon := Vector2(0, -15)
	for dx in [-7.0, 7.0]:
		draw_circle(icon + Vector2(dx, -5), 4.0, color)
		draw_rect(Rect2(icon + Vector2(dx - 6, 0), Vector2(12, 8)), color)
	# Big digits; two-digit counts drop to the font's base size to fit.
	var text := "%d/%d" % [count, cap]
	var digits := DIGIT_SIZE if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, DIGIT_SIZE).x <= SIZE.x - 6 else DIGIT_SIZE / 2
	draw_string(font, Vector2(-SIZE.x / 2.0, 22), text, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, digits, color)
	draw_set_transform(Vector2.ZERO)
	if _pulse > 0.0:
		draw_string(font, Vector2(-SIZE.x / 2.0, -SIZE.y / 2.0 - 8 - 20 * (1.0 - _pulse)), "+%d" % _gain, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, DIGIT_SIZE, Color(ROOM_COLOR, _pulse))
