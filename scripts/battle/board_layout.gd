class_name BoardLayout
extends RefCounted
## World positions of every board slot. The player side is at the bottom,
## the enemy side mirrored at the top.

const SLOT_SPACING := 72.0
const FRONT_Y := 110.0
const BACK_Y := 210.0
const LEADER_SLOT_A_Y := 55.0
const LEADER_SLOT_B_Y := 160.0
const BENCH_Y := 330.0
const BENCH_SPACING := 60.0
const LEADER_BENCH_X := 300.0
const SLOT_RADIUS := 26.0
## Bench tray (Chronicle 2026-12-23, trial): the bench and the leader spot sit
## in a tray on top of the gate bar, so their world positions follow the
## camera. BoardView sets these every frame; empty means the old row.
static var bench_world: Array[Vector2] = []
static var leader_bench_world := Vector2(LEADER_BENCH_X, BENCH_Y)
## Where the benched leader stands in battle (behind the gate bar, as before).
const LEADER_BENCH_BATTLE := Vector2(LEADER_BENCH_X, BENCH_Y)
## Area units can move in during battle.
const FIELD_RECT := Rect2(-270, -260, 540, 520)


static func slot_position(zone: GameEnums.Zone, index: int, team := GameEnums.Team.PLAYER) -> Vector2:
	var pos := Vector2.ZERO
	match zone:
		GameEnums.Zone.FRONT:
			pos = Vector2((index - 2.5) * SLOT_SPACING, FRONT_Y)
		GameEnums.Zone.BACK:
			pos = Vector2((index - 2.5) * SLOT_SPACING, BACK_Y)
		GameEnums.Zone.LEADER_SLOT_A:
			pos = Vector2(0, LEADER_SLOT_A_Y)
		GameEnums.Zone.LEADER_SLOT_B:
			pos = Vector2(0, LEADER_SLOT_B_Y)
		GameEnums.Zone.BENCH:
			pos = bench_world[index] if index < bench_world.size() else Vector2((index - 3.5) * BENCH_SPACING, BENCH_Y)
		GameEnums.Zone.LEADER_BENCH:
			pos = leader_bench_world
	if team == GameEnums.Team.ENEMY:
		pos.y = -pos.y
	return pos


## Every player-side slot as [zone, index] pairs.
static func player_slots(bench_size: int) -> Array:
	var slots := []
	for i in Roster.FIELD_ROW_SIZE:
		slots.append([GameEnums.Zone.FRONT, i])
		slots.append([GameEnums.Zone.BACK, i])
	for i in bench_size:
		slots.append([GameEnums.Zone.BENCH, i])
	slots.append([GameEnums.Zone.LEADER_BENCH, 0])
	slots.append([GameEnums.Zone.LEADER_SLOT_A, 0])
	slots.append([GameEnums.Zone.LEADER_SLOT_B, 0])
	return slots


## The slot nearest to a world point within SLOT_RADIUS * 1.3, or [].
static func slot_at(point: Vector2, bench_size: int) -> Array:
	var best := []
	var best_distance := SLOT_RADIUS * 1.3
	for slot in player_slots(bench_size):
		var distance := point.distance_to(slot_position(slot[0], slot[1]))
		if distance < best_distance:
			best_distance = distance
			best = slot
	return best
