class_name Blessing
extends RefCounted
## GDD Blessing event: run-long buffs, picked 1 of 3.

enum Type { BULWARK, SWIFTNESS, FORTUNE, GREED, KINDLING, TIDECALL }

## GDD values.
const BULWARK_DEFENSE := 5.0  # Defense points (Defense is already a percentage)
const SWIFTNESS_ATTACK_SPEED := 10.0  # percent
const FORTUNE_RARITY_BONUS := 0.03  # moves 3% of the odds to Rare and Mythical
const GREED_GOLD_PER_KILL := 1
const GREED_MAX_LIVES := -1
const KINDLING_BURN_SECONDS := 1.0
const TIDECALL_HEALING := 15.0  # percent

const NAMES := {
	Type.BULWARK: "Bulwark",
	Type.SWIFTNESS: "Swiftness",
	Type.FORTUNE: "Fortune",
	Type.GREED: "Greed",
	Type.KINDLING: "Kindling",
	Type.TIDECALL: "Tidecall",
}
## Small icons next to the battle status pill (GDD UI page).
const ICONS := {
	Type.BULWARK: "🛡",
	Type.SWIFTNESS: "💨",
	Type.FORTUNE: "🍀",
	Type.GREED: "💰",
	Type.KINDLING: "🔥",
	Type.TIDECALL: "🌊",
}
const DESCRIPTIONS := {
	Type.BULWARK: "+5% Defense for the team",
	Type.SWIFTNESS: "+10% attack speed for the team",
	Type.FORTUNE: "+3% Rare and Mythical odds",
	Type.GREED: "+1 Gold per kill, -1 max life",
	Type.KINDLING: "All burns last +1 s",
	Type.TIDECALL: "Heals +15%",
}


static func text(type: Type) -> String:
	return "%s: %s" % [NAMES[type], DESCRIPTIONS[type]]
