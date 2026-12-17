extends SceneTree
## Balance test bot (GDD Balance page: "Tune them with the test bot's logs").
## Plays whole runs headless with a simple strategy and logs, per node:
## Gold earned and spent, leader level, field cap vs enemy count, team power vs
## enemy power, the leader's evolution-condition progress, evolutions made and
## lives lost. It rotates through all 5 leaders (3 runs each by default) and,
## after max leader level, spends Gold on refreshes, shop evolves and gear.
## During Preparation it refreshes the Gate while above 20 Gold, buying copies
## of monsters it owns toward evolutions.
##
## Run from the project folder:
##   Godot_console.exe --headless --script res://tools/balance_bot.gd -- runs=15
## The log is printed and also written to user://balance_log.csv. Options:
## leader=N plays only leader N, log=name.csv picks the log file name.
## It resets the meta save (Summoner Essence, unlocks) before it starts.

var log_path := "user://balance_log.csv"
const CSV_HEADER := "run,leader,act,row,node,gold_earned,gold_spent,gold_left,leader_level,field_cap,max_enemies,team_power,enemy_power,condition_progress,first_goal,final_goal,leader_stage,lives,evolutions,lives_lost"

var runs_wanted := 15
## Set with leader=N to play only that leader (index in GameData.leaders).
var only_leader := -1
const RUNS_PER_LEADER := 3
var runs_done := 0
var frames := 0
var last_scene := ""
var prep_handled := -1
var log_file: FileAccess
## Facts about the node being played, filled while it runs.
var node_log := {}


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
	print(CSV_HEADER)
	change_scene_to_file("res://scenes/hub/hub.tscn")


func _finalize() -> void:
	if log_file:
		log_file.close()


func _process(_delta: float) -> bool:
	frames += 1
	var scene = current_scene
	if scene == null:
		return false
	var run = root.get_node("RunState")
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
				_drive_shop(scene, run)
		"RunEndScreen":
			if frames % 10 == 0:
				print("# Run end: ", "won" if run.last_result.get("won", false) else "lost", ", +%d Essence" % run.last_result.get("essence", 0))
				runs_done += 1
				if runs_done >= runs_wanted:
					return true
				change_scene_to_file(run.HUB_SCENE)
		"EventScreen":
			if frames % 10 == 0:
				var reward = scene.get_node("%RewardDialog")
				if _leave_full_backpack(scene):
					pass
				elif reward.visible:
					reward._on_pick(null)
				else:
					# First usable option (skips disabled and just-cleared buttons).
					# An event that opened its backpack / team picker is left.
					var pressed := false
					for option in scene._options.get_children():
						if option is Button and not option.disabled and not option.is_queued_for_deletion():
							option.pressed.emit()
							pressed = true
							break
					if not pressed and scene._options.get_child_count() > 0:
						run.complete_node()
	return false


## Buys one monster; once the leader is max level, also buys every affordable
## shop evolve and gear piece.
func _drive_shop(scene, run) -> void:
	for card in scene._monster_grid.get_children():
		if not card.disabled and card.monster:
			card.pressed.emit()
			break
	if run.level_up_cost() < 0:
		# Shop evolves through the Evolve station's confirm handler.
		for unit in run.roster.units.duplicate():
			if scene._evolve_problem(unit) != "":
				continue
			# A typed (MonsterInstance) array without naming the class here:
			# this script compiles before the autoloads that class uses.
			var units = run.roster.units.slice(0, 0)
			units.append(unit)
			var price: int = scene._evolve_info(units).price
			if run.gold >= price:
				scene._on_evolve(units, price)
		var backpack_size: int = root.get_node("GameData").balance.backpack_size
		var bought := true
		while bought and run.gear_inventory.size() < backpack_size:
			bought = false
			for button in scene._gear_row.get_children():
				if button is Button and not button.disabled and not button.is_queued_for_deletion():
					button.pressed.emit()
					bought = true
					break
	scene._on_leave()


## The full-backpack prompt (an overlay added over the screen): leave the piece.
func _leave_full_backpack(host: Node) -> bool:
	for child in host.get_children():
		if child.has_signal(&"_answered"):
			child._answered.emit("leave", -1)
			return true
	return false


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
	# Every leader plays RUNS_PER_LEADER runs in a row.
	var index: int = only_leader if only_leader >= 0 else (runs_done / RUNS_PER_LEADER) % gd.leaders.size()
	var leader = gd.leaders[index]
	if not meta.unlocked_leaders.has(leader.id):
		meta.unlocked_leaders.append(leader.id)
	run.start_run(leader)
	change_scene_to_file(run.CAMPAIGN_SCENE)
	return false


func _start_node(run) -> void:
	var node = run.act_map.available_nodes()[0]
	node_log = {
		"act": run.act, "row": node.row, "node": node.label(),
		"earned": run.gold_earned, "spent": run.gold_spent,
		"evolutions": run.evolutions_made, "lives_lost": run.lives_lost,
		"field_cap": run.roster.field_cap, "max_enemies": 0, "team_power": 0.0, "enemy_power": 0.0,
	}
	run.enter_node(node)


## Writes the log line of the node just finished.
func _finish_node(run) -> void:
	if node_log.is_empty() or run.leader == null:
		return
	var leader = run.leader
	var fields := [
		runs_done + 1, leader.data.display_name, node_log.act + 1, node_log.row + 1, node_log.node,
		run.gold_earned - node_log.earned, run.gold_spent - node_log.spent, run.gold,
		leader.level, node_log.field_cap, node_log.max_enemies,
		roundi(node_log.team_power), roundi(node_log.enemy_power),
		run.leader_progress(), leader.data.first_evolution_goal, leader.data.final_evolution_goal,
		leader.stage(), run.lives,
		run.evolutions_made - node_log.evolutions, run.lives_lost - node_log.lives_lost,
	]
	var line := ",".join(fields.map(func(f) -> String: return str(f)))
	print(line)
	log_file.store_line(line)
	# Flush each line so the log survives if the run is stopped early.
	log_file.flush()
	node_log = {}


## Rough strength of one monster: sqrt(HP x Attack x attack speed). Enemy
## numbers include the wave's depth scaling and elite / boss multipliers.
static func _power(data: MonsterData, multiplier := 1.0) -> float:
	return sqrt(data.max_hp * multiplier * data.attack * multiplier * data.attack_speed)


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
		enemy_power += _power(spawn.instance.data, multiplier)
	var team_power := 0.0
	for unit in run.roster.fielded():
		team_power += _power(unit.data)
	node_log.max_enemies = maxi(node_log.max_enemies, wave.enemies.size())
	node_log.enemy_power = maxf(node_log.enemy_power, enemy_power)
	node_log.team_power = maxf(node_log.team_power, team_power)
	node_log.field_cap = run.roster.field_cap


func _drive_battle(scene, run) -> void:
	var hud = scene.hud
	if hud.reward_dialog.visible:
		hud.reward_dialog._on_pick(scene._reward_options[0] if run.roster.free_bench_index() != -1 else null)
		return
	if hud.choice_dialog.visible:
		hud.choice_dialog._on_pressed(0)
		return
	if _leave_full_backpack(hud):
		return
	if scene.phase != 0 or frames % 5 != 0:
		return
	if prep_handled == scene.wave_index * 100 + run.lives:
		return
	prep_handled = scene.wave_index * 100 + run.lives
	_prepare(scene, run)
	if not node_log.is_empty():
		_record_wave(scene, run)
	scene._on_ready_pressed()


## Buys affordable Gate offers. `copies_only` buys only monsters the roster
## already has, to work toward evolutions (3 copies).
func _buy_offers(scene, run, copies_only := false) -> void:
	for i in scene.gate_offer.size():
		var offer = scene.gate_offer[i]
		if offer == null or run.gold < offer.summon_price:
			continue
		if copies_only and _owned(run, offer) == 0:
			continue
		scene._on_summon_pressed(i)


## Trains fielded monsters, cheapest Training first, while Gold allows.
static func _train_team(run) -> void:
	var trained := true
	while trained:
		trained = false
		var best = null
		for unit in run.roster.fielded():
			var cost: int = run.training_cost(unit)
			if cost >= 0 and cost <= run.gold and (best == null or cost < run.training_cost(best)):
				best = unit
		if best:
			trained = run.train(best)


static func _owned(run, data) -> int:
	return run.roster.units.filter(func(u): return u.data == data).size()


## Simple strategy: level up, summon what it can afford, evolve, equip gear,
## field the most expensive monsters by their specialty row.
func _prepare(scene, run) -> void:
	var roster = run.roster
	while run.level_up_cost() > 0 and run.gold >= run.level_up_cost() + 3:
		run.level_up()
	_buy_offers(scene, run)
	# Refresh the Gate while above 20 Gold, buying copies toward evolutions.
	var copy_refreshes := 0
	while run.gold > 20 and copy_refreshes < 10 and run.roster.free_bench_index() != -1:
		scene._on_refresh_pressed()
		_buy_offers(scene, run, true)
		copy_refreshes += 1
	# Max level: train fielded monsters (Gold sink), then refresh.
	if run.level_up_cost() < 0:
		_train_team(run)
	# Max level: spend spare Gold on refreshes (keeps a few Gold back).
	if run.level_up_cost() < 0:
		var refreshes := 0
		while run.gold >= run.refresh_cost() + 4 and refreshes < 10 and run.roster.free_bench_index() != -1:
			scene._on_refresh_pressed()
			_buy_offers(scene, run)
			refreshes += 1
	var evolved := true
	while evolved:
		evolved = false
		for group in roster.evolvable_groups():
			run.evolve(group[0])
			evolved = true
			break
	for piece in run.gear_inventory.duplicate():
		for unit in roster.fielded():
			if run.equip_gear(piece, unit):
				break
	var bench := []
	for unit in roster.units:
		if not unit.is_on_field() and not unit.is_leader:
			bench.append(unit)
	bench.sort_custom(func(a, b): return a.data.summon_price > b.data.summon_price)
	var leader = roster.leader()
	if roster.special_slot_unlocked:
		roster.place(leader, GameEnums.Zone.LEADER_SLOT_A, 0)
	for unit in bench:
		if roster.field_count() >= roster.field_cap:
			break
		var zone = GameEnums.Zone.BACK if unit.data.passive.preferred_row == GameEnums.Row.BACK else GameEnums.Zone.FRONT
		var other = GameEnums.Zone.FRONT if zone == GameEnums.Zone.BACK else GameEnums.Zone.BACK
		for i in 6:
			if roster.at(zone, i) == null and roster.place(unit, zone, i):
				break
			if roster.at(other, i) == null and roster.place(unit, other, i):
				break
	if not leader.is_on_field() and roster.field_count() < roster.field_cap:
		if not roster.place(leader, GameEnums.Zone.FRONT, 5):
			roster.place(leader, GameEnums.Zone.FRONT, 4)
	if roster.free_bench_index() == -1:
		for unit in roster.units.duplicate():
			if unit.zone == GameEnums.Zone.BENCH:
				run.sell(unit)
				break
	scene._refresh_ui()
