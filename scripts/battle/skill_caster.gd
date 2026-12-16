class_name SkillCaster
extends RefCounted
## Applies a SkillData for a caster: picks its targets, then applies the
## payload to each. Used for autocast skills and the leader's ultimate.

const T := SkillData.Target
const LINE_WIDTH := 26.0
const LINE_LENGTH := 420.0
const CONE_HALF_ANGLE := deg_to_rad(35.0)


## `pulse` is true for the repeats of a skill with several pulses.
static func cast(caster: BattleUnit, skill: SkillData, pulse := false) -> void:
	if not caster.alive:
		return
	var arena := caster.arena
	if not pulse:
		arena.show_text(caster.position, skill.display_name, Color(0.6, 0.85, 1.0))
		if skill.pulses > 1:
			arena.schedule_pulses(caster, skill)
	_apply(caster, skill)
	if not pulse:
		PassiveRules.on_skill_cast(caster)


static func _apply(caster: BattleUnit, skill: SkillData) -> void:
	var targets := _targets(caster, skill)
	if skill.dash and not targets.is_empty():
		caster.dash_to(targets[targets.size() - 1])
	if skill.self_buff_value != 0.0:
		caster.add_buff(skill.self_buff_stat, skill.self_buff_value, skill.self_buff_seconds)
	if skill.targets_enemies():
		_draw_hit(caster, skill, targets)
		var extra := PassiveRules.take_stored_skill_damage(caster)
		for target in targets:
			for i in skill.hits:
				_hit_enemy(caster, skill, target, extra)
				extra = 0.0
	else:
		for target in targets:
			_help_ally(caster, skill, target)
	if skill.special == SkillData.Special.REVIVE_FIRST_ALLY:
		caster.arena.set_team_revive(caster.team, skill.special_value)
	if skill.follow_up:
		_apply(caster, skill.follow_up)


static func _hit_enemy(caster: BattleUnit, skill: SkillData, target: BattleUnit, extra_damage: float) -> void:
	if not target.alive:
		return
	var attack := caster.stat(GameEnums.Stat.ATTACK)
	if skill.damage > 0.0 or extra_damage > 0.0:
		var damage := (attack * skill.damage + extra_damage) * caster.skill_power * GearRules.skill_damage_scale(caster)
		if _is_area(skill):
			damage *= 1.0 + caster.team_value(LeaderFormData.TeamEffect.AREA_DAMAGE) / 100.0
		var dealt := target.take_damage(damage, caster, BattleUnit.HitKind.SKILL)
		if skill.self_heal_ratio > 0.0:
			caster.heal(dealt * skill.self_heal_ratio, caster)
		if skill.ally_heal_ratio > 0.0:
			var ally := caster.arena.lowest_hp_ally(caster)
			if ally:
				ally.heal(dealt * skill.ally_heal_ratio, caster)
		PassiveRules.on_skill_hit(caster, target, dealt)
		var chains := int(caster.instance.gear_effect_value(GearData.Effect.SKILL_CHAIN))
		if chains > 0:
			caster.chain_lightning(target, dealt, chains)
	if not target.alive:
		return
	if skill.burn_seconds > 0.0:
		target.apply_burn(attack * GameData.balance.skill_burn_percent / 100.0, skill.burn_seconds, caster)
	if skill.stun_seconds > 0.0:
		target.stun(skill.stun_seconds)
	if skill.slow_percent > 0.0:
		target.add_buff(GameEnums.Stat.SPEED, -skill.slow_percent, skill.slow_seconds)
	if skill.root_seconds > 0.0:
		target.add_buff(GameEnums.Stat.SPEED, -100.0, skill.root_seconds)
	if skill.knockback > 0.0:
		target.push_from(caster.position, skill.knockback)
	if skill.taunt_seconds > 0.0:
		target.taunt(caster, skill.taunt_seconds)
	if skill.buff_value != 0.0:
		target.add_buff(skill.buff_stat, skill.buff_value, skill.buff_seconds)


static func _help_ally(caster: BattleUnit, skill: SkillData, ally: BattleUnit) -> void:
	var amount := (caster.stat(GameEnums.Stat.ATTACK) * skill.heal_attack + ally.max_hp * skill.heal_max_hp) * caster.skill_power
	if amount > 0.0:
		ally.heal(amount, caster)
	if skill.shield_max_hp > 0.0:
		ally.add_shield(ally.max_hp * skill.shield_max_hp * caster.skill_power, caster)
	if skill.buff_value != 0.0:
		ally.add_buff(skill.buff_stat, skill.buff_value, skill.buff_seconds)
	if skill.buff2_value != 0.0:
		ally.add_buff(skill.buff2_stat, skill.buff2_value, skill.buff_seconds)
	if skill.status != SkillData.Status.NONE:
		ally.add_status(skill.status, skill.status_value, skill.status_seconds)
	match skill.special:
		SkillData.Special.FILL_SKILL_BAR:
			ally.fill_skill_bar(skill.special_value)
		SkillData.Special.ALLIES_STRIKE:
			var enemy := ally.current_target()
			if enemy:
				ally.dash_to(enemy)
				enemy.take_damage(ally.stat(GameEnums.Stat.ATTACK) * skill.special_value, ally, BattleUnit.HitKind.SKILL)


static func _is_area(skill: SkillData) -> bool:
	return skill.target in [T.AREA, T.AROUND_SELF, T.ALL_IN_RANGE, T.LINE, T.CONE, T.ALL_ENEMIES, T.LARGEST_GROUP]


static func _targets(caster: BattleUnit, skill: SkillData) -> Array[BattleUnit]:
	var arena := caster.arena
	var result: Array[BattleUnit] = []
	var current := caster.current_target()
	var reach := caster.stat(GameEnums.Stat.RANGE)
	match skill.target:
		T.CURRENT:
			if current:
				result.append(current)
		T.LOWEST_HP_ENEMY:
			var weakest := arena.lowest_hp_enemy_in_range(caster, reach)
			if weakest == null:
				weakest = current
			if weakest:
				result.append(weakest)
		T.HIGHEST_HP_ENEMY:
			var strongest := arena.highest_hp_enemy(caster)
			if strongest:
				result.append(strongest)
		T.FURTHEST_ENEMY:
			var in_range := arena.enemies_in_range(caster, reach)
			if not in_range.is_empty():
				result.append(in_range[in_range.size() - 1])
			elif current:
				result.append(current)
		T.RANDOM_ENEMIES:
			var enemies := arena.enemies_of(caster.team)
			if not enemies.is_empty():
				for i in skill.count:
					result.append(enemies[randi() % enemies.size()])
		T.AREA:
			if current:
				result = arena.enemies_near(current, skill.radius)
		T.LARGEST_GROUP:
			var center := arena.largest_enemy_group(caster, skill.radius)
			if center:
				result = arena.enemies_near(center, skill.radius)
		T.AROUND_SELF:
			result = arena.enemies_in_range(caster, skill.radius)
		T.ALL_IN_RANGE:
			result = arena.enemies_in_range(caster, reach)
			if result.is_empty() and current:
				result.append(current)
		T.LINE:
			if current:
				result = _in_line(caster, current.position)
		T.CONE:
			if current:
				result = _in_cone(caster, current.position, skill.radius)
		T.BOUNCE:
			result = _bounce(caster, current, skill.count)
		T.NEAREST_BACKLINE:
			var back := arena.nearest_backline_enemy(caster)
			if back == null:
				back = current
			if back:
				result.append(back)
		T.ALL_ENEMIES:
			result = arena.enemies_of(caster.team)
		T.SELF:
			result.append(caster)
		T.LOWEST_HP_ALLIES:
			result = arena.lowest_hp_allies(caster, skill.count)
		T.ALL_ALLIES:
			for ally in arena.allies_of(caster.team):
				if skill.ally_class < 0 or ally.instance.classes().has(skill.ally_class):
					result.append(ally)
		T.ALLIES_IN_RANGE:
			result = arena.allies_in_range(caster, reach)
		T.FRONTLINE_ALLIES:
			for ally in arena.allies_of(caster.team):
				if ally.row == GameEnums.Row.FRONT:
					result.append(ally)
	return result


static func _in_line(caster: BattleUnit, toward: Vector2) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	var direction := (toward - caster.position).normalized()
	for enemy in caster.arena.enemies_of(caster.team):
		var offset := enemy.position - caster.position
		var along := offset.dot(direction)
		if along >= 0.0 and along <= LINE_LENGTH and absf(offset.cross(direction)) <= LINE_WIDTH:
			result.append(enemy)
	return result


static func _in_cone(caster: BattleUnit, toward: Vector2, radius: float) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	var direction := (toward - caster.position).normalized()
	for enemy in caster.arena.enemies_in_range(caster, radius):
		var offset := enemy.position - caster.position
		if offset.length() < 1.0 or absf(direction.angle_to(offset)) <= CONE_HALF_ANGLE:
			result.append(enemy)
	return result


## Up to `count` different enemies, each the nearest unhit one to the last.
static func _bounce(caster: BattleUnit, first: BattleUnit, count: int) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	var current := first
	while current and result.size() < count:
		result.append(current)
		var next: BattleUnit = null
		var best := INF
		for enemy in caster.arena.enemies_of(caster.team):
			var distance := current.position.distance_squared_to(enemy.position)
			if not result.has(enemy) and distance < best:
				best = distance
				next = enemy
		current = next
	return result


## Short visual cue for the area a skill hit.
static func _draw_hit(caster: BattleUnit, skill: SkillData, targets: Array[BattleUnit]) -> void:
	var arena := caster.arena
	var color := GameEnums.element_color(caster.data.element)
	match skill.target:
		T.AREA, T.LARGEST_GROUP:
			if not targets.is_empty():
				arena.spawn_burst(targets[0].position, skill.radius, color)
		T.AROUND_SELF:
			arena.spawn_burst(caster.position, skill.radius, color)
		_:
			for target in targets:
				arena.spawn_chain(caster.position, target.position, color)
