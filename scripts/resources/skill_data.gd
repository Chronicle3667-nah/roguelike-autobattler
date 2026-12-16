class_name SkillData
extends Resource
## A skill. Its bar fills over `interval` seconds, then it autocasts.
## Leader ultimates use the same resource but are cast by the player.
##
## A skill is "who it hits" (target, count, radius) plus "what it does to
## each of them" (the payload fields below). SkillCaster applies it.

enum Target {
	## The caster's current target.
	CURRENT,
	## The lowest-HP enemy within the caster's Range.
	LOWEST_HP_ENEMY,
	## The highest-HP enemy on the field.
	HIGHEST_HP_ENEMY,
	## The furthest enemy within the caster's Range.
	FURTHEST_ENEMY,
	## `count` random enemies (the same enemy can be hit more than once).
	RANDOM_ENEMIES,
	## Every enemy within `radius` of the current target.
	AREA,
	## Every enemy within `radius` of the caster.
	AROUND_SELF,
	## Every enemy within the caster's Range.
	ALL_IN_RANGE,
	## Every enemy in a straight line from the caster toward the target.
	LINE,
	## Every enemy in a cone of `radius` toward the target.
	CONE,
	## Bounces between up to `count` different enemies, starting at the target.
	BOUNCE,
	## The nearest enemy standing in the enemy backline.
	NEAREST_BACKLINE,
	## Every enemy on the field.
	ALL_ENEMIES,
	## The enemy with the most other enemies around it, then AREA around it.
	LARGEST_GROUP,
	## Only the caster.
	SELF,
	## The `count` lowest-HP allies.
	LOWEST_HP_ALLIES,
	## Every ally (optionally only `ally_class`).
	ALL_ALLIES,
	## Every ally within the caster's Range.
	ALLIES_IN_RANGE,
	## Every ally fighting in the frontline.
	FRONTLINE_ALLIES,
}

## Ongoing states a skill can put on its targets for `status_seconds`.
enum Status {
	NONE,
	## Takes `status_value` percent less damage.
	DAMAGE_REDUCTION,
	## Takes no damage.
	IMMUNE,
	## Hits burn for `status_value` percent of Attack per second (3 s).
	BURN_ON_HIT,
	## Heals `status_value` percent of the damage it deals.
	LIFESTEAL,
	## Every hit chains to 1 nearby enemy.
	CHAIN_ATTACKS,
	## Attackers that hit it take `status_value` percent of its Attack.
	SHOCK_ATTACKERS,
	## Melee attackers that hit it burn for `status_value` percent of its Attack per second (2 s).
	BURN_ATTACKERS,
	## Dodges the next hit.
	DODGE,
}

## One-off effects that are not damage, healing or a status.
enum Special {
	NONE,
	## Adds `special_value` (0-1) to each target's skill bar.
	FILL_SKILL_BAR,
	## The first ally to die this wave revives with `special_value` of its HP.
	REVIVE_FIRST_ALLY,
	## Each target dashes to its own target and deals `special_value` x its Attack.
	ALLIES_STRIKE,
}

@export var display_name: String = "Skill"
@export_multiline var description: String = ""
## Seconds for the skill bar to fill.
@export var interval: float = 6.0

@export_group("Targets")
@export var target: Target = Target.CURRENT
## Targets for RANDOM_ENEMIES / BOUNCE / LOWEST_HP_ALLIES.
@export var count: int = 1
## Pixels, for AREA / AROUND_SELF / CONE / LARGEST_GROUP.
@export var radius: float = 60.0
## ALL_ALLIES only: -1 = everyone, else only this class (GameEnums.MonsterClass).
@export var ally_class: int = -1
## Times the payload is applied to each target (multi-strike skills).
@export var hits: int = 1
## The payload repeats this many times, `pulse_interval` seconds apart.
@export var pulses: int = 1
@export var pulse_interval: float = 1.0
## The caster dashes next to its (last) target first.
@export var dash: bool = false

@export_group("Payload")
## Damage dealt: damage * caster Attack.
@export var damage: float = 0.0
@export var burn_seconds: float = 0.0
@export var stun_seconds: float = 0.0
@export var slow_percent: float = 0.0
@export var slow_seconds: float = 0.0
@export var root_seconds: float = 0.0
## Pixels pushed away from the caster.
@export var knockback: float = 0.0
## Enemies hit attack the caster for this long.
@export var taunt_seconds: float = 0.0
## Healing: heal_attack * caster Attack, plus heal_max_hp * target max HP.
@export var heal_attack: float = 0.0
@export var heal_max_hp: float = 0.0
@export var shield_max_hp: float = 0.0
## Caster heals this fraction of the damage it dealt.
@export var self_heal_ratio: float = 0.0
## The lowest-HP ally heals this fraction of the damage dealt.
@export var ally_heal_ratio: float = 0.0
## Percent buff on every target, for buff_seconds (negative = debuff).
@export var buff_stat: GameEnums.Stat = GameEnums.Stat.ATTACK
@export var buff_value: float = 0.0
@export var buff_seconds: float = 0.0
## Second buff, for skills that grant two stats.
@export var buff2_stat: GameEnums.Stat = GameEnums.Stat.ATTACK
@export var buff2_value: float = 0.0
## Buff on the caster only (e.g. "+20 Defense for 3 s").
@export var self_buff_stat: GameEnums.Stat = GameEnums.Stat.DEFENSE
@export var self_buff_value: float = 0.0
@export var self_buff_seconds: float = 0.0
@export var status: Status = Status.NONE
@export var status_value: float = 0.0
@export var status_seconds: float = 0.0
@export var special: Special = Special.NONE
@export var special_value: float = 0.0
## Applied together with this skill, for two-part skills
## (e.g. "taunts all enemies and all allies take 40% less damage").
@export var follow_up: SkillData


## True when the skill hits enemies (otherwise it targets allies or self).
func targets_enemies() -> bool:
	return target < Target.SELF
