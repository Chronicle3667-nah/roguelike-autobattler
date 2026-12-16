class_name AttackData
extends Resource
## A melee or ranged attack. Every monster has one of each.

@export var display_name: String = "Attack"
## Damage dealt = Attack stat * damage_multiplier.
@export var damage_multiplier: float = 1.0
## Ranged only: hit every enemy within Range (nearest first) instead of one.
@export var multi_target: bool = false
## Colour of the projectile drawn for ranged attacks.
@export var projectile_color: Color = Color.WHITE
