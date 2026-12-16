class_name SynergyTracker
extends VBoxContainer
## Left-side list of active and partial synergies with counts (like TFT).


## `preview` (a hovered Gate card) shows the team as if it were fielded:
## synergies it raises are marked green with their new tier.
func update_team(team: Array[MonsterInstance], preview: MonsterData = null) -> void:
	for child in get_children():
		child.queue_free()
	var before := {}
	for entry in SynergyRules.evaluate(team):
		before[entry.synergy] = entry
	var shown := before.values()
	if preview:
		var with_preview := team.duplicate()
		with_preview.append(MonsterInstance.new(preview))
		shown = SynergyRules.evaluate(with_preview)
	for entry in shown:
		var synergy: SynergyData = entry.synergy
		var count: int = entry.count
		var tier: int = entry.tier
		var next_index := mini(tier + 1, synergy.thresholds.size() - 1)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.text = "%s  %d / %d" % [synergy.display_name, count, synergy.thresholds[next_index]]
		if tier >= 0:
			label.text = "%s  [T%d]  %d / %d" % [synergy.display_name, tier + 1, count, synergy.thresholds[next_index]] if tier < 3 else "%s  [T4]  %d" % [synergy.display_name, count]
		label.modulate = Color(1, 0.9, 0.4) if tier >= 0 else Color(0.7, 0.7, 0.7)
		var old_count: int = before[synergy].count if before.has(synergy) else 0
		if preview and count > old_count:
			var old_tier: int = before[synergy].tier if before.has(synergy) else -1
			label.text = "+ " + label.text + ("  (new tier)" if tier > old_tier else "")
			label.modulate = Color(0.5, 1, 0.5)
		label.tooltip_text = MonsterInfo.describe_synergy(synergy, count, tier)
		label.add_theme_font_size_override(&"font_size", 14)
		add_child(label)
