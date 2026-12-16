class_name LibraryMenu
extends RefCounted
## Library: permanent perks bought with Summoner Essence (GDD Balance page).
## The "Free mutation reroll" perk is left out until mutation is built.


static func build(panel: AreaPanel) -> void:
	var balance := GameData.balance
	panel.add_label("Summoner Essence: %d" % MetaProgress.essence, 18, Color(0.7, 0.85, 1))
	_perk(panel, MetaProgress.PERK_EXTRA_LIFE, "Extra life", "+1 max life (up to %d)." % balance.max_lives_cap,
		"Max lives: %d" % MetaProgress.max_lives())
	_perk(panel, MetaProgress.PERK_FORGE_CAPACITY, "Forge capacity", "+1 Blacksmith capacity.",
		"Blacksmith capacity: %d" % MetaProgress.blacksmith_capacity())
	_perk(panel, MetaProgress.PERK_RESEARCH_CAPACITY, "Research capacity", "+1 Research Center capacity.",
		"Research capacity: %d" % MetaProgress.research_capacity())
	_perk(panel, MetaProgress.PERK_FREE_REFRESH, "Free refresh", "The first refresh or reroll in each node is free.",
		_owned(MetaProgress.PERK_FREE_REFRESH))
	_perk(panel, MetaProgress.PERK_FAIR_PRICE, "Fair price", "Shop prices -%d%%." % roundi(balance.fair_price_discount * 100.0),
		_owned(MetaProgress.PERK_FAIR_PRICE))
	_perk(panel, MetaProgress.PERK_ESSENCE_BONUS, "Essence bonus", "+%d%% Summoner Essence per run." % roundi(balance.essence_bonus_percent),
		_owned(MetaProgress.PERK_ESSENCE_BONUS))


static func _owned(perk: StringName) -> String:
	return "Owned" if MetaProgress.has_perk(perk) else "Not owned"


static func _perk(panel: AreaPanel, perk: StringName, title: String, effect: String, current: String) -> void:
	var cost := MetaProgress.perk_cost(perk)
	panel.add_label("%s - %s  (%s)" % [title, effect, current])
	if cost < 0:
		panel.add_button("Fully upgraded", func() -> void: pass, true)
	else:
		panel.add_button("Buy for %d Essence" % cost, func() -> void:
			MetaProgress.buy_perk(perk)
			panel.refresh(), MetaProgress.essence < cost)