class_name TeamShowcase
extends PanelContainer
## Team & backpack view's team (Chronicle 2026-12-23): a framed live picture
## of the board on the current act's ground, with its animated effects and
## props, the frontline and backline, and the bench with the leader spot
## below. The monsters play their idle animation like on the preparation
## screen; hovering one shows its info. View only.

## The bench sits in its own row here (there is no gate bar to put it on).
const BENCH_Y := 330.0
const BENCH_STEP := 60.0
const LEADER_X := 300.0
const SOCKET := 48.0
## World area the picture must show (field rows, special slots, bench).
## Just the two field rows and the bench tray (Chronicle 2026-12-23).
const VIEW := Rect2(-292, 62, 634, 306)
const ZOOM := 0.86

var _container := SubViewportContainer.new()
var _viewport := SubViewport.new()
var _world := Node2D.new()
var _camera := Camera2D.new()
var _fx := FieldFx.new()
## No act ground, effects or frame: just the slots, bench and monsters on a
## transparent box (the run end page; Chronicle 2026-12-23). Set before
## adding to the tree.
var plain := false
var _hits := Control.new()
var _roster: Roster
var _element: GameEnums.Element = GameEnums.Element.FIRE
var _ground: Texture2D
var _slot_tex: Texture2D
var _leader_slot_tex: Texture2D
var _tray_style := StyleBoxTexture.new()
var _bench_tex: Texture2D = load("res://Sprites/UI/arcane/x2/bench_slot.png")
var _socket_tex: Texture2D
var _tokens: Array[MonsterToken] = []


func _ready() -> void:
	if plain:
		add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	else:
		theme_type_variation = &"ArcaneTreeBox"
	_container.stretch = true
	_container.custom_minimum_size = (_view().size * ZOOM).floor()
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_viewport.transparent_bg = plain
	_viewport.handle_input_locally = false
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_container.add_child(_viewport)
	_viewport.add_child(_world)
	_world.draw.connect(_draw_world)
	_world.add_child(_fx)
	_world.add_child(_camera)
	_camera.position = _view().get_center()
	_tray_style.texture = load("res://Sprites/UI/arcane/x2/bench_tray.png")
	_tray_style.set_texture_margin_all(24)
	_tray_style.texture_margin_top = 30
	_tray_style.texture_margin_bottom = 4
	# Hover areas over the monsters, for their info tips (fills the same
	# rect as the picture).
	_hits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hits)
	_container.resized.connect(_fit)


func show_roster(roster: Roster) -> void:
	_roster = roster
	_element = RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE
	var name: String = ActBanner.NAMES[_element]
	_ground = load("res://Sprites/UI/fields/%s_ground.png" % name)
	_slot_tex = load("res://Sprites/UI/fields/%s_slot.png" % name)
	_leader_slot_tex = load("res://Sprites/UI/fields/%s_leader.png" % name)
	var leader := roster.leader()
	_socket_tex = load("res://Sprites/UI/arcane/x2/leader_%s.png" % ActBanner.NAMES[leader.data.element if leader else _element])
	if plain:
		_fx.hide()
	else:
		_fx.setup(_element)
	for token in _tokens:
		token.queue_free()
	_tokens.clear()
	for unit in roster.units:
		# The result page shows the benched leader big on its own.
		if plain and unit.zone == GameEnums.Zone.LEADER_BENCH:
			continue
		var token := MonsterToken.new()
		_world.add_child(token)
		token.setup(unit)
		token.position = _position(unit)
		token.can_evolve = roster.can_evolve(unit)
		token.refresh()
		token.z_index = 1
		if not unit.is_on_field():
			# Bench and leader spot: sized to their sockets.
			token.scale = Vector2.ONE * 0.85
		_tokens.append(token)
	_world.queue_redraw()
	_fit()


## Board position of a monster here: field slots as on the board, the bench
## and the leader spot in a row below.
func _position(unit: MonsterInstance) -> Vector2:
	match unit.zone:
		GameEnums.Zone.BENCH:
			return Vector2(_bench_x(unit.slot_index), BENCH_Y)
		GameEnums.Zone.LEADER_BENCH:
			return Vector2(LEADER_X, BENCH_Y)
	return BoardLayout.slot_position(unit.zone, unit.slot_index)


## The world area shown. The result page (plain, no leader spot) is
## centred on the rows and the bench alone (Chronicle 2026-12-23).
func _view() -> Rect2:
	if not plain:
		return VIEW
	var xs: Array[float] = [_bench_x(0), _bench_x(7)]
	for zone in [GameEnums.Zone.FRONT, GameEnums.Zone.BACK]:
		for i in Roster.FIELD_ROW_SIZE:
			xs.append(BoardLayout.slot_position(zone, i).x)
	var pad := BoardLayout.SLOT_RADIUS + 12.0
	var left: float = xs.min() - pad
	var right: float = xs.max() + pad
	return Rect2(left, VIEW.position.y, right - left, VIEW.size.y)


func _bench_x(index: int) -> float:
	var x := (index - 3.5) * BENCH_STEP - 20.0
	if plain:
		# Centred under the field rows (no leader spot on its right).
		var front := BoardLayout.slot_position(GameEnums.Zone.FRONT, 0).x
		var back := BoardLayout.slot_position(GameEnums.Zone.BACK, Roster.FIELD_ROW_SIZE - 1).x
		x += (front + back) / 2.0 + 20.0
	return x


func _fit() -> void:
	var size := _container.size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var view := _view()
	var zoom := minf(size.x / view.size.x, size.y / view.size.y)
	_camera.zoom = Vector2.ONE * zoom
	for child in _hits.get_children():
		child.queue_free()
	var xf := Transform2D(0.0, Vector2.ONE * zoom, 0.0, size / 2.0 - view.get_center() * zoom)
	for token in _tokens:
		var hit := Control.new()
		var side := BoardLayout.SLOT_RADIUS * 2.0 * zoom
		hit.position = xf * token.position - Vector2.ONE * side / 2.0
		hit.size = Vector2.ONE * side
		hit.mouse_filter = Control.MOUSE_FILTER_PASS
		RichTip.set_tip(hit, MonsterInfo.describe_bb(token.unit.data, token.unit))
		_hits.add_child(hit)


func _draw_world() -> void:
	if _ground == null or _roster == null:
		return
	if not plain:
		_world.draw_texture_rect(_ground, BoardView.GROUND_RECT, false)
	var r := BoardLayout.SLOT_RADIUS
	var size := Vector2(r, r) * 2.0
	for i in Roster.FIELD_ROW_SIZE:
		for zone in [GameEnums.Zone.FRONT, GameEnums.Zone.BACK]:
			_world.draw_texture_rect(_slot_tex, Rect2(BoardLayout.slot_position(zone, i) - Vector2(r, r), size), false)
	if _roster.special_slot_unlocked:
		for zone in [GameEnums.Zone.LEADER_SLOT_A, GameEnums.Zone.LEADER_SLOT_B]:
			_world.draw_texture_rect(_leader_slot_tex, Rect2(BoardLayout.slot_position(zone, 0) - Vector2(r, r), size), false)
	var half := SOCKET / 2.0
	if plain:
		# On the paper page: the bench in the same slot marks as the rows,
		# no tray (Chronicle 2026-12-23).
		for i in _roster.bench_size:
			_world.draw_texture_rect(_slot_tex, Rect2(Vector2(_bench_x(i) - half, BENCH_Y - half), Vector2(SOCKET, SOCKET)), false)
		return
	# Bench row in the arcane tray, with the leader's element socket.
	var left := _bench_x(0) - half - 14.0
	var tray := Rect2(left, BENCH_Y - half - 16.0, LEADER_X + half + 14.0 - left, SOCKET + 24.0)
	_world.draw_style_box(_tray_style, tray)
	for i in _roster.bench_size:
		_world.draw_texture_rect(_bench_tex, Rect2(Vector2(_bench_x(i) - half, BENCH_Y - half), Vector2(SOCKET, SOCKET)), false)
	_world.draw_texture_rect(_socket_tex, Rect2(Vector2(LEADER_X - half, BENCH_Y - half), Vector2(SOCKET, SOCKET)), false)
