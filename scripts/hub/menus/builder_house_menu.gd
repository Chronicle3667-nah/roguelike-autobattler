class_name BuilderHouseMenu
extends RefCounted
## Builder House: unlock the other hub areas with Summoner Essence.
## GDD: each area costs more than the last (5, 8, 12, 15 in unlock order).

const AREA_NAMES := {
	MetaProgress.AREA_LIBRARY: "Library",
	MetaProgress.AREA_RESEARCH_CENTER: "Monster Research Center",
	MetaProgress.AREA_BLACKSMITH: "Blacksmith",
	MetaProgress.AREA_SHOP: "Shop",
}


static func build(panel: AreaPanel) -> void:
	var cost := MetaProgress.next_area_cost()
	panel.add_label("Summoner Essence: %d" % MetaProgress.essence, 18, Color(0.7, 0.85, 1))
	for area: StringName in AREA_NAMES:
		if MetaProgress.has_area(area):
			panel.add_label("%s - built" % AREA_NAMES[area], 16, Color(0.6, 1, 0.6))
		else:
			panel.add_button("Build %s (%d Essence)" % [AREA_NAMES[area], cost], func() -> void:
				MetaProgress.unlock_area(area)
				panel.refresh(), MetaProgress.essence < cost)