class_name MonsterInstance
extends RefCounted
## A monster the player owns during a run, with its gear and board position.

var data: MonsterData
var gear: Array[GearData] = []
var is_leader := false
var zone: GameEnums.Zone = GameEnums.Zone.BENCH
var slot_index := 0
## GDD Training: times this monster was trained (each +5% all stats).
var training := 0


func _init(monster_data: MonsterData = null) -> void:
	data = monster_data


## True while this monster counts as fielded (fights and counts for synergies).
func is_on_field() -> bool:
	return zone != GameEnums.Zone.BENCH and zone != GameEnums.Zone.LEADER_BENCH


## The row whose attack this monster uses in battle.
func row() -> GameEnums.Row:
	match zone:
		GameEnums.Zone.FRONT, GameEnums.Zone.LEADER_SLOT_A:
			return GameEnums.Row.FRONT
		GameEnums.Zone.BACK, GameEnums.Zone.LEADER_SLOT_B:
			return GameEnums.Row.BACK
	return GameEnums.Row.NONE


## Elements counted for synergies, including Element Emblems.
func elements() -> Array[GameEnums.Element]:
	var result: Array[GameEnums.Element] = [data.element]
	for piece in gear:
		if piece.has_effect(GearData.Effect.SECOND_ELEMENT) and not result.has(piece.granted_element):
			result.append(piece.granted_element)
	return result


## Classes counted for synergies, including Class Emblems.
func classes() -> Array[GameEnums.MonsterClass]:
	var result: Array[GameEnums.MonsterClass] = [data.monster_class]
	for piece in gear:
		if piece.has_effect(GearData.Effect.SECOND_CLASS) and not result.has(piece.granted_class):
			result.append(piece.granted_class)
	return result


func has_gear_effect(effect: GearData.Effect) -> bool:
	for piece in gear:
		if piece.has_effect(effect):
			return true
	return false


## Sum of `effect`'s values over all equipped pieces (0 when none has it).
func gear_effect_value(effect: GearData.Effect) -> float:
	var total := 0.0
	for piece in gear:
		total += piece.effects.get(effect, 0.0)
	return total
