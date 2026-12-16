class_name PassiveData
extends Resource
## A monster passive. The base part always applies. The position part only
## applies while the monster fights from its preferred row (specialization,
## GDD: it relates to that row's attack). BattleUnit / PassiveRules run it.

## Always-on effects beyond plain stat bonuses.
enum BaseEffect {
	NONE,
	## Every 3 s, heals the lowest-HP ally for base_value % of its max HP.
	HEAL_LOWEST_ALLY,
	## Allies within Range regenerate base_value % max HP every 3 s.
	REGEN_AURA,
	## Burns this monster applies last 2 s longer.
	LONGER_BURNS,
	## Allies within Range gain base_value % Speed.
	SPEED_AURA,
	## Allies within Range gain base_value % attack speed.
	ATTACK_SPEED_AURA,
}

## Position-part effects. "value" is position_value; "value2" position_value2.
enum PositionEffect {
	NONE,
	# --- Frontline (melee) ---
	## Melee hits burn for value % Attack per second, 3 s.
	MELEE_BURN,
	## Melee attackers burn for value % of this monster's Attack per second, 2 s.
	BURN_ATTACKERS,
	## Each hit taken: +2 % Attack for the wave, up to value %.
	ATTACK_WHEN_HIT,
	## On death: explodes for value % max HP to nearby enemies and burns them.
	EXPLODE_ON_DEATH,
	## Starts each wave with a shield of value % max HP.
	WAVE_START_SHIELD,
	## First melee hit each wave: knockback and +value % damage.
	OPENING_KNOCKBACK,
	## Heals value % of melee damage dealt.
	MELEE_LIFESTEAL,
	## First value melee attacks each wave are twice as fast.
	FAST_OPENING,
	## Every value-th melee hit leaps to the lowest-HP enemy in range.
	LEAP_EVERY_N,
	## Takes value % less damage while above 50 % HP.
	REDUCTION_ABOVE_HALF,
	## Blocks the first value hits each wave.
	BLOCK_FIRST_HITS,
	## Melee hits give a shield of value % of the damage dealt.
	MELEE_SHIELD,
	## +value % Attack for each enemy within melee range.
	ATTACK_PER_NEARBY_ENEMY,
	## Rolls into its first target: value % Attack and 0.5 s stun.
	OPENING_ROLL,
	## Hit taken = 1 charge; at 5, next melee hit +value % Attack and 0.5 s stun.
	CHARGE_WHEN_HIT,
	## Melee hits call lightning on the target for value % Attack.
	MELEE_LIGHTNING,
	## Every melee hit builds static; at 4 stacks, zaps for value % Attack.
	STATIC_STACKS,
	## First melee hit each wave: +value % damage and burns for 3 s.
	OPENING_BURN,
	## Takes value % less skill damage; stores it and adds it to its next skill.
	ABSORB_SKILLS,
	## Melee hits on a burning enemy deal +value % damage.
	BONUS_VS_BURNING,
	## Once per wave, the first time it would die, revives with value % HP.
	REVIVE_ONCE,
	## Heals value % max HP every 3 s while below half HP.
	REGEN_BELOW_HALF,
	## Melee hits ignore value % of the target's Defense.
	IGNORE_DEFENSE,
	## Melee hits knock back; every 3rd hit deals +value % Attack.
	KNOCKBACK_HITS,
	## Every 4th melee hit stuns for value seconds.
	STUN_EVERY_4TH,
	## Melee hits burn for 3 s (default burn); value % of the burn damage it
	## deals heals the team, split across all allies.
	MELEE_BURN_TEAM_HEAL,
	## Each melee hit gives +value % attack speed for the rest of the wave, up to +60%.
	MELEE_ATTACK_SPEED_STACKS,
	# --- Backline (ranged / skill) ---
	## Every 4th ranged attack fires an extra burning feather for value % Attack.
	EXTRA_SHOT_EVERY_4TH,
	## Ranged hits splash value % of the damage to enemies next to the target.
	SPLASH,
	## Ranged hits heal the lowest-HP ally for value % of the damage.
	HEAL_ON_RANGED_HIT,
	## Ranged hits slow by value % for 2 s.
	SLOW_ON_HIT,
	## Its heals give the target +value % attack speed for 3 s.
	HEALS_HASTE,
	## Every skill cast also heals all allies value % max HP.
	SKILL_HEALS_TEAM,
	## Each ranged hit +1 % attack speed, up to value %.
	ATTACK_SPEED_STACKS,
	## Ranged attacks also hit 1 enemy behind the target for value % damage.
	PIERCE,
	## Ranged hits give the lowest-HP ally a value % max HP shield.
	SHIELD_ON_HIT,
	## Every 3rd ranged attack drops a boulder: value % Attack area, 0.5 s stun.
	BOULDER_EVERY_3RD,
	## Its skill lowers the Defense of hit enemies by value for 3 s.
	SKILL_SHRED,
	## Ranged hits have value % chance to chain to 1 nearby enemy.
	CHAIN_CHANCE,
	## Skill damage chains to value extra enemies.
	SKILL_CHAINS,
	## Ranged hits on a stunned enemy deal +value % damage.
	BONUS_VS_STUNNED,
	## Its skill slows every enemy hit by value % for 2 s.
	SKILL_SLOWS,
	## Its heals cleanse slows and heal value % more.
	HEALS_CLEANSE,
	## Ranged hits lower the target's attack speed by value % for 2 s.
	SAP_ATTACK_SPEED,
	## Every skill cast gives all allies +value % Speed for 3 s.
	SKILL_HASTES_TEAM,
	## Skill hits shield the lowest-HP ally for value % of the damage.
	SKILL_SHIELDS_ALLY,
	## Every 5th ranged hit is a lightning bolt for value % Attack.
	BOLT_EVERY_5TH,
	## Its skill pulls the enemy hit value px toward the caster.
	SKILL_PULLS,
	## Every 3rd ranged hit is a gust: +value % damage and knocks the target back.
	GUST_EVERY_3RD,
	## Each ranged hit fills its skill bar an extra value %.
	RANGED_HIT_SKILL_FILL,
}

@export var display_name: String = "Passive"
@export_multiline var description: String = ""

@export_group("Base part")
## Percent bonuses. DEFENSE adds points; RANGE adds pixels.
@export var base_stats: Dictionary[GameEnums.Stat, float] = {}
## Percent bonus to every stat ("+X% all stats").
@export var base_all_stats: float = 0.0
@export var base_effect: BaseEffect = BaseEffect.NONE
@export var base_value: float = 0.0

@export_group("Position part")
## NONE for flexible monsters (no position bonus).
@export var preferred_row: GameEnums.Row = GameEnums.Row.NONE
@export var position_effect: PositionEffect = PositionEffect.NONE
@export var position_value: float = 0.0
