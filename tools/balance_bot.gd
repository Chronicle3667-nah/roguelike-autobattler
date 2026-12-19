extends SceneTree
## Balance test bot (GDD Balance page: "Tune them with the test bot's logs").
## Plays whole runs headless like a skilled player who knows the game's data:
## - picks the map path with the most value (elites, treasure, shops when
##   rich, rest when a life is missing), looking a few rows ahead;
## - levels the leader, fills the field, refreshes the Gate for upgrades
##   (higher rarity, copies toward free 3-copy evolutions);
## - in shops spends Gold on whatever gives the most power per Gold: shop
##   evolves, Training, monsters, gear, mutations;
## - crafts gear into tier 2 / tier 3 pieces and equips it where it adds
##   the most power; fields the strongest team, synergies counted.
## It logs per node (CSV): Gold, leader level, evolution goal progress and the
## team's effective power against the enemies' (from the real battle units,
## so gear, Training, synergies and leader passives are counted), plus how
## the last wave went (HP left, waves lost).
## GDD round 5 logging, next to the node log (same name, other endings):
## - <log>_leader.csv: the leader's contribution per wave (damage, shields,
##   heals, skill casts, ultimates, share of team damage, field vs bench time);
## - <log>_sources.csv: where every monster, gear piece and item came from;
## - <log>_runs.txt: every run's full action log (the "Save run log" text).
## It accepts Mythic Trials (first event option) and mutates whenever two
## spare monsters make a pair that beats its weakest fielded monster.
##
## Run from the project folder:
##   Godot_console.exe --headless --script res://tools/balance_bot.gd -- runs=15
## Options: runs=N, leader=N plays only leader N, log=name.csv picks the log
## file name (in user://). It resets the meta save before it starts.

var log_path := "user://balance_log.csv"
const CSV_HEADER := "run,leader,act,row,node,gold_earned,gold_spent,gold_left,leader_level,field_cap,max_enemies,team_power,enemy_power,condition_progress,first_goal,final_goal,leader_stage,lives,evolutions,lives_lost,eff_team_power,eff_enemy_power,power_ratio,wave_losses,team_hp_left,enemy_hp_left_on_loss,shop_evolves,mutations,gear_t2,gear_t3,rarity_mix"

var runs_wanted := 15
## Set with leader=N to play only that leader (index in GameData.leaders).
var only_leader := -1
const RUNS_PER_LEADER := 3
var runs_done := 0
var frames := 0
var last_scene := ""
var prep_handled := -1
var log_file: FileAccess
var leader_file: FileAccess
var sources_file: FileAccess
var runs_file: FileAccess
const LEADER_HEADER := "run,leader,act,row,node,wave,won,damage,shields,heals,skill_casts,ultimates,team_damage_share,team_heal_share,team_shield_share,field_seconds,bench_seconds,wave_seconds,ultimate_charge,threat"
const SOURCES_HEADER := "run,leader,kind,name,source,act,row"
## Facts about the node being played, filled while it runs.
var node_log := {}
var stall_frames := 0
## Shop evolves the bot made this run (shop evolves don't add to a RunState counter of their own).
var shop_evolves := 0
var hooked_scene := 0
var measured_key := -1
var handled_scene := 0

const STAT_ATTACK := 0
const STAT_DEFENSE := 1
const STAT_HP := 2
const STAT_ATTACK_SPEED := 4


var _libs := {}


## Game scripts that need the autoloads, loaded at run time (this script
## compiles before the autoloads exist).
func _lib(path: String):
	if not _libs.has(path):
		_libs[path] = load(path)
	return _libs[path]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("runs="):
			runs_wanted = int(arg.trim_prefix("runs="))
		elif arg.begins_with("leader="):
			only_leader = int(arg.trim_prefix("leader="))
		elif arg.begins_with("log="):
			log_path = "user://" + arg.trim_prefix("log=")
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 16
	var meta = root.get_node("MetaProgress")
	meta.essence = 0
	meta.unlocked_leaders.clear()
	meta.selected_leader = &""
	meta.unlocked_areas.assign(meta.STARTING_AREAS)
	meta.codex_picks.clear()
	meta.blacksmith_picks.clear()
	log_file = FileAccess.open(log_path, FileAccess.WRITE)
	log_file.store_line(CSV_HEADER)
	var base := log_path.get_basename()
	leader_file = FileAccess.open(base + "_leader.csv", FileAccess.WRITE)
	leader_file.store_line(LEADER_HEADER)
	sources_file = FileAccess.open(base + "_sources.csv", FileAccess.WRITE)
	sources_file.store_line(SOURCES_HEADER)
	runs_file = FileAccess.open(base + "_runs.txt", FileAccess.WRITE)
	print(CSV_HEADER)
	change_scene_to_file("res://scenes/hub/hub.tscn")


func _finalize() -> void:
	for file in [log_file, leader_file, sources_file, runs_file]:
		if file:
			file.close()


func _process(_delta: float) -> bool:
	frames += 1
	var scene = current_scene
	if scene == null:
		return false
	var run = root.get_node("RunState")
	if scene.name != last_scene:
		stall_frames = 0
	else:
		stall_frames += 1
		if stall_frames % 6000 == 5999:
			_report_stall(scene)
	if scene.name != last_scene:
		last_scene = scene.name
		prep_handled = -1
		if scene.name == "CampaignMap" or scene.name == "Hub" or scene.name == "RunEndScreen":
			_finish_node(run)
	match String(scene.name):
		"Hub":
			return _drive_hub(scene, run)
		"CampaignMap":
			if frames % 10 == 0:
				_start_node(run)
		"BattleScreen":
			_drive_battle(scene, run)
		"ShopScreen":
			if frames % 10 == 0:
				if _leave_full_backpack(scene) or _pick_gear_dialog(scene, run):
					pass
				elif handled_scene != scene.get_instance_id():
					handled_scene = scene.get_instance_id()
					_drive_shop(scene, run)
		"RestScreen":
			if frames % 10 == 0 and not _leave_full_backpack(scene) and not _pick_gear_dialog(scene, run):
				# Rest when a life is missing, else search the camp for gear.
				var rest_button = scene.get_node("%RestButton")
				var search_button = scene.get_node("%SearchButton")
				if not rest_button.disabled:
					rest_button.pressed.emit()
				elif not search_button.disabled:
					search_button.pressed.emit()
					search_button.disabled = true
		"RunEndScreen":
			if frames % 10 == 0:
				print("# Run end: ", "won" if run.last_result.get("won", false) else "lost", ", +%d Essence" % run.last_result.get("essence", 0))
				_write_run_logs(run)
				runs_done += 1
				if runs_done >= runs_wanted:
					return true
				change_scene_to_file(run.HUB_SCENE)
		"EventScreen":
			if frames % 10 == 0:
				var reward = scene.get_node("%RewardDialog")
				if _leave_full_backpack(scene) or _pick_gear_dialog(scene, run):
					pass
				elif reward.visible:
					_pick_from_dialog(reward, run)
				else:
					# First usable option (skips disabled and just-cleared buttons).
					var pressed := false
					for option in scene._options.get_children():
						if option is Button and not option.disabled and not option.is_queued_for_deletion():
							option.pressed.emit()
							pressed = true
							break
					if not pressed and scene._options.get_child_count() > 0:
						run.complete_node()
	return false


# --- Valuation -------------------------------------------------------------

## Rough strength of a monster with its Training, gear and mutation:
## sqrt(effective HP x Attack x attack speed), +6% per gear effect.
func _unit_power(unit, extra = null) -> float:
	var gear: Array = unit.gear.duplicate()
	if extra:
		gear.append(extra)
	var training_percent: float = root.get_node("GameData").balance.training_percent
	var p := _power_of(unit.data, gear, unit.training * training_percent)
	if unit.is_mutated():
		p *= 1.12
	return p


func _data_power(data) -> float:
	return _power_of(data, [], 0.0)


func _power_of(data, gear: Array, all_percent: float) -> float:
	var atk_p := 0.0
	var hp_p := 0.0
	var as_p := 0.0
	var hp_flat := 0.0
	var def_points := 0.0
	var effects := 0
	for piece in gear:
		atk_p += piece.stat_percent.get(STAT_ATTACK, 0.0)
		hp_p += piece.stat_percent.get(STAT_HP, 0.0)
		as_p += piece.stat_percent.get(STAT_ATTACK_SPEED, 0.0)
		def_points += piece.stat_percent.get(STAT_DEFENSE, 0.0) + piece.stat_flat.get(STAT_DEFENSE, 0.0)
		hp_flat += piece.stat_flat.get(STAT_HP, 0.0)
		all_percent += piece.all_stats_percent
		effects += piece.effects.size()
	var all := 1.0 + all_percent / 100.0
	var hp: float = (data.max_hp + hp_flat) * (1.0 + hp_p / 100.0) * all
	var atk: float = data.attack * (1.0 + atk_p / 100.0) * all
	var spd: float = data.attack_speed * (1.0 + as_p / 100.0) * all
	var defense := clampf(data.defense + def_points, -50.0, 80.0)
	var ehp := hp / (1.0 - defense / 100.0)
	return sqrt(maxf(ehp * atk * spd, 0.0)) * (1.0 + 0.06 * effects)


## Team strength: each monster's power, +7% per synergy tier step it gets.
func _team_score(team: Array) -> float:
	var typed = root.get_node("RunState").roster.units.slice(0, 0)
	for unit in team:
		typed.append(unit)
	var tiers: Dictionary = _lib("res://scripts/battle/synergy_rules.gd").active_tiers(typed)
	var total := 0.0
	for unit in team:
		var bonus := 0
		for synergy in tiers:
			var member: bool = unit.elements().has(synergy.archetype) if synergy.kind == 0 else unit.classes().has(synergy.archetype)
			if member:
				bonus += tiers[synergy] + 1
		total += _unit_power(unit) * (1.0 + 0.07 * bonus)
	return total


## The monsters the bot wants on the field (leader included when it takes a slot).
func _selection(run) -> Array:
	var roster = run.roster
	var leader = roster.leader()
	var chosen: Array = []
	var extra: Array = []
	if roster.special_slot_unlocked:
		extra.append(leader)
	else:
		chosen.append(leader)
	var pool: Array = []
	for unit in roster.units:
		if not unit.is_leader:
			pool.append(unit)
	while chosen.size() < roster.field_cap and not pool.is_empty():
		var best = null
		var best_score := -1.0
		for unit in pool:
			var score := _team_score(chosen + extra + [unit])
			if score > best_score:
				best_score = score
				best = unit
		chosen.append(best)
		pool.erase(best)
	return chosen + extra


func _weakest_selected(run) -> float:
	var selection := _selection(run)
	var roster = run.roster
	var weakest := INF
	var count := 0
	for unit in selection:
		if unit.is_leader:
			continue
		count += 1
		weakest = minf(weakest, _unit_power(unit))
	var slots: int = roster.field_cap - (0 if roster.special_slot_unlocked else 1)
	if count < slots or weakest == INF:
		return 0.0
	return weakest


func _owned(run, data) -> int:
	return run.roster.units.filter(func(u): return u.data == data).size()


## How much a monster offer adds: power over the weakest fielded monster,
## plus progress toward a free 3-copy evolution.
func _monster_value(run, data, weakest: float) -> float:
	var value := maxf(_data_power(data) - weakest, 0.0)
	var copies := _owned(run, data)
	if copies > 0 and data.next_form:
		var step := _data_power(data.next_form) - _data_power(data)
		value += step * (1.0 if copies >= 2 else 0.35)
	if data.rarity == GameEnums.Rarity.MYTHICAL:
		value += _data_power(data) * 0.25
	return value


func _gear_value(run, piece) -> float:
	var best := 0.0
	var slots: int = root.get_node("GameData").balance.gear_slots
	for unit in _selection(run):
		if unit.gear.size() < slots:
			best = maxf(best, _unit_power(unit, piece) - _unit_power(unit))
		else:
			# Full slots: it can still upgrade by combining with a worn piece.
			for worn in unit.gear:
				var made = run.combine_result(piece, worn)
				if made and not _is_element_emblem(made):
					var gear: Array = unit.gear.duplicate()
					gear.erase(worn)
					gear.append(made)
					best = maxf(best, _power_of(unit.data, gear, unit.training * 5.0) - _unit_power(unit))
	return best


func _is_element_emblem(piece) -> bool:
	return piece.recipe_any_three_same


# --- Team, gear ------------------------------------------------------------

## Fields the strongest team (synergies counted) on its preferred rows.
func _arrange(run) -> void:
	var roster = run.roster
	var leader = roster.leader()
	var chosen := _selection(run)
	if roster.special_slot_unlocked:
		roster.place(leader, GameEnums.Zone.LEADER_SLOT_A, 0)
	# Bench the fielded monsters that are not chosen (or swap them out below).
	for unit in roster.units:
		if unit.is_on_field() and not chosen.has(unit) and not unit.is_leader:
			var free: int = roster.free_bench_index()
			if free != -1:
				roster.place(unit, GameEnums.Zone.BENCH, free)
	for unit in chosen:
		if unit.is_on_field() and (unit.zone == GameEnums.Zone.FRONT or unit.zone == GameEnums.Zone.BACK or unit.zone == GameEnums.Zone.LEADER_SLOT_A):
			continue
		var passive = unit.data.passive
		var zone = GameEnums.Zone.BACK if passive and passive.preferred_row == GameEnums.Row.BACK else GameEnums.Zone.FRONT
		var other = GameEnums.Zone.FRONT if zone == GameEnums.Zone.BACK else GameEnums.Zone.BACK
		var placed := false
		# Swap with a fielded monster that is not chosen, if any.
		for out in roster.units:
			if out != unit and out.is_on_field() and not chosen.has(out) and not out.is_leader:
				placed = roster.place(unit, out.zone, out.slot_index)
				if placed:
					break
		if placed:
			continue
		for z in [zone, other]:
			for i in 6:
				if roster.at(z, i) == null and roster.place(unit, z, i):
					placed = true
					break
			if placed:
				break


## Takes all gear off, crafts it into the best pieces and equips each piece
## where it adds the most power. Extras stay in the backpack.
func _optimize_gear(run) -> void:
	var balance = root.get_node("GameData").balance
	var pool: Array = run.gear_inventory.duplicate()
	run.gear_inventory.clear()
	for unit in run.roster.units:
		pool.append_array(unit.gear)
		unit.gear.clear()
	_craft_all(run, pool)
	pool.sort_custom(func(a, b): return a.tier > b.tier)
	var selection := _selection(run)
	var leftover: Array = []
	for piece in pool:
		var best = null
		var best_gain := -1.0
		for unit in selection:
			if unit.gear.size() >= balance.gear_slots:
				continue
			var gain := _unit_power(unit, piece) - _unit_power(unit)
			if gain > best_gain:
				best_gain = gain
				best = unit
		if best:
			best.gear.append(piece)
		else:
			leftover.append(piece)
	for piece in leftover:
		if run.gear_inventory.size() < balance.backpack_size:
			run.gear_inventory.append(piece)
		else:
			# Backpack full: park it on a benched monster.
			for unit in run.roster.units:
				if not unit.is_on_field() and unit.gear.size() < balance.gear_slots:
					unit.gear.append(piece)
					break
	run.roster.changed.emit()


## Crafts tier 3 pieces first (tier 2 + component), then tier 2 pieces from
## two components (pairs that can become a tier 3 with a spare component first).
func _craft_all(run, pool: Array) -> void:
	var made_any := true
	while made_any:
		made_any = false
		for a in pool.duplicate():
			if a.tier != 2 or not pool.has(a):
				continue
			for c in pool:
				if c.tier != 1:
					continue
				var made = _craft(run, [a, c])
				if made and made.tier == 3:
					pool.erase(a)
					pool.erase(c)
					pool.append(made)
					made_any = true
					break
		if made_any:
			continue
		var comps: Array = pool.filter(func(g): return g.tier == 1)
		var best_pair: Array = []
		var best_score := -1
		for i in comps.size():
			for j in range(i + 1, comps.size()):
				var made = _craft(run, [comps[i], comps[j]])
				if made == null or made.tier != 2:
					continue
				var score := 1
				for k in comps.size():
					if k != i and k != j:
						var t3 = _craft(run, [made, comps[k]])
						if t3 and t3.tier == 3:
							score = 2
				if score > best_score:
					best_score = score
					best_pair = [comps[i], comps[j], made]
		if not best_pair.is_empty():
			pool.erase(best_pair[0])
			pool.erase(best_pair[1])
			pool.append(best_pair[2])
			made_any = true


## What `pieces` combine into (no Element Emblems; Class Emblems take the
## team's most common class), or null.
func _craft(run, pieces: Array):
	var parts: Array[GearData] = []
	for piece in pieces:
		parts.append_array(run.gear_parts(piece))
	if parts.size() > 3:
		return null
	if parts.size() == 3 and parts[0] == parts[1] and parts[1] == parts[2]:
		return null
	var made = run.craft(parts, _common_class(run))
	if made and _is_element_emblem(made):
		return null
	return made


func _common_class(run) -> int:
	var counts := {}
	for unit in run.roster.fielded():
		counts[unit.data.monster_class] = counts.get(unit.data.monster_class, 0) + 1
	var best := 0
	var best_count := -1
	for c in counts:
		if counts[c] > best_count:
			best_count = counts[c]
			best = c
	return best


## Sells the least useful benched monster (no copies on the team) to make room.
func _free_bench_slot(run) -> void:
	if run.roster.free_bench_index() != -1:
		return
	var selection := _selection(run)
	var worst = null
	var worst_value := INF
	for unit in run.roster.units:
		if unit.is_leader or selection.has(unit):
			continue
		var value := _data_power(unit.data) * (2.0 if _owned(run, unit.data) >= 2 else 1.0)
		if value < worst_value:
			worst_value = value
			worst = unit
	if worst:
		run.sell(worst)


# --- Map -------------------------------------------------------------------

func _start_node(run) -> void:
	var options = run.act_map.available_nodes()
	var node = options[0]
	var best := -INF
	for option in options:
		var value := _path_value(run, option, 0)
		if value > best:
			best = value
			node = option
	node_log = {
		"act": run.act, "row": node.row, "node": node.label(),
		"earned": run.gold_earned, "spent": run.gold_spent,
		"evolutions": run.evolutions_made, "lives_lost": run.lives_lost,
		"shop_evolves": shop_evolves, "mutations": run.mutations_made,
		"field_cap": run.roster.field_cap, "max_enemies": 0, "team_power": 0.0, "enemy_power": 0.0,
		"eff_team": 0.0, "eff_enemy": 0.0, "wave_losses": 0, "team_hp_left": -1.0, "enemy_hp_left": -1.0,
	}
	run.enter_node(node)


func _path_value(run, node, depth: int) -> float:
	var value := _node_value(run, node)
	if depth < 4 and not node.next.is_empty():
		var best := -INF
		for next in node.next:
			best = maxf(best, _path_value(run, next, depth + 1))
		value += 0.9 * best
	return value


func _node_value(run, node) -> float:
	match node.type:
		1:
			return 3.2
		4:
			return 2.8
		3:
			return 1.5 + minf(run.gold / 8.0, 3.0)
		5:
			return 3.5 if run.lives < run.max_lives else 2.2
		2:
			return 2.2
		0:
			return 2.3
		7:
			# Mythic Trial node: worth a detour when no quest is active.
			return 4.0 if run.trial == null else 0.5
	return 0.0


# --- Hub -------------------------------------------------------------------

func _drive_hub(scene, run) -> bool:
	if frames % 20 != 0:
		return false
	var meta = root.get_node("MetaProgress")
	var gd = root.get_node("GameData")
	var dialog = scene.get_node("%ChoiceDialog")
	if dialog.visible:
		print("# ", dialog._body.text)
		dialog._on_pressed(0)
		runs_done += 1
		return runs_done >= runs_wanted
	var index: int = only_leader if only_leader >= 0 else (runs_done / RUNS_PER_LEADER) % gd.leaders.size()
	var leader = gd.leaders[index]
	if not meta.unlocked_leaders.has(leader.id):
		meta.unlocked_leaders.append(leader.id)
	run.start_run(leader)
	shop_evolves = 0
	change_scene_to_file(run.CAMPAIGN_SCENE)
	return false


# --- Battle ----------------------------------------------------------------

func _drive_battle(scene, run) -> void:
	var hud = scene.hud
	if hooked_scene != scene.get_instance_id():
		hooked_scene = scene.get_instance_id()
		measured_key = -1
		scene.arena.finished.connect(func(won: bool) -> void: _on_wave_end(scene, won))
	if hud.reward_dialog.visible:
		_pick_reward(scene, run)
		return
	if hud.choice_dialog.visible:
		hud.choice_dialog._on_pressed(0)
		return
	if _leave_full_backpack(hud) or _pick_gear_dialog(hud, run):
		return
	if scene.phase == 1 and measured_key != scene.wave_index and scene.arena.units.size() > 0:
		measured_key = scene.wave_index
		_measure(scene)
	# A player clicks the leader's ultimate as soon as its bar is full.
	if scene.phase == 1 and frames % 5 == 0:
		scene._try_ultimate()
	if scene.phase != 0 or frames % 5 != 0:
		return
	if prep_handled == scene.wave_index * 100 + run.lives:
		return
	prep_handled = scene.wave_index * 100 + run.lives
	_prepare(scene, run)
	if not node_log.is_empty():
		_record_wave(scene, run)
	scene._on_ready_pressed()


## Effective power of the real battle units (first try of each wave; the
## last wave's numbers stay, so a boss node keeps the boss wave).
func _measure(scene) -> void:
	if node_log.is_empty():
		return
	var team := 0.0
	var enemy := 0.0
	for unit in scene.arena.units:
		var p := _battle_power(unit)
		if unit.team == GameEnums.Team.PLAYER:
			team += p
		else:
			enemy += p
	node_log.eff_team = team
	node_log.eff_enemy = enemy


func _battle_power(unit) -> float:
	var defense := clampf(unit.stat(STAT_DEFENSE), -50.0, 80.0)
	var ehp: float = (unit.max_hp + unit.shield) / (1.0 - defense / 100.0)
	return sqrt(maxf(ehp * unit.stat(STAT_ATTACK) * unit.stat(STAT_ATTACK_SPEED), 0.0))


func _on_wave_end(scene, won: bool) -> void:
	_log_leader_wave(scene, won)
	if node_log.is_empty():
		return
	var hp := {GameEnums.Team.PLAYER: 0.0, GameEnums.Team.ENEMY: 0.0}
	var max_hp := {GameEnums.Team.PLAYER: 0.0, GameEnums.Team.ENEMY: 0.0}
	for unit in scene.arena.units:
		max_hp[unit.team] += unit.max_hp
		if unit.alive:
			hp[unit.team] += unit.hp
	if won:
		node_log.team_hp_left = hp[GameEnums.Team.PLAYER] / maxf(max_hp[GameEnums.Team.PLAYER], 1.0)
	else:
		node_log.wave_losses += 1
		node_log.enemy_hp_left = hp[GameEnums.Team.ENEMY] / maxf(max_hp[GameEnums.Team.ENEMY], 1.0)


## Picks the reward card worth the most (monster or gear).
func _pick_reward(scene, run) -> void:
	var weakest := _weakest_selected(run)
	var best = null
	var best_value := 0.0
	for option in scene._reward_options:
		var value := 0.0
		if option is GearData:
			value = _gear_value(run, option) + 1.0
		else:
			value = _monster_value(run, option, weakest)
		if value > best_value:
			best_value = value
			best = option
	if best == null and not scene._reward_options.is_empty():
		best = scene._reward_options[0]
	if best is MonsterData and run.roster.free_bench_index() == -1:
		_free_bench_slot(run)
	if best is MonsterData and run.roster.free_bench_index() == -1:
		best = null
	scene.hud.reward_dialog._on_pick(best)


## A reward dialog (event recruit): the best monster card, or skip.
func _pick_from_dialog(dialog, run) -> void:
	var options := _dialog_options(dialog)
	var weakest := _weakest_selected(run)
	var best = null
	var best_value := -1.0
	for option in options:
		var value := _gear_value(run, option) + 1.0 if option is GearData else _monster_value(run, option, weakest)
		if value > best_value:
			best_value = value
			best = option
	if best is MonsterData:
		_free_bench_slot(run)
		if run.roster.free_bench_index() == -1:
			best = null
	dialog._on_pick(best)


func _dialog_options(dialog) -> Array:
	var options: Array = []
	for column in dialog._cards.get_children():
		if column.is_queued_for_deletion():
			continue
		for card in column.get_children():
			if "gear" in card and "monster" in card:
				if card.gear:
					options.append(card.gear)
				elif card.monster:
					options.append(card.monster)
	return options


func _record_wave(scene, run) -> void:
	var balance = root.get_node("GameData").balance
	var wave = scene.waves[scene.wave_index]
	var enemy_power := 0.0
	for spawn in wave.enemies:
		var multiplier: float = wave.stat_scale
		if spawn.is_boss:
			multiplier *= wave.boss_multiplier
		elif spawn.is_elite:
			multiplier *= balance.elite_stat_multiplier
		enemy_power += _simple_power(spawn.instance.data, multiplier)
	var team_power := 0.0
	for unit in run.roster.fielded():
		team_power += _simple_power(unit.data)
	node_log.max_enemies = maxi(node_log.max_enemies, wave.enemies.size())
	node_log.enemy_power = maxf(node_log.enemy_power, enemy_power)
	node_log.team_power = maxf(node_log.team_power, team_power)
	node_log.field_cap = run.roster.field_cap


## The old bot's measure (base stats only), kept for comparison with past logs.
static func _simple_power(data: MonsterData, multiplier := 1.0) -> float:
	return sqrt(data.max_hp * multiplier * data.attack * multiplier * data.attack_speed)


## Preparation: free evolutions, leader levels, Gate summons and refreshes,
## then the best team and gear.
func _prepare(scene, run) -> void:
	_evolve_copies(run)
	_arrange(run)
	# Fill empty field slots first (cheap Gate monsters).
	if _weakest_selected(run) == 0.0:
		_buy_offers(scene, run, 0.0)
	while run.level_up_cost() > 0 and run.gold >= run.level_up_cost():
		run.level_up()
		_arrange(run)
		if _weakest_selected(run) == 0.0:
			_buy_offers(scene, run, 0.0)
	_buy_offers(scene, run, 4.0)
	# Refresh the Gate for upgrades while Gold allows (keeps a little for shops).
	var refreshes := 0
	# Save for the next leader level (field cap) before refreshing.
	var reserve: int = maxi(6, run.level_up_cost())
	while run.gold >= run.refresh_cost() + reserve and refreshes < 12:
		_free_bench_slot(run)
		scene._on_refresh_pressed()
		_buy_offers(scene, run, 4.0)
		refreshes += 1
	_evolve_copies(run)
	_arrange(run)
	_optimize_gear(run)
	if run.roster.free_bench_index() == -1:
		_free_bench_slot(run)
	scene._refresh_ui()


## Buys Gate offers worth it, keeping `reserve` Gold.
func _buy_offers(scene, run, reserve: float) -> void:
	for i in scene.gate_offer.size():
		var offer = scene.gate_offer[i]
		if offer == null or run.gold - offer.summon_price < reserve:
			continue
		var value := _monster_value(run, offer, _weakest_selected(run))
		if value <= 0.0:
			continue
		_free_bench_slot(run)
		scene._on_summon_pressed(i)
		_evolve_copies(run)
		_arrange(run)


func _evolve_copies(run) -> void:
	var evolved := true
	while evolved:
		evolved = false
		for group in run.roster.evolvable_groups():
			run.evolve(group[0])
			evolved = true
			break


# --- Shop ------------------------------------------------------------------

## Spends Gold on the action with the most power per Gold until nothing is
## worth it: shop evolves, Training, monsters, gear, mutations, leader levels.
func _drive_shop(scene, run) -> void:
	var balance = root.get_node("GameData").balance
	_evolve_copies(run)
	_arrange(run)
	_optimize_gear(run)
	for step in 60:
		var weakest := _weakest_selected(run)
		var selection := _selection(run)
		var best := {}
		var best_ratio := 0.0
		# Leader levels.
		var level_cost: int = run.level_up_cost()
		if level_cost > 0 and run.gold >= level_cost:
			var avg := 0.0
			for unit in selection:
				avg += _unit_power(unit) / selection.size()
			best = {"kind": "level"}
			best_ratio = avg / level_cost
		# Monsters on offer.
		for i in scene._monsters.size():
			var offer = scene._monsters[i]
			if offer == null:
				continue
			var price: int = scene._price(offer.summon_price)
			var value := _monster_value(run, offer, weakest)
			# A cheap monster shop-evolved twice can beat a pricier one.
			var form = offer
			var chain_price := price
			while form.next_form:
				chain_price += scene._price(form.summon_price * balance.shop_evolve_price_multiplier)
				form = form.next_form
			var chain_value := maxf(_data_power(form) - weakest, 0.0)
			var ratio := maxf(value / maxf(price, 1), chain_value / maxf(chain_price, 1) * 0.8)
			if price <= run.gold and ratio > best_ratio:
				best_ratio = ratio
				best = {"kind": "monster", "index": i}
		# Shop evolves (any monster that is or would be fielded).
		for unit in run.roster.units:
			if unit.is_leader or unit.data.next_form == null:
				continue
			var units = run.roster.units.slice(0, 0)
			units.append(unit)
			var price: int = scene._evolve_info(units).price
			var gain := _data_power(unit.data.next_form) - _data_power(unit.data)
			if not selection.has(unit):
				gain = maxf(_data_power(unit.data.next_form) - weakest, 0.0)
			var ratio := gain / maxf(price, 1)
			if price <= run.gold and ratio > best_ratio:
				best_ratio = ratio
				best = {"kind": "evolve", "unit": unit, "price": price}
		# Training.
		for unit in selection:
			var cost: int = run.training_cost(unit)
			if cost < 0 or cost > run.gold:
				continue
			var ratio: float = _unit_power(unit) * balance.training_percent / 100.0 / cost
			if ratio > best_ratio:
				best_ratio = ratio
				best = {"kind": "train", "unit": unit}
		# Gear.
		for i in scene._gear.size():
			var piece = scene._gear[i]
			if piece == null or i == scene._item_slot:
				continue
			var price: int = scene._price(scene._gear_price(piece))
			if price > run.gold or run.gear_inventory.size() >= balance.backpack_size:
				continue
			var ratio := _gear_value(run, piece) / price
			if ratio > best_ratio:
				best_ratio = ratio
				best = {"kind": "gear", "index": i}
		# Mutations: whenever two spare monsters make a pair that beats the
		# weakest fielded monster, mutate first (GDD round 5 bot rule).
		var mutate := _best_mutation(scene, run, selection, weakest)
		if not mutate.is_empty():
			best_ratio = INF
			best = mutate
		if best.is_empty():
			break
		match best.kind:
			"level":
				run.level_up()
			"monster":
				_free_bench_slot(run)
				scene._buy_monster(best.index)
			"evolve":
				var units = run.roster.units.slice(0, 0)
				units.append(best.unit)
				scene._on_evolve(units, best.price)
				shop_evolves += 1
			"train":
				run.train(best.unit)
			"gear":
				scene._buy_gear(best.index)
			"mutate":
				_do_mutation(scene, run, best)
		_evolve_copies(run)
		_arrange(run)
		_optimize_gear(run)
	# Sell gear that has no use on the team when the backpack is full.
	_arrange(run)
	_optimize_gear(run)
	scene._on_leave()


func _best_mutation(scene, run, selection: Array, weakest: float) -> Dictionary:
	var balance = root.get_node("GameData").balance
	if scene._mutations >= balance.mutation_prices.size():
		return {}
	var price: int = balance.mutation_prices[scene._mutations]
	if run.gold < price:
		return {}
	var spares: Array = []
	for unit in run.roster.units:
		if not unit.is_leader and not selection.has(unit) and not unit.is_mutated():
			spares.append(unit)
	var best := {}
	for i in spares.size():
		for j in range(i + 1, spares.size()):
			var a = spares[i]
			var b = spares[j]
			var pool: Array = _lib("res://scripts/core/mutation.gd").candidates(a.data, b.data)
			if pool.is_empty():
				continue
			# Expected best of the offers: the pool's upper quarter.
			var powers: Array = pool.map(func(m): return _data_power(m))
			powers.sort()
			var expected: float = powers[int(powers.size() * 0.75)] * 1.12
			var gain := expected - weakest
			var cost: int = price + a.data.summon_price + b.data.summon_price
			var ratio := gain / cost
			if gain > 0.0 and (best.is_empty() or ratio > best.ratio):
				best = {"kind": "mutate", "a": a, "b": b, "price": price, "ratio": ratio}
	return best


## The Mutate station's steps without the ritual screen: pay, roll the
## offers, take the strongest, 50 / 50 inherited passive.
func _do_mutation(scene, run, plan: Dictionary) -> void:
	var balance = root.get_node("GameData").balance
	if not run.spend_gold(plan.price):
		return
	scene._mutations += 1
	var offers: Array = _lib("res://scripts/core/mutation.gd").roll_offers(plan.a.data, plan.b.data, balance.mutation_offers, run.rng)
	var pick = offers[0]
	for offer in offers:
		if _data_power(offer) > _data_power(pick):
			pick = offer
	var inheritance: Array = _lib("res://scripts/core/mutation.gd").roll_inheritance(plan.a.data, plan.b.data, run.rng)
	var returned = run.mutate(plan.a, plan.b, pick, inheritance[0], inheritance[1])
	run.gear_inventory.append_array(returned)


# --- Dialogs ---------------------------------------------------------------

## The full-backpack prompt (an overlay added over the screen): leave the piece.
func _leave_full_backpack(host: Node) -> bool:
	for child in host.get_children():
		if child.has_signal(&"_answered"):
			child._answered.emit("leave", -1)
			return true
	return false


## A gear pick (RewardDialog.pick_gear adds its own dialog over the screen):
## takes the piece worth the most.
func _pick_gear_dialog(host: Node, run) -> bool:
	for child in host.get_children():
		if child is Control and child.visible and child.has_signal(&"picked") and child.has_method(&"_on_pick"):
			# The screen's own reward dialog is driven elsewhere.
			if child == host.get("reward_dialog") or child == host.get("_reward_dialog"):
				continue
			var best = null
			var best_value := -1.0
			for option in _dialog_options(child):
				if option is GearData:
					var value: float = _gear_value(run, option) + option.tier
					if value > best_value:
						best_value = value
						best = option
			child._on_pick(best)
			return true
	return false


## Prints the screen and its visible overlays when one screen lasts too long.
func _report_stall(scene) -> void:
	var names := []
	_collect_visible(scene, names, 0)
	print("# STALL on ", scene.name, " phase=", scene.get("phase"), " visible: ", ", ".join(names))


func _collect_visible(node: Node, names: Array, depth: int) -> void:
	if depth > 3:
		return
	for child in node.get_children():
		if child is CanvasItem and not child.visible:
			continue
		if child is Control and (child.get_script() != null or depth <= 1):
			names.append("%s(%s)" % [child.name, child.get_class()])
		_collect_visible(child, names, depth + 1)


# --- Log -------------------------------------------------------------------

## One line per wave: what the leader did (Arena.leader_report).
func _log_leader_wave(scene, won: bool) -> void:
	var run = root.get_node("RunState")
	var report: Dictionary = scene.arena.leader_report
	if report.is_empty() or run.leader == null:
		return
	var node = run.current_node
	var share: float = report.damage / report.team_damage if report.team_damage > 0.0 else 0.0
	var heal_share: float = report.heals / report.team_heals if report.team_heals > 0.0 else 0.0
	var shield_share: float = report.shields / report.team_shields if report.team_shields > 0.0 else 0.0
	var leader_unit = scene.arena.leader_unit
	var charge: float = leader_unit.ultimate_progress if leader_unit and is_instance_valid(leader_unit) else 0.0
	var fields := [
		runs_done + 1, run.leader.data.display_name, run.act + 1, node.row + 1 if node else 0,
		MapNode.Type.keys()[node.type] if node else "", scene.wave_index + 1, 1 if won else 0,
		roundi(report.damage), roundi(report.shields), roundi(report.heals), report.skills, report.ultimates,
		"%.2f" % share, "%.2f" % heal_share, "%.2f" % shield_share,
		"%.1f" % report.field_time, "%.1f" % report.bench_time, "%.1f" % scene.arena.battle_time,
		"%.2f" % charge, run.threat_score(),
	]
	leader_file.store_line(",".join(fields.map(func(f) -> String: return str(f))))
	leader_file.flush()


## At run end: the run's acquisitions (sources) and its full action log.
func _write_run_logs(run) -> void:
	var run_log = root.get_node("RunLog")
	var leader_name: String = run.leader.data.display_name if run.leader else ""
	for entry in run_log.acquisitions:
		var fields := [runs_done + 1, leader_name, entry.kind, entry.name.replace(",", " "), entry.source, entry.act, entry.row]
		sources_file.store_line(",".join(fields.map(func(f) -> String: return str(f))))
	sources_file.flush()
	runs_file.store_line("=== Run %d (%s) ===" % [runs_done + 1, leader_name])
	runs_file.store_string("\n".join(run_log.lines) + "\n\n")
	runs_file.flush()


## Writes the log line of the node just finished.
func _finish_node(run) -> void:
	if node_log.is_empty() or run.leader == null:
		return
	var leader = run.leader
	var t2 := 0
	var t3 := 0
	var rarity := [0, 0, 0]
	for unit in run.roster.fielded():
		for piece in unit.gear:
			if piece.tier == 2:
				t2 += 1
			elif piece.tier == 3:
				t3 += 1
		if not unit.is_leader:
			rarity[unit.data.rarity] += 1
	var ratio := 0.0
	if node_log.eff_enemy > 0.0:
		ratio = node_log.eff_team / node_log.eff_enemy
	var fields := [
		runs_done + 1, leader.data.display_name, node_log.act + 1, node_log.row + 1, node_log.node,
		run.gold_earned - node_log.earned, run.gold_spent - node_log.spent, run.gold,
		leader.level, node_log.field_cap, node_log.max_enemies,
		roundi(node_log.team_power), roundi(node_log.enemy_power),
		run.leader_progress(), leader.data.first_evolution_goal, leader.data.final_evolution_goal,
		leader.stage(), run.lives,
		run.evolutions_made - node_log.evolutions, run.lives_lost - node_log.lives_lost,
		roundi(node_log.eff_team), roundi(node_log.eff_enemy), "%.2f" % ratio,
		node_log.wave_losses, "%.2f" % node_log.team_hp_left, "%.2f" % node_log.enemy_hp_left,
		shop_evolves - node_log.shop_evolves, run.mutations_made - node_log.mutations, t2, t3,
		"C%d/R%d/M%d" % rarity,
	]
	var line := ",".join(fields.map(func(f) -> String: return str(f)))
	print(line)
	log_file.store_line(line)
	# Flush each line so the log survives if the run is stopped early.
	log_file.flush()
	node_log = {}
