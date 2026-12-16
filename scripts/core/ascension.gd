class_name Ascension
extends RefCounted
## GDD Ascension: unlocks after the first win. Each level adds one modifier on
## top of the previous ones and gives +10% Summoner Essence for that run.
## The GDD plans 10 levels but only gives example modifiers so far; levels are
## offered only up to the modifiers written here.

enum Modifier { ENEMY_HP, ONE_LESS_LIFE }

## Modifier added at each level, in order (level 1 = index 0).
const LEVELS: Array[Modifier] = [Modifier.ENEMY_HP, Modifier.ONE_LESS_LIFE]
const DESCRIPTIONS := {
	Modifier.ENEMY_HP: "+10% enemy HP",
	Modifier.ONE_LESS_LIFE: "One less starting life",
}
## GDD values.
const ENEMY_HP_PERCENT := 10.0
const ESSENCE_PERCENT_PER_LEVEL := 10.0


static func max_level() -> int:
	return LEVELS.size()


static func has(level: int, modifier: Modifier) -> bool:
	return LEVELS.slice(0, level).has(modifier)


static func enemy_hp_multiplier(level: int) -> float:
	return 1.0 + ENEMY_HP_PERCENT / 100.0 if has(level, Modifier.ENEMY_HP) else 1.0


static func essence_multiplier(level: int) -> float:
	return 1.0 + level * ESSENCE_PERCENT_PER_LEVEL / 100.0


## Modifiers active at `level`, for display.
static func describe(level: int) -> String:
	var parts: PackedStringArray = []
	for modifier in LEVELS.slice(0, level):
		parts.append(DESCRIPTIONS[modifier])
	parts.append("+%d%% Summoner Essence" % roundi(level * ESSENCE_PERCENT_PER_LEVEL))
	return ", ".join(parts)
