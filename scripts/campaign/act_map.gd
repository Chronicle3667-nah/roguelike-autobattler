class_name ActMap
extends RefCounted
## A generated act map: rows of branching nodes ending in a boss node,
## inspired by Slay the Spire.

## GDD node mix (percent) for rows after the first.
const TYPE_WEIGHTS := {
	MapNode.Type.BATTLE: 45.0,
	MapNode.Type.EVENT: 22.0,
	MapNode.Type.ELITE: 12.0,
	MapNode.Type.SHOP: 12.0,
	MapNode.Type.TREASURE: 9.0,
}

var act := 0
var theme: GameEnums.Element = GameEnums.Element.FIRE
## rows[r] = Array[MapNode]. The last row holds the boss node only.
var rows: Array = []
## The node the player last cleared (null before the first node).
var current: MapNode


static func generate(act_index: int, rng: RandomNumberGenerator, balance: BalanceConfig) -> ActMap:
	var map := ActMap.new()
	map.act = act_index
	map.theme = (rng.randi() % GameEnums.Element.size()) as GameEnums.Element
	var row_count := balance.rows_per_act
	var columns := balance.map_columns
	var grid := {}  # Vector2i(row, column) -> MapNode
	# Walk several paths up the grid; each step moves at most one column.
	for p in balance.map_paths:
		var column := rng.randi() % columns
		var previous: MapNode = null
		for r in row_count:
			var key := Vector2i(r, column)
			if not grid.has(key):
				var new_node := MapNode.new()
				new_node.row = r
				new_node.column = column
				new_node.type = map._roll_type(r, row_count, rng)
				# GDD: from act 2, some elites are mutated.
				new_node.mutant = new_node.type == MapNode.Type.ELITE and act_index >= 1 and rng.randf() < balance.mutant_elite_chance
				grid[key] = new_node
			var node: MapNode = grid[key]
			if previous and not previous.next.has(node):
				previous.next.append(node)
			previous = node
			column = clampi(column + rng.randi_range(-1, 1), 0, columns - 1)
	var boss := MapNode.new()
	boss.type = MapNode.Type.BOSS
	boss.row = row_count
	boss.column = columns / 2
	for r in row_count:
		var row_nodes: Array[MapNode] = []
		for c in columns:
			if grid.has(Vector2i(r, c)):
				row_nodes.append(grid[Vector2i(r, c)])
		map.rows.append(row_nodes)
	for node in map.rows[row_count - 1]:
		node.next.append(boss)
	map._place_mythic_trial(rng)
	map.rows.append([boss] as Array[MapNode])
	return map


## GDD round 6: each act has one Mythic Trial node in rows 3 to 6 (0-based
## 2 to 5), on one of the paths (it replaces a random node there).
const TRIAL_ROWS := Vector2i(2, 5)


func _place_mythic_trial(rng: RandomNumberGenerator) -> void:
	var candidates: Array[MapNode] = []
	for r in range(TRIAL_ROWS.x, mini(TRIAL_ROWS.y, rows.size() - 2) + 1):
		for node: MapNode in rows[r]:
			candidates.append(node)
	if candidates.is_empty():
		return
	var trial_node := candidates[rng.randi() % candidates.size()]
	trial_node.type = MapNode.Type.MYTHIC_TRIAL
	trial_node.mutant = false


func _roll_type(row: int, row_count: int, rng: RandomNumberGenerator) -> MapNode.Type:
	# GDD: row 1 is always battles; the row before the boss is a shop or a
	# rest, about half each.
	if row == 0:
		return MapNode.Type.BATTLE
	if row == row_count - 1:
		return MapNode.Type.REST if rng.randf() < 0.5 else MapNode.Type.SHOP
	var total := 0.0
	for weight in TYPE_WEIGHTS.values():
		total += weight
	var roll := rng.randf() * total
	for type in TYPE_WEIGHTS:
		roll -= TYPE_WEIGHTS[type]
		if roll <= 0.0:
			return type
	return MapNode.Type.BATTLE


## Nodes the player may enter next.
func available_nodes() -> Array[MapNode]:
	if current == null:
		var first: Array[MapNode] = []
		first.assign(rows[0])
		return first
	return current.next


func boss_node() -> MapNode:
	return rows[rows.size() - 1][0]
