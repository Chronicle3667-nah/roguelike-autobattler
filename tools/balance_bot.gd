extends SceneTree
## Balance test bot (GDD Balance page: "Tune them with the test bot's logs").
## Plays whole runs headless like an average player who knows TFT-style
## autobattlers and only uses what the screen shows (card stats, traits,
## prices, synergy tiers, the map). It makes no deliberate mistakes and
## adapts its plan to each run (Chronicle, 2026-12-23):
## - commits to the element and class it owns most of (leader counted, a
##   Mythic Trial's element pushed) and pivots when its monsters change;
## - levels the leader when it can, saves Gold and only rolls the Gate hard
##   when it struggles, before elites and bosses, or with Gold to spare;
## - builds gear on its carry (attack pieces) and its tank (defense pieces),
##   combining one step at a time, Emblems where they reach a synergy tier;
## - takes elites only when its team is clearly ahead; never mutates a Mythic.
## Older notes:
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
## Run it on the copy at E:\Roguelike Autobattler\copy (never the project folder itself), which
## has an override.cfg next to project.godot with:
##   [application]
##   config/use_custom_user_dir=true
##   config/custom_user_dir_name="Roguelike Autobattler Bot"
## so the bot plays on its own save in %APPDATA%\Roguelike Autobattler Bot
## (logs go there too). It refuses to start on the real save.
##   Godot_console.exe --headless --path <copy> --script res://tools/balance_bot.gd -- runs=15
## Options: runs=N, leader=N plays only leader N, log=name.csv picks the log
## file name (in user://). It resets its own meta save before it starts.

var log_path := "user://balance_log.csv"
## The bot's own user folder (%APPDATA%\\<this>), never the game's.
const BOT_USER_DIR := "Roguelike Autobattler Bot"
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
const LEADER_HEADER := "run,leader,act,row,node,wave,won,damage,shields,heals,skill_casts,ultimates,team_damage_share,team_heal_share,team_shield_share,field_seconds,bench_seconds,wave_seconds,ultimate_charge,threat,team_hp_left,enemy_hp_left"
const SOURCES_HEADER := "run,leader,kind,name,source,act,row"
## Facts about the node being played, filled while it runs.
var node_log := {}
var stall_frames := 0
## Shop evolves the bot made this run (shop evolves don't add to a RunState counter of their own).
var shop_evolves := 0
var hooked_scene := 0
var measured_key := -1
var handled_scene := 0
## The run's plan: the element and class it builds around (-1 = none yet).
var theme_element := -1
var theme_class := -1
## Last battle's team / enemy power and whether the team is struggling
## (lost a wave in the last battle node or is missing a life).
var last_ratio := 0.0
var struggling := false
const EFFECT_SECOND_ELEMENT := 9
const EFFECT_SECOND_CLASS := 10
const MYTHICAL := 2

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
	# Never touch the player's real save: the bot only runs with its own
	# user folder (override.cfg in a snapshot copy, see the header).
	if not OS.get_user_data_dir().ends_with(BOT_USER_DIR):
		printerr("balance_bot: refusing to run on the real save (%s). Run it on a project copy with an override.cfg that sets application/config/use_custom_user_dir=true and custom_user_dir_name=\"%s\"." % [OS.get_user_data_dir(), BOT_USER_DIR])
		quit(1)
		return
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 16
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


## Fresh meta state for the bot's own save. Done on the first frame: the
## MetaProgress autoload loads the save only after _initialize.
func _reset_meta() -> void:
	var meta = root.get_node("MetaProgress")
	meta.essence = 0
	meta.unlocked_leaders.clear()
	meta.selected_leader = &""
	meta.unlocked_areas.assign(meta.STARTING_AREAS)
	meta.codex_picks.clear()
	meta.blacksmith_picks.clear()
	for perk in meta.perk_levels:
		meta.perk_levels[perk] = 0
	meta.runs_won = 0
	meta.ascension_level = 0
	meta.save_progress()


func _process(_delta: float) -> bool:
	if not OS.get_user_data_dir().ends_with(BOT_USER_DIR):
		return true
	frames += 1
	if frames == 1:
		_reset_meta()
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


## Team strength: each monster's power, +15% per synergy tier step it gets
## (a TFT player values traits), +5% for each theme trait it carries, and a
## push to finish an active Mythic Trial's element task.
func _team_score(team: Array) -> float:
	var typed = root.get_node("RunState").roster.units.slice(0, 0)
	for unit in team:
		typed.append(unit)
	var tiers: Dictionary = _lib("res://scripts/battle/synergy_rules.gd").active_tiers(typed)
	var total := 0.0
	var trial_element := _trial_element()
	var trial_count := 0
	for unit in team:
		var bonus := 0
		for synergy in tiers:
			var member: bool = unit.elements().has(synergy.archetype) if synergy.kind == 0 else unit.classes().has(synergy.archetype)
			if member:
				bonus += tiers[synergy] + 1
		var theme := 0
		if unit.elements().has(theme_element):
			theme += 1
		if unit.classes().has(theme_class):
			theme += 1
		if trial_element >= 0 and unit.elements().has(trial_element):
			trial_count += 1
		total += _unit_power(unit) * (1.0 + 0.15 * bonus + 0.05 * theme)
	if trial_element >= 0 and trial_count >= 3:
		total *= 1.15
	return total


## The element an active "field 3+ of this element" Mythic Trial asks for, or -1.
func _trial_element() -> int:
	var trial = root.get_node("RunState").trial
	if trial == null or trial.done or trial.task != 1:
		return -1
	return trial.monster.element


## Picks the run's theme: the element and class with the most different
## monsters owned (the leader counts three times, an element trial three).
func _update_theme(run) -> void:
	var elements := {}
	var classes := {}
	var seen := {}
	for unit in run.roster.units:
		if seen.has(unit.data) and not unit.is_leader:
			continue
		seen[unit.data] = true
		# The leader counts three times, so early plans lean to its traits.
		var weight := 3 if unit.is_leader else 1
		for e in unit.elements():
			elements[e] = elements.get(e, 0) + weight
		for c in unit.classes():
			classes[c] = classes.get(c, 0) + weight
	var trial_element := _trial_element()
	if trial_element >= 0:
		elements[trial_element] = elements.get(trial_element, 0) + 3
	theme_element = _top_key(elements, theme_element)
	theme_class = _top_key(classes, theme_class)


## The key with the highest count; the current one wins ties (no flip-flopping).
static func _top_key(counts: Dictionary, current: int) -> int:
	var best := current
	var best_count: int = counts.get(current, -1)
	for key in counts:
		if counts[key] > best_count:
			best_count = counts[key]
			best = key
	return best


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


## How much a monster card adds, from what the card shows: stats over the
## weakest fielded monster, its traits (theme), copies toward a free 3-copy
## evolution, and Mythical rarity.
func _monster_value(run, data, weakest: float) -> float:
	var value := maxf(_data_power(data) - weakest, 0.0)
	var base := maxf(weakest, _data_power(data))
	if data.element == theme_element:
		value += base * 0.3
	if data.monster_class == theme_class:
		value += base * 0.2
	var trial_element := _trial_element()
	if trial_element >= 0 and data.element == trial_element:
		value += base * 0.3
	var copies := _owned(run, data)
	if copies > 0 and data.next_form:
		var step := _data_power(data.next_form) - _data_power(data)
		value += step * (1.0 if copies >= 2 else 0.35)
	if data.rarity == MYTHICAL:
		value += _data_power(data) * 0.25
	# Off-theme monsters that don't beat the team aren't worth a bench slot.
	if weakest > 0.0 and data.element != theme_element and data.monster_class != theme_class and _data_power(data) <= weakest and copies == 0:
		return 0.0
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


## Gear like a player, one step at a time (each step goes through RunState,
## so the run log shows it): gear on benched monsters comes back, backpack
## components upgrade worn tier 2 pieces into tier 3, pairs combine into
## tier 2, then pieces go on the carry (attack) or tank (defense), Emblems on
## the monster that reaches a synergy tier with them. Emblems are never
## combined.
func _manage_gear(run) -> void:
	var balance = root.get_node("GameData").balance
	var roster = run.roster
	for unit in roster.units:
		if unit.is_on_field() or unit.is_leader:
			continue
		for piece in unit.gear.duplicate():
			if run.gear_inventory.size() < balance.backpack_size:
				run.unequip_gear(piece, unit)
	var fielded: Array = roster.fielded()
	var made := true
	var guard := 0
	while made and guard < 20:
		made = false
		guard += 1
		# A backpack component onto a worn tier 2 piece: tier 3.
		for unit in fielded:
			for gi in unit.gear.size():
				var worn = unit.gear[gi]
				if worn.tier != 2 or _is_emblem(worn):
					continue
				for bi in run.gear_inventory.size():
					var comp = run.gear_inventory[bi]
					if comp.tier != 1 or _is_emblem(comp):
						continue
					var result = _craft(run, [comp, worn])
					if result and result.tier == 3:
						run.combine_pieces(null, bi, unit, gi, _emblem_choice(run))
						made = true
						break
				if made:
					break
			if made:
				break
		if made:
			continue
		# Backpack: tier 2 + component, then the best component pair.
		var pair := _backpack_pair(run)
		if not pair.is_empty():
			run.combine_pieces(null, pair[0], null, pair[1], _emblem_choice(run))
			made = true
	# Equip from the backpack.
	var carry = null
	var tank = null
	for unit in fielded:
		var attack: float = unit.data.attack * unit.data.attack_speed
		var bulk: float = unit.data.max_hp * (1.0 + unit.data.defense / 100.0)
		if unit.zone == GameEnums.Zone.FRONT and (tank == null or bulk > tank.data.max_hp * (1.0 + tank.data.defense / 100.0)):
			tank = unit
		if unit.zone != GameEnums.Zone.FRONT and (carry == null or attack > carry.data.attack * carry.data.attack_speed):
			carry = unit
	if carry == null:
		carry = tank
	for piece in run.gear_inventory.duplicate():
		var target = _emblem_target(run, piece, fielded) if _is_emblem(piece) else _gear_target(run, piece, fielded, carry, tank)
		if target:
			run.equip_gear(piece, target)
	# Move worn Emblems between waves when another monster reaches a higher
	# synergy step with them.
	for unit in fielded.duplicate():
		for piece in unit.gear.duplicate():
			if not _is_emblem(piece) or run.gear_inventory.size() >= balance.backpack_size:
				continue
			var base := _team_score(fielded)
			unit.gear.erase(piece)
			var target = _emblem_target(run, piece, fielded)
			var moved_score := -INF
			if target and target != unit:
				target.gear.append(piece)
				moved_score = _team_score(fielded)
				target.gear.erase(piece)
			unit.gear.append(piece)
			if moved_score > base:
				run.unequip_gear(piece, unit)
				run.equip_gear(piece, target)


## The class a crafted Class Emblem grants: the theme class.
func _emblem_choice(run) -> int:
	return theme_class if theme_class >= 0 else _common_class(run)


func _is_emblem(piece) -> bool:
	return piece.effects.has(EFFECT_SECOND_ELEMENT) or piece.effects.has(EFFECT_SECOND_CLASS)


## Backpack indices [source, target] for the best combine: tier 2 + component
## into tier 3 first, else a component pair (one that a third component
## could finish into tier 3 first). Empty when nothing combines.
func _backpack_pair(run) -> Array:
	var inv: Array = run.gear_inventory
	for i in inv.size():
		if inv[i].tier != 1 or _is_emblem(inv[i]):
			continue
		for j in inv.size():
			if i == j or inv[j].tier != 2 or _is_emblem(inv[j]):
				continue
			var made = _craft(run, [inv[i], inv[j]])
			if made and made.tier == 3:
				return [i, j]
	var best: Array = []
	var best_score := -1
	for i in inv.size():
		for j in range(i + 1, inv.size()):
			if inv[i].tier != 1 or inv[j].tier != 1 or _is_emblem(inv[i]) or _is_emblem(inv[j]):
				continue
			var made = _craft(run, [inv[i], inv[j]])
			if made == null or made.tier != 2:
				continue
			var score := 1
			for k in inv.size():
				if k != i and k != j and inv[k].tier == 1:
					var t3 = _craft(run, [made, inv[k]])
					if t3 and t3.tier == 3:
						score = 2
			if score > best_score:
				best_score = score
				best = [i, j]
	return best


## Where a non-Emblem piece goes: attack pieces favor the carry, defense
## pieces the tank; otherwise the fielded monster it helps most.
func _gear_target(run, piece, fielded: Array, carry, tank):
	var slots: int = root.get_node("GameData").balance.gear_slots
	var offense: float = piece.stat_percent.get(STAT_ATTACK, 0.0) + piece.stat_percent.get(STAT_ATTACK_SPEED, 0.0)
	var defense: float = piece.stat_percent.get(STAT_HP, 0.0) + piece.stat_flat.get(STAT_DEFENSE, 0.0) + piece.stat_percent.get(STAT_DEFENSE, 0.0) + piece.stat_flat.get(STAT_HP, 0.0) / 20.0
	var favored = carry if offense >= defense else tank
	if favored and favored.gear.size() < slots:
		return favored
	var best = null
	var best_gain := 0.0
	for unit in fielded:
		if unit.gear.size() >= slots:
			continue
		var gain := _unit_power(unit, piece) - _unit_power(unit)
		if gain > best_gain:
			best_gain = gain
			best = unit
	return best


## The fielded monster an Emblem helps most (team synergy score with it worn).
func _emblem_target(run, piece, fielded: Array):
	var slots: int = root.get_node("GameData").balance.gear_slots
	var base := _team_score(fielded)
	var best = null
	var best_gain := 0.0
	for unit in fielded:
		if unit.gear.size() >= slots:
			continue
		unit.gear.append(piece)
		var gain := _team_score(fielded) - base
		unit.gear.erase(piece)
		if gain > best_gain:
			best_gain = gain
			best = unit
	return best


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
	var made = run.craft(parts, _emblem_choice(run))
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


## Sells the least useful benched monster to make room: off-theme first,
## never one that is part of a copy pair.
func _free_bench_slot(run) -> void:
	if run.roster.free_bench_index() != -1:
		return
	var selection := _selection(run)
	var worst = null
	var worst_value := INF
	for unit in run.roster.units:
		if unit.is_leader or selection.has(unit):
			continue
		var value := _data_power(unit.data)
		if _owned(run, unit.data) >= 2:
			value *= 3.0
		if unit.data.element == theme_element or unit.data.monster_class == theme_class:
			value *= 1.5
		if unit.data.rarity == MYTHICAL:
			value *= 3.0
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


## The team's expected power against an elite: the last judged battle's
## ratio over the elite stat multiplier (0 until a row 3+ battle is seen).
func _elite_estimate() -> float:
	return last_ratio / root.get_node("GameData").balance.elite_stat_multiplier


## Map choice like a player: elites only when the team is clearly ahead (or
## a Mythic Trial asks for one), shops when there's Gold to spend, rest when
## a life is missing, Mythic Trials when no quest is active.
func _node_value(run, node) -> float:
	var strong := _elite_estimate() >= 1.3 and not struggling
	var trial = run.trial
	match node.type:
		1:
			# Elites only when the team clearly beats one (about 1.3x).
			var value := 3.4 if strong else 0.2
			if trial != null and not trial.done and trial.task == 2:
				value += 2.5
			return value
		4:
			return 2.8
		3:
			return 1.5 + minf(run.gold / 8.0, 3.0)
		5:
			return 3.6 if run.lives < run.max_lives else 2.0
		2:
			return 2.2
		0:
			return 2.4
		7:
			# Mythic Trial node: worth a detour when no quest is active.
			return 4.0 if trial == null else 0.5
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
	theme_element = -1
	theme_class = -1
	last_ratio = 0.0
	struggling = false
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
		# Out of lives: never pay Essence to Continue (Balance round 8), end the run.
		if run.lives <= 0 and hud.choice_dialog._buttons.get_child_count() > 1:
			hud.choice_dialog._on_pressed(1)
		else:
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


## Preparation: free evolutions, leader levels, a few Gate buys, then the
## best team and gear. Rolls the Gate hard only when struggling, before an
## elite or boss, or with Gold piled up (spends the part above 50).
func _prepare(scene, run) -> void:
	_update_theme(run)
	_evolve_copies(run)
	_arrange(run)
	if _weakest_selected(run) == 0.0:
		_buy_offers(scene, run, 0.0)
	while run.level_up_cost() > 0 and run.gold >= run.level_up_cost():
		run.level_up()
		_arrange(run)
		if _weakest_selected(run) == 0.0:
			_buy_offers(scene, run, 0.0)
	_buy_offers(scene, run, 2.0)
	# Gate rolls (Balance round 7): spend everything before a boss when the
	# team is weak; otherwise roll only when one or two copies from an
	# evolution or a synergy step, keeping Gold for a coming shop (main
	# fighters' evolves) or else for the next leader level.
	var node_type: int = run.current_node.type if run.current_node else 0
	var keep := -1
	var weak := struggling or _elite_estimate() < 1.3
	if (node_type == 6 or node_type == 1) and weak and scene.wave_index == 0:
		# A weak team spends everything before a boss or a forced elite.
		keep = 0
	elif _roll_target(run):
		keep = _shop_reserve(run) if _shop_coming(run) else maxi(run.level_up_cost(), 0)
	var refreshes := 0
	while keep >= 0 and run.gold - run.refresh_cost() >= keep and refreshes < 40:
		_free_bench_slot(run)
		scene._on_refresh_pressed()
		_buy_offers(scene, run, keep)
		refreshes += 1
		if keep > 0 and not _roll_target(run):
			break
	_update_theme(run)
	_evolve_copies(run)
	_arrange(run)
	_manage_gear(run)
	if run.roster.free_bench_index() == -1:
		_free_bench_slot(run)
	scene._refresh_ui()


## True when a fielded monster is one or two copies from a 3-copy
## evolution, or a theme trait is one or two monsters from its next tier.
func _roll_target(run) -> bool:
	var fielded: Array = run.roster.fielded()
	for unit in fielded:
		if unit.is_leader or unit.data.next_form == null:
			continue
		var copies := _owned(run, unit.data)
		if copies >= 1 and copies <= 2 and (unit.data.element == theme_element or unit.data.monster_class == theme_class):
			return true
	var typed = run.roster.units.slice(0, 0)
	for unit in fielded:
		typed.append(unit)
	for entry in _lib("res://scripts/battle/synergy_rules.gd").evaluate(typed):
		var synergy = entry.synergy
		var theme: bool = synergy.archetype == theme_element if synergy.kind == 0 else synergy.archetype == theme_class
		if not theme:
			continue
		for threshold in synergy.thresholds:
			if threshold > entry.count:
				if threshold - entry.count <= 2:
					return true
				break
	return false


## True when the path the bot plans to take goes to a shop next.
func _shop_coming(run) -> bool:
	var node = run.current_node
	if node == null or node.next.is_empty():
		return false
	var best = node.next[0]
	var best_value := -INF
	for next in node.next:
		var value := _path_value(run, next, 0)
		if value > best_value:
			best_value = value
			best = next
	return best.type == 3


## Gold to keep for a coming shop: the shop evolves of the main fighters
## (the three strongest fielded monsters that can evolve), at card price.
func _shop_reserve(run) -> int:
	var balance = root.get_node("GameData").balance
	var fighters: Array = run.roster.fielded().filter(func(u): return not u.is_leader and u.data.next_form != null)
	fighters.sort_custom(func(a, b): return _unit_power(a) > _unit_power(b))
	var total := 0
	for i in mini(3, fighters.size()):
		total += balance.shop_evolve_price(fighters[i].data)
	return total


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
	_update_theme(run)
	_evolve_copies(run)
	_arrange(run)
	_manage_gear(run)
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
			# A level adds field slots (shown on the field cap badge): each is
			# worth about one average monster.
			var caps: PackedInt32Array = balance.field_cap_by_level
			var level: int = run.leader.level
			var slots: int = caps[mini(level, caps.size() - 1)] - caps[level - 1]
			best = {"kind": "level"}
			best_ratio = avg * maxf(slots, 0.5) / level_cost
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
				chain_price += scene._price(balance.shop_evolve_price(form))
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
				if unit.data.element != theme_element and unit.data.monster_class != theme_class:
					continue
				gain = maxf(_data_power(unit.data.next_form) - weakest, 0.0)
			var ratio := gain / maxf(price, 1)
			# Main fighters (fielded) evolve first.
			if selection.has(unit):
				ratio *= 2.0
			if price <= run.gold and ratio > best_ratio:
				best_ratio = ratio
				best = {"kind": "evolve", "unit": unit, "price": price}
		# Training: only with Gold to spare (players rarely train).
		for unit in selection:
			var cost: int = run.training_cost(unit)
			if cost < 0 or cost > run.gold or run.gold - cost < 25:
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
		_manage_gear(run)
	# Sell gear that has no use on the team when the backpack is full.
	_arrange(run)
	_manage_gear(run)
	scene._on_leave()


func _best_mutation(scene, run, selection: Array, weakest: float) -> Dictionary:
	var balance = root.get_node("GameData").balance
	if scene._mutations >= balance.mutations_per_shop:
		return {}
	var spares: Array = []
	for unit in run.roster.units:
		if unit.is_leader or selection.has(unit) or unit.is_mutated():
			continue
		# A player never feeds a Mythic, a theme monster or a copy pair into a mutation.
		if unit.data.rarity == MYTHICAL or unit.data.element == theme_element or unit.data.monster_class == theme_class or _owned(run, unit.data) >= 2:
			continue
		spares.append(unit)
	var best := {}
	for i in spares.size():
		for j in range(i + 1, spares.size()):
			var a = spares[i]
			var b = spares[j]
			var price: int = balance.mutation_price(a.data) + balance.mutation_price(b.data)
			if run.gold < price:
				continue
			var pool: Array = _lib("res://scripts/core/mutation.gd").candidates(a.data, b.data)
			if pool.is_empty():
				continue
			# Expected best of the offers: the pool's upper quarter.
			var powers: Array = pool.map(func(m): return _data_power(m))
			powers.sort()
			var expected: float = powers[int(powers.size() * 0.75)] * 1.12
			var gain := expected - weakest
			var cost: int = price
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
	# HP left after this wave (share of max HP), for sizing healing items.
	var hp := [0.0, 0.0]
	var max_hp := [0.0, 0.0]
	for unit in scene.arena.units:
		var side := 0 if unit.team == GameEnums.Team.PLAYER else 1
		max_hp[side] += unit.max_hp
		if unit.alive:
			hp[side] += unit.hp
	var leader_unit = scene.arena.leader_unit
	var charge: float = leader_unit.ultimate_progress if leader_unit and is_instance_valid(leader_unit) else 0.0
	var fields := [
		runs_done + 1, run.leader.data.display_name, run.act + 1, node.row + 1 if node else 0,
		MapNode.Type.keys()[node.type] if node else "", scene.wave_index + 1, 1 if won else 0,
		roundi(report.damage), roundi(report.shields), roundi(report.heals), report.skills, report.ultimates,
		"%.2f" % share, "%.2f" % heal_share, "%.2f" % shield_share,
		"%.1f" % report.field_time, "%.1f" % report.bench_time, "%.1f" % scene.arena.battle_time,
		"%.2f" % charge, run.threat_score(),
		"%.2f" % (hp[0] / maxf(max_hp[0], 1.0)), "%.2f" % (hp[1] / maxf(max_hp[1], 1.0)),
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
	# Rows 1 and 2 are too easy to judge strength by (Balance round 8).
	if node_log.eff_enemy > 0.0 and node_log.row >= 2:
		last_ratio = node_log.eff_team / node_log.eff_enemy
		struggling = node_log.wave_losses > 0
	struggling = struggling or run.lives < run.max_lives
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
