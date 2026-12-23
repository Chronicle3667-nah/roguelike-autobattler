class_name RewardHints
extends RefCounted
## GDD wave reward hint lines: the synergy change a monster would bring to the
## fielded team, or who has a free gear slot for a piece.


static func for_options(options: Array) -> PackedStringArray:
	var hints := PackedStringArray()
	for option in options:
		if option is ItemData:
			hints.append("Healing item · bag %d / %d" % [RunState.bag.size(), GameData.balance.item_bag_size])
		else:
			hints.append(gear_hint(option) if option is GearData else monster_hint(option))
	return hints


## e.g. "Fire 2 → 3 (new tier)" for the synergies the monster would raise.
static func monster_hint(monster: MonsterData) -> String:
	var team := RunState.roster.fielded()
	var before := {}
	for entry in SynergyRules.evaluate(team):
		before[entry.synergy] = entry
	var with_monster := team.duplicate()
	with_monster.append(MonsterInstance.new(monster))
	var parts: PackedStringArray = []
	for entry in SynergyRules.evaluate(with_monster):
		var old_count: int = before[entry.synergy].count if before.has(entry.synergy) else 0
		var old_tier: int = before[entry.synergy].tier if before.has(entry.synergy) else -1
		if entry.count > old_count:
			parts.append("%s %d → %d%s" % [entry.synergy.display_name, old_count, entry.count, " (new tier)" if entry.tier > old_tier else ""])
	return ", ".join(parts) if not parts.is_empty() else "No synergy change on the field"


## e.g. "Free slot: Emberpup, Stone Skink" (fielded monsters first).
static func gear_hint(_piece: GearData) -> String:
	var names: PackedStringArray = []
	var units := RunState.roster.fielded()
	for unit in RunState.roster.units:
		if not units.has(unit):
			units.append(unit)
	for unit in units:
		if unit.gear.size() < GameData.balance.gear_slots:
			names.append(unit.data.display_name)
	if names.is_empty():
		return "No monster has a free gear slot"
	var shown := names.slice(0, 3)
	return "Free slot: %s%s" % [", ".join(shown), " +%d" % (names.size() - 3) if names.size() > 3 else ""]
