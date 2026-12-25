class_name ItemBagFullDialog
extends Control
## GDD full item bag prompt, built like the full-backpack prompt: the new
## healing item on top and the bag's items below. Use it now (between waves
## only) · Swap (tap an item to discard it) · Leave it.

signal _answered(action: String, index: int)

const ITEM_SIZE := Vector2(120, 46)
const NEW_ITEM_SIZE := Vector2(200, 84)
const COLOR := Color("#6fdc8c")

var _swap_button: Button
var _swap_index := -1


## Returns ["use" | "swap" | "leave", bag index for swap].
static func ask(host: Node, item: ItemData, can_use: bool) -> Array:
	var dialog := ItemBagFullDialog.new()
	host.add_child(dialog)
	dialog._build(item, can_use)
	JournalTheme.ink_colors(dialog)
	var answer: Array = await dialog._answered
	dialog.queue_free()
	return answer


func _build(item: ItemData, can_use: bool) -> void:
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
	title.text = "Item bag full (%d/%d)" % [RunState.bag.size(), GameData.balance.item_bag_size]
	title.theme_type_variation = &"TitleLabel"
	box.add_child(title)
	box.add_child(_muted("New item: what do you want to do?"))
	var new_card := PanelContainer.new()
	new_card.theme_type_variation = &"CardPanel"
	new_card.custom_minimum_size = NEW_ITEM_SIZE
	new_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var new_box := VBoxContainer.new()
	new_box.alignment = BoxContainer.ALIGNMENT_CENTER
	new_card.add_child(new_box)
	var name_label := Label.new()
	name_label.text = item.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override(&"font_size", 17)
	name_label.add_theme_color_override(&"font_color", COLOR)
	new_box.add_child(name_label)
	var sub := _muted(Readable.plain(item.description))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.custom_minimum_size.x = 260.0
	new_box.add_child(sub)
	box.add_child(new_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var group := ButtonGroup.new()
	for i in RunState.bag.size():
		var owned := RunState.bag[i]
		var button := Button.new()
		button.text = owned.display_name
		button.icon = PillMaker.item_data_badge(owned)
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = ITEM_SIZE
		button.theme_type_variation = &"LeatherHealSlotButton"
		RichTip.set_tip(button, "[b]%s[/b]\n%s" % [owned.display_name, Readable.format(owned.description)])
		button.add_theme_font_size_override(&"font_size", 12)
		button.add_theme_color_override(&"font_color", COLOR)
		button.pressed.connect(func() -> void:
			_swap_index = i
			_swap_button.disabled = false
			_swap_button.text = "Swap with %s" % owned.display_name)
		row.add_child(button)
	box.add_child(_muted("Tap an item in the bag to swap it out (it is discarded)."))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 12)
	box.add_child(buttons)
	var use := _button(buttons, "Use it now", func() -> void: _answered.emit("use", -1))
	use.disabled = not can_use
	if not can_use:
		use.tooltip_text = "Healing items can only be used between waves"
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
