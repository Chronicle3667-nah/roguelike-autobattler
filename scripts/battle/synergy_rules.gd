class_name SynergyRules
extends RefCounted
## Counts archetypes on a team and works out which synergy tiers are active.
## GDD rule: count *different* monsters per archetype on the field;
## duplicates count once, each evolved form counts as a different monster.
## Synergy buffs apply to the monsters of that archetype.


## Returns Array of Dictionaries {synergy: SynergyData, count: int, tier: int},
## for every archetype with at least one fielded monster, sorted by tier then count.
static func evaluate(team: Array[MonsterInstance]) -> Array:
	var distinct := {}  # SynergyData -> {MonsterData: true}
	for unit in team:
		for element in unit.elements():
			_add(distinct, GameData.synergy_for(SynergyData.Kind.ELEMENT, element), unit.data)
		for monster_class in unit.classes():
			_add(distinct, GameData.synergy_for(SynergyData.Kind.CLASS, monster_class), unit.data)
	var result := []
	for synergy: SynergyData in distinct:
		var count: int = distinct[synergy].size()
		result.append({"synergy": synergy, "count": count, "tier": synergy.tier_for_count(count)})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.tier != b.tier:
			return a.tier > b.tier
		return a.count > b.count)
	return result


static func _add(distinct: Dictionary, synergy: SynergyData, monster: MonsterData) -> void:
	if synergy == null:
		return
	if not distinct.has(synergy):
		distinct[synergy] = {}
	distinct[synergy][monster] = true


## Active tier per archetype for quick lookup: SynergyData -> tier (>= 0 only).
static func active_tiers(team: Array[MonsterInstance]) -> Dictionary:
	var tiers := {}
	for entry in evaluate(team):
		if entry.tier >= 0:
			tiers[entry.synergy] = entry.tier
	return tiers


## Tier value of a synergy that applies to `unit`, or 0 when inactive / not a member.
static func value_for(unit: MonsterInstance, tiers: Dictionary, kind: SynergyData.Kind, archetype: int, secondary := false) -> float:
	var synergy := GameData.synergy_for(kind, archetype)
	if synergy == null or not tiers.has(synergy):
		return 0.0
	var member := unit.elements().has(archetype) if kind == SynergyData.Kind.ELEMENT else unit.classes().has(archetype)
	if not member:
		return 0.0
	var values := synergy.secondary_values if secondary else synergy.tier_values
	return values[tiers[synergy]]


static func tier_for(unit: MonsterInstance, tiers: Dictionary, kind: SynergyData.Kind, archetype: int) -> int:
	var synergy := GameData.synergy_for(kind, archetype)
	if synergy == null or not tiers.has(synergy):
		return -1
	var member := unit.elements().has(archetype) if kind == SynergyData.Kind.ELEMENT else unit.classes().has(archetype)
	return tiers[synergy] if member else -1
