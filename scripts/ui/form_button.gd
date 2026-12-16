class_name FormButton
extends VBoxContainer
## A monster form drawn as a clickable portrait with its name under it.
## Used by the evolution lines and the leader branch tree.

signal pressed

var button: Button


func setup(monster: MonsterData, selected := false, portrait_size := 56.0, label_width := portrait_size + 30.0) -> void:
	add_theme_constant_override(&"separation", 2)
	button = Button.new()
	button.custom_minimum_size = Vector2.ONE * portrait_size
	button.toggle_mode = true
	button.button_pressed = selected
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(pressed.emit)
	var icon := MonsterIcon.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.monster = monster
	button.add_child(icon)
	add_child(button)
	var label := Label.new()
	label.text = monster.display_name
	label.add_theme_font_size_override(&"font_size", 11)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = label_width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)


## An evolution line (Form 1 -> 2 -> 3) as form buttons with arrows between.
## `on_pick` gets the clicked MonsterData.
static func line(first: MonsterData, selected: MonsterData, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var form := first
	while form:
		if form != first:
			var arrow := Label.new()
			arrow.text = "→"
			arrow.theme_type_variation = &"MutedLabel"
			arrow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			arrow.custom_minimum_size.y = 50.0
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(arrow)
		var item := FormButton.new()
		item.setup(form, form == selected)
		item.pressed.connect(on_pick.bind(form))
		row.add_child(item)
		form = form.next_form
	return row
