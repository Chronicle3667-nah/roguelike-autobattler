class_name SkillCast
extends RefCounted
## One cast of a skill: who casts it, who it hits, and the cast's strength,
## fixed at the cast so that blows landing later (shots in flight, hops)
## still count for it.

var caster: BattleUnit
var skill: SkillData
var targets: Array[BattleUnit] = []
## The enemy the skill is aimed at (the centre of an area).
var focus: BattleUnit
## Where the caster stood when it cast.
var origin := Vector2.ZERO
var power := 1.0
var is_ultimate := false
## The caster dashes to its target as part of the animation.
var has_dashed := false


## The pack's animation of this skill; {} for ultimates and follow-up parts,
## which use shared effects.
func animation() -> Dictionary:
	return AssetPack.animation(caster.data.id, "skill") if skill == caster.data.skill else {}


func aim() -> Vector2:
	var direction := (focus.position - origin).normalized() if focus else Vector2.ZERO
	if direction == Vector2.ZERO:
		return Vector2.UP if caster.team == GameEnums.Team.PLAYER else Vector2.DOWN
	return direction


func has_living_target() -> bool:
	return targets.any(func(target: BattleUnit) -> bool: return target.alive)
