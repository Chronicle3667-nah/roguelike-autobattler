class_name WaveFactory
extends RefCounted
## Builds the enemy waves of a battle node from the GDD wave structures.
## Enemy strength follows the GDD Balance page: count by act, evolution and
## rarity by depth, and Attack / HP growth per node.

enum Encounter { NORMAL, ELITE, ACT_BOSS, FINAL_BOSS, AMBUSH, AMBUSH_ELITE }

## Chance an enemy is themed on the act's element.
const THEME_CHANCE := 0.5


## `depth` = nodes deep into the run (0 at the first node of act 1).
## `mutant`: a mutant elite node; its elite carries another monster's passive.
## `threat_scale` is the GDD round 6 Threat multiplier on enemy Attack and HP.
static func build(encounter: Encounter, act: int, depth: int, theme: GameEnums.Element, rng: RandomNumberGenerator, mutant := false, threat_scale := 1.0) -> Array[WaveData]:
	var waves: Array[WaveData] = []
	var ctx := {"act": act, "depth": depth, "theme": theme, "rng": rng, "final": encounter == Encounter.FINAL_BOSS, "mutant": mutant, "threat": threat_scale}
	match encounter:
		Encounter.NORMAL:
			for i in 3:
				waves.append(_wave(ctx, i, false, false))
		Encounter.ELITE:
			for i in 3:
				waves.append(_wave(ctx, i, false, false))
			waves.append(_wave(ctx, 3, true, false))
		Encounter.ACT_BOSS:
			# Act 1: W1, W2, W3 boss. Act 2: W1, W2, W3 elite, W4 boss.
			waves.append(_wave(ctx, 0, false, false))
			waves.append(_wave(ctx, 1, false, false))
			if act >= 1:
				waves.append(_wave(ctx, 2, true, false))
			waves.append(_wave(ctx, 3, false, true))
		Encounter.FINAL_BOSS:
			# 5 waves, each with an elite; wave 5 also holds the final boss.
			for i in 4:
				waves.append(_wave(ctx, i, true, false))
			waves.append(_wave(ctx, 4, true, true))
		Encounter.AMBUSH:
			waves.append(_wave(ctx, 1, false, false))
		Encounter.AMBUSH_ELITE:
			waves.append(_wave(ctx, 1, true, false))
	return waves


## Number of waves `build` makes for an encounter (shown on the map).
static func wave_count(encounter: Encounter, act: int) -> int:
	match encounter:
		Encounter.NORMAL:
			return 3
		Encounter.ELITE:
			return 4
		Encounter.ACT_BOSS:
			return 4 if act >= 1 else 3
		Encounter.FINAL_BOSS:
			return 5
	return 1


static func _wave(ctx: Dictionary, wave_index: int, elite: bool, boss: bool) -> WaveData:
	var balance := GameData.balance
	var act: int = ctx.act
	var depth: int = ctx.depth
	var rng: RandomNumberGenerator = ctx.rng
	var wave := WaveData.new()
	wave.has_elite = elite
	wave.has_boss = boss
	wave.timed = not elite and not boss
	wave.time_limit = balance.final_act_wave_time_limit if act >= balance.acts_per_run - 1 else balance.wave_time_limit
	wave.stat_scale = 1.0 + depth * balance.enemy_scaling_per_depth
	# GDD: act 1 opening rows use normal stats and only Form 1 Commons.
	var opening := act == 0 and depth < balance.act_1_hard_from_row
	if act == 0 and not opening:
		wave.stat_scale *= balance.act_1_enemy_stat_multiplier
	wave.stat_scale *= ctx.threat
	if ctx.final:
		wave.boss_multiplier = balance.final_boss_stat_multiplier
	else:
		wave.boss_multiplier = balance.act_1_boss_stat_multiplier if act == 0 else balance.boss_stat_multiplier
	var count := enemy_count(act, depth, wave_index)
	if elite or boss:
		count = maxi(count - 2, 1)
	# GDD: no Mythical enemies in act 1 normal waves.
	var allow_mythical := act > 0 or elite or boss
	var spawns: Array[WaveData.EnemySpawn] = []
	for i in count:
		var enemy := _opening_enemy(ctx.theme, rng) if opening else _roll_enemy(act, depth, ctx.theme, rng, allow_mythical)
		var spawn := _make_spawn(enemy)
		_maybe_gear(spawn, act, rng)
		spawns.append(spawn)
	if elite:
		var spawn := _make_spawn(_roll_strong(ctx.theme, rng))
		spawn.is_elite = true
		# GDD: from act 2, some elites are mutated (decided per map node).
		if ctx.mutant:
			_mutate(spawn.instance, rng)
		spawns.append(spawn)
	if boss:
		var spawn := _make_spawn(_roll_strong(ctx.theme, rng))
		spawn.is_boss = true
		spawns.append(spawn)
	_assign_slots(spawns)
	wave.enemies = spawns
	return wave


## GDD: normal waves hold 2-4 enemies in act 1, 4-7 in act 2 and 6-10 in act 3,
## growing through the act and the node's waves, and never more than the field
## cap the player is expected to have at that point. Act 1 has a floor:
## at least 2 enemies in row 1 and at least 3 from row 3.
static func enemy_count(act: int, depth: int, wave_index: int) -> int:
	var balance := GameData.balance
	var act_index := clampi(act, 0, balance.enemy_count_by_act.size() - 1)
	var span: Vector2i = balance.enemy_count_by_act[act_index]
	var row := depth - act * (balance.rows_per_act + 1)
	var progress := clampf(float(row) / balance.rows_per_act, 0.0, 1.0)
	var count := roundi(lerpf(span.x, span.y - 1, progress)) + mini(wave_index, 1)
	count = clampi(count, span.x, span.y)
	count = clampi(count, 1, expected_field_cap(act, progress))
	if act == 0:
		var floor_count := balance.act_1_min_enemies_from_row_3 if row >= 2 else balance.act_1_min_enemies_row_1
		count = maxi(count, floor_count)
	return count


## Field cap of the leader level a player is expected to have (GDD: about
## Lv 4 by the end of act 1 and Lv 7 by the end of act 2).
static func expected_field_cap(act: int, progress: float) -> int:
	var balance := GameData.balance
	var levels := balance.expected_leader_level_by_act
	var start_level := 1 if act == 0 else levels[mini(act - 1, levels.size() - 1)]
	var end_level := levels[mini(act, levels.size() - 1)]
	var level := clampi(roundi(lerpf(start_level, end_level, progress)), 1, balance.field_cap_by_level.size())
	return balance.field_cap_by_level[level - 1]


## GDD: from act 2 some enemies wear a visible gear piece and drop it when
## killed (a component in act 2, a tier 2 piece from act 3).
static func _maybe_gear(spawn: WaveData.EnemySpawn, act: int, rng: RandomNumberGenerator) -> void:
	if act < 1 or rng.randf() >= GameData.balance.geared_enemy_chance:
		return
	spawn.instance.gear.append(GameData.gear_choices(rng, 1 if act == 1 else 2, 1)[0])


static func _make_spawn(monster: MonsterData) -> WaveData.EnemySpawn:
	var spawn := WaveData.EnemySpawn.new()
	spawn.instance = MonsterInstance.new(monster)
	return spawn


## A base form rolled with the GDD enemy rarity bonus, then evolved by the
## GDD evolution chance. Form 3 enemies only appear from act 2.
static func _roll_enemy(act: int, depth: int, theme: GameEnums.Element, rng: RandomNumberGenerator, allow_mythical: bool) -> MonsterData:
	var balance := GameData.balance
	var bonus := minf(depth * balance.enemy_rarity_per_depth, balance.enemy_rarity_max)
	var rarity := GameData.roll_rarity(rng, bonus, true)
	if rarity == GameEnums.Rarity.MYTHICAL and not allow_mythical:
		rarity = GameEnums.Rarity.RARE
	var monster: MonsterData = null
	if rng.randf() < THEME_CHANCE:
		monster = _themed(rarity, theme, rng)
	if monster == null:
		monster = GameData.random_of(rng, rarity, 1)
	var evolve_chance := clampf((depth - balance.enemy_evolve_start_depth) * balance.enemy_evolve_per_depth, 0.0, balance.enemy_evolve_max)
	var max_form := 3 if act >= 1 else 2
	while monster.next_form and monster.form < max_form and rng.randf() < evolve_chance:
		monster = monster.next_form
	return monster


## Act 1 opening rows: a Form 1 Common, themed when the roll says so.
static func _opening_enemy(theme: GameEnums.Element, rng: RandomNumberGenerator) -> MonsterData:
	var monster: MonsterData = null
	if rng.randf() < THEME_CHANCE:
		monster = _themed(GameEnums.Rarity.COMMON, theme, rng)
	return monster if monster else GameData.random_of(rng, GameEnums.Rarity.COMMON, 1)


static func _themed(rarity: GameEnums.Rarity, theme: GameEnums.Element, rng: RandomNumberGenerator) -> MonsterData:
	var options: Array[MonsterData] = []
	for monster in GameData.monsters:
		if monster.summonable and monster.form == 1 and monster.rarity == rarity and monster.element == theme:
			options.append(monster)
	return options[rng.randi() % options.size()] if not options.is_empty() else null


## A "really strong monster" for elite and boss slots: the final form of a
## Rare or Mythical monster, themed when possible.
static func _roll_strong(theme: GameEnums.Element, rng: RandomNumberGenerator) -> MonsterData:
	var options: Array[MonsterData] = []
	for monster in GameData.monsters:
		if monster.summonable and monster.next_form == null and monster.rarity != GameEnums.Rarity.COMMON:
			options.append(monster)
	var themed := options.filter(func(m: MonsterData) -> bool: return m.element == theme)
	if not themed.is_empty():
		return themed[rng.randi() % themed.size()]
	return options[rng.randi() % options.size()]


## Gives an enemy a mutation: the passive of another monster of its form.
static func _mutate(instance: MonsterInstance, rng: RandomNumberGenerator) -> void:
	var options: Array[MonsterData] = []
	for monster in GameData.monsters:
		if monster.summonable and monster.passive and monster != instance.data and monster.form == instance.data.form:
			options.append(monster)
	if not options.is_empty():
		instance.mutation = options[rng.randi() % options.size()]


## Backline specialists go to the back row, everyone else to the front.
static func _assign_slots(spawns: Array[WaveData.EnemySpawn]) -> void:
	var free := {GameEnums.Zone.FRONT: [0, 1, 2, 3, 4, 5], GameEnums.Zone.BACK: [0, 1, 2, 3, 4, 5]}
	for zone in free:
		free[zone].shuffle()
	for spawn in spawns:
		var passive := spawn.instance.data.passive
		var zone := GameEnums.Zone.BACK if passive and passive.preferred_row == GameEnums.Row.BACK else GameEnums.Zone.FRONT
		if free[zone].is_empty():
			zone = GameEnums.Zone.FRONT if zone == GameEnums.Zone.BACK else GameEnums.Zone.BACK
		spawn.instance.zone = zone
		spawn.instance.slot_index = free[zone].pop_back()