class_name BackpackFullDialog
extends Control
## GDD full-backpack prompt: a centre dialog with the new piece on top and
## the 8 backpack pieces below. Equip on a monster · Swap (tap a piece to
## discard it) · Leave it. Built in code over the current screen.

signal _answered(action: String, index: int)

const PIECE_SIZE := Vector2(120, 46)
const NEW_PIECE_SIZE := Vector2(200, 84)

var _swap_button: Button
var _swap_index := -1


## Returns ["equip" | "swap" | "leave", backpack index for swap].
static func ask(host: Node, piece: GearData, can_equip: bool) -> Array:
	var dialog := BackpackFullDialog.new()
	host.add_child(dialog)
	dialog._build(piece, can_equip)
	JournalTheme.ink_colors(dialog)
	var answer: Array = await dialog._answered
	dialog.queue_free()
	return answer


func _build(piece: GearData, can_equip: bool) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560.0
	center.add_child(panel)
	JournalTheme.paper(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Backpack full (%d/%d)" % [RunState.gear_inventory.size(), GameData.balance.backpack_size]
	title.theme_type_variation = &"TitleLabel"
	box.add_child(title)
	box.add_child(_muted("New gear: what do you want to do?"))
	# The new piece, highlighted.
	var new_card := PanelContainer.new()
	new_card.theme_type_variation = &"CardPanel"
	new_card.custom_minimum_size = NEW_PIECE_SIZE
	new_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	RichTip.set_tip(new_card, MonsterInfo.describe_gear_bb(piece))
	var new_box := VBoxContainer.new()
	new_box.alignment = BoxContainer.ALIGNMENT_CENTER
	new_card.add_child(new_box)
	var sprite := TextureRect.new()
	sprite.texture = GearIcon.texture(piece, 3)
	sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	new_box.add_child(sprite)
	var name_label := Label.new()
	name_label.text = piece.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override(&"font_size", 17)
	name_label.add_theme_color_override(&"font_color", GearPanel.TIER_COLORS[piece.tier - 1])
	new_box.add_child(name_label)
	var sub := _muted("new · tier %d · %s" % [piece.tier, MonsterInfo.stats_text(piece)])
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	new_box.add_child(sub)
	box.add_child(new_card)
	# The backpack pieces; one can be picked to swap out.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	var group := ButtonGroup.new()
	for i in RunState.gear_inventory.size():
		var owned := RunState.gear_inventory[i]
		var button := Button.new()
		button.text = owned.display_name
		GearIcon.apply(button, owned, 2, true)
		button.icon = PillMaker.item_badge(&"gear", owned.icon, 2)
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = PIECE_SIZE
		button.theme_type_variation = &"LeatherSlotButton"
		RichTip.set_tip(button, MonsterInfo.describe_gear_bb(owned))
		button.add_theme_font_size_override(&"font_size", 12)
		button.add_theme_color_override(&"font_color", GearPanel.TIER_COLORS[owned.tier - 1])
		button.pressed.connect(func() -> void:
			_swap_index = i
			_swap_button.disabled = false
			_swap_button.text = "Swap with %s" % owned.display_name)
		grid.add_child(button)
	box.add_child(_muted("Tap a backpack piece to swap it out (it is discarded)."))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 12)
	box.add_child(buttons)
	var equip := _button(buttons, "Equip on a monster", func() -> void: _answered.emit("equip", -1))
	equip.disabled = not can_equip
	_swap_button = _button(buttons, "Swap", func() -> void: _answered.emit("swap", _swap_index))
	_swap_button.theme_type_variation = &"RedButton"
	_swap_button.disabled = true
	_button(buttons, "Leave it", func() -> void: _answered.emit("leave", -1))


func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(170, 40)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _muted(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"MutedLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
