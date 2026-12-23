class_name MonsterInfo
extends RefCounted
## Builds tooltip / info text for monsters, gear and synergies.


## Gold Key line color (dark enough for the light card and panel backgrounds).
const KEY_COLOR := Color("#b8860b")


## "★ Frontline burner" (GDD readability Key line), or "" if none.
static func key_text(monster: MonsterData) -> String:
	return "★\u00a0" + monster.key if monster and monster.key != "" else ""


static func describe(monster: MonsterData, unit: MonsterInstance = null) -> String:
	var lines: PackedStringArray = []
	if monster.key != "":
		lines.append(key_text(monster))
	lines.append("%s  (%s, %s)" % [monster.display_name, GameEnums.rarity_name(monster.rarity), form_stars_text(monster)])
	if unit and unit.training > 0:
		lines.append("Trained %d / %d: +%d%% all stats" % [unit.training, GameData.balance.training_costs.size(), roundi(unit.training * GameData.balance.training_percent)])
	if unit and unit.is_leader and RunState.leader_level_bonus_percent() > 0.0:
		lines.append("Leader Lv %d: +%d%% all stats" % [RunState.leader.level, roundi(RunState.leader_level_bonus_percent())])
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
	var stats: PackedStringArray = []
	for row in stat_rows(monster):
		stats.append("%s %s" % [row[0], row[1]])
	lines.append("  ".join(stats))
	if monster.passive:
		lines.append("Specialty: " + specialty_text(monster.passive))
		lines.append("Passive - %s: %s" % [monster.passive.display_name, Readable.plain(monster.passive.description)])
	if unit and unit.is_mutated():
		lines.append("%s Mutation - %s: %s" % [MutationMark.ICON, unit.mutation_passive().display_name, mutation_source_text(unit)])
	if monster.skill:
		lines.append("✦ Skill - %s (%s %.0f s): %s" % [monster.skill.display_name, Readable.stat_label(GameEnums.Stat.SKILL_RATE), monster.skill.interval, Readable.plain(monster.skill.description)])
	if monster.melee_attack and monster.ranged_attack:
		var ranged := monster.ranged_attack.display_name + (" (hits all in range)" if monster.ranged_attack.multi_target else "")
		lines.append("Melee · %s   Ranged · %s" % [monster.melee_attack.display_name, ranged])
	if unit and not unit.gear.is_empty():
		lines.append("Gear (%d / %d):" % [unit.gear.size(), 3])
		for piece in unit.gear:
			lines.append("  %s: %s %s" % [piece.display_name, stats_text(piece), Readable.plain(piece.description)])
	if monster.next_form:
		lines.append("Evolves into %s (3 copies)." % monster.next_form.display_name)
	return "\n".join(lines)


## Hover tooltip for a monster, styled like the inspect panel (BBCode):
## Key line, name, rarity/form/row, traits, stat icons, then skill,
## passive, attacks, gear and evolution.
static func describe_bb(monster: MonsterData, unit: MonsterInstance = null) -> String:
	var lines: PackedStringArray = []
	if monster.key != "":
		lines.append("[center][color=#%s]%s[/color][/center]" % [KEY_COLOR.to_html(false), key_text(monster)])
	lines.append("[b]%s[/b]" % monster.display_name)
	lines.append(subtitle(monster))
	lines.append(tags_bbcode(monster, unit))
	lines.append(stats_line_bbcode(monster))
	var body := body_bbcode(monster, unit, true)
	if unit and not unit.gear.is_empty():
		var gear: PackedStringArray = []
		for piece in unit.gear:
			gear.append("%s %s %s" % [_gear_img(piece, true), piece.display_name, stats_bbcode(piece)])
		body += "\n\n[b]Gear (%d / %d)[/b]\n%s" % [unit.gear.size(), GameData.balance.gear_slots, "\n".join(gear)]
	return "\n".join(lines) + "\n\n" + body


## Hover tooltip for a gear piece, styled like the inspect panel (BBCode).
static func describe_gear_bb(piece: GearData) -> String:
	var text := "%s [b]%s[/b]  [color=#9aa1b9]Gear · Tier %d[/color]\n%s\n%s" % [_gear_img(piece, true), piece.display_name, piece.tier, stats_bbcode(piece), Readable.format(piece.description)]
	if not piece.recipe.is_empty() or piece.recipe_any_three_same:
		text += "\n\n[b]Recipe[/b]  " + (recipe_bbcode(piece) if not piece.recipe_any_three_same else "3 of the same component")
	var makes := combinations_bbcode(piece)
	if makes != "":
		text += "\n\n[b]Combines into[/b]\n" + makes
	return text


## Specialty from the passive's preferred row (GDD: the position part only
## works in that row).
static func specialty_text(passive: PassiveData) -> String:
	match passive.preferred_row:
		GameEnums.Row.FRONT:
			return "Frontline"
		GameEnums.Row.BACK:
			return "Backline"
	return "Flexible"


const STAT_UNITS := {
	GameEnums.Stat.ATTACK: "% Attack", GameEnums.Stat.DEFENSE: " Defense", GameEnums.Stat.HP: " HP",
	GameEnums.Stat.SPEED: " px/s Speed", GameEnums.Stat.ATTACK_SPEED: "% attack speed",
	GameEnums.Stat.RANGE: " px Range", GameEnums.Stat.SKILL_RATE: "% faster skill bar",
}


static func _num(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else str(value)


## "+10% ⚔, +150 ❤." for a gear piece (combined gear sums its components),
## with stat icons (GDD readability). stats_bbcode colors the numbers.
static func stats_text(piece: GearData) -> String:
	return Readable.plain(_stats_words(piece))


static func stats_bbcode(piece: GearData) -> String:
	return Readable.format(_stats_words(piece))


static func _stats_words(piece: GearData) -> String:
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
	var text := "%s (Tier %d)\n%s\n%s" % [piece.display_name, piece.tier, stats_text(piece), Readable.plain(piece.description)]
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


## Recipe as gear icons, e.g. [Crystal] + [Crystal] + [Lens] = [Archmage Crystal].
## Components the backpack doesn't hold (counting duplicates) are greyed out.
static func recipe_bbcode(piece: GearData) -> String:
	var owned := {}
	for held in RunState.gear_inventory:
		owned[held] = owned.get(held, 0) + 1
	var parts: Array = piece.recipe
	if piece.recipe_any_three_same:
		parts = []
	var icons: PackedStringArray = []
	for part: GearData in parts:
		var have: int = owned.get(part, 0)
		owned[part] = have - 1
		icons.append(_gear_img(part, have > 0))
	return " + ".join(icons)


## Every gear this tier 1 piece can be crafted into, as icon recipes.
static func combinations_bbcode(piece: GearData) -> String:
	if piece.tier != 1:
		return ""
	var lines: PackedStringArray = []
	for candidate in GameData.gear:
		if candidate.recipe.has(piece) and not _is_class_emblem_copy(candidate):
			lines.append("%s  =  %s" % [recipe_bbcode(candidate), _gear_img(candidate, true)])
	# 3 of the same component makes an Element Emblem.
	var emblem: GearData = null
	for candidate in GameData.gear:
		if candidate.recipe_any_three_same:
			emblem = candidate
			break
	if emblem:
		var three := GearData.new()
		three.recipe = [piece, piece, piece]
		lines.append("%s  =  %s" % [recipe_bbcode(three), _gear_img(emblem, true, "Element Emblem (choose the element)")])
	return "\n".join(lines)


## A 16 px gear icon with its name on hover; greyed out when not held.
static func _gear_img(piece: GearData, held: bool, name := "") -> String:
	var label := name if name != "" else piece.display_name
	if piece.icon == null:
		return label
	if not held:
		label += " (not in your backpack)"
	return "[img width=16 height=16 color=%s tooltip=\"%s\"]%s[/img]" % ["#ffffffff" if held else "#ffffff40", label, piece.icon.resource_path]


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
		var value := "Effect on" if synergy.kind == SynergyData.Kind.CLASS else str(synergy.tier_values[i])
		if synergy.secondary_values[i] > 0.0:
			value += " / %s" % synergy.secondary_values[i]
		var mark := " <" if i == tier else ""
		tiers.append("(%d) %s%s" % [synergy.thresholds[i], value, mark])
	return "%s: %d different monsters\n%s\n%s" % [synergy.display_name, count, synergy.description, "\n".join(tiers)]


# --- Inspect panel and comparison views ---

## A copy of `monster` with `percent` more of every stat (for previews only).
static func _with_bonus(monster: MonsterData, percent: float) -> MonsterData:
	if percent <= 0.0:
		return monster
	var scaled: MonsterData = monster.duplicate()
	for property in ["max_hp", "attack", "defense", "speed", "attack_speed", "attack_range"]:
		scaled.set(property, monster.get(property) * (1.0 + percent / 100.0))
	return scaled

const CHANGED_COLOR := "#6fdc8c"


## "Common · ★★☆ · Frontline" line under a monster's name
## (bbcode). Leader forms keep their own wording (they level up instead).
static func subtitle(monster: MonsterData) -> String:
	var role := specialty_text(monster.passive) if monster.passive else "Flexible"
	if is_leader_form(monster):
		return "%s · Form %d · %s" % [Readable.rarity_bb(monster.rarity), monster.form, role]
	return "%s · %s · %s" % [Readable.rarity_bb(monster.rarity), form_stars_bb(monster), role]


## Gold evolution stars for a monster: its form, out of its line's last form.
static func form_stars_bb(monster: MonsterData) -> String:
	return Readable.stars_bb(monster.form, max_form(monster))


## Filled stars only, for plain-text tooltips and buttons ("★★").
static func form_stars_text(monster: MonsterData) -> String:
	return "★".repeat(monster.form)


## The last form this monster's evolution line reaches.
static func max_form(monster: MonsterData) -> int:
	var last := monster
	while last.next_form != null and last.next_form != monster:
		last = last.next_form
	return maxi(last.form, monster.form)


static var _leader_forms := {}


static func is_leader_form(monster: MonsterData) -> bool:
	if _leader_forms.is_empty():
		for leader: LeaderData in GameData.leaders:
			for form in [leader.base_form, leader.melee_form, leader.ranged_form, leader.melee_fighter_form, leader.melee_support_form, leader.ranged_fighter_form, leader.ranged_support_form]:
				if form and form.monster:
					_leader_forms[form.monster] = true
	return _leader_forms.has(monster)


## Card line: evolution stars, then trait icons (names on hover).
static func card_traits_bb(monster: MonsterData) -> String:
	var stars := "" if is_leader_form(monster) else form_stars_bb(monster) + "  "
	return stars + Readable.traits_bb([monster.element], [monster.monster_class])


## Element and class as coloured bbcode tags (with granted extras for a unit).
static func tags_bbcode(monster: MonsterData, unit: MonsterInstance = null) -> String:
	var elements: Array = unit.elements() if unit else [monster.element]
	var classes: Array = unit.classes() if unit else [monster.monster_class]
	return Readable.traits_bb(elements, classes, true)


## [stat name, value, stat] rows for the stat grid.
static func stat_rows(monster: MonsterData) -> Array:
	var S := GameEnums.Stat
	var rows := []
	# Two rows of three (inspect grid): HP, Attack, Range / Defense, Attack speed, Speed.
	for entry in [[S.HP, str(roundi(monster.max_hp))], [S.ATTACK, str(roundi(monster.attack))],
			[S.RANGE, str(roundi(monster.attack_range))], [S.DEFENSE, "%d%%" % roundi(monster.defense)],
			[S.ATTACK_SPEED, "%.2f/s" % monster.attack_speed], [S.SPEED, str(roundi(monster.speed))]]:
		rows.append([Readable.stat_label(entry[0]), entry[1], entry[0]])
	return rows


## One line of colored stat icons and values, e.g. "❤ 520  ⚔ 40  🛡 8% ...".
static func stats_line_bbcode(monster: MonsterData) -> String:
	var parts: PackedStringArray = []
	for row in stat_rows(monster):
		parts.append("%s%s%s" % [Readable.stat_icon_bb(row[2]), Readable.JOIN, row[1]])
	return "   ".join(parts)


## Skill header: pink Skill tag with the name, then the purple skill-bar time.
static func skill_header_bbcode(skill: SkillData) -> String:
	return "%s %s%s[color=%s]%.0fs[/color]" % [Readable.kind_tag(Readable.Kind.SKILL, skill.display_name), Readable.stat_icon_bb(GameEnums.Stat.SKILL_RATE), Readable.JOIN, Readable.STAT_ICONS[GameEnums.Stat.SKILL_RATE][1], skill.interval]


## Attacks line: two tags, [🗡 Melee · Claw] [🏹 Ranged · Fireball].
static func attacks_bbcode(monster: MonsterData) -> String:
	if not (monster.melee_attack and monster.ranged_attack):
		return ""
	var ranged := monster.ranged_attack.display_name + (" (all in range)" if monster.ranged_attack.multi_target else "")
	return "%s\n%s" % [Readable.kind_tag(Readable.Kind.MELEE, monster.melee_attack.display_name), Readable.kind_tag(Readable.Kind.RANGED, ranged)]


## Skill, passive, attacks, training and evolution as bbcode for the inspect panel.
## `with_mutation` false leaves the mutation out (the inspect panel shows it
## in its own purple box).
static func body_bbcode(monster: MonsterData, unit: MonsterInstance = null, with_mutation := true) -> String:
	var lines: PackedStringArray = []
	if monster.skill:
		lines.append("%s\n%s" % [skill_header_bbcode(monster.skill), Readable.format(monster.skill.description)])
	if monster.passive:
		lines.append("%s\n%s" % [Readable.pill_bb(&"passive", "Passive · " + monster.passive.display_name, Readable.ICONS + "passive.png"), Readable.format(monster.passive.description, Readable.row_state_for(monster.passive, unit))])
	if with_mutation and unit and unit.is_mutated():
		lines.append(mutation_bbcode(unit))
	var attacks := attacks_bbcode(monster)
	if attacks != "":
		lines.append(attacks)
	if unit and unit.training > 0:
		lines.append("[color=%s]Trained %d / %d: +%d%% all stats[/color]" % [CHANGED_COLOR, unit.training, GameData.balance.training_costs.size(), roundi(unit.training * GameData.balance.training_percent)])
	if unit and unit.is_leader and RunState.leader_level_bonus_percent() > 0.0:
		lines.append("[color=%s]Leader Lv %d: +%d%% all stats[/color]" % [CHANGED_COLOR, RunState.leader.level, roundi(RunState.leader_level_bonus_percent())])
	if monster.next_form:
		lines.append("[color=#9aa1b9]Evolves into %s (3 copies).[/color]" % monster.next_form.display_name)
	return "\n\n".join(lines)


## GDD inspect panel: the mutation passive in its own section, with where it came from.
static func mutation_bbcode(unit: MonsterInstance) -> String:
	var passive := unit.mutation_passive()
	return "%s\n%s\n[color=#9aa1b9]%s[/color]" % [Readable.pill_bb(&"mutation", "Mutation · " + passive.display_name, "res://Sprites/UI/icons16/mutation.png"), Readable.format(passive.description, Readable.row_state_for(passive, unit)), mutation_source_text(unit)]


## "From Emberpup ★ · Training +10% (1/3)".
static func mutation_source_text(unit: MonsterInstance) -> String:
	var bonus := roundi((unit.mutation_scale() - 1.0) * 100.0)
	return "From %s %s · Training +%d%% (%d/%d)" % [unit.mutation.display_name, form_stars_text(unit.mutation), bonus, unit.training, GameData.balance.training_costs.size()]


## Evolution / training comparison (GDD readability "change arrows"): the
## left column is the monster now (name and abilities); the right column
## shows only the new stat values with a green ▲ / red ▼ and the difference,
## unchanged stats dimmed, and marks abilities that change.
## Bonus percents show Training (+% all stats) on either side.
static func compare_bbcode(before: MonsterData, after: MonsterData, after_bonus_percent := 0.0, before_bonus_percent := 0.0) -> PackedStringArray:
	var old := _with_bonus(before, before_bonus_percent)
	var new := _with_bonus(after, after_bonus_percent)
	# Same layout on both sides: name, rarity/form/role, full stat lines
	# (two per line; the AFTER side marks changes with ▲/▼), then abilities.
	var now_text := "[b]%s[/b]\n[color=#9aa1b9]%s[/color]\n%s\n\n%s" % [before.display_name, subtitle(before), _stat_lines(old, old), _abilities(before, null)]
	var after_text := "[b]%s[/b]\n[color=#9aa1b9]%s[/color]\n%s\n\n%s" % [after.display_name, subtitle(after), _stat_lines(old, new), _abilities(after, before)]
	return PackedStringArray([now_text, after_text])


## Six stats in a three-column table: `new`'s values, with change arrows against `old`.
static func _stat_lines(old: MonsterData, new: MonsterData) -> String:
	var S := GameEnums.Stat
	var cells := [
		Readable.change_bb(S.HP, old.max_hp, new.max_hp, "", 0, true),
		Readable.change_bb(S.ATTACK, old.attack, new.attack, "", 0, true),
		Readable.change_bb(S.DEFENSE, old.defense, new.defense, "%", 0, true),
		Readable.change_bb(S.ATTACK_SPEED, old.attack_speed, new.attack_speed, "\u2060/\u2060s", 2, true),
		Readable.change_bb(S.RANGE, old.attack_range, new.attack_range, "", 0, true),
		Readable.change_bb(S.SPEED, old.speed, new.speed, "", 0, true)]
	# Three columns, two stats in each (Chronicle 2026-12-23).
	var order := [0, 1, 2, 3, 4, 5]
	var table := "[table=3]"
	for i in order:
		table += "[cell padding=0,0,12,2]%s[/cell]" % cells[i]
	return table + "[/table]"


## Skill and passive bbcode. With `before`, abilities that differ from it get
## a green "▲ new" mark and the unchanged ones are dimmed.
static func _abilities(monster: MonsterData, before: MonsterData) -> String:
	var parts: PackedStringArray = []
	if monster.skill:
		var changed := before != null and (before.skill == null or monster.skill.description != before.skill.description)
		if before != null and not changed:
			parts.append(_dim("✦ Skill · %s\n%s" % [monster.skill.display_name, Readable.plain(monster.skill.description)]))
		else:
			parts.append(_new_mark(before) + "%s\n%s" % [skill_header_bbcode(monster.skill), Readable.format(monster.skill.description)])
	if monster.passive:
		var changed := before != null and (before.passive == null or monster.passive.description != before.passive.description)
		if before != null and not changed:
			parts.append(_dim("Passive - %s\n%s" % [monster.passive.display_name, Readable.plain(monster.passive.description)]))
		else:
			parts.append(_new_mark(before) + "%s\n%s" % [Readable.pill_bb(&"passive", "Passive · " + monster.passive.display_name, Readable.ICONS + "passive.png"), Readable.format(monster.passive.description)])
	return "\n\n".join(parts)


static func _new_mark(before: MonsterData) -> String:
	return "" if before == null else "[b][color=%s]▲ new[/color][/b] " % Readable.UP_COLOR


static func _dim(text: String) -> String:
	return "[color=%s]%s[/color]" % [Readable.DIM_COLOR, text]
