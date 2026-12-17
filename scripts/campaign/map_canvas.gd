class_name MapCanvas
extends Control
## Draws an act map: paths and color-coded nodes (GDD "Node colors and
## icons"). The boss is at the top and the first row at the bottom; it sits in
## a ScrollContainer for scrolling.

signal node_selected(node: MapNode)
## A click on the map away from the nodes (closes the node panel).
signal empty_clicked

const ROW_HEIGHT := 110.0
const COLUMN_WIDTH := 170.0
const MARGIN := 70.0
const NODE_SIZE := Vector2(60, 60)
## GDD: the boss is a larger node.
const BOSS_SCALE := 1.5

var _map: ActMap
var _positions: Dictionary = {}  # MapNode -> Vector2 centre
var _info_label: Label


func build(map: ActMap) -> void:
	_map = map
	for child in get_children():
		child.queue_free()
	_positions.clear()
	var columns := GameData.balance.map_columns
	var row_count := map.rows.size()
	custom_minimum_size = Vector2(columns * COLUMN_WIDTH + MARGIN * 2, (row_count - 1) * ROW_HEIGHT + MARGIN * 2)
	var available := map.available_nodes()
	for row_nodes in map.rows:
		for node: MapNode in row_nodes:
			var center := Vector2(MARGIN + (node.column + 0.5) * COLUMN_WIDTH, custom_minimum_size.y - MARGIN - node.row * ROW_HEIGHT)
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
	queue_redraw()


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
		return custom_minimum_size.y
	return _positions.get(_map.current, Vector2.ZERO).y


func _draw() -> void:
	if _map == null:
		return
	# The path taken is a solid line; the ways on from the current node are
	# brighter dashes; all other paths are faint dashes.
	for node: MapNode in _positions:
		for next in node.next:
			if node.visited and next.visited:
				draw_line(_positions[node], _positions[next], Color(1, 1, 1, 0.9), 3.0)
			else:
				var alpha := 0.6 if _map.current == node else 0.25
				draw_dashed_line(_positions[node], _positions[next], Color(1, 1, 1, alpha), 2.0, 8.0)