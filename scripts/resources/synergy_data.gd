class_name SynergyData
extends Resource
## Numbers for one archetype synergy. The effect logic lives in SynergyRules;
## this resource only holds the balancing values so they can be tuned
## without code changes.

enum Kind { ELEMENT, CLASS }

@export var kind: Kind = Kind.ELEMENT
## GameEnums.Element or GameEnums.MonsterClass value, depending on kind.
@export var archetype: int = 0
@export var display_name: String = ""
@export_multiline var description: String = ""
## Different monsters needed per tier (GDD round 5: elements 3 / 6 / 9,
## classes one tier at 5).
@export var thresholds: PackedInt32Array = PackedInt32Array([3, 6, 9])
## Main value per tier (percent, count or chance, see description).
@export var tier_values: PackedFloat32Array = PackedFloat32Array([0, 0, 0])
## Second value per tier where the GDD gives one (e.g. Thunder chain targets).
@export var secondary_values: PackedFloat32Array = PackedFloat32Array([0, 0, 0])


## Active tier index for a monster count, or -1 if none.
func tier_for_count(count: int) -> int:
	var tier := -1
	for i in thresholds.size():
		if count >= thresholds[i]:
			tier = i
	return tier
