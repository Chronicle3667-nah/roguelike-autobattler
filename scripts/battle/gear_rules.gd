class_name GearRules
extends RefCounted
## Runs the effects of a BattleUnit's equipped gear (GearData.Effect) at the
## moments the unit reports. Gear stats are applied in BattleUnit.apply_stats.

const E := GearData.Effect
const EXECUTE_THRESHOLD := 0.3
const EMERGENCY_THRESHOLD := 0.4
const MAX_RANGE_FRACTION := 0.75
const ATTACK_SPEED_STACK_CAP := 50.0
const TAUNT_RADIUS := 90.0
const ADJACENT_RADIUS := 60.0


static func _value(unit: BattleUnit, effect: GearData.Effect) -> float:
	return unit.instance.gear_effect_value(effect)


static func _has(unit: BattleUnit, effect: GearData.Effect) -> bool:
	return unit.instance.has_gear_effect(effect)


## Called once both teams are on the field.
static func on_battle_start(unit: BattleUnit) -> void:
	var arena := unit.arena
	if _has(unit, E.SHIELD_AT_START):
		unit.add_shield(unit.max_hp * _value(unit, E.SHIELD_AT_START))
	if _has(unit, E.SKILL_STARTS_HALF):
		unit.skill_progress = maxf(unit.skill_progress, 0.5)
	unit.blocks_left += int(_value(unit, E.BLOCK_FIRST_HIT))
	if _has(unit, E.DODGE_FIRST):
		unit.add_status(SkillData.Status.DODGE, 0.0, INF)
	if _has(unit, E.LEAP_TO_BACKLINE):
		var back := arena.nearest_backline_enemy(unit)
		if back:
			unit.dash_to(back)
	if _has(unit, E.WAVE_START_TAUNT):
		for enemy in arena.enemies_in_range(unit, TAUNT_RADIUS):
			enemy.taunt(unit, _value(unit, E.WAVE_START_TAUNT))


## Defense bonus this unit's gear gives to allies next to it (frontline only).
static func adjacent_defense(unit: BattleUnit) -> float:
	if unit.row == GameEnums.Row.FRONT:
		return _value(unit, E.ADJACENT_DEFENSE)
	return 0.0


## True when gear makes the unit target the lowest-HP enemy in range.
static func targets_lowest_hp(unit: BattleUnit) -> bool:
	return _has(unit, E.TARGET_LOWEST_HP)


## Bonus damage percent for an attack about to hit `target`.
static func attack_bonus(unit: BattleUnit, target: BattleUnit, is_melee: bool) -> float:
	var bonus := 0.0
	if target.hp < target.max_hp * EXECUTE_THRESHOLD:
		bonus += _value(unit, E.EXECUTE_BONUS)
	if not is_melee:
		if unit.position.distance_to(target.position) >= unit.stat(GameEnums.Stat.RANGE) * MAX_RANGE_FRACTION:
			bonus += _value(unit, E.MAX_RANGE_BONUS)
		if unit.ranged_attacks == 1 and _has(unit, E.OPENING_SHOT):
			bonus += _value(unit, E.OPENING_SHOT) - 100.0
	return bonus


## Flat extra damage added to every attack (Juggernaut Plate).
static func attack_flat_damage(unit: BattleUnit) -> float:
	return unit.max_hp * _value(unit, E.HP_DAMAGE) / 100.0


## True when this attack should hit twice (Twin Claws: every 3rd attack).
static func double_hit(unit: BattleUnit, attack_count: int) -> bool:
	return _has(unit, E.EVERY_3RD_DOUBLE) and attack_count % 3 == 0


## Extra arrows for this ranged attack (Tempest Bow: every 4th attack).
static func spread_arrows(unit: BattleUnit) -> int:
	if _has(unit, E.SPREAD_EVERY_4TH) and unit.ranged_attacks % 4 == 0:
		return int(_value(unit, E.SPREAD_EVERY_4TH)) - 1
	return 0


## After any attack lands (melee hit or ranged hit).
static func after_attack(unit: BattleUnit, target: BattleUnit, dealt: float, is_melee: bool) -> void:
	if _has(unit, E.LIFESTEAL):
		unit.heal(dealt * _value(unit, E.LIFESTEAL) / 100.0)
	if _has(unit, E.HEAL_ON_ATTACK):
		unit.heal(unit.max_hp * _value(unit, E.HEAL_ON_ATTACK) / 100.0)
	if _has(unit, E.SKILL_FILL_ON_ATTACK):
		unit.fill_skill_bar(_value(unit, E.SKILL_FILL_ON_ATTACK) / 100.0)
	if _has(unit, E.ATTACK_SPEED_PER_ATTACK):
		var current: float = unit.stacks.get(GameEnums.Stat.ATTACK_SPEED, 0.0)
		unit.stacks[GameEnums.Stat.ATTACK_SPEED] = minf(current + _value(unit, E.ATTACK_SPEED_PER_ATTACK), ATTACK_SPEED_STACK_CAP)
	if is_melee and unit.row == GameEnums.Row.FRONT and _has(unit, E.MELEE_KNOCKBACK) and target.alive:
		target.push_from(unit.position, GameData.balance.knockback_distance * 0.5)


## Percent of incoming damage prevented by gear.
static func damage_reduction(unit: BattleUnit, kind: BattleUnit.HitKind) -> float:
	var reduction := _value(unit, E.DAMAGE_REDUCTION)
	if kind == BattleUnit.HitKind.RANGED:
		reduction += _value(unit, E.RANGED_REDUCTION)
	return minf(reduction, 90.0)


static func after_hit_taken(unit: BattleUnit, source: BattleUnit, amount: float, kind: BattleUnit.HitKind) -> void:
	if unit.alive and not unit.emergency_heal_used and _has(unit, E.EMERGENCY_HEAL) and unit.hp < unit.max_hp * EMERGENCY_THRESHOLD:
		unit.emergency_heal_used = true
		unit.heal(unit.max_hp * _value(unit, E.EMERGENCY_HEAL) / 100.0)
	if source == null or not source.alive or kind == BattleUnit.HitKind.BURN:
		return
	var reflect := _value(unit, E.REFLECT_ALL)
	if kind == BattleUnit.HitKind.MELEE:
		reflect += _value(unit, E.REFLECT_MELEE)
		if _has(unit, E.SLOW_MELEE_ATTACKERS):
			source.add_buff(GameEnums.Stat.SPEED, -_value(unit, E.SLOW_MELEE_ATTACKERS), 2.0)
	if reflect > 0.0 and kind != BattleUnit.HitKind.EFFECT:
		source.take_damage(amount * reflect, unit)


static func try_revive(unit: BattleUnit) -> bool:
	if _has(unit, E.REVIVE) and not unit.gear_revive_used:
		unit.gear_revive_used = true
		unit.hp = unit.max_hp * _value(unit, E.REVIVE) / 100.0
		unit.arena.show_text(unit.position, "Revived", Color(1, 0.7, 0.3))
		return true
	return false


## After the unit casts its own skill (not ultimates).
static func on_skill_cast(unit: BattleUnit, skill: SkillData) -> void:
	if _has(unit, E.HEAL_ON_SKILL):
		unit.heal(unit.max_hp * _value(unit, E.HEAL_ON_SKILL))
	if _has(unit, E.SHIELD_ON_SKILL):
		unit.add_shield(unit.max_hp * _value(unit, E.SHIELD_ON_SKILL))
	if _has(unit, E.HASTE_AFTER_SKILL):
		var haste := _value(unit, E.HASTE_AFTER_SKILL)
		unit.add_buff(GameEnums.Stat.SPEED, haste, 3.0)
		unit.add_buff(GameEnums.Stat.ATTACK_SPEED, haste, 3.0)
	if _has(unit, E.SKILL_RALLY):
		for ally in unit.arena.allies_in_range(unit, unit.stat(GameEnums.Stat.RANGE)):
			ally.add_buff(GameEnums.Stat.ATTACK, _value(unit, E.SKILL_RALLY), 4.0)
	unit.skill_casts += 1
	if _has(unit, E.SKILL_ECHO) and unit.skill_casts % 2 == 0:
		unit.skill_power = _value(unit, E.SKILL_ECHO) / 100.0
		SkillCaster.cast(unit, skill, true)
		unit.skill_power = 1.0


## Skill damage multiplier from gear.
static func skill_damage_scale(unit: BattleUnit) -> float:
	return 1.0 + _value(unit, E.SKILL_DAMAGE) / 100.0


## Extra percent on heals and shields this unit gives.
static func support_bonus(unit: BattleUnit) -> float:
	return _value(unit, E.STRONGER_HEALS)
