class_name BlacksmithMenu
extends RefCounted
## Blacksmith: bring gear into the next run for free, up to the capacity.
## Capacity cost per piece = its tier.


static func build(panel: AreaPanel) -> void:
	var capacity := MetaProgress.blacksmith_capacity()
	var used := MetaProgress.blacksmith_used()
	panel.add_label("Capacity used: %d / %d (tier 1 = 1, tier 2 = 2, tier 3 = 3)" % [used, capacity])
	var picks := MetaProgress.blacksmith_picks
	if not picks.is_empty():
		panel.add_label("Bringing (click to remove):", 16, Color(1, 0.85, 0.4))
		var picked_row := panel.add_row()
		for i in picks.size():
			var piece := GameData.gear_by_id(picks[i])
			if piece == null:
				continue
			var button := Button.new()
			button.text = piece.display_name
			button.pressed.connect(func() -> void:
				picks.remove_at(i)
				MetaProgress.save_progress()
				panel.refresh())
			picked_row.add_child(button)
	for tier in [1, 2, 3]:
		panel.add_label("Tier %d" % tier, 16, Color(0.8, 0.8, 0.8))
		var row := panel.add_row()
		for piece in GameData.gear_of_tier(tier):
			var button := Button.new()
			button.text = piece.display_name
			button.tooltip_text = MonsterInfo.describe_gear(piece)
			button.disabled = used + piece.capacity_cost() > capacity
			button.pressed.connect(func() -> void:
				picks.append(piece.id)
				MetaProgress.save_progress()
				panel.refresh())
			row.add_child(button)
