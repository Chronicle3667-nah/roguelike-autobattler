class_name Arena
extends Node2D
## Runs one battle phase: spawns both teams as BattleUnits, steps the
## simulation, answers targeting queries, draws effects and reports the
## result. Knows nothing about menus or the run; BattleScreen drives it.

signal finished(player_won: bool)
signal enemy_defeated(spawn: WaveData.EnemySpawn)

const PROJECTILE_SPEED := 420.0
## Shots drawn as beams or falling drops hit after this long instead of flying.
const BEAM_SECONDS := 0.05
const DROP_SECONDS := 0.3
const EXTRA_SHOT_SCALE := 1.3

var running := false
var units: Array[BattleUnit] = []
var leader_unit: BattleUnit
## Asset pack effects, drawn below the monsters.
var effects: EffectLayer
## The act's battlefield hazard (ActHazard), below the monsters.
var hazard: ActHazard
## Shows the leader's ultimate; set by the battle screen (null = no cutscenes).
var cutscene: UltimateCutscene
## Run progress counters gathered for the player team this battle.
var stats := {
	LeaderData.Condition.DEFEAT_ENEMIES: 0,
	LeaderData.Condition.LAND_ATTACKS: 0,
	LeaderData.Condition.ABSORB_DAMAGE: 0.0,
	LeaderData.Condition.HEAL_HP: 0.0,
	LeaderData.Condition.DEAL_DAMAGE: 0.0,
}

var _ultimate_enabled := false
## Leader stages whose team passives apply to the player team.
var _team_forms: Array[LeaderFormData] = []
## Run blessings (player team) and the Ascension enemy HP multiplier; set by
## the battle screen before `start`.
var blessings: Array[Blessing.Type] = []
var enemy_hp_multiplier := 1.0
## Ultimate charge the leader starts the wave with (GDD round 6: it carries
## over between waves and nodes); set by the battle screen before `start`.
var ultimate_start_charge := 0.0
## Seconds the current wave has run (bot log: GDD round 6 wave length).
var battle_time := 0.0
## Wave damage meter for the player team:
## MonsterInstance -> {dealt, taken, healed}.
var meter := {}
## Leader contribution this wave (GDD round 5 bot log): damage, shields,
## heals, skill casts, ultimates, the player team's total damage, and
## seconds on the field vs on the leader bench.
var leader_report := {}
## Team -> HP fraction for the next ally that dies (ultimate "revive" effects).
var _team_revive: Dictionary = {}
var _pulses: Array[Dictionary] = []  # {caster, skill, left, time}
var _spawn_of: Dictionary = {}  # BattleUnit -> WaveData.EnemySpawn
var _later: Array[Dictionary] = []  # {time, call}
var _projectiles: Array[Dictionary] = []
var _effects: Array[Dictionary] = []  # short-lived lines / bursts to draw


func _ready() -> void:
	effects = EffectLayer.new()
	add_child(effects)
	hazard = ActHazard.new()
	add_child(hazard)


## `player` are fielded MonsterInstances; `leader` the leader instance when it
## fights or casts from the bench; `team_forms` the leader stages whose team
## passives are unlocked.
func start(player: Array[MonsterInstance], wave: WaveData, team_forms: Array[LeaderFormData], leader: MonsterInstance, ultimate_enabled: bool) -> void:
	clear()
	battle_time = 0.0
	leader_report = {"damage": 0.0, "shields": 0.0, "heals": 0.0, "skills": 0, "ultimates": 0, "team_damage": 0.0, "team_heals": 0.0, "team_shields": 0.0, "field_time": 0.0, "bench_time": 0.0}
	_ultimate_enabled = ultimate_enabled
	_team_forms = team_forms
	var no_forms: Array[LeaderFormData] = []
	var player_tiers := SynergyRules.active_tiers(player)
	for unit in player:
		if unit.is_dead():
			continue
		var in_special := unit.zone == GameEnums.Zone.LEADER_SLOT_A or unit.zone == GameEnums.Zone.LEADER_SLOT_B
		var battle_unit := _spawn(unit, GameEnums.Team.PLAYER, unit.row(), BoardLayout.slot_position(unit.zone, unit.slot_index))
		battle_unit.apply_stats(player_tiers, team_forms, 1.0, in_special)
		# GDD step 2: the HP left from the last wave of this node.
		battle_unit.hp = battle_unit.max_hp * unit.hp_fraction
		if unit == leader:
			leader_unit = battle_unit
	# A support leader on the leader bench still casts its ultimate from there.
	if leader and not leader.is_dead() and leader_unit == null and ultimate_enabled:
		leader_unit = _spawn(leader, GameEnums.Team.PLAYER, GameEnums.Row.NONE, BoardLayout.slot_position(GameEnums.Zone.LEADER_BENCH, 0))
		leader_unit.apply_stats(player_tiers, team_forms, 1.0, false)
		leader_unit.set_meta(&"benched", true)
		units.erase(leader_unit)
	if leader_unit and ultimate_enabled:
		leader_unit.ultimate_progress = ultimate_start_charge
	var enemy_team: Array[MonsterInstance] = []
	for spawn in wave.living_enemies():
		enemy_team.append(spawn.instance)
	var enemy_tiers := SynergyRules.active_tiers(enemy_team)
	var balance := GameData.balance
	for spawn in wave.living_enemies():
		var inst := spawn.instance
		var multiplier := wave.boss_multiplier if spawn.is_boss else (balance.elite_stat_multiplier if spawn.is_elite else 1.0)
		multiplier *= wave.stat_scale
		var battle_unit := BattleUnit.new()
		battle_unit.is_elite = spawn.is_elite
		battle_unit.is_boss = spawn.is_boss
		_add_unit(battle_unit, inst, GameEnums.Team.ENEMY, inst.row(), BoardLayout.slot_position(inst.zone, inst.slot_index, GameEnums.Team.ENEMY))
		battle_unit.apply_stats(enemy_tiers, no_forms, multiplier, false)
		# Ascension multiplier and the GDD round 6 HP bonus for longer waves.
		battle_unit.max_hp *= enemy_hp_multiplier * balance.enemy_hp_multiplier
		battle_unit.base_stats[GameEnums.Stat.HP] = battle_unit.max_hp
		battle_unit.hp = battle_unit.max_hp * spawn.hp_fraction
		_spawn_of[battle_unit] = spawn
	_spawn_beast_summons(player, player_tiers, GameEnums.Team.PLAYER)
	_spawn_beast_summons(enemy_team, enemy_tiers, GameEnums.Team.ENEMY)
	for battle_unit in units:
		battle_unit.on_battle_start()
	running = true


func _spawn(unit: MonsterInstance, team: GameEnums.Team, row: GameEnums.Row, pos: Vector2) -> BattleUnit:
	var battle_unit := BattleUnit.new()
	_add_unit(battle_unit, unit, team, row, pos)
	return battle_unit


func _add_unit(battle_unit: BattleUnit, unit: MonsterInstance, team: GameEnums.Team, row: GameEnums.Row, pos: Vector2) -> void:
	battle_unit.position = pos
	battle_unit.setup(unit, team, row, self)
	add_child(battle_unit)
	units.append(battle_unit)


## Beast synergy (one tier at 5): each fielded Beast monster creates one
## smaller copy that uses the same attack type. An evolved monster summons
## its previous form; a Form 1 summons a smaller Form 1.
func _spawn_beast_summons(team_units: Array[MonsterInstance], tiers: Dictionary, team: GameEnums.Team) -> void:
	var beast := GameData.synergy_for(SynergyData.Kind.CLASS, GameEnums.MonsterClass.BEAST)
	if beast == null or not tiers.has(beast):
		return
	for battle_unit in units.duplicate():
		if battle_unit.is_summon or battle_unit.team != team or not battle_unit.instance.classes().has(GameEnums.MonsterClass.BEAST):
			continue
		var form := GameData.previous_form(battle_unit.data)
		var copy := MonsterInstance.new(form if form else battle_unit.data)
		var summon := BattleUnit.new()
		summon.is_summon = true
		var offset := Vector2(randf_range(-20, 20), 24 if team == GameEnums.Team.PLAYER else -24)
		_add_unit(summon, copy, team, battle_unit.row, clamp_to_field(battle_unit.position + offset))
		var no_forms: Array[LeaderFormData] = []
		summon.apply_stats({}, no_forms, GameData.balance.beast_summon_stat_ratio, false)


func clear() -> void:
	if hazard:
		hazard.clear()
	running = false
	for battle_unit in units:
		battle_unit.queue_free()
	if leader_unit and is_instance_valid(leader_unit) and leader_unit.get_parent() == self:
		leader_unit.queue_free()
	units.clear()
	leader_unit = null
	_spawn_of.clear()
	_projectiles.clear()
	_later.clear()
	effects.clear()
	_effects.clear()
	_pulses.clear()
	_team_revive.clear()
	_team_forms = []
	meter = {}
	for key in stats:
		stats[key] = 0
	for child in get_children():
		if child is Label:
			child.queue_free()


func ultimate_enabled() -> bool:
	return _ultimate_enabled


## Player clicked the leader: cast its ultimate if the bar is full. The leader
## powers up first; the ultimate lands on that animation's trigger frame.
func try_cast_ultimate(skill: SkillData) -> bool:
	if not running or leader_unit == null or not leader_unit.alive or leader_unit.ultimate_progress < 1.0 or leader_unit.is_powering_up() or is_frozen():
		return false
	leader_unit.power_up(_release_ultimate.bind(skill))
	return true


func _release_ultimate(skill: SkillData) -> void:
	if cutscene and cutscene.is_wanted():
		# Freezes the battle (units, shots, effects, wave timer) meanwhile.
		process_mode = Node.PROCESS_MODE_DISABLED
		await cutscene.play(leader_unit.data, skill)
		process_mode = Node.PROCESS_MODE_INHERIT
		if not running:
			return
	leader_unit.ultimate_progress = 0.0
	# Damage numbers of the ultimate are gold (GDD readability).
	leader_unit.casting_ultimate = true
	SkillCaster.cast(leader_unit, skill)
	leader_unit.casting_ultimate = false
	_add_leader_report("ultimates", 1)


## True while an ultimate cutscene holds the battle.
func is_frozen() -> bool:
	return process_mode == Node.PROCESS_MODE_DISABLED


## Sum of the unlocked leader team passive values of `effect` for `team`.
func team_value(team: GameEnums.Team, effect: LeaderFormData.TeamEffect) -> float:
	if team != GameEnums.Team.PLAYER:
		return 0.0
	var total := 0.0
	for form in _team_forms:
		if form.team_effect == effect:
			total += form.team_effect_value
	# Blessings that work like team passives.
	if effect == LeaderFormData.TeamEffect.LONGER_BURNS and blessings.has(Blessing.Type.KINDLING):
		total += Blessing.KINDLING_BURN_SECONDS
	if effect == LeaderFormData.TeamEffect.HEALING and blessings.has(Blessing.Type.TIDECALL):
		total += Blessing.TIDECALL_HEALING
	return total


## Repeats a multi-pulse skill (the first pulse is cast right away).
func schedule_pulses(caster: BattleUnit, skill: SkillData) -> void:
	_pulses.append({"caster": caster, "skill": skill, "left": skill.pulses - 1, "time": skill.pulse_interval})


func set_team_revive(team: GameEnums.Team, hp_fraction: float) -> void:
	_team_revive[team] = hp_fraction


## The first ally to die after a revive effect comes back instead.
func try_team_revive(unit: BattleUnit) -> bool:
	if not _team_revive.has(unit.team) or unit.is_summon:
		return false
	unit.hp = unit.max_hp * _team_revive[unit.team]
	_team_revive.erase(unit.team)
	show_text(unit.position, "Revived", Color(1, 0.8, 0.4))
	return true


## Burn ticks: Boiling Depths heals the team, Hearth Spirit heals the burner.
func on_burn_tick(source: BattleUnit, dealt: float) -> void:
	if source == null or not is_instance_valid(source) or dealt <= 0.0:
		return
	# Boiling Depths: part of the burner's own burn damage heals its team.
	var leech := PassiveRules.burn_team_heal(source)
	if leech > 0.0:
		var allies := allies_of(source.team)
		for ally in allies:
			ally.heal(dealt * leech / 100.0 / allies.size())
	var burn_heal := team_value(source.team, LeaderFormData.TeamEffect.BURN_HEALS)
	if burn_heal > 0.0 and source.alive:
		source.heal(source.max_hp * burn_heal / 100.0)


func _physics_process(delta: float) -> void:
	if not running:
		return
	for battle_unit in units.duplicate():
		battle_unit.tick(delta)
	battle_time += delta
	if leader_unit:
		leader_unit.tick_power_up(delta)
		_add_leader_report("bench_time" if leader_unit.has_meta(&"benched") else "field_time", delta)
	# A benched support leader only charges its ultimate.
	if leader_unit and leader_unit.has_meta(&"benched") and _ultimate_enabled:
		leader_unit.ultimate_progress = minf(leader_unit.ultimate_progress + delta / GameData.balance.ultimate_fill_seconds, 1.0)
	_update_auras()
	_tick_pulses(delta)
	_tick_later(delta)
	_tick_projectiles(delta)
	_tick_effects(delta)
	hazard.tick(delta)
	queue_redraw()
	_check_end()


func _check_end() -> void:
	var player_alive := false
	var enemy_alive := false
	for battle_unit in units:
		if not battle_unit.alive:
			continue
		if battle_unit.team == GameEnums.Team.PLAYER:
			player_alive = true
		else:
			enemy_alive = true
	if not enemy_alive or not player_alive:
		running = false
		hazard.clear()
		finished.emit(not enemy_alive)


## GDD step 2: player monsters keep the HP they have left after the wave;
## the dead stay dead. Summons and the benched leader are left out.
func store_player_health() -> void:
	for battle_unit in units:
		if battle_unit.team != GameEnums.Team.PLAYER or battle_unit.is_summon:
			continue
		battle_unit.instance.hp_fraction = clampf(battle_unit.hp / battle_unit.max_hp, 0.0, 1.0) if battle_unit.alive else 0.0


## Writes the enemies' HP back into the wave (for restarts). GDD round 8:
## dead enemies stay dead and survivors get back half of the HP they lost.
func store_enemy_health() -> void:
	for battle_unit in _spawn_of:
		var spawn: WaveData.EnemySpawn = _spawn_of[battle_unit]
		if not battle_unit.alive:
			spawn.hp_fraction = 0.0
			continue
		var left := clampf(battle_unit.hp / battle_unit.max_hp, 0.0, 1.0)
		spawn.hp_fraction = left + (1.0 - left) / 2.0


## Speed / attack speed auras from allies within each aura owner's Range.
func _update_auras() -> void:
	for unit in units:
		unit.aura.clear()
	for owner in units:
		if not owner.alive:
			continue
		var bonus := PassiveRules.aura_of(owner)
		if not bonus.is_empty():
			for ally in allies_in_range(owner, owner.stat(GameEnums.Stat.RANGE)):
				for s in bonus:
					ally.aura[s] = ally.aura.get(s, 0.0) + bonus[s]
		# Bulwark Greaves: allies next to a frontline wearer gain Defense.
		var defense := GearRules.adjacent_defense(owner)
		if defense > 0.0:
			for ally in allies_in_range(owner, GearRules.ADJACENT_RADIUS):
				if ally != owner:
					ally.aura[GameEnums.Stat.DEFENSE] = ally.aura.get(GameEnums.Stat.DEFENSE, 0.0) + defense


func _tick_pulses(delta: float) -> void:
	for i in range(_pulses.size() - 1, -1, -1):
		var p: Dictionary = _pulses[i]
		p.time -= delta
		if p.time > 0.0:
			continue
		var caster: BattleUnit = p.caster
		if is_instance_valid(caster) and caster.alive:
			SkillCaster.cast(caster, p.skill, true)
		p.left -= 1
		p.time += (p.skill as SkillData).pulse_interval
		if p.left <= 0 or not is_instance_valid(caster) or not caster.alive:
			_pulses.remove_at(i)


# --- Queries ---

## Targetable enemies of `team` (a diving Aquatic can't be targeted).
func enemies_of(team: GameEnums.Team) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for battle_unit in units:
		if battle_unit.alive and battle_unit.team != team and not battle_unit.is_diving():
			result.append(battle_unit)
	return result


func allies_of(team: GameEnums.Team) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for battle_unit in units:
		if battle_unit.alive and battle_unit.team == team:
			result.append(battle_unit)
	return result


func nearest_enemy(of: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := INF
	for enemy in enemies_of(of.team):
		var distance := of.position.distance_squared_to(enemy.position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


## Enemies of `of` within range, nearest first.
func enemies_in_range(of: BattleUnit, attack_range: float) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for enemy in enemies_of(of.team):
		if of.position.distance_to(enemy.position) <= attack_range:
			result.append(enemy)
	result.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		return of.position.distance_squared_to(a.position) < of.position.distance_squared_to(b.position))
	return result


## Units on the same team as `around` (the victims' side) within radius.
func enemies_near(around: BattleUnit, radius: float) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for battle_unit in units:
		if battle_unit.alive and battle_unit.team == around.team and not battle_unit.is_diving() and battle_unit.position.distance_to(around.position) <= radius:
			result.append(battle_unit)
	return result


## Allies of `of` (itself included) within range.
func allies_in_range(of: BattleUnit, reach: float) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for ally in allies_of(of.team):
		if of.position.distance_to(ally.position) <= reach:
			result.append(ally)
	return result


## The `count` allies with the lowest HP fraction.
func lowest_hp_allies(of: BattleUnit, count: int) -> Array[BattleUnit]:
	var result := allies_of(of.team)
	result.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool: return a.hp / a.max_hp < b.hp / b.max_hp)
	return result.slice(0, count)


func lowest_hp_enemy_in_range(of: BattleUnit, reach: float) -> BattleUnit:
	var best: BattleUnit = null
	for enemy in enemies_in_range(of, reach):
		if best == null or enemy.hp < best.hp:
			best = enemy
	return best


func highest_hp_enemy(of: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for enemy in enemies_of(of.team):
		if best == null or enemy.hp > best.hp:
			best = enemy
	return best


## The nearest enemy fighting from the backline, or null.
func nearest_backline_enemy(of: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for enemy in enemies_in_range(of, INF):
		if enemy.row == GameEnums.Row.BACK:
			return enemy
	return best


## The enemy with the most other enemies within radius of it.
func largest_enemy_group(of: BattleUnit, radius: float) -> BattleUnit:
	var best: BattleUnit = null
	var best_count := -1
	for enemy in enemies_of(of.team):
		var count := enemies_near(enemy, radius).size()
		if count > best_count:
			best_count = count
			best = enemy
	return best


## The enemy right behind `target` as seen from `shooter` (piercing shots).
func enemy_behind(shooter: BattleUnit, target: BattleUnit) -> BattleUnit:
	var direction := (target.position - shooter.position).normalized()
	var best: BattleUnit = null
	var best_distance := 70.0
	for enemy in enemies_near(target, 70.0):
		if enemy == target:
			continue
		var offset := enemy.position - target.position
		if offset.dot(direction) > 0.0 and offset.length() < best_distance:
			best_distance = offset.length()
			best = enemy
	return best


func lowest_hp_ally(of: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_ratio := INF
	for ally in allies_of(of.team):
		var ratio := ally.hp / ally.max_hp
		if ratio < best_ratio:
			best_ratio = ratio
			best = ally
	return best


## Soft push away from nearby units so monsters do not stack.
func separation_push(of: BattleUnit) -> Vector2:
	var push := Vector2.ZERO
	for other in units:
		if other == of or not other.alive:
			continue
		var offset := of.position - other.position
		var distance := offset.length()
		if distance < BattleUnit.SEPARATION and distance > 0.01:
			push += offset / distance * (BattleUnit.SEPARATION - distance) * 6.0
		elif distance <= 0.01:
			push += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 20.0
	return push


func clamp_to_field(pos: Vector2) -> Vector2:
	var rect := BoardLayout.FIELD_RECT
	return Vector2(clampf(pos.x, rect.position.x, rect.end.x), clampf(pos.y, rect.position.y, rect.end.y))


# --- Reporting (player team progress for leader evolution conditions) ---

func report_attack(attacker: BattleUnit) -> void:
	if attacker.team == GameEnums.Team.PLAYER:
		stats[LeaderData.Condition.LAND_ATTACKS] += 1


func report_damage(source: BattleUnit, amount: float, target: BattleUnit = null) -> void:
	if source and source.team == GameEnums.Team.PLAYER:
		stats[LeaderData.Condition.DEAL_DAMAGE] += amount
		_add_leader_report("team_damage", amount)
		if _is_leader(source):
			_add_leader_report("damage", amount)
	_add_to_meter(source, "dealt", amount)
	_add_to_meter(target, "taken", amount)


func report_absorbed(target: BattleUnit, amount: float) -> void:
	if target.team == GameEnums.Team.PLAYER:
		stats[LeaderData.Condition.ABSORB_DAMAGE] += amount


func report_heal(target: BattleUnit, amount: float, healer: BattleUnit = null) -> void:
	if target.team == GameEnums.Team.PLAYER:
		stats[LeaderData.Condition.HEAL_HP] += amount
	_add_to_meter(healer, "healed", amount)
	# Leader report: self-heals (lifesteal etc.) count for the unit itself.
	if target.team == GameEnums.Team.PLAYER:
		_add_leader_report("team_heals", amount)
		if _is_leader(healer if healer else target):
			_add_leader_report("heals", amount)


## A shield was given to `target`; `source` is who it counts for.
func report_shield(source: BattleUnit, amount: float, target: BattleUnit) -> void:
	if target.team != GameEnums.Team.PLAYER:
		return
	_add_leader_report("team_shields", amount)
	if _is_leader(source):
		_add_leader_report("shields", amount)


## The leader's wave-start team shield on `target` (given in apply_stats,
## so the shield was already reported under the target).
func credit_leader_shield(target: BattleUnit, amount: float) -> void:
	if target.team == GameEnums.Team.PLAYER and not _is_leader(target):
		_add_leader_report("shields", amount)


## A leader unit cast its skill.
func report_skill(caster: BattleUnit) -> void:
	if _is_leader(caster):
		_add_leader_report("skills", 1)


## The player's leader (it may cast from the leader bench).
func _is_leader(unit: BattleUnit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.team == GameEnums.Team.PLAYER and unit.instance and unit.instance.is_leader and not unit.is_summon


func _add_leader_report(key: String, amount: float) -> void:
	if leader_report.has(key):
		leader_report[key] += amount


## Player monsters only (summons are left out).
func _add_to_meter(unit: BattleUnit, key: String, amount: float) -> void:
	if unit == null or not is_instance_valid(unit) or unit.team != GameEnums.Team.PLAYER or unit.is_summon:
		return
	if not meter.has(unit.instance):
		meter[unit.instance] = {"dealt": 0.0, "taken": 0.0, "healed": 0.0}
	meter[unit.instance][key] += amount


func report_death(victim: BattleUnit, _killer: BattleUnit) -> void:
	if victim.team == GameEnums.Team.ENEMY:
		stats[LeaderData.Condition.DEFEAT_ENEMIES] += 1
		if _spawn_of.has(victim):
			var spawn: WaveData.EnemySpawn = _spawn_of[victim]
			spawn.hp_fraction = 0.0
			enemy_defeated.emit(spawn)


# --- Effects ---

## Calls `call` after `seconds` of battle time.
func later(seconds: float, call: Callable) -> void:
	_later.append({"time": seconds, "call": call})


## Flies a skill's strip to `target` (or to where it fell), then calls `on_landed`.
func fly(strip: String, from: Vector2, target: BattleUnit, on_landed: Callable, strip_scale := AssetPack.PIXEL_SCALE) -> void:
	var node := effects.play_aimed(strip, from, target.position - from, strip_scale)
	node.seconds = INF
	_projectiles.append({"target": target, "pos": from, "on_landed": on_landed, "strip": strip, "node": node})


## A basic attack's shot, drawn with the shooter's own strip.
## `extra` marks special projectiles (see BattleUnit.projectile_hit).
func spawn_projectile(from: BattleUnit, target: BattleUnit, color: Color, damage: float, extra := {}) -> void:
	var shot := {"from": from, "target": target, "pos": from.position, "color": color, "damage": damage, "extra": extra}
	var strip := from.shot_strip(true)
	if strip != "":
		shot.strip = strip
		var strip_scale := AssetPack.PIXEL_SCALE if extra.is_empty() else EXTRA_SHOT_SCALE
		match from.shot_kind():
			"beam":
				if extra.is_empty():
					effects.play_line(strip, from.position, target.position)
				shot.delay = BEAM_SECONDS
			"drop":
				effects.play(strip, target.position, strip_scale)
				shot.delay = DROP_SECONDS
			_:
				shot.node = effects.play_aimed(strip, from.position, target.position - from.position, strip_scale)
				shot.node.seconds = INF
	_projectiles.append(shot)


func spawn_chain(from: Vector2, to: Vector2, color := Color(0.7, 0.8, 1.0)) -> void:
	_effects.append({"type": "line", "a": from, "b": to, "time": 0.15, "color": color})


func spawn_burst(at: Vector2, radius: float, color: Color) -> void:
	_effects.append({"type": "circle", "a": at, "radius": radius, "time": 0.25, "color": color})


## Floating number (GDD readability: colored by attack kind; `prefix` /
## `suffix` for "+" heals, "!" ultimates and "(shield)" numbers).
func show_number(at: Vector2, amount: float, color: Color, font_size := 12, prefix := "", suffix := "") -> void:
	if amount < 0.5:
		return
	show_text(at, prefix + str(roundi(amount)) + suffix, color, font_size)


func show_text(at: Vector2, text: String, color: Color, font_size := 12) -> void:
	var label := Label.new()
	label.text = text
	label.modulate = color
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_constant_override(&"outline_size", 4)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.position = at + Vector2(randf_range(-14, 4), -40)
	label.z_index = 10
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 24, 0.7)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.7)
	tween.tween_callback(label.queue_free)


func _tick_projectiles(delta: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		var target: BattleUnit = p.target
		# Basic shots fizzle when the target dies; skill shots fly on to where it fell.
		if not is_instance_valid(target) or (not target.alive and not p.has("on_landed")):
			_remove_projectile(i)
			continue
		var to_target: Vector2 = target.position - p.pos
		var step := PROJECTILE_SPEED * delta
		var has_landed := to_target.length() <= step
		if p.has("delay"):
			p.delay -= delta
			has_landed = p.delay <= 0.0
		if has_landed:
			_remove_projectile(i)
			_show_impact(p, target.position)
			if p.has("on_landed"):
				(p.on_landed as Callable).call()
			else:
				(p.from as BattleUnit).projectile_hit(target, p.damage, p.extra)
		elif not p.has("delay"):
			p.pos += to_target.normalized() * step
			if p.has("node"):
				p.node.position = p.pos
				p.node.rotation = to_target.angle() + PI / 2.0


func _remove_projectile(index: int) -> void:
	var p: Dictionary = _projectiles[index]
	if p.has("node") and is_instance_valid(p.node):
		p.node.queue_free()
	_projectiles.remove_at(index)


func _show_impact(p: Dictionary, at: Vector2) -> void:
	var impact: String = AssetPack.effect(p.get("strip", "")).get("impact", "")
	if impact != "":
		effects.play(impact, at)


func _tick_later(delta: float) -> void:
	var due: Array[Dictionary] = []
	for i in range(_later.size() - 1, -1, -1):
		_later[i].time -= delta
		if _later[i].time <= 0.0:
			due.push_front(_later[i])
			_later.remove_at(i)
	for entry in due:
		(entry.call as Callable).call()


func _tick_effects(delta: float) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		_effects[i].time -= delta
		if _effects[i].time <= 0.0:
			_effects.remove_at(i)


func _draw() -> void:
	for p in _projectiles:
		if not p.has("strip"):
			draw_circle(p.pos, 3.0, p.color)
	for e in _effects:
		if e.type == "line":
			draw_line(e.a, e.b, e.color, 2.0)
		else:
			draw_arc(e.a, e.radius, 0, TAU, 32, e.color, 2.0)
