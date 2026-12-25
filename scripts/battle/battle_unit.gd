class_name BattleUnit
extends Node2D
## A monster fighting in the battle phase. Moves freely, picks targets,
## attacks with its row's attack, fills and casts its skill, and takes
## damage, healing and status effects. Passive effects run in PassiveRules,
## skills in SkillCaster. Owned and driven by Arena.

signal died(unit: BattleUnit)

## What kind of hit a damage instance is (passives react differently).
enum HitKind { MELEE, RANGED, SKILL, BURN, EFFECT }

const MELEE_REACH := 34.0
const SEPARATION := 26.0
const SPRITE_SCALE := 2.0
const BURN_DURATION := 3.0
const BURN_TICK := 1.0
const WATER_HEAL_INTERVAL := 3.0
const AVIAN_BONUS_DAMAGE := 0.3
## GDD class synergies (round 5): Draconic breath every Nth attack, its
## damage share and reach; Aquatic dive threshold and length; Reptilian
## double-Defense window.
const DRACONIC_BREATH_EVERY := 4
const DRACONIC_BREATH_DAMAGE := 0.6
const DRACONIC_BREATH_RADIUS := 60.0
const AQUATIC_DIVE_HP := 0.3
const AQUATIC_DIVE_SECONDS := 1.5
const REPTILIAN_GUARD_SECONDS := 5.0
## Avian dive: lands this far in front of the enemy it dives at.
const AVIAN_DIVE_OFFSET := 30.0
## Hunter's Bow in backline (Gear.html): extra Range (px) and attack speed (%).
const HUNTERS_BOW_RANGE := 20.0
const HUNTERS_BOW_ATTACK_SPEED := 10.0
const CHAIN_RADIUS := 90.0
const CHAIN_DAMAGE := 0.5
const BAR_WIDTH := 34.0
## Position effects whose value is a count, not a strength: the Training
## bonus on an inherited passive (GDD Mutation) leaves these unchanged.
const COUNT_EFFECTS: Array[PassiveData.PositionEffect] = [PassiveData.PositionEffect.FAST_OPENING,
	PassiveData.PositionEffect.LEAP_EVERY_N, PassiveData.PositionEffect.BLOCK_FIRST_HITS, PassiveData.PositionEffect.SKILL_CHAINS]
## Stats raised by "+X% all stats".
const ALL_STATS: Array[GameEnums.Stat] = [GameEnums.Stat.ATTACK, GameEnums.Stat.DEFENSE, GameEnums.Stat.HP,
	GameEnums.Stat.SPEED, GameEnums.Stat.ATTACK_SPEED]

var instance: MonsterInstance
var data: MonsterData
var team: GameEnums.Team
var row: GameEnums.Row
var is_elite := false
var is_boss := false
var is_summon := false
var arena: Arena
## True while fighting from the passive's preferred row (position part active).
var in_position := false
## [PassiveData, scale] for its own passive and its inherited one (GDD
## Mutation); scale multiplies the inherited passive's numbers (Training).
var base_passives: Array = []
## [PassiveData.PositionEffect, value] of each passive fighting from its row.
var position_effects: Array = []

## Stats after passive base part, gear, synergies, leader bonuses and
## elite multipliers. Dynamic bonuses (buffs, stacks, auras, Draconic) apply on top.
var base_stats: Dictionary = {}
var max_hp := 1.0
var hp := 1.0
var shield := 0.0
var alive := true

var skill_progress := 0.0
var ultimate_progress := 0.0

# Per-wave counters used by PassiveRules (units are rebuilt every wave).
var melee_hits := 0
var ranged_attacks := 0
var ranged_hits := 0
var charges := 0
var blocks_left := 0
var revive_used := false
var gear_revive_used := false
var emergency_heal_used := false
var skill_casts := 0
## Skill strength multiplier (gear echo casts at reduced power).
var skill_power := 1.0
var attacks_made := 0
var stored_skill_damage := 0.0
var passive_timer := 0.0
var regen_timer := 0.0
var ramp_timer := 0.0
## Stacking percent bonuses per stat (e.g. "+2% Attack per hit taken").
var stacks: Dictionary = {}
## Percent bonuses from allies' auras, refreshed by Arena every frame.
var aura: Dictionary = {}

var _attack_cooldown := 0.0
var _stun_time := 0.0
## Seconds of stun immunity left; counts down once the stun has ended.
var _stun_immunity := 0.0
var _buffs: Array[Dictionary] = []  # {stat, value, time}
## True while this (leader) unit casts its ultimate: its numbers are gold.
var casting_ultimate := false
var _statuses: Dictionary = {}  # SkillData.Status -> {value, time}
var _taunt_source: BattleUnit
var _taunt_time := 0.0
var _burn_dps := 0.0
var _burn_time := 0.0
var _burn_tick := 0.0
var _burn_source: BattleUnit
var _water_timer := 0.0
var _battle_time := 0.0
var _opening_stun_used := false
var _target: BattleUnit
var _visual: MonsterVisual
var _lunge_tween: Tween
## The attack or skill animation being played (null when none).
var _action: UnitAction
## The leader's power-up before its ultimate.
var _power_up: UnitAction
## Seconds an attack was ready but had to wait for a skill animation; the
## next attack cooldowns are shorter by this, so attack numbers stay.
var _owed_time := 0.0
var _is_walking := false

# Synergy effect values for this unit (0 when inactive).
var _fire_burn_percent := 0.0
var _water_heal_percent := 0.0
var _thunder_chance := 0.0
var _thunder_targets := 0
var _thunder_stun := false
# Class synergies (one tier at 5): on or off for this unit.
var _avian := false
var _draconic := false
var _aquatic := false
var _reptilian := false
## Aquatic: the dive was used this wave / seconds of dive left.
var _aquatic_used := false
var _dive_time := 0.0
## Draconic: attack number of the last breath (one per attack).
var _last_breath := -1


func setup(unit: MonsterInstance, unit_team: GameEnums.Team, unit_row: GameEnums.Row, owner_arena: Arena) -> void:
	instance = unit
	data = unit.data
	team = unit_team
	row = unit_row
	arena = owner_arena
	in_position = data.passive != null and data.passive.preferred_row != GameEnums.Row.NONE and data.passive.preferred_row == row
	_collect_passives()
	_visual = MonsterVisual.new()
	_visual.scale = Vector2.ONE * SPRITE_SCALE * (1.35 if is_boss else (1.15 if is_elite else 1.0))
	if is_summon:
		_visual.scale *= 0.65
	_visual.flip_h = team == GameEnums.Team.ENEMY
	_visual.aura = unit.is_mutated()
	add_child(_visual)
	_visual.set_monster(data)


func _collect_passives() -> void:
	base_passives.clear()
	position_effects.clear()
	if data.passive:
		base_passives.append([data.passive, 1.0])
	var inherited := instance.mutation_passive()
	if inherited:
		base_passives.append([inherited, instance.mutation_scale()])
	for entry in base_passives:
		var passive: PassiveData = entry[0]
		if passive.position_effect == PassiveData.PositionEffect.NONE or passive.preferred_row != row:
			continue
		var scale: float = 1.0 if COUNT_EFFECTS.has(passive.position_effect) else entry[1]
		position_effects.append([passive.position_effect, passive.position_value * scale])


## Computes base stats. `team_forms` are the leader stages whose team
## passives apply (player team only); `tiers` are the team's active synergies.
func apply_stats(tiers: Dictionary, team_forms: Array[LeaderFormData], stat_multiplier: float, in_special_slot: bool) -> void:
	var percent := {}
	for s in GameEnums.Stat.values():
		percent[s] = 0.0
	var flat := {}
	for s in GameEnums.Stat.values():
		flat[s] = 0.0
	var all_percent := 0.0
	var defense_multiplier := 1.0
	for entry in base_passives:
		var passive: PassiveData = entry[0]
		var scale: float = entry[1]
		for s in passive.base_stats:
			if s == GameEnums.Stat.RANGE:
				flat[s] += passive.base_stats[s] * scale
			else:
				percent[s] += passive.base_stats[s] * scale
		all_percent += passive.base_all_stats * scale
	for form in team_forms:
		if not form.applies_to(instance, row):
			continue
		for s in form.team_stats:
			if s == GameEnums.Stat.RANGE:
				flat[s] += form.team_stats[s]
			else:
				percent[s] += form.team_stats[s]
		all_percent += form.team_all_stats
		if form.team_effect == LeaderFormData.TeamEffect.DEFENSE_MULTIPLIER:
			defense_multiplier += form.team_effect_value / 100.0
	all_percent += instance.training * GameData.balance.training_percent
	# GDD round 6: the leader gets +6% all stats per level above Lv 2.
	if instance.is_leader and team == GameEnums.Team.PLAYER:
		all_percent += RunState.leader_level_bonus_percent()
	for piece in instance.gear:
		for s in piece.stat_percent:
			percent[s] += piece.stat_percent[s]
		for s in piece.stat_flat:
			flat[s] += piece.stat_flat[s]
		all_percent += piece.all_stats_percent
	if row == GameEnums.Row.BACK and instance.has_gear_effect(GearData.Effect.BACKLINE_RANGE_SPEED):
		flat[GameEnums.Stat.RANGE] += HUNTERS_BOW_RANGE
		percent[GameEnums.Stat.ATTACK_SPEED] += HUNTERS_BOW_ATTACK_SPEED
	if in_special_slot:
		for s in percent:
			percent[s] += GameData.balance.special_slot_bonus_percent
	# Synergies (members only).
	var by_element := SynergyData.Kind.ELEMENT
	var by_class := SynergyData.Kind.CLASS
	percent[GameEnums.Stat.ATTACK_SPEED] += SynergyRules.value_for(instance, tiers, by_element, GameEnums.Element.WIND)
	_fire_burn_percent = SynergyRules.value_for(instance, tiers, by_element, GameEnums.Element.FIRE)
	_water_heal_percent = SynergyRules.value_for(instance, tiers, by_element, GameEnums.Element.WATER)
	_thunder_chance = SynergyRules.value_for(instance, tiers, by_element, GameEnums.Element.THUNDER)
	_thunder_targets = int(SynergyRules.value_for(instance, tiers, by_element, GameEnums.Element.THUNDER, true))
	# Thunder's top tier (9) also stuns.
	_thunder_stun = SynergyRules.tier_for(instance, tiers, by_element, GameEnums.Element.THUNDER) == 2
	_avian = SynergyRules.tier_for(instance, tiers, by_class, GameEnums.MonsterClass.AVIAN) >= 0
	_draconic = SynergyRules.tier_for(instance, tiers, by_class, GameEnums.MonsterClass.DRACONIC) >= 0
	_aquatic = SynergyRules.tier_for(instance, tiers, by_class, GameEnums.MonsterClass.AQUATIC) >= 0
	_reptilian = SynergyRules.tier_for(instance, tiers, by_class, GameEnums.MonsterClass.REPTILIAN) >= 0
	# Run blessings (player team).
	if team == GameEnums.Team.PLAYER:
		if arena.blessings.has(Blessing.Type.BULWARK):
			percent[GameEnums.Stat.DEFENSE] += Blessing.BULWARK_DEFENSE
		if arena.blessings.has(Blessing.Type.SWIFTNESS):
			percent[GameEnums.Stat.ATTACK_SPEED] += Blessing.SWIFTNESS_ATTACK_SPEED

	for s in GameEnums.Stat.values():
		var value := data.base_stat(s)
		if s == GameEnums.Stat.DEFENSE:
			# Defense is already a percentage, so bonuses add points.
			value = (value + percent[s] + flat[s]) * defense_multiplier
		else:
			value = (value + flat[s]) * (1.0 + percent[s] / 100.0)
		if ALL_STATS.has(s):
			value *= 1.0 + all_percent / 100.0
		if s == GameEnums.Stat.ATTACK or s == GameEnums.Stat.HP:
			value *= stat_multiplier
		base_stats[s] = value
	max_hp = base_stats[GameEnums.Stat.HP]
	hp = max_hp

	# Wave-start effects.
	var earth := SynergyRules.value_for(instance, tiers, by_element, GameEnums.Element.EARTH)
	add_shield(max_hp * earth / 100.0)
	for form in team_forms:
		if form.team_effect == LeaderFormData.TeamEffect.WAVE_START_SHIELD:
			# The leader's team passive: counts as the leader's shield.
			var before := shield
			add_shield(max_hp * form.team_effect_value / 100.0)
			arena.credit_leader_shield(self, shield - before)
	PassiveRules.on_wave_start(self)


## Called by Arena once both teams are on the field.
func on_battle_start() -> void:
	GearRules.on_battle_start(self)
	if _avian:
		_avian_dive()


## Avian synergy: jumps next to the nearest enemy in the enemy backline (or
## the farthest enemy when nobody stands there) at wave start.
func _avian_dive() -> void:
	var enemies := arena.enemies_of(team)
	var backline := enemies.filter(func(enemy: BattleUnit) -> bool: return enemy.row == GameEnums.Row.BACK)
	var pool: Array = backline if not backline.is_empty() else enemies
	var target: BattleUnit = null
	for enemy: BattleUnit in pool:
		if target == null:
			target = enemy
			continue
		var closer := position.distance_squared_to(enemy.position) < position.distance_squared_to(target.position)
		# Nearest backline enemy; with no backline, the farthest enemy.
		if closer == not backline.is_empty():
			target = enemy
	if target == null:
		return
	var toward_home := (position - target.position).normalized()
	position = arena.clamp_to_field(target.position + toward_home * AVIAN_DIVE_OFFSET)
	arena.show_text(position, "Dive", Color(0.75, 0.88, 1.0))


## Aquatic synergy: diving (can't be targeted, healed or act).
func is_diving() -> bool:
	return _dive_time > 0.0


## Current value of a stat, including dynamic bonuses.
func stat(s: GameEnums.Stat) -> float:
	var bonus: float = stacks.get(s, 0.0) + aura.get(s, 0.0)
	for buff in _buffs:
		if buff.stat == s:
			bonus += buff.value
	var balance := GameData.balance
	if s == GameEnums.Stat.DEFENSE:
		var defense: float = base_stats[s] + bonus
		# Reptilian synergy: double Defense for the first seconds of the wave.
		if _reptilian and _battle_time < REPTILIAN_GUARD_SECONDS:
			defense *= 2.0
		return maxf(_soft_cap(defense, balance.defense_soft_cap), -50.0)
	var value := maxf(base_stats[s] * (1.0 + bonus / 100.0), 0.0)
	if s == GameEnums.Stat.ATTACK_SPEED:
		return _soft_cap(value, balance.attack_speed_soft_cap)
	return value


## GDD soft cap: the part of `value` above `cap` counts half (no hard cap).
static func _soft_cap(value: float, cap: float) -> float:
	return value if value <= cap else cap + (value - cap) * 0.5


## Sum of the leader team passive values of `effect` for this unit's team.
func team_value(effect: LeaderFormData.TeamEffect) -> float:
	return arena.team_value(team, effect)


func _process(_delta: float) -> void:
	queue_redraw()


func tick(delta: float) -> void:
	if not alive:
		return
	_battle_time += delta
	_tick_effects(delta)
	if not alive:
		return
	if _dive_time > 0.0:
		_dive_time -= delta
		modulate.a = 0.35 if _dive_time > 0.0 else 1.0
		return
	PassiveRules.tick(self, delta)
	_visual.hold = _stun_time > 0.0 and not is_powering_up()
	if _stun_time > 0.0:
		_stun_time -= delta
		return
	_stun_immunity = maxf(_stun_immunity - delta, 0.0)
	_tick_skill(delta)
	if arena.leader_unit == self and arena.ultimate_enabled():
		ultimate_progress = minf(ultimate_progress + delta / GameData.balance.ultimate_fill_seconds, 1.0)
	if _is_busy():
		_wait_for_action(delta)
	else:
		_tick_combat(delta)
	if _is_walking:
		_visual.walk(stat(GameEnums.Stat.SPEED))
	else:
		_visual.loop("idle")


## True until the blow of the current animation has landed.
func _is_busy() -> bool:
	return is_powering_up() or (_action != null and _action.is_locked())


## Stands (or dashes) through an animation until its blow lands.
func _wait_for_action(delta: float) -> void:
	_is_walking = false
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_owed_time += delta
	if is_powering_up():
		return
	if _action.dash_target:
		position = _dash_position(delta)
	else:
		position = arena.clamp_to_field(position + arena.separation_push(self) * delta)
	_action.advance(delta)


## Where the dash is `delta` seconds from now: it slides next to its target.
func _dash_position(delta: float) -> Vector2:
	_target = _action.dash_target
	var side := (_action.dash_from - _target.position).normalized()
	if side == Vector2.ZERO:
		side = Vector2.DOWN
	var goal := arena.clamp_to_field(_target.position + side * MELEE_REACH * 0.8)
	return _action.dash_from.lerp(goal, _action.dash_progress(delta))


func _tick_effects(delta: float) -> void:
	for i in range(_buffs.size() - 1, -1, -1):
		_buffs[i].time -= delta
		if _buffs[i].time <= 0.0:
			_buffs.remove_at(i)
	for status in _statuses.keys():
		_statuses[status].time -= delta
		if _statuses[status].time <= 0.0:
			_statuses.erase(status)
	_taunt_time -= delta
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick += BURN_TICK
			var dealt := take_damage(_burn_dps, _burn_source, HitKind.BURN)
			arena.on_burn_tick(_burn_source, dealt)
	if _water_heal_percent > 0.0:
		_water_timer += delta
		if _water_timer >= WATER_HEAL_INTERVAL:
			_water_timer -= WATER_HEAL_INTERVAL
			heal(max_hp * _water_heal_percent / 100.0)


func _tick_skill(delta: float) -> void:
	if data.skill == null:
		return
	skill_progress += delta * stat(GameEnums.Stat.SKILL_RATE) / data.skill.interval
	if skill_progress >= 1.0 and _current_target_valid() and not _is_busy():
		skill_progress = 0.0
		_start_skill()


## Plays the skill animation: the effect starts on the art's frame and the
## skill lands on the hit frame.
func _start_skill() -> void:
	var skill := data.skill
	var anim := AssetPack.animation(data.id, "skill")
	if anim.is_empty():
		SkillCaster.cast(self, skill)
		_after_skill()
		return
	_face(current_target())
	_visual.play_once("skill")
	_action = UnitAction.new()
	var land_time := AssetPack.hit_time(anim)
	if anim.kind == "zigzag_path":
		land_time = AssetPack.frame_time(anim, anim.start)
	var art_time := minf(AssetPack.frame_time(anim, anim.fx_frame), land_time)
	# The plan in use, in an array so the effect event can replace it.
	var held := [SkillCaster.plan_cast(self, skill)]
	SkillCaster.announce(held[0])
	if skill.dash and not held[0].targets.is_empty():
		var plan: SkillCast = held[0]
		plan.has_dashed = true
		_action.dash_target = plan.targets[plan.targets.size() - 1]
		_action.dash_from = position
		_action.dash_start = AssetPack.frame_time(anim, anim.start)
		_action.dash_end = land_time
		_face(_action.dash_target)
		_action.add_event(art_time, SkillArt.play.bind(plan))
	else:
		# Targets are picked when the effect starts, then kept for the hit.
		_action.add_event(art_time, func() -> void:
			held[0] = SkillCaster.plan_cast(self, skill)
			SkillArt.play(held[0])
			if anim.kind == "zigzag_path":
				_run_zigzag(held[0], AssetPack.frame_time(anim, anim.peak - anim.start)))
	_action.add_event(land_time, func() -> void: _land_skill(held[0]))


func _land_skill(plan: SkillCast) -> void:
	if plan.skill.targets_enemies() and not plan.has_dashed and not plan.has_living_target():
		# Everyone aimed at died during the wind-up: aim again.
		plan = SkillCaster.plan_cast(self, plan.skill)
	SkillCaster.land(plan)
	_after_skill()


func _after_skill() -> void:
	arena.report_skill(self)
	# GDD round 6: +2% ultimate charge per leader skill cast.
	ultimate_progress = minf(ultimate_progress + GameData.balance.ultimate_fill_per_skill, 1.0)
	GearRules.on_skill_cast(self, data.skill)


## Zig Zag: the sprite runs through the targets and comes back; the unit
## itself stays in place.
func _run_zigzag(plan: SkillCast, seconds: float) -> void:
	if plan.targets.is_empty():
		return
	var tween := create_tween()
	for target in plan.targets:
		tween.tween_property(_visual, "position", target.position - position, seconds / plan.targets.size())
	tween.tween_property(_visual, "position", Vector2.ZERO, 0.2)


## Plays the leader's power-up, then calls `release` on its trigger frame.
func power_up(release: Callable) -> void:
	var anim := AssetPack.animation(data.id, "ult")
	_power_up = UnitAction.new()
	if anim.is_empty():
		_power_up.add_event(0.0, release)
		return
	_visual.hold = false
	_visual.play_once("ult")
	_power_up.add_event(AssetPack.frame_time(anim, anim.trigger), release)


func is_powering_up() -> bool:
	return _power_up != null and _power_up.is_locked()


## Driven by Arena, so stuns and the leader bench do not stop it.
func tick_power_up(delta: float) -> void:
	if alive and is_powering_up():
		_power_up.advance(delta)


## Turns the sprite toward a unit.
func _face(other: BattleUnit) -> void:
	if other and absf(other.position.x - position.x) > 2.0:
		_visual.flip_h = other.position.x < position.x


func _tick_combat(delta: float) -> void:
	_attack_cooldown -= delta
	_target = _choose_target()
	_is_walking = false
	if _target == null:
		return
	var distance := position.distance_to(_target.position)
	var reach := MELEE_REACH if row == GameEnums.Row.FRONT else stat(GameEnums.Stat.RANGE)
	_face(_target)
	if distance > reach:
		var step := (_target.position - position).normalized() * stat(GameEnums.Stat.SPEED) * delta
		position += step
		_is_walking = true
		_visual.stop_once()
	elif _attack_cooldown <= 0.0:
		var interval := PassiveRules.cooldown_scale(self) / maxf(stat(GameEnums.Stat.ATTACK_SPEED), 0.05)
		var refund := minf(_owed_time, interval * 0.5)
		_owed_time -= refund
		_attack_cooldown = interval - refund
		_start_attack(_target, _attack_cooldown)
	position = arena.clamp_to_field(position + arena.separation_push(self) * delta)


## A taunting enemy overrides the usual nearest-enemy target.
func _choose_target() -> BattleUnit:
	if _taunt_time > 0.0 and is_instance_valid(_taunt_source) and _taunt_source.alive:
		return _taunt_source
	if GearRules.targets_lowest_hp(self):
		var weakest := arena.lowest_hp_enemy_in_range(self, stat(GameEnums.Stat.RANGE))
		if weakest:
			return weakest
	return arena.nearest_enemy(self)


func _current_target_valid() -> bool:
	return _target != null and _target.alive


func current_target() -> BattleUnit:
	return _target if _current_target_valid() else arena.nearest_enemy(self)


## Plays the row's attack animation; the blow lands on its hit frame and shots
## leave on its release frame. Fast attackers play it faster.
func _start_attack(target: BattleUnit, interval: float) -> void:
	var key := "melee" if row == GameEnums.Row.FRONT else "ranged"
	var anim := AssetPack.animation(data.id, key)
	if anim.is_empty():
		_land_attack(target)
		return
	var speed := maxf(AssetPack.seconds(anim) / interval, 1.0)
	_visual.play_once(key, speed)
	_action = UnitAction.new()
	_action.add_event(AssetPack.hit_time(anim) / speed, _land_attack.bind(target))


func _land_attack(target: BattleUnit) -> void:
	if row != GameEnums.Row.FRONT:
		if arena.enemies_in_range(self, stat(GameEnums.Stat.RANGE)).is_empty():
			_attack_cooldown = 0.0  # nobody left to shoot at: attack again at once
			return
		_ranged_attack()
		return
	if not target.alive:
		target = _choose_target()
		if target == null or position.distance_to(target.position) > MELEE_REACH:
			_attack_cooldown = 0.0
			return
	_play_melee_effect(target)
	_melee_attack(target)


## The attack's own slash or bite; a leader whose attack is ranged uses its
## element's claw slash.
func _play_melee_effect(target: BattleUnit) -> void:
	var anim := AssetPack.animation(data.id, "melee")
	if anim.is_empty():
		return
	var strip: String = anim.fx
	if anim.kind != "melee":
		strip = "%s_claw_slash_s%d" % [AssetPack.element_key(data.element), AssetPack.stage(data)]
	arena.effects.play_aimed(strip, target.position, target.position - position)


## Strip of this monster's shots: its own, or its element's orb for a leader
## whose attack is melee. Hopping skills (`as_attack` false) need a strip
## that flies, so beams and drops use the element's dart.
func shot_strip(as_attack := false) -> String:
	var anim := AssetPack.animation(data.id, "ranged")
	if anim.is_empty():
		return ""
	if anim.kind == "proj" or (as_attack and anim.kind != "melee"):
		return anim.fx
	return "%s_proj_%s_s%d" % [AssetPack.element_key(data.element), "orb" if anim.kind == "melee" else "dart", AssetPack.stage(data)]


## "proj", "beam" or "drop".
func shot_kind() -> String:
	var kind: String = AssetPack.animation(data.id, "ranged").get("kind", "proj")
	return "proj" if kind == "melee" else kind


func _melee_attack(target: BattleUnit) -> void:
	var attack := data.melee_attack
	if not _visual.has_strips() and not _visual.play_animation(&"melee"):
		_play_lunge(target.position)
	melee_hits += 1
	attacks_made += 1
	var mods := PassiveRules.before_melee_hit(self, target)
	var bonus: float = mods.percent + GearRules.attack_bonus(self, target, true)
	var ignore_defense: float = mods.ignore_defense
	var damage := stat(GameEnums.Stat.ATTACK) * (attack.damage_multiplier if attack else 1.0) * (1.0 + bonus / 100.0)
	damage += GearRules.attack_flat_damage(self)
	var strikes := 2 if GearRules.double_hit(self, attacks_made) else 1
	for i in strikes:
		if not target.alive:
			break
		var dealt := target.take_damage(damage, self, HitKind.MELEE, ignore_defense)
		PassiveRules.after_melee_hit(self, target, dealt)
		GearRules.after_attack(self, target, dealt, true)
		_after_hit(target, dealt, true)
	if not _opening_stun_used and instance.has_gear_effect(GearData.Effect.FRONTLINE_OPENING_STUN):
		_opening_stun_used = true
		target.stun(instance.gear_effect_value(GearData.Effect.FRONTLINE_OPENING_STUN))


func _ranged_attack() -> void:
	var attack := data.ranged_attack
	_visual.play_animation(&"ranged")
	ranged_attacks += 1
	attacks_made += 1
	var damage := stat(GameEnums.Stat.ATTACK) * (attack.damage_multiplier if attack else 1.0)
	damage *= 1.0 + team_value(LeaderFormData.TeamEffect.RANGED_DAMAGE) / 100.0
	var color := attack.projectile_color if attack else Color.WHITE
	var targets: Array[BattleUnit] = []
	var in_range := arena.enemies_in_range(self, stat(GameEnums.Stat.RANGE))
	if in_range.is_empty():
		return
	if attack and attack.multi_target:
		targets = in_range
	else:
		targets.append(in_range[0])
		if instance.has_gear_effect(GearData.Effect.SECOND_TARGET) and in_range.size() > 1:
			targets.append(in_range[1])
	# Tempest Bow: extra arrows spread over other enemies in range.
	for i in GearRules.spread_arrows(self):
		targets.append(in_range[(i + 1) % in_range.size()])
	if GearRules.double_hit(self, attacks_made):
		targets.append(targets[0])
	for target in targets:
		arena.spawn_projectile(self, target, color, damage)
	if _avian:
		for i in 2:
			arena.spawn_projectile(self, in_range[0], color.lightened(0.4), damage * AVIAN_BONUS_DAMAGE, {"bonus": true})
	PassiveRules.on_ranged_attack(self, in_range[0], color)


## Called when a projectile from this unit arrives. `extra` marks special
## projectiles (Avian bonus shots, passive extra shots).
func projectile_hit(target: BattleUnit, damage: float, extra: Dictionary) -> void:
	if not target.alive:
		return
	if not alive or extra.has("bonus"):
		# Bonus shots, or the shooter died mid-flight: damage only.
		target.take_damage(damage, self, HitKind.RANGED)
		return
	if not extra.is_empty():
		PassiveRules.extra_projectile_hit(self, target, damage, extra)
		return
	ranged_hits += 1
	damage *= 1.0 + (PassiveRules.ranged_bonus(self, target) + GearRules.attack_bonus(self, target, false)) / 100.0
	damage += GearRules.attack_flat_damage(self)
	var dealt := target.take_damage(damage, self, HitKind.RANGED)
	PassiveRules.after_ranged_hit(self, target, dealt)
	GearRules.after_attack(self, target, dealt, false)
	var slow := team_value(LeaderFormData.TeamEffect.RANGED_SLOW)
	if slow > 0.0 and target.alive:
		target.add_buff(GameEnums.Stat.SPEED, -slow, 2.0)
	_after_hit(target, dealt, false)


## Shared on-hit effects of melee and ranged attacks: synergies, leader team
## passives and skill statuses.
func _after_hit(target: BattleUnit, dealt: float, is_melee: bool) -> void:
	arena.report_attack(self)
	# GDD round 6: +1% ultimate charge per leader hit.
	ultimate_progress = minf(ultimate_progress + GameData.balance.ultimate_fill_per_hit, 1.0)
	var attack := stat(GameEnums.Stat.ATTACK)
	if target.alive:
		if _fire_burn_percent > 0.0:
			target.apply_burn(attack * _fire_burn_percent / 100.0 / BURN_DURATION, BURN_DURATION, self)
		if has_status(SkillData.Status.BURN_ON_HIT):
			target.apply_burn(attack * status_value(SkillData.Status.BURN_ON_HIT) / 100.0, BURN_DURATION, self)
		var summon_burn := team_value(LeaderFormData.TeamEffect.SUMMONS_BURN)
		if is_summon and summon_burn > 0.0:
			target.apply_burn(attack * summon_burn / 100.0, BURN_DURATION, self)
		if is_melee:
			var melee_burn := team_value(LeaderFormData.TeamEffect.MELEE_BURN)
			if melee_burn > 0.0:
				target.apply_burn(attack * melee_burn / 100.0, BURN_DURATION, self)
			if randf() * 100.0 < team_value(LeaderFormData.TeamEffect.MELEE_STUN_CHANCE):
				target.stun(0.3)
	if has_status(SkillData.Status.LIFESTEAL):
		heal(dealt * status_value(SkillData.Status.LIFESTEAL) / 100.0)
	if _draconic and attacks_made % DRACONIC_BREATH_EVERY == 0 and _last_breath != attacks_made:
		_draconic_breath(target)
	if _thunder_chance > 0.0 and randf() * 100.0 < _thunder_chance:
		chain_lightning(target, dealt, _thunder_targets, _thunder_stun)
	if has_status(SkillData.Status.CHAIN_ATTACKS):
		chain_lightning(target, dealt, 1)


## Draconic synergy: the breath also hits the enemies next to the target.
func _draconic_breath(target: BattleUnit) -> void:
	_last_breath = attacks_made
	arena.show_text(target.position, "Breath", Color(1.0, 0.6, 0.3))
	var damage := stat(GameEnums.Stat.ATTACK) * DRACONIC_BREATH_DAMAGE
	for enemy in arena.enemies_near(target, DRACONIC_BREATH_RADIUS):
		if enemy != target:
			enemy.take_damage(damage, self, HitKind.EFFECT)


## Lightning jumps from `from` to up to `count` nearby enemies for half the damage.
func chain_lightning(from: BattleUnit, damage: float, count: int, stuns := false) -> void:
	count += int(team_value(LeaderFormData.TeamEffect.EXTRA_CHAINS))
	# GDD: each jump hits a new enemy, jumping on from the last one hit.
	var hit: Array[BattleUnit] = [from]
	var current := from
	for i in count:
		var next: BattleUnit = null
		var best := INF
		for enemy in arena.enemies_near(current, CHAIN_RADIUS):
			var distance := enemy.position.distance_to(current.position)
			if not hit.has(enemy) and distance < best:
				best = distance
				next = enemy
		if next == null:
			break
		arena.spawn_chain(current.position, next.position)
		next.take_damage(damage * CHAIN_DAMAGE, self, HitKind.EFFECT)
		if stuns:
			next.stun(0.5)
		hit.append(next)
		current = next


## Applies damage after dodges, blocks, Defense, reductions and shields.
## Returns the damage after Defense (what the attacker "dealt").
func take_damage(amount: float, source: BattleUnit, kind := HitKind.EFFECT, ignore_defense := 0.0) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	if has_status(SkillData.Status.IMMUNE):
		arena.show_text(position, "Immune", Color(0.9, 0.9, 1.0))
		return 0.0
	if kind != HitKind.BURN and has_status(SkillData.Status.DODGE):
		_statuses.erase(SkillData.Status.DODGE)
		arena.show_text(position, "Dodge", Color(0.9, 0.9, 1.0))
		return 0.0
	if PassiveRules.blocks_hit(self, kind):
		arena.show_text(position, "Block", Color(0.9, 0.9, 1.0))
		return 0.0
	var defense := stat(GameEnums.Stat.DEFENSE) * (1.0 - ignore_defense)
	var after_defense := amount * (1.0 - defense / 100.0)
	var absorbed := amount - after_defense
	var reduced := after_defense * (1.0 - PassiveRules.damage_reduction(self, kind) / 100.0)
	if kind == HitKind.SKILL:
		PassiveRules.store_absorbed(self, after_defense)
	if has_status(SkillData.Status.DAMAGE_REDUCTION):
		reduced *= 1.0 - status_value(SkillData.Status.DAMAGE_REDUCTION) / 100.0
	reduced *= 1.0 - GearRules.damage_reduction(self, kind) / 100.0
	absorbed += after_defense - reduced
	var dealt := reduced
	var blocked := 0.0
	if shield > 0.0:
		blocked = minf(shield, dealt)
		shield -= blocked
		dealt -= blocked
		absorbed += blocked
	arena.report_absorbed(self, absorbed)
	hp -= dealt
	arena.report_damage(source, after_defense, self)
	if _aquatic and not _aquatic_used and hp > 0.0 and hp < max_hp * AQUATIC_DIVE_HP:
		# Aquatic synergy: dives once per wave (no heal from the dive itself).
		_aquatic_used = true
		_dive_time = AQUATIC_DIVE_SECONDS
		arena.show_text(position, "Dive", Color(0.5, 0.85, 1.0))
	_show_damage_number(dealt, blocked, kind, source)
	if kind != HitKind.BURN:
		_flash()
		_react_to_hit(source, amount, kind)
	if hp <= 0.0:
		if PassiveRules.try_revive(self) or GearRules.try_revive(self) or arena.try_team_revive(self):
			return after_defense
		_die(source)
	return after_defense


## GDD readability damage colors: Melee white, Ranged sky blue, Skill pink,
## Ultimate gold and larger with "!", burn small orange; what a shield
## absorbed shows as "(n)" in pale grey-blue.
func _show_damage_number(dealt: float, blocked: float, kind: HitKind, source: BattleUnit) -> void:
	var color := Color.WHITE
	var font_size := 12
	var suffix := ""
	match kind:
		HitKind.RANGED:
			color = Readable.kind_color(Readable.Kind.RANGED)
		HitKind.SKILL:
			color = Readable.kind_color(Readable.Kind.SKILL)
		HitKind.BURN:
			color = Readable.DOT_COLOR
			font_size = 10
	if source and source.casting_ultimate:
		color = Readable.kind_color(Readable.Kind.ULTIMATE)
		font_size = 16
		suffix = "!"
	arena.show_number(position, dealt, color, font_size, "", suffix)
	arena.show_number(position + Vector2(12, 6), blocked, Readable.SHIELD_COLOR, 11, "(", ")")


## Thorn-like reactions and "when hit" passives.
func _react_to_hit(source: BattleUnit, amount: float, kind: HitKind) -> void:
	PassiveRules.after_hit_taken(self, source, kind)
	GearRules.after_hit_taken(self, source, amount, kind)
	if source == null or not source.alive:
		return
	var attack := stat(GameEnums.Stat.ATTACK)
	if kind == HitKind.MELEE:
		if has_status(SkillData.Status.BURN_ATTACKERS):
			source.apply_burn(attack * status_value(SkillData.Status.BURN_ATTACKERS) / 100.0, 2.0, self)
	if (kind == HitKind.MELEE or kind == HitKind.RANGED) and has_status(SkillData.Status.SHOCK_ATTACKERS):
		arena.spawn_chain(position, source.position)
		source.take_damage(attack * status_value(SkillData.Status.SHOCK_ATTACKERS) / 100.0, self)


## Heals this unit. `healer` (if any) applies its heal bonuses and effects.
func heal(amount: float, healer: BattleUnit = null) -> void:
	if not alive or amount <= 0.0 or is_diving():
		return
	if healer:
		var bonus := healer.team_value(LeaderFormData.TeamEffect.HEALING)
		if healer.data.element == GameEnums.Element.WATER:
			bonus += healer.team_value(LeaderFormData.TeamEffect.WATER_HEALING)
		bonus += PassiveRules.on_heal(healer, self) + GearRules.support_bonus(healer)
		amount *= 1.0 + bonus / 100.0
	var healed := minf(amount, max_hp - hp)
	hp += healed
	if healed > 0.5:
		arena.report_heal(self, healed, healer)
		arena.show_number(position, healed, Readable.HEAL_COLOR, 12, "+")
		if healer:
			var heal_shield := team_value(LeaderFormData.TeamEffect.HEALS_SHIELD)
			heal_shield += healer.instance.gear_effect_value(GearData.Effect.HEAL_SHIELD)
			if heal_shield > 0.0:
				add_shield(max_hp * heal_shield / 100.0, null, healer)


## Adds a shield. `giver` (if any) applies its shield bonuses. `credit` is
## who the shield counts for in the logs (default: the giver, else itself).
func add_shield(amount: float, giver: BattleUnit = null, credit: BattleUnit = null) -> void:
	if amount <= 0.0:
		return
	var bonus := team_value(LeaderFormData.TeamEffect.STRONGER_SHIELDS)
	if giver:
		bonus += GearRules.support_bonus(giver)
	var added := amount * (1.0 + bonus / 100.0)
	shield += added
	var source := credit if credit else (giver if giver else self)
	arena.report_shield(source, added, self)


## GDD: after a stun ends, the unit is immune to stuns for a short time.
func stun(seconds: float) -> void:
	# Reptilian synergy: immune to stun.
	if _reptilian or (_stun_time <= 0.0 and _stun_immunity > 0.0):
		return
	_stun_time = maxf(_stun_time, seconds)
	_stun_immunity = GameData.balance.stun_immunity_seconds


func is_stunned() -> bool:
	return _stun_time > 0.0


## Burns for `damage_per_second` every second for `seconds`. A new burn
## refreshes the old one, keeping the stronger damage rate.
func apply_burn(damage_per_second: float, seconds: float, source: BattleUnit) -> void:
	if not alive or damage_per_second <= 0.0:
		return
	if source:
		seconds += source.burn_extension()
	if _burn_time <= 0.0:
		_burn_dps = damage_per_second
		_burn_tick = BURN_TICK
	else:
		_burn_dps = maxf(_burn_dps, damage_per_second)
	_burn_time = maxf(_burn_time, seconds)
	_burn_source = source


func is_burning() -> bool:
	return _burn_time > 0.0


## Extra seconds this unit's burns last (leader passive, Boiling Depths).
func burn_extension() -> float:
	var extra := team_value(LeaderFormData.TeamEffect.LONGER_BURNS)
	for entry in base_passives:
		if entry[0].base_effect == PassiveData.BaseEffect.LONGER_BURNS:
			extra += 2.0
	return extra


## Percent buff (DEFENSE: points) for `seconds`. Negative values are debuffs.
func add_buff(s: GameEnums.Stat, value: float, seconds: float) -> void:
	# Reptilian synergy: immune to slow.
	if _reptilian and s == GameEnums.Stat.SPEED and value < 0.0:
		return
	_buffs.append({"stat": s, "value": value, "time": seconds})


## Removes every slow (negative Speed buff).
func cleanse_slows() -> void:
	for i in range(_buffs.size() - 1, -1, -1):
		if _buffs[i].stat == GameEnums.Stat.SPEED and _buffs[i].value < 0.0:
			_buffs.remove_at(i)


func add_status(status: SkillData.Status, value: float, seconds: float) -> void:
	_statuses[status] = {"value": value, "time": seconds}


func has_status(status: SkillData.Status) -> bool:
	return _statuses.has(status)


func status_value(status: SkillData.Status) -> float:
	return _statuses[status].value if _statuses.has(status) else 0.0


## Forces this unit to attack `source` for `seconds`.
func taunt(source: BattleUnit, seconds: float) -> void:
	_taunt_source = source
	_taunt_time = maxf(_taunt_time, seconds)


func fill_skill_bar(amount: float) -> void:
	skill_progress = minf(skill_progress + amount, 1.0)


## Moves `distance` pixels away from `origin` (negative = toward it).
func push_from(origin: Vector2, distance: float) -> void:
	var direction := (position - origin).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.UP if team == GameEnums.Team.ENEMY else Vector2.DOWN
	position = arena.clamp_to_field(position + direction * distance)


## Jumps next to `target` (dashes, leaps, pounces).
func dash_to(target: BattleUnit) -> void:
	var side := (position - target.position).normalized()
	if side == Vector2.ZERO:
		side = Vector2.DOWN
	position = arena.clamp_to_field(target.position + side * MELEE_REACH * 0.8)
	_target = target


func _die(killer: BattleUnit) -> void:
	alive = false
	hp = 0.0
	for action: UnitAction in [_action, _power_up]:
		if action:
			action.cancel()
	PassiveRules.on_death(self)
	arena.report_death(self, killer)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(hide)
	died.emit(self)


# --- Placeholder animation tweens (GDD: idle bob, attack lunge, hit flash) ---

func _play_lunge(toward: Vector2) -> void:
	if _lunge_tween and _lunge_tween.is_running():
		return
	var offset := (toward - position).normalized() * 8.0
	_lunge_tween = create_tween()
	_lunge_tween.tween_property(_visual, "position", offset, 0.08)
	_lunge_tween.tween_property(_visual, "position", Vector2.ZERO, 0.12)


func _flash() -> void:
	_visual.modulate = Color(3, 3, 3)
	var tween := create_tween()
	tween.tween_property(_visual, "modulate", Color.WHITE, 0.15)


## Icons of the effects active on this unit, in a row above its bars
## (GDD readability). The first time an icon shows, its name floats up too.
func _draw_status_icons(at: Vector2) -> void:
	var keys: Array[StringName] = []
	if is_burning():
		keys.append(&"burn")
	if is_stunned():
		keys.append(&"stun")
	for buff in _buffs:
		if buff.stat == GameEnums.Stat.SPEED and buff.value < 0.0:
			keys.append(&"slow")
			break
	if shield > 0.0:
		keys.append(&"shield")
	if has_status(SkillData.Status.CHAIN_ATTACKS):
		keys.append(&"chain")
	if has_status(SkillData.Status.BURN_ATTACKERS) or has_status(SkillData.Status.SHOCK_ATTACKERS):
		keys.append(&"thorns")
	for i in keys.size():
		var style: Array = Readable.STATUS[keys[i]]
		# 16 px pixel icon drawn at 10 px over the unit, nearest filtering.
		draw_texture_rect(Readable.icon_texture(style[0]), Rect2(at + Vector2(i * 11, -9), Vector2(10, 10)), false)
		if GameSettings.mark_icon_seen(style[2]):
			arena.show_text(position + Vector2(0, -12), style[2], Color(style[1]), 11)


func _draw() -> void:
	if not alive:
		return
	var top := -24.0 * _visual.scale.y / SPRITE_SCALE - 8.0
	var left := -BAR_WIDTH / 2.0
	draw_rect(Rect2(left, top, BAR_WIDTH, 4), Color(0.1, 0.1, 0.1))
	var hp_color := Color(0.3, 0.9, 0.3) if team == GameEnums.Team.PLAYER else Color(0.95, 0.3, 0.3)
	draw_rect(Rect2(left, top, BAR_WIDTH * clampf(hp / max_hp, 0, 1), 4), hp_color)
	if shield > 0.0:
		draw_rect(Rect2(left, top - 2, BAR_WIDTH * clampf(shield / max_hp, 0, 1), 2), Color(0.85, 0.85, 1.0))
	draw_rect(Rect2(left, top + 5, BAR_WIDTH, 2), Color(0.1, 0.1, 0.1))
	draw_rect(Rect2(left, top + 5, BAR_WIDTH * clampf(skill_progress, 0, 1), 2), Readable.stat_color(GameEnums.Stat.SKILL_RATE))
	_draw_status_icons(Vector2(left, top - 4))
	if arena.leader_unit == self and arena.ultimate_enabled():
		var ult_color := Color(1, 0.85, 0.2) if ultimate_progress >= 1.0 else Color(0.7, 0.55, 0.15)
		draw_rect(Rect2(left, top + 8, BAR_WIDTH * ultimate_progress, 2), ult_color)
	if instance.is_mutated():
		var reach := 16.0 * absf(_visual.scale.x)
		MutationMark.draw_icon(self, Vector2(-reach - 4.0, -reach + 10.0), 12)
