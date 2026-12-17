class_name MutationRitual
extends Control
## GDD mutation result screen (sacrifice ritual): the two sacrificed monsters
## sit on the sides and merge into the centre, where the offered monsters
## fan out as cards. A strip on top shows the two possible inherited
## passives (50% each); clicking one opens a popup with what it does. Free
## reroll (when the Library perk gives any) and Take below. After Take the
## screen shows which passive was inherited, then closes.
## Built in code and added over the current screen by `pick`.

signal _taken(monster: MonsterData)
signal _closed

const CARD_SIZE := Vector2(150, 200)
const SIDE_SIZE := Vector2(130, 170)
## Fan angle between neighbouring offer cards (radians).
const FAN_ANGLE := 0.1
const GLOW_RADIUS := 300.0

var _first: MonsterData
var _second: MonsterData
var _count := 3
var _rerolls := 0
var _offers: Array[MonsterData] = []
var _selected := 0
## The offer cards (each inside a plain holder so its fan tilt and scale
## aren't reset by the row container).
var _cards: Array[Button] = []
var _animating := false

var _subtitle: Label
var _strip: HBoxContainer
var _popup: PanelContainer
var _popup_text: RichTextLabel
var _left_card: Control
var _right_card: Control
var _offer_row: HBoxContainer
var _reroll_button: Button
var _take_button: Button
var _buttons: HBoxContainer


## Shows the ritual over `host` and returns the offer the player took.
## Call `reveal` afterwards to show the inherited passive, then it closes.
static func open_over(host: Node, first: MonsterData, second: MonsterData, count: int, rerolls: int) -> MutationRitual:
	var ritual := MutationRitual.new()
	host.add_child(ritual)
	ritual._build(first, second, count, rerolls)
	return ritual


func wait_for_pick() -> MonsterData:
	return await _taken


## Result state: the taken monster alone, the inherited passive, Continue.
func reveal(result: MonsterData, inherited: MonsterData) -> void:
	_offers = [result]
	_selected = 0
	_fill_offers()
	_subtitle.text = "%s is born." % result.display_name
	for child in _strip.get_children():
		child.queue_free()
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text = "[color=#b48cff][b]Inherited: %s %s[/b][/color]  from %s" % [MutationMark.ICON, inherited.passive.display_name if inherited.passive else "none", inherited.display_name]
	_strip.add_child(label)
	_popup_text.text = "[b]%s[/b]\n%s" % [inherited.passive.display_name, Readable.format(inherited.passive.description)] if inherited.passive else ""
	_popup.visible = inherited.passive != null
	_reroll_button.hide()
	_take_button.text = "Continue"
	_take_button.disabled = false
	await _closed
	queue_free()


func _build(first: MonsterData, second: MonsterData, count: int, rerolls: int) -> void:
	_first = first
	_second = second
	_count = count
	_rerolls = rerolls
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override(&"separation", 14)
	center.add_child(layout)
	var title := Label.new()
	title.text = "%s Mutation" % MutationMark.ICON
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)
	_subtitle = Label.new()
	_subtitle.text = "%s and %s merge..." % [first.display_name, second.display_name]
	_subtitle.theme_type_variation = &"MutedLabel"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_subtitle)
	layout.add_child(_build_strip())
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override(&"panel", _purple_box(0.18))
	_popup.custom_minimum_size.x = 420.0
	_popup.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_popup.hide()
	_popup_text = RichTextLabel.new()
	_popup_text.bbcode_enabled = true
	_popup_text.fit_content = true
	_popup_text.add_theme_font_size_override(&"normal_font_size", 13)
	_popup.add_child(_popup_text)
	layout.add_child(_popup)
	var middle := HBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override(&"separation", 70)
	layout.add_child(middle)
	_left_card = _side_card(first)
	middle.add_child(_left_card)
	_offer_row = HBoxContainer.new()
	_offer_row.add_theme_constant_override(&"separation", 4)
	_offer_row.custom_minimum_size.y = CARD_SIZE.y + 30.0
	_offer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_child(_offer_row)
	_right_card = _side_card(second)
	middle.add_child(_right_card)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override(&"separation", 16)
	layout.add_child(_buttons)
	_reroll_button = _button("", false)
	_reroll_button.pressed.connect(_on_reroll)
	_reroll_button.visible = rerolls > 0
	_take_button = _button("", true)
	_take_button.pressed.connect(_on_take)
	_offers = Mutation.roll_offers(first, second, count, RunState.rng)
	_fill_offers()
	_animate_in()


## "Inherited passive: [50% A ⓘ] or [50% B ⓘ]"; a click toggles the popup.
func _build_strip() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", _purple_box(0.1))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override(&"separation", 10)
	panel.add_child(_strip)
	var label := Label.new()
	label.text = "Inherited passive:"
	label.add_theme_color_override(&"font_color", MutationMark.COLOR)
	_strip.add_child(label)
	for source in [_first, _second]:
		if source != _first:
			var or_label := Label.new()
			or_label.text = "or"
			or_label.theme_type_variation = &"MutedLabel"
			_strip.add_child(or_label)
		var chip := Button.new()
		chip.text = "50%% %s ⓘ" % (source.passive.display_name if source.passive else "none")
		chip.focus_mode = Control.FOCUS_NONE
		chip.add_theme_font_size_override(&"font_size", 13)
		chip.pressed.connect(_toggle_popup.bind(source))
		_strip.add_child(chip)
	return panel


func _toggle_popup(source: MonsterData) -> void:
	var text := Mutation.passive_bbcode(source)
	_popup.visible = not (_popup.visible and _popup_text.text == text)
	_popup_text.text = text


## A sacrificed monster on the side of the ritual.
func _side_card(monster: MonsterData) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = SIDE_SIZE
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	var icon := MonsterIcon.new()
	icon.custom_minimum_size = Vector2(72, 72)
	icon.monster = monster
	box.add_child(icon)
	box.add_child(_label(monster.display_name, 14, &"", true))
	box.add_child(_label("sacrificed", 12, &"MutedLabel", true))
	card.tooltip_text = MonsterInfo.describe(monster)
	return card


func _fill_offers() -> void:
	for child in _offer_row.get_children():
		child.queue_free()
	_cards.clear()
	var group := ButtonGroup.new()
	for i in _offers.size():
		var holder := Control.new()
		holder.custom_minimum_size = CARD_SIZE
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_offer_row.add_child(holder)
		var card := _offer_card(_offers[i], i, group)
		card.size = CARD_SIZE
		# Fan: the outer cards tilt outwards and sit a little lower.
		var offset := i - (_offers.size() - 1) / 2.0
		card.position.y = absf(offset) * 12.0
		card.rotation = offset * FAN_ANGLE
		holder.add_child(card)
		_cards.append(card)
	_selected = clampi(_selected, 0, _offers.size() - 1)
	_update_buttons()


## An offered monster as a fanned card; click to select it.
func _offer_card(monster: MonsterData, index: int, group: ButtonGroup) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.button_group = group
	card.button_pressed = index == _selected
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = CARD_SIZE
	card.tooltip_text = MonsterInfo.describe(monster)
	card.pivot_offset = CARD_SIZE / 2.0
	card.pressed.connect(func() -> void:
		_selected = index
		_update_buttons())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var key := _label(MonsterInfo.key_text(monster), 12, &"", true)
	key.add_theme_color_override(&"font_color", Color("#f2c14e"))
	box.add_child(key)
	var icon := MonsterIcon.new()
	icon.custom_minimum_size = Vector2(64, 64)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.monster = monster
	# Every offer (and the result) is born mutated.
	icon.mutated = true
	box.add_child(icon)
	var name_label := _label(monster.display_name, 15, &"", true)
	name_label.modulate = GameEnums.rarity_color(monster.rarity)
	box.add_child(name_label)
	var tags := RichTextLabel.new()
	tags.bbcode_enabled = true
	tags.fit_content = true
	tags.mouse_filter = Control.MOUSE_FILTER_PASS
	tags.add_theme_font_size_override(&"normal_font_size", 12)
	tags.text = "[center]%s\n%s[/center]" % [MonsterInfo.tags_bbcode(monster), MonsterInfo.form_stars_bb(monster)]
	box.add_child(tags)
	box.add_child(_label(GameEnums.rarity_name(monster.rarity), 12, &"MutedLabel", true))
	var mutation := _label("+ %s mutation" % MutationMark.ICON, 12, &"", true)
	mutation.add_theme_color_override(&"font_color", MutationMark.COLOR)
	box.add_child(mutation)
	return card


func _update_buttons() -> void:
	_reroll_button.text = "↻ Free reroll (%d left)" % _rerolls
	_reroll_button.disabled = _rerolls <= 0
	_take_button.text = "Take %s" % _offers[_selected].display_name
	# The selected card stands out; the others dim a little.
	for i in _cards.size():
		_cards[i].self_modulate = Color.WHITE if i == _selected else Color(0.7, 0.7, 0.75)
		_cards[i].z_index = 1 if i == _selected else 0
		if not _animating:
			_cards[i].scale = Vector2.ONE * (1.08 if i == _selected else 1.0)


func _on_reroll() -> void:
	if _rerolls <= 0:
		return
	_rerolls -= 1
	_offers = Mutation.roll_offers(_first, _second, _count, RunState.rng, _offers)
	_selected = 0
	_fill_offers()
	_animate_in()


func _on_take() -> void:
	if _take_button.text == "Continue":
		_closed.emit()
		return
	_take_button.disabled = true
	_taken.emit(_offers[_selected])


## Offer cards grow out of the centre; the sacrificed monsters fade a little.
func _animate_in() -> void:
	_animating = true
	var tween := create_tween().set_parallel(true)
	for i in _cards.size():
		var card := _cards[i]
		card.scale = Vector2.ONE * 0.4
		card.modulate.a = 0.0
		var target := 1.08 if i == _selected else 1.0
		tween.tween_property(card, "scale", Vector2.ONE * target, 0.35).set_delay(i * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(i * 0.08)
	tween.chain().tween_callback(func() -> void: _animating = false)
	for side in [_left_card, _right_card]:
		side.modulate.a = 1.0
		tween.tween_property(side, "modulate:a", 0.75, 0.4)


func _process(_delta: float) -> void:
	queue_redraw()


## Dark backdrop, a purple glow in the middle and dashed lines from the
## sacrificed monsters into the centre.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.05, 0.96))
	var middle := size / 2.0
	if _offer_row:
		middle = _offer_row.get_global_rect().get_center() - get_global_position()
	for i in 6:
		draw_circle(middle, GLOW_RADIUS * (1.0 - i * 0.15), Color(MutationMark.COLOR, 0.035))
	for side: Control in [_left_card, _right_card]:
		if side == null:
			continue
		var rect := side.get_global_rect()
		rect.position -= get_global_position()
		var from := Vector2(rect.end.x if side == _left_card else rect.position.x, rect.get_center().y)
		var to := Vector2(_offer_row.get_global_rect().position.x - get_global_position().x if side == _left_card else _offer_row.get_global_rect().end.x - get_global_position().x, from.y)
		draw_dashed_line(from, to, Color(MutationMark.COLOR, 0.8), 2.0, 8.0)


func _button(text: String, green: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 42)
	button.focus_mode = Control.FOCUS_NONE
	if green:
		button.theme_type_variation = &"GreenButton"
	_buttons.add_child(button)
	return button


func _label(text: String, font_size: int, variation: StringName, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if variation != &"":
		label.theme_type_variation = variation
	return label


static func _purple_box(alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(MutationMark.COLOR, alpha)
	style.border_color = MutationMark.COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	return style
