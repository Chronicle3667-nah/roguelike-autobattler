class_name LeaderData
extends Resource
## A leader monster: base form, two first-evolution branches and four
## final evolutions, plus the run-wide condition each evolution needs.

enum Condition { DEFEAT_ENEMIES, LAND_ATTACKS, ABSORB_DAMAGE, HEAL_HP, DEAL_DAMAGE }

@export var id: StringName
@export var display_name: String = ""
@export var element: GameEnums.Element = GameEnums.Element.FIRE
@export var monster_class: GameEnums.MonsterClass = GameEnums.MonsterClass.BEAST
## Summoner Essence to unlock at the Summoner Altar.
@export var unlock_cost: int = 10

@export_group("Evolution condition")
@export var condition: Condition = Condition.DEFEAT_ENEMIES
@export var first_evolution_goal: int = 15
@export var final_evolution_goal: int = 50

@export_group("Forms")
@export var base_form: LeaderFormData
@export var melee_form: LeaderFormData
@export var ranged_form: LeaderFormData
@export var melee_fighter_form: LeaderFormData
@export var melee_support_form: LeaderFormData
@export var ranged_fighter_form: LeaderFormData
@export var ranged_support_form: LeaderFormData


func condition_text() -> String:
	match condition:
		Condition.DEFEAT_ENEMIES:
			return "Defeat enemies"
		Condition.LAND_ATTACKS:
			return "Land attacks"
		Condition.ABSORB_DAMAGE:
			return "Absorb damage"
		Condition.HEAL_HP:
			return "Heal HP"
		Condition.DEAL_DAMAGE:
			return "Deal damage"
	return ""
