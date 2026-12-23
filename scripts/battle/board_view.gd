class_name BoardView
extends Node2D
## Preparation board: draws the slots, shows the roster and enemy preview as
## tokens, and handles pointer input (drag to move or sell, click, hover,
## and dropping gear onto a monster). Single-pointer, so it works on mobile.

signal unit_hovered(unit: MonsterInstance)
signal unit_clicked(unit: MonsterInstance)
signal sell_requested(unit: MonsterInstance)
## A backpack drag ended. `gear` is a GearData, or an ItemData (Twist
## Serum, Graft Stone); `unit` is the own monster under the pointer, or null
## (the drop may still land on a HUD gear slot to combine).
signal gear_dropped(gear: Resource, unit: MonsterInstance)
## The pointer moved during a backpack drag (drag-to-combine preview).
signal gear_drag_moved(gear: Resource)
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
## Field cap counter left of the player's rows (Preparation only).
var _cap_badge := FieldCapBadge.new()
## Act battlefield (Chronicle 2026-12-23, trial): ground and slot tiles for
## the act's element (tools/make_fields.py). The ground covers the field,
## bench and leader spot.
const GROUND_RECT := Rect2(-900, -800, 1800, 1700)
var ground_texture: Texture2D
var slot_texture: Texture2D
var leader_texture: Texture2D
## Bench tray (Chronicle 2026-12-23, trial): the bench and the leader spot
## live in an arcane tray on top of the gate bar, a fixed size on screen
## whatever the camera does. Drawn here so the tokens sit in it; hidden in
## battle (the battle view shows the whole field down to the gate bar).
## Returns the screen rect the tray may use; its bottom is the gate bar top.
var tray_room: Callable = func() -> Rect2: return Rect2()
const TRAY_SLOT := 48.0
const TRAY_GAP := 6.0
const TRAY_LABEL := 0.0
const TRAY_SIDE := 14.0
const TRAY_TOP := 16.0
const TRAY_BOTTOM := 8.0
const TRAY_HEIGHT := TRAY_SLOT + TRAY_TOP + TRAY_BOTTOM
const TRAY_Z := 4
const TRAY_TOKEN_Z := 5
var _tray := Node2D.new()
var _tray_screen := Rect2()
var _tray_slot := TRAY_SLOT
var _tray_style := StyleBoxTexture.new()
var _tray_slot_tex: Texture2D = load("res://Sprites/UI/arcane/x2/bench_slot.png")
var _tray_leader_tex: Texture2D = load("res://Sprites/UI/arcane/x2/bench_leader.png")
## Leader spot in the leader's element (Chronicle 2026-12-23), glowing and
## with the act bar's element effect over it.
var _leader_element := -1
var _leader_fx := ActBanner.new()
var _glow_time := 0.0
var _tray_xf := Transform2D()
## "Field full" tooltip while a refused drag hovers the field, and after the drop.
var _full_tip := PanelContainer.new()
var _full_tip_time := 0.0
const FULL_TIP_SECONDS := 1.4


func _ready() -> void:
	set_field_element(RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE)
	_cap_badge.position = Vector2(_badge_x(), (BoardLayout.FRONT_Y + BoardLayout.BACK_Y) / 2.0)
	add_child(_cap_badge)
	_full_tip.theme_type_variation = &"PillPanel"
	_full_tip.z_index = 20
	_full_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_label := Label.new()
	tip_label.text = "Field full: level up your leader"
	# Text on the field keeps its size (Text size only scales info text).
	tip_label.add_theme_font_size_override(&"font_size", 12)
	tip_label.set_meta(TextScale.FIXED, true)
	tip_label.add_theme_color_override("font_color", FieldCapBadge.OVER_COLOR)
	_full_tip.add_child(tip_label)
	_full_tip.hide()
	add_child(_full_tip)
	_tray_style.texture = load("res://Sprites/UI/arcane/x2/bench_tray.png")
	_tray_style.set_texture_margin_all(24)
	_tray_style.texture_margin_top = 30
	_tray_style.texture_margin_bottom = 4
	_tray.z_index = TRAY_Z
	_tray.draw.connect(_draw_tray)
	add_child(_tray)
	_leader_fx.z_index = TRAY_TOKEN_Z + 1
	add_child(_leader_fx)


func _process(delta: float) -> void:
	_update_tray()
	if _full_tip_time > 0.0:
		_full_tip_time -= delta
		if _full_tip_time <= 0.0 and not _over_full_field():
			_full_tip.hide()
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
			_fit_tray_token(unit, token)
		token.can_evolve = roster.can_evolve(unit)
		token.refresh()
	_cap_badge.set_counts(roster.field_count(), roster.field_cap)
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
		# The tray hides in battle, and its monsters with it.
		_tokens[unit].visible = not in_battle
	for token in _enemy_tokens:
		token.visible = not in_battle
	_cap_badge.visible = not in_battle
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


## Screen rect of an own monster's token (drag-to-combine outline).
func token_screen_rect(unit: MonsterInstance) -> Rect2:
	var xf := get_global_transform_with_canvas()
	var radius := BoardLayout.SLOT_RADIUS * xf.get_scale().x
	return Rect2(xf * _tokens[unit].position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## The short bright flash of a monster whose gear was just combined.
func flash_unit(unit: MonsterInstance) -> void:
	if not _tokens.has(unit):
		return
	var token: MonsterToken = _tokens[unit]
	token.modulate = Color(2.2, 2.0, 1.3)
	token.create_tween().tween_property(token, "modulate", Color.WHITE, 0.45)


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
			_drag_ghost.draw_circle(Vector2.ZERO, 8, MutationMark.COLOR if gear is ItemData else Color(0.9, 0.75, 0.3)))
	_drag_ghost.position = get_global_mouse_position()
	_drag_ghost.queue_redraw()


func _input(event: InputEvent) -> void:
	# Releases are caught in _input so a drag ending over the HUD still resolves.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _drag_gear:
			var target := unit_at(get_global_mouse_position())
			var gear := _drag_gear
			_cancel_drag()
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
			gear_drag_moved.emit(_drag_gear)
		elif _pressed_unit:
			if not _dragging and event.position.distance_to(_press_position) > DRAG_THRESHOLD:
				_dragging = true
				unit_hovered.emit(null)
				if _blocked_by_cap():
					_cap_badge.flash_full()
				queue_redraw()
			if _dragging:
				_tokens[_pressed_unit].position = get_global_mouse_position()
				_tokens[_pressed_unit].z_index = TRAY_TOKEN_Z + 2
				_tokens[_pressed_unit].scale = Vector2.ONE
				_update_full_tip()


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
	_full_tip_time = 0.0
	_full_tip.hide()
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
		elif _full_tip.visible:
			# Refused by the field cap: the tooltip stays a moment.
			_full_tip_time = FULL_TIP_SECONDS
	if _full_tip_time <= 0.0:
		_full_tip.hide()
	refresh()


## True while a monster from outside the field is dragged and the field is full.
## The badge sits in the field's left margin, its right side just clear of
## the first slots.
static func _badge_x() -> float:
	var margin_right := BoardLayout.slot_position(GameEnums.Zone.FRONT, 0).x - BoardLayout.SLOT_RADIUS - 6.0
	return margin_right - FieldCapBadge.SIZE.x / 2.0


## Field width the camera must fit (the badge is inside it).
static func needed_width() -> float:
	return BoardLayout.FIELD_RECT.size.x + 24.0


func _blocked_by_cap() -> bool:
	if not _dragging or _pressed_unit == null:
		return false
	var on_field := _pressed_unit.zone == GameEnums.Zone.FRONT or _pressed_unit.zone == GameEnums.Zone.BACK
	return not on_field and roster.field_count() >= roster.field_cap


## The pointer is over an empty field slot that the cap refuses.
func _over_full_field() -> bool:
	if not _blocked_by_cap():
		return false
	var slot := BoardLayout.slot_at(get_global_mouse_position(), roster.bench_size)
	return not slot.is_empty() and (slot[0] == GameEnums.Zone.FRONT or slot[0] == GameEnums.Zone.BACK) and roster.at(slot[0], slot[1]) == null


func _update_full_tip() -> void:
	if _over_full_field():
		_full_tip_time = 0.0
		_full_tip.show()
		_full_tip.reset_size()
		_full_tip.position = get_global_mouse_position() - global_position + Vector2(-_full_tip.size.x / 2.0, -BoardLayout.SLOT_RADIUS - _full_tip.size.y - 8.0)
	elif _full_tip_time <= 0.0:
		_full_tip.hide()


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


func set_field_element(element: GameEnums.Element, ground_override: Texture2D = null) -> void:
	var name: String = ActBanner.NAMES[element]
	ground_texture = ground_override if ground_override else load("res://Sprites/UI/fields/%s_ground.png" % name)
	slot_texture = load("res://Sprites/UI/fields/%s_slot.png" % name)
	leader_texture = load("res://Sprites/UI/fields/%s_leader.png" % name)
	queue_redraw()


func _draw() -> void:
	var radius := BoardLayout.SLOT_RADIUS
	var field := BoardLayout.FIELD_RECT
	# Ground, kept to its aspect and cropped to cover the area.
	if ground_texture:
		var tex_size := ground_texture.get_size()
		var scale := maxf(GROUND_RECT.size.x / tex_size.x, GROUND_RECT.size.y / tex_size.y)
		var drawn := tex_size * scale
		var src := Rect2((drawn - GROUND_RECT.size) / 2.0 / scale, GROUND_RECT.size / scale)
		draw_texture_rect_region(ground_texture, GROUND_RECT, src)
	# The enemy half sits a little darker than yours.
	draw_rect(Rect2(GROUND_RECT.position, Vector2(GROUND_RECT.size.x, -GROUND_RECT.position.y)), Color(0, 0, 0, 0.18))
	draw_line(Vector2(field.position.x, 0), Vector2(field.end.x, 0), Color(1, 1, 1, 0.15), 2.0)
	if not interactive:
		return
	var font := ThemeDB.fallback_font
	for team in [GameEnums.Team.PLAYER, GameEnums.Team.ENEMY]:
		for i in Roster.FIELD_ROW_SIZE:
			_draw_slot(BoardLayout.slot_position(GameEnums.Zone.FRONT, i, team), radius, Color(0.9, 0.5, 0.3, 0.5))
			_draw_slot(BoardLayout.slot_position(GameEnums.Zone.BACK, i, team), radius, Color(0.4, 0.7, 1.0, 0.5))
	_draw_wanted_row(radius)
	_draw_full_tint(radius)
	if roster.special_slot_unlocked:
		_draw_slot(BoardLayout.slot_position(GameEnums.Zone.LEADER_SLOT_A, 0), radius, Color(1, 0.85, 0.3, 0.8))
		_draw_slot(BoardLayout.slot_position(GameEnums.Zone.LEADER_SLOT_B, 0), radius, Color(1, 0.85, 0.3, 0.8))
	# Row labels sit just above each row, inside the field.
	# Row labels start over the first slot, leaving the left margin to the
	# field cap badge.
	var label_x := BoardLayout.slot_position(GameEnums.Zone.FRONT, 0).x - radius
	var label_dy := -radius - 6
	draw_string(font, Vector2(label_x, BoardLayout.FRONT_Y + label_dy), "FRONTLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.9, 0.6, 0.4))
	draw_string(font, Vector2(label_x, BoardLayout.BACK_Y + label_dy), "BACKLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.5, 0.75, 1.0))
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


## While a refused drag is held, the empty field slots get a red tint.
func _draw_full_tint(radius: float) -> void:
	if not _blocked_by_cap():
		return
	for zone in [GameEnums.Zone.FRONT, GameEnums.Zone.BACK]:
		for i in Roster.FIELD_ROW_SIZE:
			if roster.at(zone, i) == null:
				var center := BoardLayout.slot_position(zone, i)
				draw_rect(Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), Color(FieldCapBadge.OVER_COLOR, 0.3))
				draw_rect(Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), FieldCapBadge.OVER_COLOR, false, 2.0)


func _draw_slot(center: Vector2, radius: float, color: Color) -> void:
	var rect := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	if slot_texture:
		# Gold-rimmed tile for the leader spots; the row tint stays as a faint wash.
		# Inset marks cut into the ground; the row colour stays as a faint wash.
		draw_texture_rect(leader_texture if color.r > 0.95 and color.g > 0.8 else slot_texture, rect, false)
		draw_rect(rect.grow(-4), Color(color, 0.08))
		return
	draw_rect(rect, color, false, 2.0)


## Bench tray layout: places it on the gate bar, works out where its sockets
## are in the world for this camera, and keeps tray monsters screen-sized.
func _update_tray() -> void:
	var room: Rect2 = tray_room.call()
	var shown := interactive and roster != null and room.size.x > 0.0
	_tray.visible = shown
	var leader := roster.leader() if roster else null
	_leader_fx.visible = shown and leader != null
	if not shown:
		return
	_glow_time += get_process_delta_time()
	_tray.queue_redraw()
	if leader and int(leader.data.element) != _leader_element:
		_leader_element = int(leader.data.element)
		_tray_leader_tex = load("res://Sprites/UI/arcane/x2/leader_%s.png" % ActBanner.NAMES[leader.data.element])
		_leader_fx.element = leader.data.element
	var count := roster.bench_size
	var slot := TRAY_SLOT
	var fixed := TRAY_SIDE * 2.0 + TRAY_LABEL + TRAY_GAP * 2.0
	var width := fixed + (count + 1) * (slot + TRAY_GAP)
	if width > room.size.x:
		slot = (room.size.x - fixed) / (count + 1) - TRAY_GAP
		width = room.size.x
	var rect := Rect2(room.position.x + (room.size.x - width) / 2.0, room.end.y - TRAY_HEIGHT, width, TRAY_HEIGHT)
	var xf := get_global_transform_with_canvas()
	if rect == _tray_screen and xf == _tray_xf and BoardLayout.bench_world.size() == count:
		return
	_tray_screen = rect
	_tray_slot = slot
	_tray_xf = xf
	var inv := xf.affine_inverse()
	var y := rect.position.y + TRAY_TOP + slot / 2.0
	var x0 := rect.position.x + TRAY_SIDE + TRAY_LABEL + slot / 2.0
	var bench: Array[Vector2] = []
	for i in count:
		bench.append(inv * Vector2(x0 + i * (slot + TRAY_GAP), y))
	BoardLayout.bench_world = bench
	BoardLayout.leader_bench_world = inv * Vector2(rect.end.x - TRAY_SIDE - slot / 2.0, y)
	# The element effect over the Leader spot, screen-sized like the tray.
	var fx_rect := Rect2(Vector2(rect.end.x - TRAY_SIDE - slot - 4.0, y - slot / 2.0 - 4.0), Vector2(slot + 8.0, slot + 8.0))
	_leader_fx.position = inv * fx_rect.position
	_leader_fx.scale = Vector2.ONE / maxf(xf.get_scale().x, 0.01)
	_leader_fx.size = fx_rect.size
	_leader_fx.band_override = Rect2(Vector2.ZERO, fx_rect.size)
	for unit: MonsterInstance in _tokens:
		if not (_dragging and unit == _pressed_unit):
			_tokens[unit].position = BoardLayout.slot_position(unit.zone, unit.slot_index)
			_fit_tray_token(unit, _tokens[unit])
	_tray.queue_redraw()
	queue_redraw()


func _fit_tray_token(unit: MonsterInstance, token: MonsterToken) -> void:
	if unit.is_on_field():
		token.scale = Vector2.ONE
		token.z_index = 0
		return
	var zoom := get_global_transform_with_canvas().get_scale().x
	token.scale = Vector2.ONE * (_tray_slot / (BoardLayout.SLOT_RADIUS * 2.0)) / maxf(zoom, 0.01)
	token.z_index = TRAY_TOKEN_Z


func _draw_tray() -> void:
	# Drawn in screen pixels, so the 2x kit stays crisp at any zoom.
	_tray.draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
	_tray.draw_style_box(_tray_style, _tray_screen)
	var y := _tray_screen.position.y + TRAY_TOP
	var size := Vector2(_tray_slot, _tray_slot)
	var x := _tray_screen.position.x + TRAY_SIDE + TRAY_LABEL
	for i in roster.bench_size:
		_tray.draw_texture_rect(_tray_slot_tex, Rect2(Vector2(x + i * (_tray_slot + TRAY_GAP), y), size), false)
	var leader_x := _tray_screen.end.x - TRAY_SIDE - _tray_slot
	var leader_rect := Rect2(Vector2(leader_x, y), size)
	if _leader_element >= 0:
		# A soft pulsing glow in the element's colour behind the spot.
		var glow: Color = ActBanner.FX[_leader_element][0]
		var pulse := 0.55 + 0.45 * sin(_glow_time * 3.0)
		for i in 4:
			_tray.draw_rect(leader_rect.grow(2.0 + i * 2.0), Color(glow, (0.16 - i * 0.035) * pulse))
	_tray.draw_texture_rect(_tray_leader_tex, leader_rect, false)
	# A thin silver divider between the bench and the leader spot.
	var div_x := leader_x - TRAY_GAP
	_tray.draw_line(Vector2(div_x, y + 4), Vector2(div_x, y + _tray_slot - 4), Color("#5a698a"), 2.0)


## Height of the tray on screen (the prep camera keeps the field above it).
static func tray_height() -> float:
	return TRAY_HEIGHT
