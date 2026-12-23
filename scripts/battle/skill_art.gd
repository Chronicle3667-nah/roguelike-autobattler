class_name SkillArt
extends RefCounted
## Shows a skill with the asset pack's effects and times when each blow lands.
## The game's rules decide who is hit; the art is placed where the hits land
## and area effects are scaled to the skill's real size.

const T := SkillData.Target
## Pack effect sizes for effects drawn once per target.
const EACH_TARGET_SCALE := 1.4
const SMALL_SCALE := 1.2
## Radius of the shared ring and burst strips, in pack pixels.
const SHARED_RADIUS := 34.0
const STATUS_SECONDS := 0.9
## Seconds between the shots of a volley, between falling strikes, and until a
## falling strike lands.
const VOLLEY_GAP := 0.06
const FALL_GAP := 0.09
const FALL_SECONDS := 0.3
## Statuses that protect: shown with the element's shield bubble.
const SHIELDING: Array[SkillData.Status] = [SkillData.Status.DAMAGE_REDUCTION, SkillData.Status.IMMUNE, SkillData.Status.DODGE]


## Effects shown when the cast is released.
static func play(plan: SkillCast) -> void:
	var anim := plan.animation()
	if anim.is_empty():
		_play_shared(plan)
	elif plan.skill.targets_enemies():
		_play_attack(plan, anim)
	else:
		_play_support(plan, anim)


static func _play_attack(plan: SkillCast, anim: Dictionary) -> void:
	var caster := plan.caster
	var effects := caster.arena.effects
	var skill := plan.skill
	if skill.target == T.AROUND_SELF:
		effects.attach(anim.fx, caster, skill.radius / anim.radius)
		return
	if plan.focus == null:
		return
	var at := plan.focus.position
	if anim.kind == "dash_trail":
		effects.trail(anim, caster, plan.origin, plan.aim(), AssetPack.frame_time(anim, anim.peak - anim.start + 2))
		return
	if anim.get("mode", "") == "pounce":
		effects.play_arc(anim.fx, plan.origin, at)
		return
	match skill.target:
		T.ALL_ENEMIES:
			effects.wave(plan.origin, plan.aim(), _wave_distance(plan))
		T.CONE:
			effects.play_cone(anim.fx, caster.position, plan.aim(), skill.radius, anim.radius)
		T.LINE:
			effects.play_line(anim.fx, caster.position, caster.position + plan.aim() * SkillCaster.LINE_LENGTH)
		T.AREA, T.LARGEST_GROUP:
			if anim.kind != "proj":
				effects.play(anim.fx, at, skill.radius / anim.radius)
		T.ALL_IN_RANGE:
			for target in plan.targets:
				effects.play(anim.fx, target.position, EACH_TARGET_SCALE)
		T.RANDOM_ENEMIES:
			if anim.kind == "target":
				for target in plan.targets:
					effects.play(anim.fx, target.position, SMALL_SCALE)
		T.BOUNCE:
			pass  # drawn hop by hop in `deliver`
		_:
			_play_single(plan, anim, at)


## Skills that hit one enemy.
static func _play_single(plan: SkillCast, anim: Dictionary, at: Vector2) -> void:
	var effects := plan.caster.arena.effects
	match anim.kind:
		"melee":
			effects.play_aimed(anim.fx, at, plan.aim())
		"cone":
			var reach := clampf(plan.caster.position.distance_to(at), anim.radius, anim.radius * AssetPack.PIXEL_SCALE)
			effects.play_cone(anim.fx, plan.caster.position, plan.aim(), reach, anim.radius)
		"beam", "path_span":
			effects.play_line(anim.fx, plan.caster.position, at)
		"aura", "target":
			effects.play(anim.fx, at)


## Casts on the caster or its team.
static func _play_support(plan: SkillCast, anim: Dictionary) -> void:
	var caster := plan.caster
	var effects := caster.arena.effects
	if anim.kind == "target":
		# Downpour: a rain cloud over each healed ally, raining until the next pulse.
		for ally in plan.targets:
			effects.attach(anim.fx, ally, SMALL_SCALE, plan.skill.pulse_interval)
	elif anim.fx == "lava_wall_barrier":
		effects.play(anim.fx, caster.position + plan.aim() * 26.0, EACH_TARGET_SCALE)
	else:
		var seen_from_top: bool = anim.has("fx_down") and caster.team == GameEnums.Team.ENEMY
		effects.attach(anim.fx_down if seen_from_top else anim.fx, caster)


## Ultimates and follow-up parts: the element's shared effects.
static func _play_shared(plan: SkillCast) -> void:
	var skill := plan.skill
	if not skill.targets_enemies():
		return
	var effects := plan.caster.arena.effects
	var element := AssetPack.element_key(plan.caster.data.element)
	if skill.damage > 0.0:
		match skill.target:
			T.AROUND_SELF:
				effects.play(element + "_skill_ring_s3", plan.caster.position, skill.radius / SHARED_RADIUS)
			T.AREA, T.LARGEST_GROUP:
				if plan.focus:
					effects.play(element + "_skill_area_burst_s3", plan.focus.position, skill.radius / SHARED_RADIUS)
			T.RANDOM_ENEMIES:
				pass  # falls target by target in `deliver`
			_:
				for target in plan.targets:
					effects.play(element + "_skill_area_burst_s3", target.position, SMALL_SCALE)
	if skill.taunt_seconds > 0.0:
		for target in plan.targets:
			effects.attach("status_taunt", target, AssetPack.PIXEL_SCALE, STATUS_SECONDS)


## Effect on each ally a skill reaches: heal sparkles, a shield bubble, or a
## small element ring for buffs (the pack has no buff overlay).
static func show_on_ally(plan: SkillCast, ally: BattleUnit) -> void:
	var skill := plan.skill
	var effects := plan.caster.arena.effects
	var element := AssetPack.element_key(plan.caster.data.element)
	var fx: String = plan.animation().get("fx", "")
	if skill.target == T.SELF and fx != "" and fx != "lava_wall_barrier":
		return  # the cast itself already wraps the caster
	if skill.heal_attack > 0.0 or skill.heal_max_hp > 0.0:
		effects.attach("status_heal", ally, AssetPack.PIXEL_SCALE, STATUS_SECONDS)
	if skill.shield_max_hp > 0.0 or SHIELDING.has(skill.status):
		effects.attach("shield_" + element, ally, AssetPack.PIXEL_SCALE, STATUS_SECONDS)
	elif skill.buff_value != 0.0 or skill.status != SkillData.Status.NONE or skill.special != SkillData.Special.NONE:
		effects.attach(element + "_skill_ring_s1", ally, SMALL_SCALE)


## Calls `strike` for each enemy hit, at the moment the art reaches it.
static func deliver(plan: SkillCast, strike: Callable) -> void:
	var arena := plan.caster.arena
	var anim := plan.animation()
	var kind: String = anim.get("kind", "")
	var skill := plan.skill
	if kind == "" and plan.is_ultimate and skill.target == T.RANDOM_ENEMIES:
		_fall(plan, strike)
	elif kind == "proj" and plan.focus:
		arena.fly(anim.fx, plan.caster.position, plan.focus, _on_shot_landed.bind(plan, strike))
	elif kind == "path_span" and skill.target == T.RANDOM_ENEMIES:
		for i in plan.targets.size():
			arena.later(i * VOLLEY_GAP, _shoot.bind(plan, plan.targets[i], strike))
	elif kind == "zigzag_path":
		_zigzag(plan, anim, strike)
	elif kind != "" and skill.target == T.BOUNCE:
		_hop(plan, 0, plan.caster.position, strike)
	elif kind == "wave_sweep":
		for target in plan.targets:
			arena.later(maxf((target.position - plan.origin).dot(plan.aim()), 0.0) / EffectLayer.WAVE_SPEED, strike.bind(target))
	else:
		for target in plan.targets:
			strike.call(target)


static func _on_shot_landed(plan: SkillCast, strike: Callable) -> void:
	var skill := plan.skill
	if skill.target != T.AREA:
		strike.call(plan.focus)
		return
	# The blast: everyone near the point where the shot lands.
	var arena := plan.caster.arena
	var element := AssetPack.element_key(plan.caster.data.element)
	arena.effects.play("%s_skill_area_burst_s%d" % [element, AssetPack.stage(plan.caster.data)], plan.focus.position, skill.radius / SHARED_RADIUS)
	for enemy in arena.enemies_near(plan.focus, skill.radius):
		strike.call(enemy)


## One small dart of a volley.
static func _shoot(plan: SkillCast, target: BattleUnit, strike: Callable) -> void:
	var strip := "%s_proj_dart_s%d" % [AssetPack.element_key(plan.caster.data.element), AssetPack.stage(plan.caster.data)]
	plan.caster.arena.fly(strip, plan.caster.position, target, strike.bind(target), EACH_TARGET_SCALE)


## Rockfall, Judgement Storm: one falling strike per target, one after another.
static func _fall(plan: SkillCast, strike: Callable) -> void:
	var arena := plan.caster.arena
	var strip := AssetPack.element_key(plan.caster.data.element) + "_skill_fall_streak_s3"
	for i in plan.targets.size():
		var target := plan.targets[i]
		arena.later(i * FALL_GAP, func() -> void: arena.effects.play(strip, target.position, EACH_TARGET_SCALE))
		arena.later(i * FALL_GAP + FALL_SECONDS, strike.bind(target))


## Chain Bolt, Wind Pearl: one shot that jumps from enemy to enemy.
static func _hop(plan: SkillCast, index: int, from: Vector2, strike: Callable) -> void:
	if index >= plan.targets.size():
		return
	var target := plan.targets[index]
	plan.caster.arena.fly(plan.caster.shot_strip(), from, target, func() -> void:
		strike.call(target)
		_hop(plan, index + 1, target.position, strike))


## Zig Zag: the caster's sprite runs through its targets, hitting each on the way.
static func _zigzag(plan: SkillCast, anim: Dictionary, strike: Callable) -> void:
	var arena := plan.caster.arena
	var leg_seconds := AssetPack.frame_time(anim, anim.peak - anim.start) / maxi(plan.targets.size(), 1)
	var from := plan.caster.position
	for i in plan.targets.size():
		var target := plan.targets[i]
		var leg_start := from
		var leg_end := target.position
		arena.later(leg_seconds * i, func() -> void: arena.effects.play_line(anim.fx, leg_start, leg_end))
		arena.later(leg_seconds * (i + 1), strike.bind(target))
		from = leg_end


static func _wave_distance(plan: SkillCast) -> float:
	var furthest := 0.0
	for target in plan.targets:
		furthest = maxf(furthest, (target.position - plan.origin).dot(plan.aim()))
	return furthest + 50.0
