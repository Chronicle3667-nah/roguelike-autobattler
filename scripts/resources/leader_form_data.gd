class_name LeaderFormData
extends Resource
## One stage of a leader: its monster form, the team-wide passive this
## evolution unlocks, and (final forms only) its ultimate. Team passives of
## every stage the leader has reached stay active (GDD: each evolution
## unlocks a new team-wide skill or passive).

## Which allies the team passive's stat bonuses apply to.
enum TeamFilter { ALL, FRONTLINE, CLASS }

## Team passive effects beyond stat bonuses.
enum TeamEffect {
	NONE,
	## Melee attacks burn for value % Attack per second (3 s).
	MELEE_BURN,
	## Beast synergy summons burn on hit (value % Attack per second).
	SUMMONS_BURN,
	## Ranged attacks deal +value % damage.
	RANGED_DAMAGE,
	## Burns last value seconds longer.
	LONGER_BURNS,
	## Allies heal value % max HP per burn tick they deal.
	BURN_HEALS,
	## Shields are value % stronger.
	STRONGER_SHIELDS,
	## Allies start each wave with a value % max HP shield.
	WAVE_START_SHIELD,
	## Area damage +value %.
	AREA_DAMAGE,
	## Defense from all sources +value %.
	DEFENSE_MULTIPLIER,
	## Frontline allies heal value % max HP every 2 s.
	FRONTLINE_REGEN,
	## Healing +value %.
	HEALING,
	## Water allies' heals +value %.
	WATER_HEALING,
	## Heals also grant a shield of value % max HP.
	HEALS_SHIELD,
	## Ranged attacks slow by value %.
	RANGED_SLOW,
	## Melee hits have a value % chance to stun 0.3 s.
	MELEE_STUN_CHANCE,
	## Thunder chains hit value more targets.
	EXTRA_CHAINS,
}

@export var monster: MonsterData
@export var team_bonus_name: String = ""
@export_multiline var team_bonus_description: String = ""

@export_group("Team passive")
@export var team_filter: TeamFilter = TeamFilter.ALL
## TeamFilter.CLASS only (GameEnums.MonsterClass).
@export var team_class: int = 0
## Percent bonuses. DEFENSE adds points; RANGE adds pixels.
@export var team_stats: Dictionary[GameEnums.Stat, float] = {}
@export var team_all_stats: float = 0.0
@export var team_effect: TeamEffect = TeamEffect.NONE
@export var team_effect_value: float = 0.0

@export_group("Ultimate")
## Final forms only. Cast by the player clicking the leader at Lv 10.
@export var ultimate: SkillData
## Support forms can cast their ultimate from the leader bench slot.
@export var is_support: bool = false


## True when this form's stat bonuses apply to `unit` fighting in `row`.
func applies_to(unit: MonsterInstance, row: GameEnums.Row) -> bool:
	match team_filter:
		TeamFilter.FRONTLINE:
			return row == GameEnums.Row.FRONT
		TeamFilter.CLASS:
			return unit.classes().has(team_class)
	return true
