class_name GearChip
extends Button
## A small gear button. Equipped pieces shown in the inspect panel can be
## dragged off (onto the backpack) to unequip them; empty slots read "empty".

var piece: GearData
var unit: MonsterInstance
var draggable := false


func setup(gear: GearData, owner_unit: MonsterInstance, can_drag: bool) -> void:
	piece = gear
	unit = owner_unit
	draggable = can_drag and gear != null
	text = gear.display_name if gear else "empty"
	disabled = gear == null
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override(&"font_size", 12)
	custom_minimum_size = Vector2(0, 26)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable:
		return null
	var preview := Label.new()
	preview.text = piece.display_name
	preview.add_theme_color_override(&"font_color", Color("#f2c14e"))
	set_drag_preview(preview)
	return {"type": "equipped_gear", "unit": unit, "piece": piece}
