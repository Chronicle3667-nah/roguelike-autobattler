class_name LeaderState
extends RefCounted
## The run's leader: level (1-10), evolution stage and chosen branches.

enum FirstBranch { NONE, MELEE, RANGED }
enum FinalBranch { NONE, FIGHTER, SUPPORT }

const MAX_LEVEL := 10
const FIRST_EVOLUTION_LEVEL := 3
const FINAL_EVOLUTION_LEVEL := 7

var data: LeaderData
var level := 1
var first_branch := FirstBranch.NONE
var final_branch := FinalBranch.NONE


func _init(leader_data: LeaderData = null) -> void:
	data = leader_data


## 1 = base, 2 = first evolution, 3 = final evolution.
func stage() -> int:
	if final_branch != FinalBranch.NONE:
		return 3
	if first_branch != FirstBranch.NONE:
		return 2
	return 1


func current_form() -> LeaderFormData:
	match stage():
		2:
			return data.melee_form if first_branch == FirstBranch.MELEE else data.ranged_form
		3:
			if first_branch == FirstBranch.MELEE:
				return data.melee_fighter_form if final_branch == FinalBranch.FIGHTER else data.melee_support_form
			return data.ranged_fighter_form if final_branch == FinalBranch.FIGHTER else data.ranged_support_form
	return data.base_form


## Every form reached so far, base included (each has a team-wide passive).
func unlocked_forms() -> Array[LeaderFormData]:
	var forms: Array[LeaderFormData] = [data.base_form]
	if stage() >= 2:
		forms.append(data.melee_form if first_branch == FirstBranch.MELEE else data.ranged_form)
	if stage() >= 3:
		forms.append(current_form())
	return forms


func has_ultimate() -> bool:
	return level >= MAX_LEVEL and current_form().ultimate != null


## Run progress toward the next evolution condition goal.
func next_goal() -> int:
	return data.first_evolution_goal if stage() == 1 else data.final_evolution_goal


## The evolution waiting for a branch choice: 0 none, 2 first, 3 final.
func pending_evolution(progress: int) -> int:
	if stage() == 1 and level >= FIRST_EVOLUTION_LEVEL and progress >= data.first_evolution_goal:
		return 2
	if stage() == 2 and level >= FINAL_EVOLUTION_LEVEL and progress >= data.final_evolution_goal:
		return 3
	return 0
