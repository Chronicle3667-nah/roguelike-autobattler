class_name MonsterData
extends Resource
## One monster form. Each evolution form is its own MonsterData, linked by
## next_form. Leaders use MonsterData for each of their stages as well.

@export var id: StringName
@export var display_name: String = ""
@export var element: GameEnums.Element = GameEnums.Element.FIRE
@export var monster_class: GameEnums.MonsterClass = GameEnums.MonsterClass.BEAST
@export var rarity: GameEnums.Rarity = GameEnums.Rarity.COMMON
## Evolution stage, starting at 1.
@export var form: int = 1
## The form this one evolves into (null = cannot evolve).
@export var next_form: MonsterData
@export var summon_price: int = 1
## False for leader forms and boss-only monsters: keeps them out of the
## Summoning Gate, rewards and shops.
@export var summonable: bool = true
## GDD readability Key line: role + standout effect in a few words
## ("Frontline burner"), shown in gold at the top of cards and the inspect panel.
@export var key: String = ""

@export_group("Visuals")
@export var sprite: Texture2D
## Optional idle / melee / ranged animations. Without them the unit uses
## code tweens as placeholder animation (see BattleUnit).
@export var sprite_frames: SpriteFrames
## Placeholder drawn when there is no sprite: a coloured shape whose size
## grows with the evolution form (see MonsterVisual).
@export var placeholder_shape: MonsterVisual.Shape = MonsterVisual.Shape.CIRCLE
@export var placeholder_color: Color = Color.WHITE

@export_group("Stats")
@export var max_hp: float = 500.0
@export var attack: float = 40.0
## Percent of incoming damage blocked.
@export var defense: float = 10.0
## Movement speed, pixels per second.
@export var speed: float = 60.0
## Attacks per second.
@export var attack_speed: float = 0.8
## Ranged attack reach, pixels.
@export var attack_range: float = 180.0

@export_group("Abilities")
@export var passive: PassiveData
@export var skill: SkillData
@export var melee_attack: AttackData
@export var ranged_attack: AttackData


func base_stat(stat: GameEnums.Stat) -> float:
	match stat:
		GameEnums.Stat.ATTACK:
			return attack
		GameEnums.Stat.DEFENSE:
			return defense
		GameEnums.Stat.HP:
			return max_hp
		GameEnums.Stat.SPEED:
			return speed
		GameEnums.Stat.ATTACK_SPEED:
			return attack_speed
		GameEnums.Stat.RANGE:
			return attack_range
		GameEnums.Stat.SKILL_RATE:
			return 1.0
	return 0.0


func archetype_text() -> String:
	return "%s · %s" % [GameEnums.element_name(element), GameEnums.class_name_of(monster_class)]
