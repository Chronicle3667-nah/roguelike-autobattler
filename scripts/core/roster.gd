class_name Roster
extends RefCounted
## The player's monsters for the current run and the board rules for
## placing them: bench size, field cap, leader-only slots and evolution.

signal changed

const FIELD_ROW_SIZE := 6

var units: Array[MonsterInstance] = []
var bench_size := 8
## Set by RunState from the leader level.
var field_cap := 1
## True once the leader reaches Lv 10 (special leader slots open).
var special_slot_unlocked := false


func leader() -> MonsterInstance:
	for unit in units:
		if unit.is_leader:
			return unit
	return null


func at(zone: GameEnums.Zone, index: int) -> MonsterInstance:
	for unit in units:
		if unit.zone == zone and unit.slot_index == index:
			return unit
	return null


func fielded() -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	result.assign(units.filter(func(u: MonsterInstance) -> bool: return u.is_on_field()))
	return result


## Fielded monsters that are alive: they fight and count for synergies. Dead
## ones keep their slot (and count for the field cap) until moved.
func fighting() -> Array[MonsterInstance]:
	var result: Array[MonsterInstance] = []
	result.assign(units.filter(func(u: MonsterInstance) -> bool: return u.is_on_field() and not u.is_dead()))
	return result


## Full HP for everyone, the dead included (new node, lost wave).
func heal_all() -> void:
	for unit in units:
		unit.hp_fraction = 1.0


## Heals every living monster in one row (or every row with Row.NONE) by
## `amount` of its max HP (group heal items).
func heal_row(row: GameEnums.Row, amount: float) -> void:
	for unit in units:
		if row == GameEnums.Row.NONE or unit.row() == row:
			unit.heal_fraction(amount)


## Monsters counting toward the field cap (the special leader slot does not).
func field_count() -> int:
	var count := 0
	for unit in fielded():
		if unit.zone == GameEnums.Zone.FRONT or unit.zone == GameEnums.Zone.BACK:
			count += 1
	return count


func free_bench_index() -> int:
	for i in bench_size:
		if at(GameEnums.Zone.BENCH, i) == null:
			return i
	return -1


func add_to_bench(data: MonsterData) -> MonsterInstance:
	var index := free_bench_index()
	if index == -1:
		return null
	var unit := MonsterInstance.new(data)
	unit.zone = GameEnums.Zone.BENCH
	unit.slot_index = index
	units.append(unit)
	changed.emit()
	return unit


func remove(unit: MonsterInstance) -> void:
	units.erase(unit)
	changed.emit()


## Whether `unit` may move to the given slot (swapping with its occupant).
func can_place(unit: MonsterInstance, zone: GameEnums.Zone, index: int) -> bool:
	match zone:
		GameEnums.Zone.LEADER_BENCH:
			return unit.is_leader
		GameEnums.Zone.LEADER_SLOT_A, GameEnums.Zone.LEADER_SLOT_B:
			return unit.is_leader and special_slot_unlocked
		GameEnums.Zone.BENCH:
			if unit.is_leader:
				return false
			var occupant := at(zone, index)
			# A swap would put the occupant into the leader's old slot.
			return occupant == null or _occupant_fits(occupant, unit.zone)
		GameEnums.Zone.FRONT, GameEnums.Zone.BACK:
			var occupant := at(zone, index)
			if occupant and not _occupant_fits(occupant, unit.zone):
				return false
			var counts_now := unit.zone == GameEnums.Zone.FRONT or unit.zone == GameEnums.Zone.BACK
			if counts_now or occupant != null:
				return true
			return field_count() < field_cap
	return false


func _occupant_fits(occupant: MonsterInstance, zone: GameEnums.Zone) -> bool:
	match zone:
		GameEnums.Zone.LEADER_BENCH, GameEnums.Zone.LEADER_SLOT_A, GameEnums.Zone.LEADER_SLOT_B:
			return occupant.is_leader
		GameEnums.Zone.BENCH:
			return not occupant.is_leader
	return true


## Moves `unit` to the slot, swapping with whoever is there.
func place(unit: MonsterInstance, zone: GameEnums.Zone, index: int) -> bool:
	if not can_place(unit, zone, index):
		return false
	var occupant := at(zone, index)
	if occupant and occupant != unit:
		occupant.zone = unit.zone
		occupant.slot_index = unit.slot_index
	unit.zone = zone
	unit.slot_index = index
	changed.emit()
	return true


## When the cap drops below the fielded count (it never does in normal play)
## or the special slot locks, push extra monsters back to the bench.
func enforce_limits() -> void:
	for unit in units:
		if unit.is_leader and (unit.zone == GameEnums.Zone.LEADER_SLOT_A or unit.zone == GameEnums.Zone.LEADER_SLOT_B) and not special_slot_unlocked:
			unit.zone = GameEnums.Zone.LEADER_BENCH
			unit.slot_index = 0
	changed.emit()


## Groups of 3 copies of the same form that can evolve: Array of Array[MonsterInstance].
func evolvable_groups() -> Array:
	var by_data := {}
	for unit in units:
		if unit.is_leader or unit.data.next_form == null:
			continue
		if not by_data.has(unit.data):
			by_data[unit.data] = []
		by_data[unit.data].append(unit)
	var groups := []
	for data in by_data:
		if by_data[data].size() >= 3:
			groups.append(by_data[data])
	return groups


func can_evolve(unit: MonsterInstance) -> bool:
	for group in evolvable_groups():
		if group.has(unit):
			return true
	return false


## The 3 copies an evolution of `chosen` combines: `chosen` first, then two
## other copies (benched ones first, so the evolved monster stays fielded).
## Empty when there aren't 3 copies.
func evolution_group(chosen: MonsterInstance) -> Array[MonsterInstance]:
	var copies: Array[MonsterInstance] = []
	for unit in units:
		if unit != chosen and unit.data == chosen.data and not unit.is_leader:
			copies.append(unit)
	if copies.size() < 2 or chosen.data.next_form == null:
		return []
	copies.sort_custom(func(a: MonsterInstance, b: MonsterInstance) -> bool: return not a.is_on_field() and b.is_on_field())
	var group: Array[MonsterInstance] = [chosen, copies[0], copies[1]]
	return group


## Combines `chosen` with two other copies into its next form. The evolved
## monster keeps `chosen`'s slot (or a fielded copy's slot, if one is
## fielded). Gear from all three copies is returned in `returned_gear`.
## GDD Mutation: the evolved form carries `mutation_from`'s mutation (the
## copy the player picked; null = the first mutated copy, if any).
func evolve(chosen: MonsterInstance, returned_gear: Array[GearData], mutation_from: MonsterInstance = null) -> MonsterInstance:
	var group := evolution_group(chosen)
	if group.is_empty():
		return null
	var consumed := group.slice(1, 3)
	if mutation_from == null or not group.has(mutation_from):
		for copy in group:
			if copy.is_mutated():
				mutation_from = copy
				break
	var mutation: MonsterData = mutation_from.mutation if mutation_from else null
	var mutation_other: MonsterData = mutation_from.mutation_other if mutation_from else null
	var keeper := chosen
	if not chosen.is_on_field():
		for copy in consumed:
			if copy.is_on_field():
				keeper = copy
				break
	for copy in group:
		# The evolved monster keeps the best Training of the 3 copies.
		keeper.training = maxi(keeper.training, copy.training)
		if copy != keeper:
			returned_gear.append_array(copy.gear)
			units.erase(copy)
	keeper.data = chosen.data.next_form
	keeper.mutation = mutation
	keeper.mutation_other = mutation_other
	changed.emit()
	return keeper
