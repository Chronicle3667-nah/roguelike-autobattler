extends Node
## Permanent (meta) progression kept between runs and sessions: Summoner
## Essence, hub unlocks, leaders, Library perks, codex and Blacksmith picks.
## Autoloaded as MetaProgress and saved to user://.

signal essence_changed(amount: int)
signal changed

const SAVE_PATH := "user://meta_progress.cfg"

const AREA_LIBRARY := &"library"
const AREA_BUILDER_HOUSE := &"builder_house"
const AREA_RESEARCH_CENTER := &"research_center"
const AREA_BLACKSMITH := &"blacksmith"
const AREA_SHOP := &"shop"
const AREA_SUMMONER_ALTAR := &"summoner_altar"
const AREA_GATE := &"gate"
## Areas open from the start; the Builder House unlocks the rest.
const STARTING_AREAS: Array[StringName] = [AREA_BUILDER_HOUSE, AREA_SUMMONER_ALTAR, AREA_GATE]

const PERK_EXTRA_LIFE := &"extra_life"
const PERK_FORGE_CAPACITY := &"forge_capacity"
const PERK_RESEARCH_CAPACITY := &"research_capacity"
const PERK_FREE_REFRESH := &"free_refresh"
const PERK_FAIR_PRICE := &"fair_price"
const PERK_ESSENCE_BONUS := &"essence_bonus"
const PERK_MUTATION_REROLL := &"mutation_reroll"

var essence := 0
var unlocked_areas: Array[StringName] = STARTING_AREAS.duplicate()
var unlocked_leaders: Array[StringName] = []
var selected_leader: StringName = &""
var perk_levels := {
	PERK_EXTRA_LIFE: 0, PERK_FORGE_CAPACITY: 0, PERK_RESEARCH_CAPACITY: 0,
	PERK_FREE_REFRESH: 0, PERK_FAIR_PRICE: 0, PERK_ESSENCE_BONUS: 0, PERK_MUTATION_REROLL: 0,
}
## Monster ids met as enemies or offered in the Summoning Gate.
var seen_monsters: Array[StringName] = []
## Base-form monster ids picked at the Research Center for the next run.
var codex_picks: Array[StringName] = []
## Gear ids picked at the Blacksmith for the next run.
var blacksmith_picks: Array[StringName] = []
## Runs won so far; the first win unlocks Ascension.
var runs_won := 0
## Ascension level picked for the next run (0 = off).
var ascension_level := 0
## Codex "see N monsters" milestones already rewarded.
var codex_milestones_claimed := 0
## Built hub areas whose rebuild animation has played on the street.
var rebuilt_shown: Array[StringName] = STARTING_AREAS.duplicate()
## Village time of day, picked on the sea dock bench (VillageMood).
var village_mood: StringName = &"afternoon"
## Codex milestone messages not yet shown (added to the run summary).
var codex_notes: PackedStringArray = []


func _ready() -> void:
	load_progress()


func has_area(area: StringName) -> bool:
	return unlocked_areas.has(area)


func has_starting_leader() -> bool:
	return not unlocked_leaders.is_empty()


func add_essence(amount: int) -> void:
	essence += amount
	essence_changed.emit(essence)
	save_progress()


func spend_essence(amount: int) -> bool:
	if essence < amount:
		return false
	essence -= amount
	essence_changed.emit(essence)
	save_progress()
	return true


## GDD: hub areas cost more the more have been built (5, 8, 12, 15 in unlock order).
func next_area_cost() -> int:
	var built := unlocked_areas.size() - STARTING_AREAS.size()
	var costs := GameData.balance.area_unlock_costs
	return costs[mini(built, costs.size() - 1)]


func unlock_area(area: StringName) -> bool:
	if has_area(area) or not spend_essence(next_area_cost()):
		return false
	unlocked_areas.append(area)
	_changed()
	return true


## First visit to the Summoner Altar: the starting leader is free.
func unlock_leader(leader: LeaderData) -> bool:
	if unlocked_leaders.has(leader.id):
		return false
	if has_starting_leader() and not spend_essence(leader.unlock_cost):
		return false
	unlocked_leaders.append(leader.id)
	if selected_leader == &"":
		selected_leader = leader.id
	_changed()
	return true


## The rebuild animation of a built area has played (GDD Hub, locked areas).
func mark_rebuilt_shown(area: StringName) -> void:
	if not rebuilt_shown.has(area):
		rebuilt_shown.append(area)
		save_progress()


func select_leader(leader: LeaderData) -> void:
	if unlocked_leaders.has(leader.id):
		selected_leader = leader.id
		_changed()


func perk_cost(perk: StringName) -> int:
	var costs := _perk_costs(perk)
	var level: int = perk_levels[perk]
	return costs[level] if level < costs.size() else -1


## Essence cost of each level of a perk.
func perk_costs(perk: StringName) -> PackedInt32Array:
	return _perk_costs(perk)


func perk_max_level(perk: StringName) -> int:
	return _perk_costs(perk).size()


func buy_perk(perk: StringName) -> bool:
	var cost := perk_cost(perk)
	if cost < 0 or not spend_essence(cost):
		return false
	perk_levels[perk] += 1
	_changed()
	return true


func _perk_costs(perk: StringName) -> PackedInt32Array:
	var balance := GameData.balance
	match perk:
		PERK_EXTRA_LIFE:
			return balance.extra_life_perk_costs
		PERK_FORGE_CAPACITY:
			return balance.forge_perk_costs
		PERK_RESEARCH_CAPACITY:
			return balance.research_perk_costs
		PERK_FREE_REFRESH:
			return balance.free_refresh_perk_costs
		PERK_FAIR_PRICE:
			return balance.fair_price_perk_costs
		PERK_ESSENCE_BONUS:
			return balance.essence_bonus_perk_costs
		PERK_MUTATION_REROLL:
			return balance.mutation_reroll_perk_costs
	return PackedInt32Array()


func has_perk(perk: StringName) -> bool:
	return perk_levels[perk] > 0


func max_lives() -> int:
	var balance := GameData.balance
	return mini(balance.starting_lives + perk_levels[PERK_EXTRA_LIFE], balance.max_lives_cap)


func blacksmith_capacity() -> int:
	return GameData.balance.base_blacksmith_capacity + perk_levels[PERK_FORGE_CAPACITY]


func blacksmith_used() -> int:
	var used := 0
	for id in blacksmith_picks:
		var piece := GameData.gear_by_id(id)
		if piece:
			used += piece.capacity_cost()
	return used


## GDD: +1 capacity per element whose every form has been seen.
func research_capacity() -> int:
	return GameData.balance.base_research_capacity + perk_levels[PERK_RESEARCH_CAPACITY] + completed_codex_elements()


## Elements whose every summonable monster form has been seen (codex milestone).
func completed_codex_elements() -> int:
	var completed := 0
	for element in GameEnums.Element.values():
		var line := GameData.monsters.filter(func(m: MonsterData) -> bool: return m.summonable and m.element == element)
		if not line.is_empty() and line.all(func(m: MonsterData) -> bool: return seen_monsters.has(m.id)):
			completed += 1
	return completed


func ascension_unlocked() -> bool:
	return runs_won > 0


func set_ascension(level: int) -> void:
	ascension_level = clampi(level, 0, Ascension.max_level())
	_changed()


func record_win() -> void:
	runs_won += 1
	_changed()


## GDD: Research Center capacity cost by rarity (Common 1, Rare 2, Mythical 3).
func research_cost(monster: MonsterData) -> int:
	return GameData.balance.research_cost_by_rarity[monster.rarity]


func research_used() -> int:
	var used := 0
	for id in codex_picks:
		var monster := GameData.monster_by_id(id)
		if monster:
			used += research_cost(monster)
	return used


## GDD round 5: Mythicals can't be taken (only the Mythic Trial gives them).
static func can_research(monster: MonsterData) -> bool:
	return monster.rarity != GameEnums.Rarity.MYTHICAL


## Picks or unpicks a base form for the next run. Returns false when it does not fit.
func toggle_research_pick(monster: MonsterData) -> bool:
	if codex_picks.has(monster.id):
		codex_picks.erase(monster.id)
	elif monster.form == 1 and can_research(monster) and research_used() + research_cost(monster) <= research_capacity():
		codex_picks.append(monster.id)
	else:
		return false
	_changed()
	return true


## Base forms of every monster line seen so far (any form counts as seen).
func seen_base_forms() -> Array[MonsterData]:
	var result: Array[MonsterData] = []
	for id in seen_monsters:
		var monster := GameData.monster_by_id(id)
		if monster == null or not monster.summonable:
			continue
		while GameData.previous_form(monster):
			monster = GameData.previous_form(monster)
		if not result.has(monster):
			result.append(monster)
	return result


## Every summonable base form (Form 1), seen or not: the full codex.
func codex_base_forms() -> Array[MonsterData]:
	var result: Array[MonsterData] = []
	for monster in GameData.monsters:
		if monster.summonable and GameData.previous_form(monster) == null:
			result.append(monster)
	return result


func mark_seen(monster: MonsterData) -> void:
	if not seen_monsters.has(monster.id):
		var elements_before := completed_codex_elements()
		seen_monsters.append(monster.id)
		_claim_codex_milestones()
		if completed_codex_elements() > elements_before:
			codex_notes.append("Codex: every %s form seen, +1 Research Center capacity." % GameEnums.element_name(monster.element))
		_changed()


## GDD codex milestones: seeing 10 / 25 / 50 monsters gives Essence once each.
func _claim_codex_milestones() -> void:
	var balance := GameData.balance
	while codex_milestones_claimed < balance.codex_seen_milestones.size() and seen_monsters.size() >= balance.codex_seen_milestones[codex_milestones_claimed]:
		var reward := balance.codex_seen_rewards[codex_milestones_claimed]
		essence += reward
		essence_changed.emit(essence)
		codex_notes.append("Codex: %d monsters seen, +%d Summoner Essence." % [balance.codex_seen_milestones[codex_milestones_claimed], reward])
		codex_milestones_claimed += 1


func _changed() -> void:
	save_progress()
	changed.emit()


func save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "essence", essence)
	config.set_value("meta", "unlocked_areas", unlocked_areas)
	config.set_value("meta", "unlocked_leaders", unlocked_leaders)
	config.set_value("meta", "selected_leader", selected_leader)
	config.set_value("meta", "perk_levels", perk_levels)
	config.set_value("meta", "seen_monsters", seen_monsters)
	config.set_value("meta", "codex_picks", codex_picks)
	config.set_value("meta", "blacksmith_picks", blacksmith_picks)
	config.set_value("meta", "runs_won", runs_won)
	config.set_value("meta", "ascension_level", ascension_level)
	config.set_value("meta", "codex_milestones_claimed", codex_milestones_claimed)
	config.set_value("meta", "rebuilt_shown", rebuilt_shown)
	config.set_value("meta", "village_mood", village_mood)
	config.save(SAVE_PATH)


func load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	essence = config.get_value("meta", "essence", 0)
	unlocked_areas.assign(config.get_value("meta", "unlocked_areas", STARTING_AREAS))
	unlocked_leaders.assign(config.get_value("meta", "unlocked_leaders", []))
	selected_leader = config.get_value("meta", "selected_leader", &"")
	perk_levels.merge(config.get_value("meta", "perk_levels", {}), true)
	seen_monsters.assign(config.get_value("meta", "seen_monsters", []))
	codex_picks.assign(config.get_value("meta", "codex_picks", []))
	# Older saves may hold evolved forms; only base forms can be brought now.
	codex_picks.assign(codex_picks.filter(func(id: StringName) -> bool:
		var monster := GameData.monster_by_id(id)
		return monster != null and monster.form == 1))
	blacksmith_picks.assign(config.get_value("meta", "blacksmith_picks", []))
	runs_won = config.get_value("meta", "runs_won", 0)
	ascension_level = config.get_value("meta", "ascension_level", 0)
	codex_milestones_claimed = config.get_value("meta", "codex_milestones_claimed", 0)
	# Saves from before the street hub: areas built back then need no animation.
	rebuilt_shown.assign(config.get_value("meta", "rebuilt_shown", unlocked_areas))
	village_mood = config.get_value("meta", "village_mood", &"afternoon")
