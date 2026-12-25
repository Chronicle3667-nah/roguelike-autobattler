class_name HubNpc
extends Node2D
## An indoor keeper (Indoor NPCs reference sheet): a 48 x 48 art px sprite
## shown at 2x, feet on the room floor (this node's y 0). Idles in a 6-frame
## loop at 8 fps, turns to face the summoner, and plays its talk loop for a
## moment when talked to. A flavour NPC also shows a line in a speech bubble.

const ART := "res://Sprites/Characters/"
const FRAMES := 6
const FPS := 8.0
const SCALE := 2.0
const TALK_SECONDS := 2.4
const BUBBLE_SECONDS := 4.0

var npc_name := ""
## Lines said in a bubble (one at random); empty for a station NPC.
var lines: PackedStringArray = []
## The summoner's x in the room, to face them.
var player_x := 0.0

var _idle: Texture2D
var _talk: Texture2D
var _time := 0.0
var _talking := 0.0
var _bubble: Label
var _bubble_left := 0.0
var _last_line := -1


func setup(id: String, display_name: String, flavour: PackedStringArray = []) -> void:
	npc_name = display_name
	lines = flavour
	_idle = load(ART + "npc_%s_idle.png" % id)
	_talk = load(ART + "npc_%s_talk.png" % id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_time = randf() * 2.0
	_bubble = Label.new()
	_bubble.visible = false
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.custom_minimum_size.x = 260.0
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble.add_theme_color_override(&"font_color", Color("#3a2618"))
	_bubble.add_theme_font_size_override(&"font_size", 12)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#f2ebda")
	box.border_color = Color("#5a3a24")
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(8.0)
	_bubble.add_theme_stylebox_override(&"normal", box)
	_bubble.z_index = 5
	add_child(_bubble)


## Talking: plays the talk loop; a flavour NPC returns the line it says.
func talk() -> String:
	_talking = TALK_SECONDS
	if lines.is_empty():
		return ""
	var index := randi() % lines.size()
	if lines.size() > 1 and index == _last_line:
		index = (index + 1) % lines.size()
	_last_line = index
	_bubble.text = lines[index]
	_bubble.reset_size()
	_bubble.visible = true
	_bubble_left = BUBBLE_SECONDS
	return lines[index]


func _process(delta: float) -> void:
	_time += delta
	_talking = maxf(0.0, _talking - delta)
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			_bubble.visible = false
		# Centred over the head (its size settles a frame after the text).
		_bubble.position = Vector2(-_bubble.size.x / 2.0, -96.0 - _bubble.size.y)
	queue_redraw()


func _draw() -> void:
	var sheet := _talk if _talking > 0.0 and _talk else _idle
	if sheet == null:
		return
	var frame := int(_time * FPS) % FRAMES
	var size := 48.0 * SCALE
	# The art faces right; turn toward the summoner.
	var facing := -1.0 if player_x < position.x - 4.0 else 1.0
	draw_texture_rect_region(sheet, Rect2(Vector2(-size / 2.0 * facing, -size), Vector2(size * facing, size)), Rect2(48.0 * frame, 0, 48, 48))
