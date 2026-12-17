class_name BoardView
extends Node2D
## Preparation board: draws the slots, shows the roster and enemy preview as
## tokens, and handles pointer input (drag to move or sell, click, hover,
## and dropping gear onto a monster). Single-pointer, so it works on mobile.

signal unit_hovered(unit: MonsterInstance)
signal unit_clicked(unit: MonsterInstance)
signal sell_requested(unit: MonsterInstance)
## `gear` is a GearData, or an ItemData (Twist Serum, Graft Stone).
signal gear_dropped(gear: Resource, unit: MonsterInstance)
signal board_changed

## Distance the pointer must move before a press becomes a drag.
const DRAG_THRESHOLD := 6.0
const PICK_RADIUS := 26.0

var roster: Roster
var interactive := true
## Returns true when a screen position is over the sell area (the gate bar).
var is_over_sell_area: Callable = func(_screen_pos: Vector2) -> bool: return false

var _tokens: Dictionary = {}  # MonsterInstance -> MonsterToken
var _enemy_tokens: Array[MonsterToken] = []
var _pressed_unit: MonsterInstance
var _press_position := Vector2.ZERO
var _dragging := false
var _drag_gear: Resource
var _drag_ghost: Node2D
var _hovered: MonsterInstance
## Touch: holding a monster without moving shows its info (desktop hover).
const LONG_PRESS_TIME := 0.45
var _pressed_enemy: MonsterInstance
var _press_time := 0.0
var _long_pressed := false


func _process(delta: float) -> void:
	var held := _pressed_unit if _pressed_unit else _pressed_enemy
	if held == null or _dragging or _long_pressed or not TouchSupport.is_touch():
		return
	_press_time += delta
	if _press_time >= LONG_PRESS_TIME:
		_long_pressed = true
		_hovered = held
		unit_hovered.emit(held)


func rebuild() -> void:
	for token in _tokens.values():
		token.queue_free()
	_tokens.clear()
	for unit in roster.units:
		var token := MonsterToken.new()
		add_child(token)
		token.setup(unit)
		_tokens[unit] = token
	refresh()


## Re-positions tokens and evolve markers after roster changes.
func refresh() -> void:
	for unit in roster.units:
		if not _tokens.has(unit):
			var token := MonsterToken.new()
			add_child(token)
			token.setup(unit)
			_tokens[unit] = token
	for unit in _tokens.keys():
		if not roster.units.has(unit):
			_tokens[unit].queue_free()
			_tokens.erase(unit)
	for unit: MonsterInstance in _tokens:
		var token: MonsterToken = _tokens[unit]
		if not (_dragging and unit == _pressed_unit):
			token.position = BoardLayout.slot_position(unit.zone, unit.slot_index)
		token.can_evolve = roster.can_evolve(unit)
		token.refresh()
	queue_redraw()


func show_enemies(wave: WaveData) -> void:
	for token in _enemy_tokens:
		token.queue_free()
	_enemy_tokens.clear()
	if wave == null:
		return
	for spawn in wave.living_enemies():
		var token := MonsterToken.new()
		token.is_elite = spawn.is_elite
		token.is_boss = spawn.is_boss
		token.hp_fraction = spawn.hp_fraction
		add_child(token)
		token.setup(spawn.instance, true)
		token.position = BoardLayout.slot_position(spawn.instance.zone, spawn.instance.slot_index, GameEnums.Team.ENEMY)
		_enemy_tokens.append(token)


## During battle the Arena shows fielded monsters, so hide their tokens.
func set_battle_mode(in_battle: bool) -> void:
	interactive = not in_battle
	for unit: MonsterInstance in _tokens:
		_tokens[unit].visible = not (in_battle and unit.is_on_field())
	for token in _enemy_tokens:
		token.visible = not in_battle
	_cancel_drag()
	queue_redraw()


func unit_at(world_pos: Vector2) -> MonsterInstance:
	var best: MonsterInstance = null
	var best_distance := PICK_RADIUS
	for unit: MonsterInstance in _tokens:
		var token: MonsterToken = _tokens[unit]
		if not token.visible:
			continue
		var distance := token.position.distance_to(world_pos)
		if distance < best_distance:
			best_distance = distance
			best = unit
	return best


## Enemy preview monster under the pointer (hover shows its info and gear).
func enemy_at(world_pos: Vector2) -> MonsterInstance:
	for token in _enemy_tokens:
		if token.visible and token.position.distance_to(world_pos) < PICK_RADIUS:
			return token.unit
	return null


func begin_gear_drag(gear: Resource) -> void:
	if not interactive:
		return
	_drag_gear = gear
	_drag_ghost = Node2D.new()
	_drag_ghost.z_index = 10
	add_child(_drag_ghost)
	_drag_ghost.draw.connect(func() -> void:
		var sprite := GearIcon.texture(gear, 2) if gear is GearData else null
		if sprite:
			_drag_ghost.draw_texture(sprite, -sprite.get_size() / 2.0)
		else:
			_drag_ghost.draw_circle(Vector2.ZERO, 8, MutationMark.COLOR if gear is ItemData else Color(0.9, 0.75, 0.3))
		_drag_ghost.draw_string(ThemeDB.fallback_font, Vector2(18, 4), gear.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12))
	_drag_ghost.position = get_global_mouse_position()
	_drag_ghost.queue_redraw()


func _input(event: InputEvent) -> void:
	# Releases are caught in _input so a drag ending over the HUD still resolves.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _drag_gear:
			# Not consumed: a release back on the backpack slot also counts
			# as a click there (selects the piece for combining).
			var target := unit_at(get_global_mouse_position())
			var gear := _drag_gear
			_cancel_drag()
			if target:
				gear_dropped.emit(gear, target)
		elif _pressed_unit:
			_release_unit(event.position)
			get_viewport().set_input_as_handled()
		elif _pressed_enemy:
			_pressed_enemy = null
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _drag_gear and _drag_ghost:
			_drag_ghost.position = get_global_mouse_position()
		elif _pressed_unit:
			if not _dragging and event.position.distance_to(_press_position) > DRAG_THRESHOLD:
				_dragging = true
				unit_hovered.emit(null)
				queue_redraw()
			if _dragging:
				_tokens[_pressed_unit].position = get_global_mouse_position()
				_tokens[_pressed_unit].z_index = 5


func _unhandled_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var unit := unit_at(get_global_mouse_position())
		_press_time = 0.0
		_long_pressed = false
		if TouchSupport.is_touch() and _hovered:
			# Touch has no "pointer left": a new press clears the shown info.
			_hovered = null
			unit_hovered.emit(null)
		if unit:
			_pressed_unit = unit
			_press_position = event.position
			_dragging = false
			get_viewport().set_input_as_handled()
		else:
			var enemy := enemy_at(get_global_mouse_position())
			if enemy:
				_pressed_enemy = enemy
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pressed_unit == null and _drag_gear == null:
		var unit := unit_at(get_global_mouse_position())
		if unit == null:
			unit = enemy_at(get_global_mouse_position())
		if unit != _hovered:
			_hovered = unit
			unit_hovered.emit(unit)


func _release_unit(screen_pos: Vector2) -> void:
	var unit := _pressed_unit
	var was_dragging := _dragging
	_pressed_unit = null
	_dragging = false
	queue_redraw()
	if _tokens.has(unit):
		_tokens[unit].z_index = 0
	if not was_dragging:
		if not _long_pressed:
			unit_clicked.emit(unit)
		return
	if is_over_sell_area.call(screen_pos) and not unit.is_leader:
		sell_requested.emit(unit)
	else:
		var slot := BoardLayout.slot_at(get_global_mouse_position(), roster.bench_size)
		if not slot.is_empty() and roster.place(unit, slot[0], slot[1]):
			board_changed.emit()
	refresh()


func _cancel_drag() -> void:
	if _drag_ghost:
		_drag_ghost.queue_free()
		_drag_ghost = null
	_drag_gear = null
	if _pressed_unit and _tokens.has(_pressed_unit):
		_tokens[_pressed_unit].z_index = 0
	_pressed_unit = null
	_dragging = false
	queue_redraw()


func _draw() -> void:
	var radius := BoardLayout.SLOT_RADIUS
	# Field halves.
	var field := BoardLayout.FIELD_RECT
	draw_rect(Rect2(field.position, Vector2(field.size.x, field.size.y / 2.0)), Color(0.35, 0.15, 0.15, 0.25))
	draw_rect(Rect2(field.position + Vector2(0, field.size.y / 2.0), Vector2(field.size.x, field.size.y / 2.0)), Color(0.15, 0.25, 0.35, 0.25))
	draw_line(Vector2(field.position.x, 0), Vector2(field.end.x, 0), Color(1, 1, 1, 0.2), 2.0)
	if not interactive:
		return
	var font := ThemeDB.fallback_font
	for team in [GameEnums.Team.PLAYER, GameEnums.Team.ENEMY]:
		for i in Roster.FIELD_ROW_SIZE:
			_draw_slot(BoardLayout.slot_position(GameEnums.Zone.FRONT, i, team), radius, Color(0.9, 0.5, 0.3, 0.5))
			_draw_slot(BoardLayout.slot_position(GameEnums.Zone.BACK, i, team), radius, Color(0.4, 0.7, 1.0, 0.5))
	_draw_wanted_row(radius)
	for i in roster.bench_size:
		_draw_slot(BoardLayout.slot_position(GameEnums.Zone.BENCH, i), radius, Color(0.7, 0.7, 0.7, 0.4))
	_draw_slot(BoardLayout.slot_position(GameEnums.Zone.LEADER_BENCH, 0), radius, Color(1, 0.85, 0.3, 0.6))
	if roster.special_slot_unlocked:
		_draw_slot(BoardLayout.slot_position(GameEnums.Zone.LEADER_SLOT_A, 0), radius, Color(1, 0.85, 0.3, 0.8))
		_draw_slot(BoardLayout.slot_position(GameEnums.Zone.LEADER_SLOT_B, 0), radius, Color(1, 0.85, 0.3, 0.8))
	# Row labels sit just above each row, inside the field.
	var label_x := BoardLayout.FIELD_RECT.position.x + 8
	var label_dy := -radius - 6
	draw_string(font, Vector2(label_x, BoardLayout.FRONT_Y + label_dy), "FRONTLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.9, 0.6, 0.4))
	draw_string(font, Vector2(label_x, BoardLayout.BACK_Y + label_dy), "BACKLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.5, 0.75, 1.0))
	var bench_x := BoardLayout.slot_position(GameEnums.Zone.BENCH, 0).x - radius
	var benched := roster.units.filter(func(u: MonsterInstance) -> bool: return u.zone == GameEnums.Zone.BENCH).size()
	draw_string(font, Vector2(bench_x, BoardLayout.BENCH_Y + label_dy), "BENCH %d/%d" % [benched, roster.bench_size], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.8, 0.8))
	draw_string(font, Vector2(field.position.x, 12), "Enemy side above", HORIZONTAL_ALIGNMENT_CENTER, field.size.x, 10, Color(1, 1, 1, 0.35))


## GDD readability: while a monster is dragged, the row its passive wants
## glows faintly.
func _draw_wanted_row(radius: float) -> void:
	if not _dragging or _pressed_unit == null or _pressed_unit.data.passive == null:
		return
	var row := _pressed_unit.data.passive.preferred_row
	if row == GameEnums.Row.NONE:
		return
	var zone := GameEnums.Zone.FRONT if row == GameEnums.Row.FRONT else GameEnums.Zone.BACK
	var first := BoardLayout.slot_position(zone, 0, GameEnums.Team.PLAYER)
	var last := BoardLayout.slot_position(zone, Roster.FIELD_ROW_SIZE - 1, GameEnums.Team.PLAYER)
	var color := Color(Readable.ROW_FRONT[1] if row == GameEnums.Row.FRONT else Readable.ROW_BACK[1])
	var band := Rect2(Vector2(minf(first.x, last.x) - radius - 6.0, first.y - radius - 6.0), Vector2(absf(last.x - first.x) + radius * 2.0 + 12.0, radius * 2.0 + 12.0))
	draw_rect(band, Color(color, 0.16))
	draw_rect(band, Color(color, 0.5), false, 2.0)


func _draw_slot(center: Vector2, radius: float, color: Color) -> void:
	draw_rect(Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), color, false, 2.0)
