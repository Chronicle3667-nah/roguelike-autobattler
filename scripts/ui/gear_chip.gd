class_name GearChip
extends Button
## A small gear button. Equipped pieces shown in the inspect panel can be
## dragged off (onto the backpack) to unequip them, or onto another piece to
## combine them; empty slots read "empty".

## Another equipped piece dropped here (drag-to-combine).
signal combine_dropped(source_unit: MonsterInstance, source_index: int, chip: GearChip)

var piece: GearData
var unit: MonsterInstance
## Position in the unit's gear.
var index := -1
var draggable := false


func setup(gear: GearData, owner_unit: MonsterInstance, can_drag: bool, slot_index := -1) -> void:
	piece = gear
	unit = owner_unit
	index = slot_index
	draggable = can_drag and gear != null
	text = gear.display_name if gear else "empty"
	GearIcon.apply(self, gear, 1)
	disabled = gear == null
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override(&"font_size", 12)
	custom_minimum_size = Vector2(0, 26)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable:
		return null
	set_drag_preview(GearIcon.drag_preview(piece))
	return {"type": "equipped_gear", "unit": unit, "piece": piece, "index": index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return draggable and data is Dictionary and data.get("type") == "equipped_gear" and not (data.unit == unit and data.index == index)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	combine_dropped.emit(data.unit, data.index, self)


## The short bright flash of a freshly combined piece.
func flash() -> void:
	modulate = Color(2.2, 2.0, 1.3)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.45)
