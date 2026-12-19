extends Node
## State of the run in progress: leader, roster, Gold, lives, gear and the
## campaign position. Autoloaded as RunState.

signal gold_changed(amount: int)
signal lives_changed(lives: int)
signal leader_changed

const HUB_SCENE := "res://scenes/hub/hub.tscn"
const CAMPAIGN_SCENE := "res://scenes/campaign/campaign_map.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle_screen.tscn"
const SHOP_SCENE := "res://scenes/campaign/shop_screen.tscn"
const EVENT_SCENE := "res://scenes/campaign/event_screen.tscn"
const REST_SCENE := "res://scenes/campaign/rest_screen.tscn"
const RUN_END_SCENE := "res://scenes/campaign/run_end_screen.tscn"

var active := false
var rng := RandomNumberGenerator.new()
var leader: LeaderState
var roster := Roster.new()
var gold := 0
var lives := 3
var max_lives := 3
var continue_used := false
## Unequipped gear.
var gear_inventory: Array[GearData] = []
var act := 0
var act_map: ActMap
## Node being played (battle, shop or event).
var current_node: MapNode
## Encounter to fight when the battle scene opens.
var pending_encounter: WaveFactory.Encounter = WaveFactory.Encounter.NORMAL
## True when the shop scene opens as the Special shop event (discounted).
var special_shop := false
var nodes_cleared := 0
var acts_cleared := 0
## Evolved forms the Gate, shops, rewards and events may offer this run:
## MonsterData -> true. GDD round 5: a form unlocks only when the player
## evolves that monster into it (not from rewards, mutation or the tamer).
var gate_unlocked_forms := {}
## Run-wide counters for leader evolution conditions (LeaderData.Condition -> amount).
var progress := {}
## Run totals read by the balance test bot (tools/balance_bot.gd).
var gold_earned := 0
var gold_spent := 0
var evolutions_made := 0
var lives_lost := 0
## Library "Free first refresh per node" perk: still unused in this node.
var free_refresh_ready := false
## Synergies that already reached their top tier this run (each gives its
## Emblem once): SynergyData -> true.
var top_synergies_rewarded := {}
## GDD Blessing event picks, kept for the rest of the run.
var blessings: Array[Blessing.Type] = []
## Ascension level of this run (0 = off).
var ascension_level := 0
## Gate lock: the next Preparation phase keeps these offers.
var gate_locked := false
var locked_gate_offer: Array[MonsterData] = []
## Run end summary stats (GDD run end screen).
var waves_won := 0
var monsters_summoned := 0
## Damage dealt this run per monster (MonsterInstance -> amount), for the MVP.
var run_damage := {}
## Set when the run ends: won, essence earned and the codex notes.
var last_result := {}
## Consumable items carried (Twist Serum, Graft Stone), used in Preparation.
var items: Array[ItemData] = []
## Mutations made this run (run end stats and the test bot).
var mutations_made := 0
## GDD Mythic Trial: the active quest (null when none).
var trial: MythicTrial
## GDD round 6: the leader's ultimate charge (0-1), kept between waves and
## nodes until it's used.
var ultimate_charge := 0.0


func start_run(leader_data: LeaderData) -> void:
	rng.randomize()
	var balance := GameData.balance
	active = true
	leader = LeaderState.new(leader_data)
	leader.level = balance.starting_leader_level
	roster = Roster.new()
	roster.bench_size = balance.bench_size
	gold = balance.starting_gold
	blessings.clear()
	gate_locked = false
	locked_gate_offer = []
	ascension_level = MetaProgress.ascension_level if MetaProgress.ascension_unlocked() else 0
	max_lives = MetaProgress.max_lives()
	if Ascension.has(ascension_level, Ascension.Modifier.ONE_LESS_LIFE):
		max_lives = maxi(1, max_lives - 1)
	lives = max_lives
	continue_used = false
	act = 0
	nodes_cleared = 0
	acts_cleared = 0
	gold_earned = 0
	gold_spent = 0
	top_synergies_rewarded.clear()
	evolutions_made = 0
	lives_lost = 0
	waves_won = 0
	monsters_summoned = 0
	mutations_made = 0
	items.clear()
	run_damage.clear()
	last_result.clear()
	progress.clear()
	gate_unlocked_forms.clear()
	trial = null
	ultimate_charge = 0.0
	for condition in LeaderData.Condition.values():
		progress[condition] = 0
	var leader_unit := MonsterInstance.new(leader.current_form().monster)
	leader_unit.is_leader = true
	leader_unit.zone = GameEnums.Zone.LEADER_BENCH
	roster.units.append(leader_unit)
	# Research Center picks and Blacksmith gear come with the player.
	for id in MetaProgress.codex_picks:
		var monster := GameData.monster_by_id(id)
		if monster and MetaProgress.can_research(monster):
			roster.add_to_bench(monster)
	gear_inventory.clear()
	for id in MetaProgress.blacksmith_picks:
		var piece := GameData.gear_by_id(id)
		if piece:
			gear_inventory.append(piece)
	_refresh_leader()
	act_map = ActMap.generate(act, rng, balance)
	RunLog.start(leader_data.display_name)
	for unit in roster.units:
		if not unit.is_leader:
			RunLog.acquired("monster", unit.data.display_name, "Research Center")
	for piece in gear_inventory:
		RunLog.acquired("gear", piece.display_name, "Blacksmith")


# --- Gold ---

func add_gold(amount: int) -> void:
	gold += amount
	gold_earned += amount
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_spent += amount
	gold_changed.emit(gold)
	return true


## Gate refresh / reward reroll cost: the first one in each node is free
## with the Library "Free first refresh per node" perk.
func refresh_cost() -> int:
	return 0 if free_refresh_ready else GameData.balance.refresh_cost


## Pays for a Gate refresh or reward reroll. Returns false when unaffordable.
func pay_refresh() -> bool:
	if free_refresh_ready:
		free_refresh_ready = false
		RunLog.add("Refresh (free)")
		return true
	var paid := spend_gold(GameData.balance.refresh_cost)
	if paid:
		RunLog.add("Refresh (%d Gold)" % GameData.balance.refresh_cost)
	return paid


# --- Monsters & gear ---

## Adds a monster to the bench. Returns false when the bench is full.
## `source` names where it came from (run log): Gate, shop, node reward, ...
func add_monster(monster: MonsterData, source := "") -> bool:
	var added := roster.add_to_bench(monster) != null
	if added and source != "":
		RunLog.acquired("monster", monster.display_name, source)
	return added


## GDD: monsters sell for their full (current form) price. Gear returns to the inventory.
func sell(unit: MonsterInstance) -> void:
	if unit.is_leader:
		return
	gear_inventory.append_array(unit.gear)
	roster.remove(unit)
	add_gold(unit.data.summon_price)
	RunLog.add("Sold %s for %d Gold" % [unit.data.display_name, unit.data.summon_price])


## GDD (approved): gear sells for half its shop
## price, rounded down.
func gear_sell_price(piece: GearData) -> int:
	return GameData.balance.shop_gear_prices[piece.tier - 1] / 2


func sell_item(index: int) -> void:
	RunLog.add("Sold %s for %d Gold" % [items[index].display_name, GameData.balance.item_sell_price])
	items.remove_at(index)
	add_gold(GameData.balance.item_sell_price)


func sell_gear(index: int) -> void:
	var piece := gear_inventory[index]
	gear_inventory.remove_at(index)
	add_gold(gear_sell_price(piece))
	RunLog.add("Sold %s for %d Gold" % [piece.display_name, gear_sell_price(piece)])


func equip_gear(piece: GearData, unit: MonsterInstance) -> bool:
	if unit.gear.size() >= GameData.balance.gear_slots or not gear_inventory.has(piece):
		return false
	gear_inventory.erase(piece)
	unit.gear.append(piece)
	roster.changed.emit()
	RunLog.add("Equipped %s on %s" % [piece.display_name, unit.data.display_name])
	return true


## GDD: gear can be unequipped at any time; it returns to the inventory.
func unequip_gear(piece: GearData, unit: MonsterInstance) -> void:
	if unit.gear.has(piece):
		unit.gear.erase(piece)
		gear_inventory.append(piece)
		roster.changed.emit()
		RunLog.add("Unequipped %s from %s" % [piece.display_name, unit.data.display_name])


## `mutation_from`: the copy whose mutation the evolved form keeps (GDD: the
## player picks the normal or the mutated copy).
func evolve(unit: MonsterInstance, mutation_from: MonsterInstance = null) -> MonsterInstance:
	var returned: Array[GearData] = []
	var evolved := roster.evolve(unit, returned, mutation_from)
	gear_inventory.append_array(returned)
	if evolved:
		evolutions_made += 1
		unlock_gate_form(evolved.data)
		RunLog.add("Evolved into %s" % evolved.data.display_name)
	return evolved


## Evolves one monster straight to its next form (shop / Evolution event).
func evolve_single(unit: MonsterInstance) -> void:
	RunLog.add("Evolved %s into %s" % [unit.data.display_name, unit.data.next_form.display_name])
	unit.data = unit.data.next_form
	evolutions_made += 1
	unlock_gate_form(unit.data)
	roster.changed.emit()


## GDD Mutation: removes both sacrificed monsters (a mutated one loses its
## mutation) and adds `result`, which inherits `inherited`'s passive. The
## result takes a bench slot, or the first sacrificed monster's field slot
## when the bench is full. Returns the gear the two wore; the caller sends
## it to the backpack (full-backpack prompt).
func mutate(first: MonsterInstance, second: MonsterInstance, result: MonsterData, inherited: MonsterData, other: MonsterData) -> Array[GearData]:
	var returned: Array[GearData] = []
	returned.append_array(first.gear)
	returned.append_array(second.gear)
	var zone := first.zone
	var index := first.slot_index
	roster.units.erase(first)
	roster.units.erase(second)
	var unit := MonsterInstance.new(result)
	var bench := roster.free_bench_index()
	unit.zone = GameEnums.Zone.BENCH if bench != -1 else zone
	unit.slot_index = bench if bench != -1 else index
	unit.mutation = inherited
	unit.mutation_other = other
	roster.units.append(unit)
	mutations_made += 1
	MetaProgress.mark_seen(result)
	RunLog.add("Mutated %s + %s into %s (passive of %s)" % [first.data.display_name, second.data.display_name, result.display_name, inherited.display_name])
	roster.changed.emit()
	return returned


## A Twist Serum or a Graft Stone, 50 / 50.
func random_mutation_item() -> ItemData:
	return GameData.item_of_kind(ItemData.Kind.TWIST_SERUM if rng.randf() < 0.5 else ItemData.Kind.GRAFT_STONE)


## Adds a mutation item; `source` names where it came from (run log).
func add_item(item: ItemData, source: String) -> void:
	items.append(item)
	RunLog.acquired("item", item.display_name, source)


## Uses one carried item of `kind`. Returns false when none is carried.
func use_item(kind: ItemData.Kind) -> bool:
	for item in items:
		if item.kind == kind:
			items.erase(item)
			return true
	return false


func item_count(kind: ItemData.Kind) -> int:
	return items.filter(func(item: ItemData) -> bool: return item.kind == kind).size()


## GDD Twist Serum: switch the inherited passive to the other sacrificed monster's.
func twist_mutation(unit: MonsterInstance) -> bool:
	if not unit.is_mutated() or unit.mutation_other == null or unit.mutation_other.passive == null:
		return false
	if not use_item(ItemData.Kind.TWIST_SERUM):
		return false
	RunLog.add("Used Twist Serum on %s" % unit.data.display_name)
	var previous := unit.mutation
	unit.mutation = unit.mutation_other
	unit.mutation_other = previous
	roster.changed.emit()
	return true


## GDD Graft Stone: move a mutation to another monster, including the leader
## (1 mutation per monster, so the target must not be mutated).
func graft_mutation(from: MonsterInstance, to: MonsterInstance) -> bool:
	if not from.is_mutated() or to.is_mutated() or from == to:
		return false
	if not use_item(ItemData.Kind.GRAFT_STONE):
		return false
	from.move_mutation_to(to)
	roster.changed.emit()
	RunLog.add("Used Graft Stone: %s to %s" % [from.data.display_name, to.data.display_name])
	return true


## Adds a monster picked from a reward (node reward, Recruit event, Mythic
## Trial or the tamer). It does not unlock its form for other sources.
func add_reward_monster(monster: MonsterData, source := "node reward") -> bool:
	return add_monster(monster, source)


## GDD Training: Gold cost of the next Training for `unit`, or -1 at the max.
func training_cost(unit: MonsterInstance) -> int:
	var costs := GameData.balance.training_costs
	return costs[unit.training] if unit.training < costs.size() else -1


func train(unit: MonsterInstance) -> bool:
	var cost := training_cost(unit)
	if cost < 0 or not spend_gold(cost):
		return false
	unit.training += 1
	roster.changed.emit()
	RunLog.add("Trained %s (level %d) for %d Gold" % [unit.data.display_name, unit.training, cost])
	return true


## Rarity bonus for the player's rolls (Gate, rewards, shops), with Fortune.
func rarity_bonus(base: float) -> float:
	return base + (Blessing.FORTUNE_RARITY_BONUS if blessings.has(Blessing.Type.FORTUNE) else 0.0)


func add_blessing(type: Blessing.Type) -> void:
	blessings.append(type)
	RunLog.add("Blessing: %s" % Blessing.Type.keys()[type].capitalize())
	if type == Blessing.Type.GREED:
		max_lives = maxi(1, max_lives + Blessing.GREED_MAX_LIVES)
		lives = mini(lives, max_lives)


## GDD Wandering tamer: trades a monster for a random one of the same rarity,
## one form higher. Returns the new monster, or null if none exists.
func tamer_trade(unit: MonsterInstance) -> MonsterData:
	if not can_tamer_trade(unit):
		return null
	var result := GameData.random_of(rng, unit.data.rarity, unit.data.form + 1)
	sacrifice(unit)
	add_reward_monster(result, "event: Wandering tamer")
	MetaProgress.mark_seen(result)
	return result


## Form 3 monsters and Mythicals can't be traded.
func can_tamer_trade(unit: MonsterInstance) -> bool:
	var data := unit.data
	return not unit.is_leader and data.rarity != GameEnums.Rarity.MYTHICAL and data.form < 3 and GameData.has_pool(data.rarity, data.form + 1)


func unlock_gate_form(monster: MonsterData) -> void:
	if monster.form > 1:
		gate_unlocked_forms[monster] = true


## Crafts the inventory pieces at `indices` into stronger gear and returns
## it, or null when no recipe matches. Emblems need `choice`: the element
## (Element Emblem) or class (Class Emblem) picked on craft.
func combine_gear(indices: Array[int], choice := -1) -> GearData:
	var pieces: Array[GearData] = []
	for i in indices:
		pieces.append(gear_inventory[i])
	var result := craft(pieces, choice)
	if result == null:
		return null
	var sorted := indices.duplicate()
	sorted.sort()
	sorted.reverse()
	for i in sorted:
		gear_inventory.remove_at(i)
	gear_inventory.append(result)
	return result


## The tier 1 components a piece is made of (a component is its own part).
static func gear_parts(piece: GearData) -> Array[GearData]:
	var parts: Array[GearData] = []
	if piece.tier == 1:
		parts.append(piece)
	else:
		parts.assign(piece.recipe)
	return parts


## GDD drag-to-combine: what dropping `source` onto `target` makes, or null
## when no recipe matches. Component + component makes the tier 2 piece;
## component + tier 2 makes the tier 3 piece whose 3 components match.
## Without `choice` an emblem result is its template (the element or class
## is picked on combine).
static func combine_result(source: GearData, target: GearData, choice := -1) -> GearData:
	var parts := gear_parts(source) + gear_parts(target)
	if parts.size() > 3:
		return null
	return craft(parts, choice)


## The gear the components `parts` craft into, or null. Emblems: see
## combine_result.
static func craft(parts: Array[GearData], choice := -1) -> GearData:
	var result := GameData.find_recipe(parts)
	if result and result.has_effect(GearData.Effect.SECOND_CLASS):
		return GameData.class_emblem(choice) if choice >= 0 else result
	if result == null and GameData.is_element_emblem_recipe(parts):
		if choice < 0:
			return GameData.element_emblem(GameEnums.Element.values()[0])
		# Combined gear adds up its components' stats, and an Element Emblem
		# can be made from any component, so this copy carries the 3 used.
		result = GameData.element_emblem(choice).duplicate(true)
		# Remember the components so a Salvage camp can break it back down.
		result.recipe.assign(parts)
		for part in parts:
			for s in part.stat_percent:
				result.stat_percent[s] = result.stat_percent.get(s, 0.0) + part.stat_percent[s]
			for s in part.stat_flat:
				result.stat_flat[s] = result.stat_flat.get(s, 0.0) + part.stat_flat[s]
	return result


## Combines the piece at `source_index` onto the one at `target_index`. A
## null unit means the backpack, otherwise that monster's gear. The result
## takes the target's place (it stays equipped on a monster) and the source
## piece is used up. Returns the result, or null when no recipe matches.
func combine_pieces(source_unit: MonsterInstance, source_index: int, target_unit: MonsterInstance, target_index: int, choice := -1) -> GearData:
	var source_list: Array[GearData] = source_unit.gear if source_unit else gear_inventory
	var target_list: Array[GearData] = target_unit.gear if target_unit else gear_inventory
	if is_same(source_list, target_list) and source_index == target_index:
		return null
	if source_index < 0 or source_index >= source_list.size() or target_index < 0 or target_index >= target_list.size():
		return null
	var result := combine_result(source_list[source_index], target_list[target_index], choice)
	if result == null:
		return null
	RunLog.add("Combined %s + %s into %s" % [source_list[source_index].display_name, target_list[target_index].display_name, result.display_name])
	target_list[target_index] = result
	source_list.remove_at(source_index)
	if source_unit or target_unit:
		roster.changed.emit()
	return result


## GDD Salvage camp: breaks a tier 2 or 3 piece back into its components.
func salvage_gear(piece: GearData) -> Array[GearData]:
	var parts: Array[GearData] = []
	if piece.tier < 2 or piece.recipe.is_empty() or not gear_inventory.has(piece):
		return parts
	gear_inventory.erase(piece)
	for part in piece.recipe:
		parts.append(part)
	gear_inventory.append_array(parts)
	return parts


## GDD Forge: trades 2 components for a random tier 2 piece.
func forge_trade(first: GearData, second: GearData) -> GearData:
	if first.tier != 1 or second.tier != 1 or not gear_inventory.has(first):
		return null
	gear_inventory.erase(first)
	if not gear_inventory.has(second):
		gear_inventory.append(first)
		return null
	gear_inventory.erase(second)
	var result := GameData.gear_choices(rng, 2, 1)[0]
	gear_inventory.append(result)
	return result


## GDD Forge: rerolls a piece into another random piece of the same tier.
func forge_reroll(piece: GearData) -> GearData:
	if not gear_inventory.has(piece):
		return null
	var options := GameData.gear_choices(rng, piece.tier, 2)
	options.erase(piece)
	var result: GearData = options[0]
	gear_inventory.erase(piece)
	gear_inventory.append(result)
	return result


## GDD Trade-off altar: removes a monster; its gear returns to the inventory.
func sacrifice(unit: MonsterInstance) -> void:
	if unit.is_leader:
		return
	gear_inventory.append_array(unit.gear)
	roster.remove(unit)


## GDD synergy milestone: the first time a synergy reaches its top tier in a
## run, the player gets that trait's Emblem. Returns the Emblems earned now
## (the caller puts them in the backpack).
func reward_top_synergies(team: Array[MonsterInstance]) -> Array[GearData]:
	var given: Array[GearData] = []
	for entry in SynergyRules.evaluate(team):
		var synergy: SynergyData = entry.synergy
		if entry.tier != synergy.thresholds.size() - 1 or top_synergies_rewarded.has(synergy):
			continue
		top_synergies_rewarded[synergy] = true
		var emblem := GameData.element_emblem(synergy.archetype as GameEnums.Element) if synergy.kind == SynergyData.Kind.ELEMENT else GameData.class_emblem(synergy.archetype as GameEnums.MonsterClass)
		if emblem:
			given.append(emblem)
	return given


# --- Leader ---

func field_cap() -> int:
	return GameData.balance.field_cap_by_level[leader.level - 1]


## Gold for the next level, or -1 at max level.
func level_up_cost() -> int:
	if leader.level >= LeaderState.MAX_LEVEL:
		return -1
	return GameData.balance.leader_level_costs[leader.level - 1]


func level_up() -> bool:
	var cost := level_up_cost()
	if cost < 0 or not spend_gold(cost):
		return false
	leader.level += 1
	_refresh_leader()
	RunLog.add("Leader to Lv %d for %d Gold" % [leader.level, cost])
	return true


func leader_progress() -> int:
	return int(progress.get(leader.data.condition, 0))


func pending_leader_evolution() -> int:
	return leader.pending_evolution(leader_progress())


## `branch` is a LeaderState.FirstBranch for stage 2 or a FinalBranch for stage 3.
func evolve_leader(branch: int) -> void:
	match pending_leader_evolution():
		2:
			leader.first_branch = branch as LeaderState.FirstBranch
		3:
			leader.final_branch = branch as LeaderState.FinalBranch
		_:
			return
	_refresh_leader()


## Keeps the leader's monster form and the board limits in step with level / stage.
func _refresh_leader() -> void:
	var unit := roster.leader()
	if unit:
		unit.data = leader.current_form().monster
	roster.field_cap = field_cap()
	roster.special_slot_unlocked = leader.level >= LeaderState.MAX_LEVEL
	roster.enforce_limits()
	leader_changed.emit()


## Leader stages reached this run; each one's team passive stays active.
func team_forms() -> Array[LeaderFormData]:
	return leader.unlocked_forms()


func add_progress(battle_stats: Dictionary) -> void:
	for condition in battle_stats:
		progress[condition] = progress.get(condition, 0) + battle_stats[condition]
	leader_changed.emit()


# --- Lives ---

## Returns false when the player is out of lives.
func lose_life() -> bool:
	lives -= 1
	lives_lost += 1
	lives_changed.emit(lives)
	return lives > 0


## Rest node: +1 life, up to the max.
func restore_life() -> void:
	lives = mini(lives + 1, max_lives)
	lives_changed.emit(lives)


func can_continue() -> bool:
	return not continue_used and MetaProgress.essence >= GameData.balance.continue_cost


func use_continue() -> bool:
	if not can_continue() or not MetaProgress.spend_essence(GameData.balance.continue_cost):
		return false
	continue_used = true
	lives = GameData.balance.continue_lives
	lives_changed.emit(lives)
	return true


# --- Campaign ---

func depth() -> int:
	return act * (GameData.balance.rows_per_act + 1) + (current_node.row if current_node else 0)


## Opens the scene for a map node.
func enter_node(node: MapNode) -> void:
	current_node = node
	RunLog.add("Entered node (%d Gold, %d lives)" % [gold, lives])
	free_refresh_ready = MetaProgress.has_perk(MetaProgress.PERK_FREE_REFRESH)
	match node.type:
		MapNode.Type.BATTLE:
			start_battle(WaveFactory.Encounter.NORMAL)
		MapNode.Type.ELITE:
			start_battle(WaveFactory.Encounter.ELITE)
		MapNode.Type.BOSS:
			var last_act := act == GameData.balance.acts_per_run - 1
			start_battle(WaveFactory.Encounter.FINAL_BOSS if last_act else WaveFactory.Encounter.ACT_BOSS)
		MapNode.Type.SHOP:
			special_shop = false
			get_tree().change_scene_to_file(SHOP_SCENE)
		MapNode.Type.EVENT, MapNode.Type.TREASURE, MapNode.Type.MYTHIC_TRIAL:
			get_tree().change_scene_to_file(EVENT_SCENE)
		MapNode.Type.REST:
			get_tree().change_scene_to_file(REST_SCENE)


func start_battle(encounter: WaveFactory.Encounter) -> void:
	pending_encounter = encounter
	get_tree().change_scene_to_file(BATTLE_SCENE)


## Accepts a Mythic Trial quest (one active at a time).
func start_trial(new_trial: MythicTrial) -> void:
	trial = new_trial
	RunLog.add("Mythic Trial accepted: %s - %s" % [trial.monster.display_name, trial.task_text()])


## A battle node was cleared: updates the Mythic Trial. Returns a message
## for the player ("" when nothing changed).
func trial_battle_cleared(encounter: WaveFactory.Encounter, lives_lost_here: int, fielded: Array[MonsterInstance], leader_alive: bool) -> String:
	if trial == null:
		return ""
	trial.on_battle_cleared(encounter, lives_lost_here, fielded, leader_alive)
	if trial.failed_at_boss(encounter):
		return _end_trial("Mythic Trial failed: your leader fell. %s leaves." % trial.monster.display_name)
	if not trial.done:
		return ""
	if add_reward_monster(trial.monster, "quest: Mythic Trial"):
		return _end_trial("Mythic Trial complete! %s joins you for free." % trial.monster.display_name)
	return "Mythic Trial complete! %s joins you once a bench slot is free." % trial.monster.display_name


## A wave was lost: a "no life lost" Mythic Trial fails. Returns a message.
func trial_life_lost() -> String:
	if trial and trial.on_life_lost():
		return _end_trial("Mythic Trial failed: you lost a life. %s leaves." % trial.monster.display_name)
	return ""


func _end_trial(message: String) -> String:
	RunLog.add(message)
	trial = null
	return message


## GDD round 6 Threat score of the whole party (field and bench): +1 per
## form above Form 1, equipped gear +1 / +2 / +3 by tier, +2 per mutated
## monster, +1 per Training level, +4 per Mythical (the leader's own
## rarity doesn't count).
func threat_score() -> int:
	var score := 0
	for unit in roster.units:
		score += unit.data.form - 1
		for piece in unit.gear:
			score += piece.tier
		if unit.is_mutated():
			score += 2
		score += unit.training
		if not unit.is_leader and unit.data.rarity == GameEnums.Rarity.MYTHICAL:
			score += 4
	return score


## Enemy Attack and HP multiplier from the Threat score (capped).
func threat_multiplier() -> float:
	var balance := GameData.balance
	return minf(1.0 + balance.threat_percent_per_point / 100.0 * threat_score(), balance.threat_max_multiplier)


## "Threat 54 · enemies +32%" (map top bar and node panel).
func threat_text() -> String:
	return "Threat %d · enemies +%d%%" % [threat_score(), roundi((threat_multiplier() - 1.0) * 100.0)]


## GDD round 6: the leader's all-stats bonus from its level (0 at Lv 2).
func leader_level_bonus_percent() -> float:
	if leader == null:
		return 0.0
	return maxf(leader.level - 2, 0) * GameData.balance.leader_level_stat_percent


## GDD round 5: fixed Gold for clearing a battle node, by encounter and act
## (0 for the final boss, which ends the run).
func node_gold(encounter: WaveFactory.Encounter) -> int:
	var balance := GameData.balance
	var table := PackedInt32Array()
	match encounter:
		WaveFactory.Encounter.NORMAL, WaveFactory.Encounter.AMBUSH:
			table = balance.battle_node_gold
		WaveFactory.Encounter.ELITE, WaveFactory.Encounter.AMBUSH_ELITE:
			table = balance.elite_node_gold
		WaveFactory.Encounter.ACT_BOSS:
			table = balance.boss_node_gold
	return table[mini(act, table.size() - 1)] if not table.is_empty() else 0


## Called when the current node is finished. Moves on to the map, the next
## act, or ends the run after the final boss.
func complete_node() -> void:
	nodes_cleared += 1
	lives = mini(lives + 1, max_lives)
	current_node.visited = true
	act_map.current = current_node
	if current_node.type == MapNode.Type.BOSS:
		acts_cleared += 1
		act += 1
		if act >= GameData.balance.acts_per_run:
			end_run(true)
			return
		act_map = ActMap.generate(act, rng, GameData.balance)
		current_node = null
	get_tree().change_scene_to_file(CAMPAIGN_SCENE)


## Ends the run, awards Summoner Essence and returns to the hub.
func end_run(won: bool) -> void:
	RunLog.add("Run ended: %s" % ("Victory" if won else "Defeat"))
	var balance := GameData.balance
	var earned := nodes_cleared * balance.essence_per_node + acts_cleared * balance.essence_per_act
	if MetaProgress.has_perk(MetaProgress.PERK_ESSENCE_BONUS):
		earned = roundi(earned * (1.0 + balance.essence_bonus_percent / 100.0))
	earned = roundi(earned * Ascension.essence_multiplier(ascension_level))
	if won:
		MetaProgress.record_win()
	last_result = {"won": won, "essence": earned, "notes": MetaProgress.codex_notes.duplicate()}
	MetaProgress.codex_notes.clear()
	MetaProgress.add_essence(earned)
	active = false
	get_tree().change_scene_to_file(RUN_END_SCENE)


## Adds a wave's damage meter to the run totals (MVP on the run end screen).
func record_damage(meter: Dictionary) -> void:
	for unit: MonsterInstance in meter:
		run_damage[unit] = run_damage.get(unit, 0.0) + meter[unit].dealt


## The roster monster that dealt the most damage this run, or null.
func mvp() -> MonsterInstance:
	var best: MonsterInstance = null
	for unit: MonsterInstance in run_damage:
		if roster.units.has(unit) and (best == null or run_damage[unit] > run_damage[best]):
			best = unit
	return best
