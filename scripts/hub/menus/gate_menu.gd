class_name GateMenu
extends RefCounted
## Gate: review the preparation (leader, codex monsters, gear) and start a run.


static func build(panel: AreaPanel) -> void:
	var leader := GameData.leader_by_id(MetaProgress.selected_leader)
	if leader == null:
		panel.add_label("You need a leader first. Visit the Summoner Altar.", 18, Color(1, 0.6, 0.4))
		return
	panel.add_label("Leader: %s" % leader.display_name, 18)
	var monsters: PackedStringArray = []
	for id in MetaProgress.codex_picks:
		var monster := GameData.monster_by_id(id)
		if monster:
			monsters.append(monster.display_name)
	panel.add_label("Codex monsters: %s" % (", ".join(monsters) if not monsters.is_empty() else "none"))
	var gear: PackedStringArray = []
	for id in MetaProgress.blacksmith_picks:
		var piece := GameData.gear_by_id(id)
		if piece:
			gear.append(piece.display_name)
	panel.add_label("Gear: %s" % (", ".join(gear) if not gear.is_empty() else "none"))
	panel.add_label("Lives: %d" % MetaProgress.max_lives())
	# GDD Ascension: unlocked after the first win; picked before a run.
	if MetaProgress.ascension_unlocked():
		var level := MetaProgress.ascension_level
		panel.add_label("Ascension %d: %s" % [level, Ascension.describe(level) if level > 0 else "off"])
		panel.add_button("Ascension -1", func() -> void:
			MetaProgress.set_ascension(level - 1)
			panel.refresh(), level <= 0)
		panel.add_button("Ascension +1", func() -> void:
			MetaProgress.set_ascension(level + 1)
			panel.refresh(), level >= Ascension.max_level())
	panel.add_button("Start run", func() -> void:
		RunState.start_run(leader)
		panel.get_tree().change_scene_to_file(RunState.CAMPAIGN_SCENE))
