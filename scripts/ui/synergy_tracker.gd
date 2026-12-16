class_name SynergyTracker
extends VBoxContainer
## GDD synergy tracker: the full list on the left. Each row shows an icon,
## the name, count / next threshold and tier pips. Active synergies are on
## top, partial ones dimmed below. The synergy preview (a hovered Gate card)
## highlights the rows it would raise and shows their new tier.

signal synergy_hovered(synergy: SynergyData, count: int, tier: int)

const PIP_ON := "●"
const PIP_OFF := "○"
const PREVIEW_COLOR := Color(0.45, 0.95, 0.55)
const ACTIVE_COLOR := Color(0.95, 0.82, 0.4)


func update_team(team: Array[MonsterInstance], preview: MonsterData = null) -> void:
	for child in get_children():
		child.queue_free()
	var before := {}
	for entry in SynergyRules.evaluate(team):
		before[entry.synergy] = entry
	var shown: Array = before.values()
	if preview:
		var with_preview := team.duplicate()
		with_preview.append(MonsterInstance.new(preview))
		shown = SynergyRules.evaluate(with_preview)
	# Active (highest tier first), then partial by count.
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.tier != b.tier:
			return a.tier > b.tier
		return a.count > b.count)
	if shown.is_empty():
		var empty := Label.new()
		empty.text = "Field monsters to start synergies."
		empty.theme_type_variation = &"MutedLabel"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(empty)
	for entry in shown:
		var old_count: int = before[entry.synergy].count if before.has(entry.synergy) else 0
		var old_tier: int = before[entry.synergy].tier if before.has(entry.synergy) else -1
		add_child(_row(entry.synergy, entry.count, entry.tier, preview != null and entry.count > old_count, entry.tier > old_tier))


func _row(synergy: SynergyData, count: int, tier: int, raised: bool, new_tier: bool) -> Control:
	var row := PanelContainer.new()
	row.theme_type_variation = &"CardPanel" if tier >= 0 or raised else &"SlotPanel"
	row.mouse_entered.connect(synergy_hovered.emit.bind(synergy, count, tier))
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var icon := SynergyIcon.new()
	icon.custom_minimum_size = Vector2(20, 20)
	icon.active = tier >= 0
	icon.synergy = synergy
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", -4)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(texts)
	var name_label := Label.new()
	name_label.text = synergy.display_name + ("  (new tier)" if raised and new_tier else "")
	name_label.add_theme_font_size_override(&"font_size", 13)
	texts.add_child(name_label)
	var pips := Label.new()
	var tier_count := synergy.thresholds.size()
	pips.text = PIP_ON.repeat(tier + 1) + PIP_OFF.repeat(tier_count - tier - 1)
	pips.add_theme_font_size_override(&"font_size", 9)
	pips.modulate = ACTIVE_COLOR
	texts.add_child(pips)
	var count_label := Label.new()
	var next_index := mini(tier + 1, tier_count - 1)
	count_label.text = "%d / %d" % [count, synergy.thresholds[next_index]] if tier < tier_count - 1 else str(count)
	count_label.add_theme_font_size_override(&"font_size", 13)
	box.add_child(count_label)
	for label: Label in [name_label, pips, count_label]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if raised:
		row.modulate = PREVIEW_COLOR
	elif tier < 0:
		row.modulate = Color(1, 1, 1, 0.6)
	return row
