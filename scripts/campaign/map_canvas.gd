class_name MapCanvas
extends Control
## Draws an act map: paths and color-coded nodes (GDD "Node colors and
## icons"). The boss is at the top middle and the empty starting node at the
## bottom middle (GDD round 7), with the player's summoner standing on the
## current node; it sits in a ScrollContainer for scrolling.

signal node_selected(node: MapNode)
## A click on the map away from the nodes (closes the node panel).
signal empty_clicked

const ROW_HEIGHT := 110.0
const COLUMN_WIDTH := 170.0
const MARGIN := 70.0
const NODE_SIZE := Vector2(60, 60)
## GDD: the boss is a larger node.
const BOSS_SCALE := 1.5
const START_RADIUS := 18.0
## The summoner figure (hub placeholder) drawn smaller on the map.
const SUMMONER_SCALE := 0.6
## Parchment map sheet: covers x -155..1145 of the canvas (tools/make_map.py).
const SHEET_LEFT := -155.0
const SHEET_WIDTH := 1300.0
const INK := Color(0.23, 0.16, 0.11)
const START_TEX := preload("res://Sprites/UI/map/node_start.png")
## Trails stop short of the landmarks.
const TRAIL_GAP := 30.0

var _sheet: Texture2D
var _pin: MapPin

var _map: ActMap
var _positions: Dictionary = {}  # MapNode -> Vector2 centre
var _info_label: Label
var _summoner: Summoner


func build(map: ActMap) -> void:
	_map = map
	_sheet = load("res://Sprites/UI/map/sheet_%s.png" % ActBanner.NAMES[map.theme])
	for child in get_children():
		child.queue_free()
	_positions.clear()
	var columns := GameData.balance.map_columns
	var row_count := map.rows.size()
	# One extra row at the bottom for the starting node.
	custom_minimum_size = Vector2(columns * COLUMN_WIDTH + MARGIN * 2, row_count * ROW_HEIGHT + MARGIN * 2)
	var middle_x := custom_minimum_size.x / 2.0
	var available := map.available_nodes()
	if map.start:
		_positions[map.start] = Vector2(middle_x, _row_y(-1))
	for row_nodes in map.rows:
		for node: MapNode in row_nodes:
			var center := Vector2(MARGIN + (node.column + 0.5) * COLUMN_WIDTH, _row_y(node.row))
			# GDD: the boss sits at the top middle, in line with the start.
			if node.type == MapNode.Type.BOSS:
				center.x = middle_x
			_positions[node] = center
			var view := MapNodeView.new()
			view.size = NODE_SIZE * (BOSS_SCALE if node.type == MapNode.Type.BOSS else 1.0)
			view.position = center - view.size / 2.0
			var state := MapNodeView.State.UNREACHABLE
			if node.visited:
				state = MapNodeView.State.VISITED
			elif available.has(node):
				state = MapNodeView.State.REACHABLE
			view.mutant = node.mutant
			view.setup(node.type, state, _info(node))
			view.selected.connect(node_selected.emit.bind(node))
			view.info_requested.connect(_show_info.bind(center))
			add_child(view)
	_info_label = Label.new()
	_info_label.hide()
	add_child(_info_label)
	# The leader's pin stands on the current node (Chronicle 2026-12-23;
	# was the summoner sprite).
	var here: MapNode = map.current if map.current else map.start
	if here and _positions.has(here):
		_pin = MapPin.new()
		var form := RunState.leader.current_form().monster if RunState.leader else null
		_pin.setup(form, RunState.leader.data.element if RunState.leader else map.theme)
		# Tip just above the landmark, so the landmark stays visible.
		_pin.position = _positions[here] + Vector2(0, -26.0 if here != map.start else 2.0)
		add_child(_pin)
	queue_redraw()


## Centre y of map row `row` (-1 is the starting node's row).
func _row_y(row: int) -> float:
	return custom_minimum_size.y - MARGIN - (row + 1) * ROW_HEIGHT


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		empty_clicked.emit()


## Waves for a battle node, or 0 for other node types.
func wave_count(node: MapNode) -> int:
	match node.type:
		MapNode.Type.BATTLE:
			return WaveFactory.wave_count(WaveFactory.Encounter.NORMAL, _map.act)
		MapNode.Type.ELITE:
			return WaveFactory.wave_count(WaveFactory.Encounter.ELITE, _map.act)
		MapNode.Type.BOSS:
			var final := _map.act >= GameData.balance.acts_per_run - 1
			return WaveFactory.wave_count(WaveFactory.Encounter.FINAL_BOSS if final else WaveFactory.Encounter.ACT_BOSS, _map.act)
	return 0


## Hover / long-press text: the node's name and, for battles, its wave count.
func _info(node: MapNode) -> String:
	var encounter := -1
	match node.type:
		MapNode.Type.BATTLE:
			encounter = WaveFactory.Encounter.NORMAL
		MapNode.Type.ELITE:
			encounter = WaveFactory.Encounter.ELITE
		MapNode.Type.BOSS:
			var final := _map.act >= GameData.balance.acts_per_run - 1
			encounter = WaveFactory.Encounter.FINAL_BOSS if final else WaveFactory.Encounter.ACT_BOSS
	if encounter < 0:
		return node.label()
	return "%s · %d waves" % [node.label(), WaveFactory.wave_count(encounter, _map.act)]


## Long press on touch screens: shows the node's info next to it.
func _show_info(text: String, center: Vector2) -> void:
	_info_label.text = text
	_info_label.position = center + Vector2(-60, -NODE_SIZE.y)
	_info_label.show()


## Vertical position (for scrolling) of the player's current row.
func current_row_y() -> float:
	if _map == null or _map.current == null:
		return _row_y(-1)
	return _positions.get(_map.current, Vector2.ZERO).y


func _draw() -> void:
	if _map == null:
		return
	if _sheet:
		draw_texture_rect(_sheet, Rect2(SHEET_LEFT, 0.0, SHEET_WIDTH, size.y), false)
	# Ink trails: the path taken is solid ink; the ways on from the current
	# node are dark dashes; all other paths are faint dashes.
	var here := _map.current if _map.current else _map.start
	for node: MapNode in _positions:
		for next in node.next:
			var from: Vector2 = _positions[node]
			var to: Vector2 = _positions[next]
			if node.visited and next.visited or node == _map.start and next.visited:
				_ink_trail(from, to, Color(INK, 0.9), 3.0, false)
			else:
				_ink_trail(from, to, Color(INK, 0.85 if here == node else 0.32), 2.0, true)
	# The starting node: a small summoning circle.
	if _map.start and _positions.has(_map.start):
		var c: Vector2 = _positions[_map.start]
		draw_texture(START_TEX, c - START_TEX.get_size() / 2.0)


## A hand-inked trail between two nodes: a slight wobble, in dashes or solid.
func _ink_trail(from: Vector2, to: Vector2, color: Color, width: float, dashed: bool) -> void:
	var dir := (to - from).normalized()
	var normal := Vector2(-dir.y, dir.x)
	var a := from + dir * TRAIL_GAP
	var b := to - dir * TRAIL_GAP
	var length := a.distance_to(b)
	var steps := maxi(2, int(length / 6.0))
	var seed := from.x * 0.013 + to.y * 0.007
	var points := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		var wob := sin(t * PI * 2.0 + seed * 10.0) * 2.5 * sin(t * PI)
		points.append(a.lerp(b, t) + normal * wob)
	if not dashed:
		draw_polyline(points, color, width)
		return
	# Dashes: 2 segments on, 1 off.
	for i in range(0, points.size() - 1, 3):
		var seg := PackedVector2Array([points[i], points[mini(i + 1, points.size() - 1)], points[mini(i + 2, points.size() - 1)]])
		draw_polyline(seg, color, width)