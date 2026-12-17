class_name GearData
extends Resource
## A piece of gear (equipment). Tier 1 components combine into tier 2 and
## tier 3 gear by recipe; combined gear adds up its components' stats.
## A monster holds up to 3 pieces. BattleUnit applies the stats and effects.

## Gear effects. The value stored in `effects` is described per entry.
enum Effect {
	NONE,
	## Reflects value (fraction) of melee damage taken.
	REFLECT_MELEE,
	## Reflects value (fraction) of all damage taken.
	REFLECT_ALL,
	## Starts each wave with a shield of value * max HP.
	SHIELD_AT_START,
	## Heals value * max HP when its skill is cast.
	HEAL_ON_SKILL,
	## Gains a shield of value * max HP when its skill is cast.
	SHIELD_ON_SKILL,
	## In backline: extra +20 px Range and +10% attack speed.
	BACKLINE_RANGE_SPEED,
	## In frontline: first melee hit each wave stuns for value seconds.
	FRONTLINE_OPENING_STUN,
	## Skill bar starts each wave half full.
	SKILL_STARTS_HALF,
	## Element Emblem: adds granted_element for synergies.
	SECOND_ELEMENT,
	## Class Emblem: adds granted_class for synergies.
	SECOND_CLASS,
	## Ranged attacks also hit a second target.
	SECOND_TARGET,
	## Heals value % of the damage it deals.
	LIFESTEAL,
	## Every 3rd attack hits twice.
	EVERY_3RD_DOUBLE,
	## Attacks on enemies below 30% HP deal +value % damage.
	EXECUTE_BONUS,
	## Skill damage +value %.
	SKILL_DAMAGE,
	## Blocks the first value hits each wave.
	BLOCK_FIRST_HIT,
	## Melee attackers are slowed by value % for 2 s.
	SLOW_MELEE_ATTACKERS,
	## In frontline: allies next to it gain +value Defense.
	ADJACENT_DEFENSE,
	## Takes value % less damage from ranged attacks.
	RANGED_REDUCTION,
	## Each attack heals it for value % max HP.
	HEAL_ON_ATTACK,
	## Once per wave, heals value % max HP when it drops below 40% HP.
	EMERGENCY_HEAL,
	## Heals and shields it gives are value % stronger.
	STRONGER_HEALS,
	## Each attack fills its skill bar an extra value %.
	SKILL_FILL_ON_ATTACK,
	## Dodges the first attack aimed at it each wave.
	DODGE_FIRST,
	## Targets the lowest-HP enemy in range instead of the nearest.
	TARGET_LOWEST_HP,
	## After casting its skill: +value % Speed and attack speed for 3 s.
	HASTE_AFTER_SKILL,
	## Ranged hits on enemies near max range deal +value % damage.
	MAX_RANGE_BONUS,
	## At the start of each wave, taunts nearby enemies for value seconds.
	WAVE_START_TAUNT,
	## Takes value % less damage.
	DAMAGE_REDUCTION,
	## Each attack gives +value % attack speed for the wave, up to +50%.
	ATTACK_SPEED_PER_ATTACK,
	## Attacks deal extra damage equal to value % of its max HP.
	HP_DAMAGE,
	## Once per wave, the first time it would die, revives with value % HP.
	REVIVE,
	## Every 2nd skill cast repeats at value % power.
	SKILL_ECHO,
	## Skill hits chain to value extra enemies for 50% damage.
	SKILL_CHAIN,
	## When it casts its skill, allies within range gain +value % Attack for 4 s.
	SKILL_RALLY,
	## Heals it gives also grant a shield of value % max HP.
	HEAL_SHIELD,
	## At the start of each wave, leaps to the enemy backline.
	LEAP_TO_BACKLINE,
	## Its first ranged attack each wave deals value % damage.
	OPENING_SHOT,
	## In frontline: every melee hit knocks the target back.
	MELEE_KNOCKBACK,
	## Every 4th ranged attack fires value arrows in a spread.
	SPREAD_EVERY_4TH,
}

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export_range(1, 3) var tier: int = 1
## 16x16 pixel sprite, drawn at integer scale with nearest filtering.
@export var icon: Texture2D
## Components (GearData) this gear is crafted from (empty for tier 1).
## Typed as Resource because a script cannot reference itself in a typed array
## without leaking (Godot cyclic script reference).
@export var recipe: Array[Resource] = []
## Element Emblem: any 3 copies of the same component.
@export var recipe_any_three_same: bool = false

@export_group("Stats")
## Percent bonuses (Attack, attack speed, skill charge, max HP).
@export var stat_percent: Dictionary[GameEnums.Stat, float] = {}
## Flat bonuses: Defense points, HP, Speed (px/s), Range (px).
@export var stat_flat: Dictionary[GameEnums.Stat, float] = {}
## Percent bonus to every stat ("+15% all stats").
@export var all_stats_percent: float = 0.0

@export_group("Effects")
## Effect -> value (see Effect).
@export var effects: Dictionary[Effect, float] = {}
@export var granted_element: GameEnums.Element = GameEnums.Element.FIRE
@export var granted_class: GameEnums.MonsterClass = GameEnums.MonsterClass.BEAST


## Blacksmith capacity used when bringing this gear into a run.
func capacity_cost() -> int:
	return tier


func has_effect(effect: Effect) -> bool:
	return effects.has(effect)
