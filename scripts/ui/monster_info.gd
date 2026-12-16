class_name MonsterInfo
extends RefCounted
## Builds tooltip / info text for monsters, gear and synergies.


static func describe(monster: MonsterData, unit: MonsterInstance = null) -> String:
	var lines: PackedStringArray = []
	lines.append("%s  (%s, Form %d)" % [monster.display_name, GameEnums.rarity_name(monster.rarity), monster.form])
	if unit and unit.training > 0:
		lines.append("Trained %d / %d: +%d%% all stats" % [unit.training, GameData.balance.training_costs.size(), roundi(unit.training * GameData.balance.training_percent)])
	var archetypes := monster.archetype_text()
	if unit:
		var extra: PackedStringArray = []
		for element in unit.elements():
			if element != monster.element:
				extra.append(GameEnums.element_name(element))
		for monster_class in unit.classes():
			if monster_class != monster.monster_class:
				extra.append(GameEnums.class_name_of(monster_class))
		if not extra.is_empty():
			archetypes += " (+%s)" % ", ".join(extra)
	lines.append(archetypes)
	lines.append("HP %d  ATK %d  DEF %d  SPD %d  AS %.2f  RNG %d" % [
		monster.max_hp, monster.attack, monster.defense, monster.speed, monster.attack_speed, monster.attack_range])
	if monster.passive:
		lines.append("Specialty: " + specialty_text(monster.passive))
		lines.append("Passive - %s: %s" % [monster.passive.display_name, monster.passive.description])
	if monster.skill:
		lines.append("Skill - %s (every %.0f s): %s" % [monster.skill.display_name, monster.skill.interval, monster.skill.description])
	if monster.melee_attack and monster.ranged_attack:
		var ranged := monster.ranged_attack.display_name + (" (hits all in range)" if monster.ranged_attack.multi_target else "")
		lines.append("Melee: %s  ·  Ranged: %s" % [monster.melee_attack.display_name, ranged])
	if unit and not unit.gear.is_empty():
		lines.append("Gear (%d / %d):" % [unit.gear.size(), 3])
		for piece in unit.gear:
			lines.append("  %s: %s %s" % [piece.display_name, stats_text(piece), piece.description])
	if monster.next_form:
		lines.append("Evolves into %s (3 copies)." % monster.next_form.display_name)
	return "\n".join(lines)


## Specialty from the passive's preferred row (GDD: the position part only
## works in that row).
static func specialty_text(passive: PassiveData) -> String:
	match passive.preferred_row:
		GameEnums.Row.FRONT:
			return "Frontline specialist"
		GameEnums.Row.BACK:
			return "Backline specialist"
	return "Flexible (no position bonus)"


const STAT_UNITS := {
	GameEnums.Stat.ATTACK: "% Attack", GameEnums.Stat.DEFENSE: " Defense", GameEnums.Stat.HP: " HP",
	GameEnums.Stat.SPEED: " px/s Speed", GameEnums.Stat.ATTACK_SPEED: "% attack speed",
	GameEnums.Stat.RANGE: " px Range", GameEnums.Stat.SKILL_RATE: "% faster skill bar",
}


static func _num(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else str(value)


## "+10% Attack, +150 HP." for a gear piece (combined gear sums its components).
static func stats_text(piece: GearData) -> String:
	var parts: PackedStringArray = []
	for s in piece.stat_percent:
		parts.append("+%s%s" % [_num(piece.stat_percent[s]), "% max HP" if s == GameEnums.Stat.HP else STAT_UNITS[s]])
	for s in piece.stat_flat:
		parts.append("+%s%s" % [_num(piece.stat_flat[s]), STAT_UNITS[s]])
	if piece.all_stats_percent > 0.0:
		parts.append("+%s%% all stats" % _num(piece.all_stats_percent))
	return (", ".join(parts) + ".") if not parts.is_empty() else ""


static func recipe_text(piece: GearData) -> String:
	if piece.recipe_any_three_same:
		return "3 of the same component"
	var names: PackedStringArray = []
	for part in piece.recipe:
		names.append(part.display_name)
	return " + ".join(names)


static func describe_gear(piece: GearData) -> String:
	var text := "%s (Tier %d)\n%s\n%s" % [piece.display_name, piece.tier, stats_text(piece), piece.description]
	if not piece.recipe.is_empty() or piece.recipe_any_three_same:
		text += "\nRecipe: " + recipe_text(piece)
	var makes := combinations_text(piece)
	if makes != "":
		text += "\nCombines into:\n" + makes
	return text


## Every gear this piece can be crafted into, one per line (components only).
static func combinations_text(piece: GearData) -> String:
	if piece.tier != 1:
		return ""
	var lines: PackedStringArray = []
	for candidate in GameData.gear:
		if candidate.recipe.has(piece) and not _is_class_emblem_copy(candidate):
			lines.append("  %s = %s" % [recipe_text(candidate), candidate.display_name])
	lines.append("  3 x %s = Element Emblem (choose the element)" % piece.display_name)
	return "\n".join(lines)


## The 5 Class Emblems share one recipe; list it once.
static func _is_class_emblem_copy(piece: GearData) -> bool:
	return piece.has_effect(GearData.Effect.SECOND_CLASS) and piece.granted_class != GameEnums.MonsterClass.BEAST


## Every recipe in the game, grouped by tier, for the recipe menu.
static func all_recipes_text() -> String:
	var lines: PackedStringArray = []
	for tier in [2, 3]:
		lines.append("Tier %d" % tier)
		for piece in GameData.gear:
			if piece.tier != tier or piece.has_effect(GearData.Effect.SECOND_ELEMENT) or _is_class_emblem_copy(piece):
				continue
			var name := "Class Emblem" if piece.has_effect(GearData.Effect.SECOND_CLASS) else piece.display_name
			var effect := "Choose a class when crafting; counts as that class." if piece.has_effect(GearData.Effect.SECOND_CLASS) else piece.description
			lines.append("  %s = %s: %s %s" % [recipe_text(piece), name, stats_text(piece), effect])
		if tier == 3:
			lines.append("  3 of the same component = Element Emblem: choose an element when crafting; counts as that element. Stats come from the 3 components.")
		lines.append("")
	return "\n".join(lines)


static func describe_synergy(synergy: SynergyData, count: int, tier: int) -> String:
	var tiers: PackedStringArray = []
	for i in synergy.thresholds.size():
		var value := str(synergy.tier_values[i])
		if synergy.secondary_values[i] > 0.0:
			value += " / %s" % synergy.secondary_values[i]
		var mark := " <" if i == tier else ""
		tiers.append("(%d) %s%s" % [synergy.thresholds[i], value, mark])
	return "%s: %d different monsters\n%s\n%s" % [synergy.display_name, count, synergy.description, "\n".join(tiers)]
