class_name PassiveRules
extends RefCounted
## Runs monster passives (PassiveData) at the moments a BattleUnit reports:
## wave start, every tick, attacks, hits, heals and skill casts. The base part
## always works; the position part only while the unit is `in_position`.
## Per-wave counters live on the BattleUnit, which is rebuilt every wave.

const PE := PassiveData.PositionEffect
const BE := PassiveData.BaseEffect
const TICK_INTERVAL := 3.0
## Storm Coil cap on melee attack speed stacks (Monsters.html).
const MELEE_ATTACK_SPEED_CAP := 60.0
const FRONTLINE_REGEN_INTERVAL := 2.0
const SPLASH_RADIUS := 45.0
const BOULDER_RADIUS := 50.0
const EXPLODE_RADIUS := 70.0


## The active position effect of `unit`, or NONE.
static func position_effect(unit: BattleUnit) -> int:
	if unit.in_position:
		return unit.data.passive.position_effect
	return PE.NONE


static func _value(unit: BattleUnit) -> float:
	return unit.data.passive.position_value


static func _base(unit: BattleUnit) -> int:
	return unit.data.passive.base_effect if unit.data.passive else BE.NONE


static func on_wave_start(unit: BattleUnit) -> void:
	match position_effect(unit):
		PE.WAVE_START_SHIELD:
			unit.add_shield(unit.max_hp * _value(unit) / 100.0)
		PE.BLOCK_FIRST_HITS:
			unit.blocks_left = int(_value(unit))


static func tick(unit: BattleUnit, delta: float) -> void:
	var passive := unit.data.passive
	if passive and passive.base_effect != BE.NONE:
		_tick_base(unit, passive, delta)
	if position_effect(unit) == PE.REGEN_BELOW_HALF and unit.hp < unit.max_hp * 0.5:
		unit.regen_timer += delta
		if unit.regen_timer >= TICK_INTERVAL:
			unit.regen_timer -= TICK_INTERVAL
			unit.heal(unit.max_hp * _value(unit) / 100.0)
	var frontline_regen := unit.team_value(LeaderFormData.TeamEffect.FRONTLINE_REGEN)
	if frontline_regen > 0.0 and unit.row == GameEnums.Row.FRONT:
		unit.ramp_timer += delta
		if unit.ramp_timer >= FRONTLINE_REGEN_INTERVAL:
			unit.ramp_timer -= FRONTLINE_REGEN_INTERVAL
			unit.heal(unit.max_hp * frontline_regen / 100.0)


static func _tick_base(unit: BattleUnit, passive: PassiveData, delta: float) -> void:
	unit.passive_timer += delta
	if unit.passive_timer < TICK_INTERVAL:
		return
	unit.passive_timer -= TICK_INTERVAL
	var arena := unit.arena
	match passive.base_effect:
		BE.HEAL_LOWEST_ALLY:
			var ally := arena.lowest_hp_ally(unit)
			if ally:
				ally.heal(ally.max_hp * passive.base_value / 100.0, unit)
		BE.REGEN_AURA:
			for ally in arena.allies_in_range(unit, unit.stat(GameEnums.Stat.RANGE)):
				ally.heal(ally.max_hp * passive.base_value / 100.0, unit)


## Aura bonuses this unit gives to allies within its Range (Arena applies them).
static func aura_of(unit: BattleUnit) -> Dictionary:
	var passive := unit.data.passive
	if passive == null:
		return {}
	match passive.base_effect:
		BE.SPEED_AURA:
			return {GameEnums.Stat.SPEED: passive.base_value}
		BE.ATTACK_SPEED_AURA:
			return {GameEnums.Stat.ATTACK_SPEED: passive.base_value}
	return {}


## Multiplier on the attack cooldown (Fleet Foot: first attacks twice as fast).
static func cooldown_scale(unit: BattleUnit) -> float:
	if position_effect(unit) == PE.FAST_OPENING and unit.melee_hits < int(_value(unit)):
		return 0.5
	return 1.0


# --- Melee ---

## Bonus damage percent and Defense ignored for the melee hit about to land.
static func before_melee_hit(unit: BattleUnit, target: BattleUnit) -> Dictionary:
	var mods := {"percent": 0.0, "ignore_defense": 0.0}
	var value := _value(unit) if unit.in_position else 0.0
	var first_hit := unit.melee_hits == 1
	match position_effect(unit):
		PE.OPENING_KNOCKBACK:
			if first_hit:
				mods.percent += value
				target.push_from(unit.position, GameData.balance.knockback_distance)
		PE.OPENING_BURN:
			if first_hit:
				mods.percent += value
				target.apply_burn(unit.stat(GameEnums.Stat.ATTACK) * GameData.balance.skill_burn_percent / 100.0, 3.0, unit)
		PE.OPENING_ROLL:
			if first_hit:
				mods.percent += value
				target.stun(0.5)
		PE.CHARGE_WHEN_HIT:
			if unit.charges >= 5:
				unit.charges = 0
				mods.percent += value
				target.stun(0.5)
		PE.BONUS_VS_BURNING:
			if target.is_burning():
				mods.percent += value
		PE.KNOCKBACK_HITS:
			target.push_from(unit.position, GameData.balance.knockback_distance * 0.5)
			if unit.melee_hits % 3 == 0:
				mods.percent += value
		PE.ATTACK_PER_NEARBY_ENEMY:
			mods.percent += value * unit.arena.enemies_in_range(unit, BattleUnit.MELEE_REACH + 16.0).size()
		PE.IGNORE_DEFENSE:
			mods.ignore_defense = value / 100.0
	return mods


static func after_melee_hit(unit: BattleUnit, target: BattleUnit, dealt: float) -> void:
	var value := _value(unit) if unit.in_position else 0.0
	var attack := unit.stat(GameEnums.Stat.ATTACK)
	match position_effect(unit):
		PE.MELEE_BURN:
			target.apply_burn(attack * value / 100.0, 3.0, unit)
		PE.MELEE_BURN_TEAM_HEAL:
			target.apply_burn(attack * GameData.balance.skill_burn_percent / 100.0, 3.0, unit)
		PE.MELEE_ATTACK_SPEED_STACKS:
			unit.stacks[GameEnums.Stat.ATTACK_SPEED] = minf(unit.stacks.get(GameEnums.Stat.ATTACK_SPEED, 0.0) + value, MELEE_ATTACK_SPEED_CAP)
		PE.MELEE_LIFESTEAL:
			unit.heal(dealt * value / 100.0)
		PE.MELEE_SHIELD:
			unit.add_shield(dealt * value / 100.0)
		PE.MELEE_LIGHTNING:
			if target.alive:
				unit.arena.spawn_chain(target.position + Vector2(0, -60), target.position)
				target.take_damage(attack * value / 100.0, unit, BattleUnit.HitKind.EFFECT)
		PE.STATIC_STACKS:
			if unit.melee_hits % 4 == 0 and target.alive:
				unit.arena.spawn_chain(unit.position, target.position)
				target.take_damage(attack * value / 100.0, unit, BattleUnit.HitKind.EFFECT)
		PE.STUN_EVERY_4TH:
			if unit.melee_hits % 4 == 0:
				target.stun(value)
		PE.LEAP_EVERY_N:
			if unit.melee_hits % int(value) == 0:
				var weakest := unit.arena.lowest_hp_enemy_in_range(unit, unit.stat(GameEnums.Stat.RANGE))
				if weakest:
					unit.dash_to(weakest)


# --- Ranged ---

## Extra projectiles fired with a ranged attack.
static func on_ranged_attack(unit: BattleUnit, target: BattleUnit, color: Color) -> void:
	var value := _value(unit) if unit.in_position else 0.0
	var attack := unit.stat(GameEnums.Stat.ATTACK)
	match position_effect(unit):
		PE.EXTRA_SHOT_EVERY_4TH:
			if unit.ranged_attacks % 4 == 0:
				unit.arena.spawn_projectile(unit, target, Color(1, 0.5, 0.1), attack * value / 100.0, {"burn": true})
		PE.BOULDER_EVERY_3RD:
			if unit.ranged_attacks % 3 == 0:
				unit.arena.spawn_projectile(unit, target, color.darkened(0.3), attack * value / 100.0, {"boulder": true})


static func extra_projectile_hit(unit: BattleUnit, target: BattleUnit, damage: float, extra: Dictionary) -> void:
	var arena := unit.arena
	if extra.has("burn"):
		target.take_damage(damage, unit, BattleUnit.HitKind.RANGED)
		target.apply_burn(unit.stat(GameEnums.Stat.ATTACK) * GameData.balance.skill_burn_percent / 100.0, 3.0, unit)
	elif extra.has("boulder"):
		arena.spawn_burst(target.position, BOULDER_RADIUS, Color(0.7, 0.55, 0.35))
		for enemy in arena.enemies_near(target, BOULDER_RADIUS):
			enemy.take_damage(damage, unit, BattleUnit.HitKind.EFFECT)
			enemy.stun(0.5)


## Bonus damage percent for the ranged hit about to land.
static func ranged_bonus(unit: BattleUnit, target: BattleUnit) -> float:
	match position_effect(unit):
		PE.BONUS_VS_STUNNED:
			if target.is_stunned():
				return _value(unit)
		PE.GUST_EVERY_3RD:
			if unit.ranged_hits % 3 == 0:
				return _value(unit)
	return 0.0


static func after_ranged_hit(unit: BattleUnit, target: BattleUnit, dealt: float) -> void:
	var arena := unit.arena
	var value := _value(unit) if unit.in_position else 0.0
	var attack := unit.stat(GameEnums.Stat.ATTACK)
	match position_effect(unit):
		PE.SPLASH:
			for enemy in arena.enemies_near(target, SPLASH_RADIUS):
				if enemy != target:
					enemy.take_damage(dealt * value / 100.0, unit, BattleUnit.HitKind.EFFECT)
		PE.PIERCE:
			var behind := arena.enemy_behind(unit, target)
			if behind:
				arena.spawn_chain(target.position, behind.position)
				behind.take_damage(attack * value / 100.0, unit, BattleUnit.HitKind.EFFECT)
		PE.HEAL_ON_RANGED_HIT:
			var ally := arena.lowest_hp_ally(unit)
			if ally:
				ally.heal(dealt * value / 100.0, unit)
		PE.SHIELD_ON_HIT:
			var ally := arena.lowest_hp_ally(unit)
			if ally:
				ally.add_shield(ally.max_hp * value / 100.0)
		PE.SLOW_ON_HIT:
			target.add_buff(GameEnums.Stat.SPEED, -value, 2.0)
		PE.SAP_ATTACK_SPEED:
			target.add_buff(GameEnums.Stat.ATTACK_SPEED, -value, 2.0)
		PE.CHAIN_CHANCE:
			if randf() * 100.0 < value:
				unit.chain_lightning(target, dealt, 1)
		PE.GUST_EVERY_3RD:
			if unit.ranged_hits % 3 == 0 and target.alive:
				target.push_from(unit.position, GameData.balance.knockback_distance)
		PE.RANGED_HIT_SKILL_FILL:
			unit.fill_skill_bar(value / 100.0)
		PE.ATTACK_SPEED_STACKS:
			unit.stacks[GameEnums.Stat.ATTACK_SPEED] = minf(unit.stacks.get(GameEnums.Stat.ATTACK_SPEED, 0.0) + 1.0, value)
		PE.BOLT_EVERY_5TH:
			if unit.ranged_hits % 5 == 0 and target.alive:
				arena.spawn_chain(target.position + Vector2(0, -60), target.position)
				target.take_damage(attack * value / 100.0, unit, BattleUnit.HitKind.EFFECT)


# --- Taking damage ---

## True when the hit is blocked outright (Hard Shell).
static func blocks_hit(unit: BattleUnit, kind: BattleUnit.HitKind) -> bool:
	if unit.blocks_left > 0 and kind != BattleUnit.HitKind.BURN and kind != BattleUnit.HitKind.EFFECT:
		unit.blocks_left -= 1
		return true
	return false


## Percent of incoming damage prevented by the passive.
static func damage_reduction(unit: BattleUnit, kind: BattleUnit.HitKind) -> float:
	match position_effect(unit):
		PE.REDUCTION_ABOVE_HALF:
			if unit.hp > unit.max_hp * 0.5:
				return _value(unit)
		PE.ABSORB_SKILLS:
			if kind == BattleUnit.HitKind.SKILL:
				return _value(unit)
	return 0.0


static func after_hit_taken(unit: BattleUnit, source: BattleUnit, kind: BattleUnit.HitKind) -> void:
	var value := _value(unit) if unit.in_position else 0.0
	match position_effect(unit):
		PE.ATTACK_WHEN_HIT:
			unit.stacks[GameEnums.Stat.ATTACK] = minf(unit.stacks.get(GameEnums.Stat.ATTACK, 0.0) + 2.0, value)
		PE.CHARGE_WHEN_HIT:
			unit.charges += 1
		PE.BURN_ATTACKERS:
			if kind == BattleUnit.HitKind.MELEE and source and source.alive:
				source.apply_burn(unit.stat(GameEnums.Stat.ATTACK) * value / 100.0, 2.0, unit)


## Records skill damage prevented by Lightning Rod, to add to the next skill.
static func store_absorbed(unit: BattleUnit, amount: float) -> void:
	if position_effect(unit) == PE.ABSORB_SKILLS:
		unit.stored_skill_damage += amount * _value(unit) / 100.0


static func try_revive(unit: BattleUnit) -> bool:
	if position_effect(unit) == PE.REVIVE_ONCE and not unit.revive_used:
		unit.revive_used = true
		unit.hp = unit.max_hp * _value(unit) / 100.0
		unit.arena.show_text(unit.position, "Rebirth", Color(1, 0.7, 0.3))
		return true
	return false


## Share of a burn tick that heals the burner's team (Boiling Depths).
static func burn_team_heal(source: BattleUnit) -> float:
	if position_effect(source) == PE.MELEE_BURN_TEAM_HEAL:
		return _value(source)
	return 0.0


static func on_death(unit: BattleUnit) -> void:
	if position_effect(unit) == PE.EXPLODE_ON_DEATH:
		var arena := unit.arena
		var damage := unit.max_hp * _value(unit) / 100.0
		var burn := unit.stat(GameEnums.Stat.ATTACK) * GameData.balance.skill_burn_percent / 100.0
		arena.spawn_burst(unit.position, EXPLODE_RADIUS, Color(1, 0.45, 0.15))
		for enemy in arena.enemies_in_range(unit, EXPLODE_RADIUS):
			enemy.take_damage(damage, unit, BattleUnit.HitKind.EFFECT)
			enemy.apply_burn(burn, 3.0, unit)


# --- Heals and skills ---

## Extra heal percent from the healer's passive; applies side effects to `target`.
static func on_heal(healer: BattleUnit, target: BattleUnit) -> float:
	var value := _value(healer) if healer.in_position else 0.0
	match position_effect(healer):
		PE.HEALS_HASTE:
			target.add_buff(GameEnums.Stat.ATTACK_SPEED, value, 3.0)
		PE.HEALS_CLEANSE:
			target.cleanse_slows()
			return value
	return 0.0


static func on_skill_cast(unit: BattleUnit) -> void:
	var value := _value(unit) if unit.in_position else 0.0
	match position_effect(unit):
		PE.SKILL_HEALS_TEAM:
			for ally in unit.arena.allies_of(unit.team):
				ally.heal(ally.max_hp * value / 100.0, unit)
		PE.SKILL_HASTES_TEAM:
			for ally in unit.arena.allies_of(unit.team):
				ally.add_buff(GameEnums.Stat.SPEED, value, 3.0)


## Effects on each enemy hit by the unit's skill.
static func on_skill_hit(unit: BattleUnit, target: BattleUnit, dealt: float) -> void:
	var value := _value(unit) if unit.in_position else 0.0
	match position_effect(unit):
		PE.SKILL_SHRED:
			target.add_buff(GameEnums.Stat.DEFENSE, -value, 3.0)
		PE.SKILL_SLOWS:
			target.add_buff(GameEnums.Stat.SPEED, -value, 2.0)
		PE.SKILL_PULLS:
			target.push_from(unit.position, -value)
		PE.SKILL_SHIELDS_ALLY:
			var ally := unit.arena.lowest_hp_ally(unit)
			if ally:
				ally.add_shield(dealt * value / 100.0)
		PE.SKILL_CHAINS:
			unit.chain_lightning(target, dealt, int(value))


## Lightning Rod: damage stored from enemy skills, added once to the next skill.
static func take_stored_skill_damage(unit: BattleUnit) -> float:
	var stored := unit.stored_skill_damage
	unit.stored_skill_damage = 0.0
	return stored
