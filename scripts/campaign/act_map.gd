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
## The node the player last cleared (null before the first node, while the
## player stands on the starting node).
var current: MapNode
## GDD round 7: the empty starting node at the bottom middle (not in `rows`).
var start: MapNode


## GDD round 7 map rules: up to 5 paths from an empty starting node (bottom
## middle) to the boss (top middle); every path has 1 or 2 shops, never two
## in a row, and a Shop or Rest right before the boss. `allow_trial` is false
## once a Mythic Trial was completed (one Mythical per run).
static func generate(act_index: int, rng: RandomNumberGenerator, balance: BalanceConfig, allow_trial := true) -> ActMap:
	var map: ActMap
	for attempt in GENERATE_ATTEMPTS:
		map = _generate_once(act_index, rng, balance, allow_trial)
		if map._fix_shops(rng):
			break
	return map


## Tries to repair the shop rules this many times before a new layout.
const GENERATE_ATTEMPTS := 30
const SHOP_FIX_STEPS := 40
## GDD: at least 1 and at most 2 shops on every path.
const MIN_SHOPS := 1
const MAX_SHOPS := 2


static func _generate_once(act_index: int, rng: RandomNumberGenerator, balance: BalanceConfig, allow_trial: bool) -> ActMap:
	var map := ActMap.new()
	map.act = act_index
	map.theme = (rng.randi() % GameEnums.Element.size()) as GameEnums.Element
	var row_count := balance.rows_per_act
	var columns := balance.map_columns
	var grid := {}  # Vector2i(row, column) -> MapNode
	# Walk several paths up the grid; each step moves at most one column.
	for p in mini(balance.map_paths, MAX_PATHS):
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
	if allow_trial:
		map._place_mythic_trial(rng)
	map.rows.append([boss] as Array[MapNode])
	map.start = MapNode.new()
	map.start.type = MapNode.Type.START
	map.start.row = -1
	map.start.visited = true
	map.start.next.assign(map.rows[0])
	return map


## GDD: at most 5 paths.
const MAX_PATHS := 5


## Repairs the shop rules on every path (start to boss), one change at a
## time: no two shops in a row, at most 2 and at least 1 shop per path.
## Returns false when it can't (the caller makes a new layout).
func _fix_shops(rng: RandomNumberGenerator) -> bool:
	for step in SHOP_FIX_STEPS:
		var problem := _shop_problem()
		if problem.is_empty():
			return true
		var node: MapNode = problem.node
		match problem.kind:
			"too_many":
				# The row before the boss turns into a Rest; others re-roll.
				node.type = MapNode.Type.REST if node.row == rows.size() - 2 else _roll_non_shop(node.row, rng)
			"too_few":
				var candidates: Array = problem.candidates
				node = candidates[rng.randi() % candidates.size()]
				node.type = MapNode.Type.SHOP
				node.mutant = false
			"none":
				return false
	return _shop_problem().is_empty()


## The first shop-rule problem: {kind, node}, or {} when there is none.
## "too_many": a shop to remove (on a path with 3+ shops or right after
## another shop); "too_few": nodes (`candidates`) that may turn into a shop
## on a path with no shop; "none": a path without a shop and no node that
## can become one.
func _shop_problem() -> Dictionary:
	var nodes := _nodes_bottom_up()
	var is_shop := func(n: MapNode) -> int: return 1 if n.type == MapNode.Type.SHOP else 0
	# Most / fewest shops on any path from the start up to and from each node.
	var max_up := {}
	var min_up := {}
	var parents := {}
	for n in nodes:
		parents[n] = []
	for n in nodes:
		for next in n.next:
			parents[next].append(n)
	for n in nodes:
		var best := 0
		var least := 0
		if not parents[n].is_empty():
			best = -1
			least = 1 << 20
			for parent in parents[n]:
				best = maxi(best, max_up[parent])
				least = mini(least, min_up[parent])
		max_up[n] = best + is_shop.call(n)
		min_up[n] = least + is_shop.call(n)
	var max_down := {}
	var min_down := {}
	for i in range(nodes.size() - 1, -1, -1):
		var n: MapNode = nodes[i]
		var best := 0
		var least := 0
		if not n.next.is_empty():
			best = -1
			least = 1 << 20
			for next in n.next:
				best = maxi(best, max_down[next])
				least = mini(least, min_down[next])
		max_down[n] = best + is_shop.call(n)
		min_down[n] = least + is_shop.call(n)
	# Two shops in a row: remove the lower one.
	for n in nodes:
		if n.type == MapNode.Type.SHOP:
			for next in n.next:
				if next.type == MapNode.Type.SHOP:
					return {"kind": "too_many", "node": n}
	# A path with more than 2 shops: remove the shop on the busiest path.
	var worst: MapNode = null
	for n in nodes:
		if n.type == MapNode.Type.SHOP and max_up[n] + max_down[n] - 1 > MAX_SHOPS:
			if worst == null or max_up[n] + max_down[n] > max_up[worst] + max_down[worst]:
				worst = n
	if worst:
		return {"kind": "too_many", "node": worst}
	# A path with no shop: turn one of its nodes into a shop where that
	# breaks no other rule.
	var candidates: Array[MapNode] = []
	var stuck := false
	for n in nodes:
		if min_up[n] + min_down[n] - is_shop.call(n) >= MIN_SHOPS:
			continue
		stuck = true
		if n.row < 1 or n.type == MapNode.Type.BOSS or n.type == MapNode.Type.MYTHIC_TRIAL:
			continue
		var next_to_shop: bool = n.next.any(func(x: MapNode) -> bool: return x.type == MapNode.Type.SHOP) \
			or parents[n].any(func(x: MapNode) -> bool: return x.type == MapNode.Type.SHOP)
		var above := 0
		for next in n.next:
			above = maxi(above, max_down[next])
		var below := 0
		for parent in parents[n]:
			below = maxi(below, max_up[parent])
		if not next_to_shop and below + above + 1 <= MAX_SHOPS:
			candidates.append(n)
	if not stuck:
		return {}
	if candidates.is_empty():
		return {"kind": "none", "node": null}
	return {"kind": "too_few", "node": null, "candidates": candidates}


## Every node from row 1 to the boss, lowest row first.
func _nodes_bottom_up() -> Array[MapNode]:
	var nodes: Array[MapNode] = []
	for row_nodes in rows:
		for n: MapNode in row_nodes:
			nodes.append(n)
	return nodes


## A random node type for `row` other than Shop.
func _roll_non_shop(row: int, rng: RandomNumberGenerator) -> MapNode.Type:
	for i in 20:
		var type := _roll_type(row, rows.size() - 1, rng)
		if type != MapNode.Type.SHOP:
			return type
	return MapNode.Type.BATTLE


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
	var weights := TYPE_WEIGHTS.duplicate()
	# GDD round 8: no elites in the first rows of act 1 (the other types keep
	# their shares).
	if act == 0 and row < GameData.balance.act_1_rows_without_elites:
		weights.erase(MapNode.Type.ELITE)
	var total := 0.0
	for weight in weights.values():
		total += weight
	var roll := rng.randf() * total
	for type in weights:
		roll -= weights[type]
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
