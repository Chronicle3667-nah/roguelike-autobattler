class_name MapNodeView
extends Control
## One node on the campaign map, drawn in its GDD color with a placeholder
## icon (simple shapes and letters until icon art exists).
## States: reachable nodes pulse softly, visited nodes turn gray with a check
## mark, unreachable nodes stay in color at 45% opacity.
## Hover shows the tooltip; on touch screens a long press shows the same text.
## Mutant elites get a purple ring and a 🧬 badge.

signal selected
signal info_requested(text: String)

enum State { REACHABLE, VISITED, UNREACHABLE, LEGEND }

## GDD "Node colors and icons".
const TYPE_COLORS := {
	MapNode.Type.BATTLE: Color("#D64545"),
	MapNode.Type.ELITE: Color("#8B4FD1"),
	MapNode.Type.BOSS: Color("#8B1E2D"),
	MapNode.Type.EVENT: Color("#3B82D6"),
	MapNode.Type.SHOP: Color("#E0A526"),
	MapNode.Type.TREASURE: Color("#F08C2E"),
	MapNode.Type.REST: Color("#3DAA5C"),
	# Not in the GDD color table (★ icon only): magenta, apart from the
	# shop's gold and the elite's purple.
	MapNode.Type.MYTHIC_TRIAL: Color("#C24FA0"),
}
const VISITED_COLOR := Color(0.45, 0.45, 0.47)
## Ink landmarks on the parchment map (Chronicle 2026-12-23,
## tools/make_map.py).
const LANDMARKS := {
	MapNode.Type.BATTLE: preload("res://Sprites/UI/map/node_battle.png"),
	MapNode.Type.ELITE: preload("res://Sprites/UI/map/node_elite.png"),
	MapNode.Type.BOSS: preload("res://Sprites/UI/map/node_boss.png"),
	MapNode.Type.EVENT: preload("res://Sprites/UI/map/node_event.png"),
	MapNode.Type.SHOP: preload("res://Sprites/UI/map/node_shop.png"),
	MapNode.Type.TREASURE: preload("res://Sprites/UI/map/node_treasure.png"),
	MapNode.Type.REST: preload("res://Sprites/UI/map/node_rest.png"),
	MapNode.Type.MYTHIC_TRIAL: preload("res://Sprites/UI/map/node_mythic.png"),
}
const TICK := preload("res://Sprites/UI/map/tick.png")
## Visited landmarks fade to a dry ink tone.
const VISITED_TINT := Color(0.7, 0.62, 0.52)
const UNREACHABLE_ALPHA := 0.45
const LONG_PRESS_SECONDS := 0.5

var type: MapNode.Type = MapNode.Type.BATTLE
var state: State = State.UNREACHABLE
var mutant := false

var _pulse := 0.0
var _press_time := -1.0
var _long_pressed := false


func setup(node_type: MapNode.Type, node_state: State, info: String) -> void:
	type = node_type
	state = node_state
	tooltip_text = info
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if state == State.REACHABLE else Control.CURSOR_ARROW
	modulate.a = UNREACHABLE_ALPHA if state == State.UNREACHABLE else 1.0
	set_process(state == State.REACHABLE)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, 1.6)
	if _press_time >= 0.0:
		_press_time += delta
		if _press_time >= LONG_PRESS_SECONDS and not _long_pressed:
			_long_pressed = true
			info_requested.emit(tooltip_text)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if state == State.LEGEND:
		return
	if event is InputEventScreenTouch:
		# Long press shows the info instead of entering the node.
		if event.pressed:
			_press_time = 0.0
			_long_pressed = false
			set_process(true)
		else:
			if not _long_pressed:
				selected.emit()
			_press_time = -1.0
			set_process(state == State.REACHABLE)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# Any node opens the node panel; only reachable ones can be entered.
		selected.emit()
		accept_event()


func _draw() -> void:
	var tex: Texture2D = LANDMARKS[type]
	if state == State.LEGEND:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
		return
	var center := size / 2.0
	# The landmark is drawn at its own pixel size (2x art), centred.
	var tex_size := tex.get_size()
	var top_left := center - tex_size / 2.0
	var tint := Color.WHITE
	if state == State.REACHABLE:
		# A soft glow in the node's colour under it, and a small bob.
		var t := sin(_pulse / 1.6 * TAU) * 0.5 + 0.5
		var glow: Color = TYPE_COLORS[type]
		var foot := center + Vector2(0, tex_size.y * 0.36)
		for i in 3:
			var r := tex_size.x * (0.42 + i * 0.1) + t * 4.0
			draw_set_transform(foot, 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, r, Color(glow, (0.22 - i * 0.06) + t * 0.12))
		draw_set_transform(Vector2.ZERO)
		draw_circle(center, tex_size.x * 0.5 + t * 3.0, Color(glow, 0.08 + t * 0.08))
		top_left.y -= 2.0 + t * 2.0
	elif state == State.VISITED:
		tint = VISITED_TINT
	draw_texture_rect(tex, Rect2(top_left, tex_size), false, tint)
	if state == State.VISITED:
		draw_texture(TICK, center + Vector2(tex_size.x * 0.1, -tex_size.y * 0.15))
	if mutant and state != State.VISITED:
		var radius := minf(size.x, size.y) / 2.0
		draw_arc(center, radius + 3.0, 0, TAU, 40, MutationMark.COLOR, 3.0)
		MutationMark.draw_icon(self, center + Vector2(radius * 0.6, -radius * 0.5), 18)


## The flat coloured circles from before the parchment map (unused).
func _draw_old() -> void:
	var center := size / 2.0
	var radius := minf(size.x, size.y) / 2.0 - 4.0
	var color: Color = VISITED_COLOR if state == State.VISITED else TYPE_COLORS[type]
	if state == State.REACHABLE:
		# Soft pulsing glow in the node's own color.
		var t := sin(_pulse / 1.6 * TAU) * 0.5 + 0.5
		draw_circle(center, radius + 2.0 + t * 5.0, Color(color, 0.25 + t * 0.25))
	draw_circle(center, radius, color)
	draw_arc(center, radius, 0, TAU, 32, color.lightened(0.35), 2.0)
	if state == State.VISITED:
		_draw_check(center, radius)
	else:
		_draw_icon(center, radius * 0.55)
	if mutant and state != State.VISITED:
		draw_arc(center, radius + 3.0, 0, TAU, 40, MutationMark.COLOR, 4.0)
		MutationMark.draw_icon(self, center + Vector2(radius * 0.55, -radius * 0.45), 18)


func _draw_check(c: Vector2, r: float) -> void:
	var points := PackedVector2Array([c + Vector2(-0.45, 0.0) * r, c + Vector2(-0.12, 0.35) * r, c + Vector2(0.5, -0.35) * r])
	draw_polyline(points, Color.WHITE, 4.0)


## Placeholder icons from the GDD list, built from simple shapes.
func _draw_icon(c: Vector2, s: float) -> void:
	var white := Color.WHITE
	match type:
		MapNode.Type.BATTLE:  # crossed swords
			draw_line(c + Vector2(-s, -s), c + Vector2(s, s), white, 3.0)
			draw_line(c + Vector2(s, -s), c + Vector2(-s, s), white, 3.0)
			draw_line(c + Vector2(-s * 0.9, s * 0.4), c + Vector2(-s * 0.4, s * 0.9), white, 3.0)
			draw_line(c + Vector2(s * 0.9, s * 0.4), c + Vector2(s * 0.4, s * 0.9), white, 3.0)
		MapNode.Type.ELITE:  # horned skull
			draw_circle(c + Vector2(0, s * 0.1), s * 0.65, white)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.2), c + Vector2(-s, -s), c + Vector2(-s * 0.2, -s * 0.5)]), white)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.55, -s * 0.2), c + Vector2(s, -s), c + Vector2(s * 0.2, -s * 0.5)]), white)
			draw_circle(c + Vector2(-s * 0.25, 0), s * 0.15, TYPE_COLORS[type])
			draw_circle(c + Vector2(s * 0.25, 0), s * 0.15, TYPE_COLORS[type])
		MapNode.Type.BOSS:  # crown
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s, s * 0.6), c + Vector2(-s, -s * 0.5), c + Vector2(-s * 0.5, 0),
				c + Vector2(0, -s * 0.8), c + Vector2(s * 0.5, 0), c + Vector2(s, -s * 0.5), c + Vector2(s, s * 0.6)]), Color(1, 0.85, 0.3))
		MapNode.Type.EVENT:
			_draw_letter(c, s, "?")
		MapNode.Type.SHOP:  # coin bag
			draw_circle(c + Vector2(0, s * 0.2), s * 0.75, white)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.35, -s * 0.9), c + Vector2(s * 0.35, -s * 0.9), c + Vector2(0, -s * 0.45)]), white)
			_draw_letter(c + Vector2(0, s * 0.2), s * 0.75, "$", TYPE_COLORS[type])
		MapNode.Type.TREASURE:  # chest
			draw_rect(Rect2(c + Vector2(-s, -s * 0.5), Vector2(s * 2, s * 1.3)), white)
			draw_line(c + Vector2(-s, -s * 0.05), c + Vector2(s, -s * 0.05), TYPE_COLORS[type], 2.0)
			draw_rect(Rect2(c + Vector2(-s * 0.15, -s * 0.2), Vector2(s * 0.3, s * 0.35)), TYPE_COLORS[type])
		MapNode.Type.MYTHIC_TRIAL:  # ★
			var star := PackedVector2Array()
			for i in 10:
				var radius := s * (1.05 if i % 2 == 0 else 0.45)
				var angle := -PI / 2.0 + i * PI / 5.0
				star.append(c + Vector2(cos(angle), sin(angle)) * radius)
			draw_colored_polygon(star, white)
		MapNode.Type.REST:  # campfire
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, s * 0.5), c + Vector2(0, -s), c + Vector2(s * 0.5, s * 0.5)]), Color(1, 0.85, 0.3))
			draw_line(c + Vector2(-s, s * 0.8), c + Vector2(s, s * 0.5), white, 3.0)
			draw_line(c + Vector2(-s, s * 0.5), c + Vector2(s, s * 0.8), white, 3.0)


func _draw_letter(c: Vector2, s: float, letter: String, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	var font_size := int(s * 2.0)
	var text_size := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	draw_string(font, c + Vector2(-text_size.x / 2.0, text_size.y * 0.3), letter, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, color)
