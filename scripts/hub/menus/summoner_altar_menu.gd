class_name SummonerAltarMenu
extends RefCounted
## Summoner Altar: unlock leaders (the first one is free) and choose the
## leader for the next run.


static func build(panel: AreaPanel) -> void:
	var first := not MetaProgress.has_starting_leader()
	if first:
		panel.add_label("Choose your first leader for free. It acts like your class for each run.", 18, Color(1, 0.85, 0.4))
	else:
		panel.add_label("Summoner Essence: %d" % MetaProgress.essence, 18, Color(0.7, 0.85, 1))
	for leader in GameData.leaders:
		var base := leader.base_form.monster
		var info := "%s - %s\nEvolution condition: %s (%d / %d)" % [leader.display_name, base.archetype_text(),
			leader.condition_text(), leader.first_evolution_goal, leader.final_evolution_goal]
		var tooltip := MonsterInfo.describe(base)
		if MetaProgress.unlocked_leaders.has(leader.id):
			var selected := MetaProgress.selected_leader == leader.id
			panel.add_label(info)
			panel.add_button("Selected" if selected else "Select", func() -> void:
				MetaProgress.select_leader(leader)
				panel.refresh(), selected, tooltip)
		else:
			panel.add_label(info, 16, Color(0.75, 0.75, 0.75))
			var cost := 0 if first else leader.unlock_cost
			panel.add_button("Choose (free)" if first else "Unlock for %d Essence" % cost, func() -> void:
				MetaProgress.unlock_leader(leader)
				panel.refresh(), MetaProgress.essence < cost, tooltip)
