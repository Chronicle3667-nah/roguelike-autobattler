extends Node
## Catalog of all data-driven content (monsters, leaders, synergies, gear)
## loaded from .tres files, plus summon-odds helpers. Autoloaded as GameData.

const MONSTER_DIR := "res://resources/monsters/"
const LEADER_DIR := "res://resources/leaders/"
const SYNERGY_DIR := "res://resources/synergies/"
const GEAR_DIR := "res://resources/gear/"
const ITEM_DIR := "res://resources/items/"

## GDD round 5: base odds per rarity (Common, Rare, Mythical) for the
## player's rolls (Gate, shops, rewards, events). Mythicals come only from
## the Mythic Trial event.
const RARITY_ODDS: Array[float] = [0.72, 0.28, 0.0]
## Enemy rolls keep their Mythicals (act 2+, see WaveFactory).
const ENEMY_RARITY_ODDS: Array[float] = [0.70, 0.27, 0.03]
## GDD: Common form split 70 / 20 / 10.
const COMMON_FORM_ODDS: Array[float] = [0.70, 0.20, 0.10]
## Not in the GDD: Rare form split (placeholder).
const RARE_FORM_ODDS: Array[float] = [0.80, 0.20]
## GDD: rewards drop evolved forms less often. Common 85 / 12 / 3, Rare 90 / 10.
const REWARD_COMMON_FORM_ODDS: Array[float] = [0.85, 0.12, 0.03]
const REWARD_RARE_FORM_ODDS: Array[float] = [0.90, 0.10]

var balance: BalanceConfig = preload("res://resources/balance.tres")
var monsters: Array[MonsterData] = []
var leaders: Array[LeaderData] = []
var synergies: Array[SynergyData] = []
var gear: Array[GearData] = []
var items: Array[ItemData] = []

## MonsterData -> the form it evolved from.
var _previous_form: Dictionary = {}
## [rarity][form - 1] -> Array[MonsterData] of summonable monsters.
var _pool: Dictionary = {}


func _ready() -> void:
	for res in _load_dir(MONSTER_DIR):
		monsters.append(res as MonsterData)
	for res in _load_dir(LEADER_DIR):
		leaders.append(res as LeaderData)
	for res in _load_dir(SYNERGY_DIR):
		synergies.append(res as SynergyData)
	for res in _load_dir(GEAR_DIR):
		gear.append(res as GearData)
	for res in _load_dir(ITEM_DIR):
		items.append(res as ItemData)
	_index_monsters()


func _load_dir(path: String) -> Array[Resource]:
	var result: Array[Resource] = []
	for file in ResourceLoader.list_directory(path):
		if file.ends_with(".tres") or file.ends_with(".res"):
			result.append(load(path + file))
	return result


func _index_monsters() -> void:
	for monster in monsters:
		if monster.next_form:
			_previous_form[monster.next_form] = monster
		if not monster.summonable:
			continue
		var key := Vector2i(monster.rarity, monster.form)
		if not _pool.has(key):
			_pool[key] = []
		_pool[key].append(monster)


func previous_form(monster: MonsterData) -> MonsterData:
	return _previous_form.get(monster)


func monster_by_id(id: StringName) -> MonsterData:
	for monster in monsters:
		if monster.id == id:
			return monster
	return null


func leader_by_id(id: StringName) -> LeaderData:
	for leader in leaders:
		if leader.id == id:
			return leader
	return null


func item_of_kind(kind: ItemData.Kind) -> ItemData:
	for item in items:
		if item.kind == kind:
			return item
	return null


func gear_by_id(id: StringName) -> GearData:
	for piece in gear:
		if piece.id == id:
			return piece
	return null


func synergy_for(kind: SynergyData.Kind, archetype: int) -> SynergyData:
	for synergy in synergies:
		if synergy.kind == kind and synergy.archetype == archetype:
			return synergy
	return null


## GDD leader milestone picks: melee branch and ranged branch components.
const MELEE_COMPONENTS: Array[StringName] = [&"claw", &"hide", &"heart", &"talon"]
const RANGED_COMPONENTS: Array[StringName] = [&"lens", &"feather", &"crystal"]


## Up to `count` different random pieces of `tier` (or of `ids` when given).
## Element Emblems are left out: their stats come from the 3 components used.
func gear_choices(rng: RandomNumberGenerator, tier: int, count: int, ids: Array[StringName] = []) -> Array[GearData]:
	# The 5 Class Emblems share one recipe, so they count as one entry: one
	# random class stands in for all of them.
	var emblem_class := rng.randi() % GameEnums.MonsterClass.size()
	var pool: Array[GearData] = []
	for piece in gear:
		if piece.recipe_any_three_same:
			continue
		if piece.has_effect(GearData.Effect.SECOND_CLASS) and piece.granted_class != emblem_class:
			continue
		if (ids.is_empty() and piece.tier == tier) or ids.has(piece.id):
			pool.append(piece)
	var result: Array[GearData] = []
	while not pool.is_empty() and result.size() < count:
		result.append(pool.pop_at(rng.randi() % pool.size()))
	return result


func random_component(rng: RandomNumberGenerator) -> GearData:
	return gear_choices(rng, 1, 1)[0]


func gear_of_tier(tier: int) -> Array[GearData]:
	var result: Array[GearData] = []
	for piece in gear:
		if piece.tier == tier:
			result.append(piece)
	return result


## Rolls one summonable monster using the GDD summon odds.
## `rarity_bonus` (0-1) shifts odds toward Rare / Mythical for later content.
## `is_reward` uses the lower evolved-form odds of wave / elite / event rewards.
func roll_monster(rng: RandomNumberGenerator, rarity_bonus := 0.0, is_reward := false) -> MonsterData:
	var rarity := roll_rarity(rng, rarity_bonus)
	var form := 1
	match rarity:
		GameEnums.Rarity.COMMON:
			form = _weighted_index(rng, REWARD_COMMON_FORM_ODDS if is_reward else COMMON_FORM_ODDS) + 1
		GameEnums.Rarity.RARE:
			form = _weighted_index(rng, REWARD_RARE_FORM_ODDS if is_reward else RARE_FORM_ODDS) + 1
	var pool: Array = _pool.get(Vector2i(rarity, form), [])
	if pool.is_empty():
		pool = _pool.get(Vector2i(GameEnums.Rarity.COMMON, 1), [])
	return pool[rng.randi() % pool.size()]


## Rolls a rarity from the GDD odds; `rarity_bonus` (0-1) moves odds from
## Common toward Rare (player rolls), or Rare (70%) and Mythical (30%) for
## `enemy` rolls.
func roll_rarity(rng: RandomNumberGenerator, rarity_bonus := 0.0, enemy := false) -> GameEnums.Rarity:
	var odds := (ENEMY_RARITY_ODDS if enemy else RARITY_ODDS).duplicate()
	var moved: float = odds[0] - maxf(odds[0] - rarity_bonus, 0.2)
	odds[0] -= moved
	if enemy:
		odds[1] += moved * 0.7
		odds[2] += moved * 0.3
	else:
		odds[1] += moved
	return _weighted_index(rng, odds) as GameEnums.Rarity


## Rolls a monster for the player (Gate, shop, node rewards, events). GDD
## round 5: an evolved form is only offered once the player has evolved that
## monster into it this run; otherwise the roll drops back to the highest
## unlocked form of that line. `is_reward` uses the reward form odds.
func roll_gate_monster(rng: RandomNumberGenerator, rarity_bonus: float, unlocked_forms: Dictionary, is_reward := false) -> MonsterData:
	var monster := roll_monster(rng, rarity_bonus, is_reward)
	while monster.form > 1 and not unlocked_forms.has(monster):
		monster = previous_form(monster)
	return monster


## A random summonable monster of an exact rarity and form, or null.
func has_pool(rarity: GameEnums.Rarity, form: int) -> bool:
	return not _pool.get(Vector2i(rarity, form), []).is_empty()


func random_of(rng: RandomNumberGenerator, rarity: GameEnums.Rarity, form: int) -> MonsterData:
	var pool: Array = _pool.get(Vector2i(rarity, form), [])
	if pool.is_empty():
		return null
	return pool[rng.randi() % pool.size()]


func _weighted_index(rng: RandomNumberGenerator, weights: Array[float]) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return weights.size() - 1


## Finds the gear crafted from exactly these pieces, or null.
## Element Emblems are matched separately by the caller (element choice).
func find_recipe(pieces: Array[GearData]) -> GearData:
	for candidate in gear:
		if candidate.recipe.is_empty() or candidate.recipe_any_three_same:
			continue
		if _same_multiset(candidate.recipe, pieces):
			return candidate
	return null


## True when the pieces are 3 copies of the same tier 1 component.
func is_element_emblem_recipe(pieces: Array[GearData]) -> bool:
	return pieces.size() == 3 and pieces[0].tier == 1 and pieces[1] == pieces[0] and pieces[2] == pieces[0]


func element_emblem(element: GameEnums.Element) -> GearData:
	for piece in gear:
		if piece.recipe_any_three_same and piece.granted_element == element:
			return piece
	return null


func class_emblem(monster_class: GameEnums.MonsterClass) -> GearData:
	for piece in gear:
		if piece.has_effect(GearData.Effect.SECOND_CLASS) and piece.granted_class == monster_class:
			return piece
	return null


func _same_multiset(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	var remaining := b.duplicate()
	for piece in a:
		var index := remaining.find(piece)
		if index == -1:
			return false
		remaining.remove_at(index)
	return true
