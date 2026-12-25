class_name ChoiceDialog
extends Control
## A modal message with a row of choice buttons. Optionally shows columns
## side by side (bbcode; the evolution comparison view, or one column per
## monster offered by a mutation).
## The last option named "Cancel" is drawn as a plain button; a first
## option that confirms (Evolve, Train, Continue...) is drawn green.

signal chosen(index: int)

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _columns: HBoxContainer = %Columns
@onready var _left: RichTextLabel = %LeftColumn
@onready var _right: RichTextLabel = %RightColumn
@onready var _buttons: HFlowContainer = %Buttons

## Column cards added past the two in the scene (removed on the next ask).
var _extra_columns: Array[Control] = []
## Big sprites on top of the columns and the ➜ between them (form compares).
var _column_icons: Array[Control] = []

const SPRITE_SCALE := 3
const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
const CARD_SIZE := Vector2(150, 150)

## Cards row (ask_cards), and how many leading answer indexes the cards take.
var _card_row: HBoxContainer
var _option_offset := 0


## Like ask, with the monsters / gear / items shown as cards with their
## picture and description (Chronicle 2026-12-23). `pickable`: the cards are
## the choices (answer = card index) and `options` follow them (answer =
## cards.size() + i). `hints`: a line under each card.
func ask_cards(title: String, body: String, cards: Array, options: PackedStringArray, pickable := false, highlight := -1, hints: PackedStringArray = PackedStringArray()) -> int:
	_build_cards(cards, pickable, hints)
	_option_offset = cards.size() if pickable else 0
	return await ask(title, body, options, PackedStringArray(), highlight, [], [], true, true)


func _build_cards(cards: Array, pickable: bool, hints: PackedStringArray) -> void:
	if _card_row == null:
		_card_row = HBoxContainer.new()
		_card_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_card_row.add_theme_constant_override(&"separation", 12)
		_buttons.add_sibling(_card_row)
		_buttons.get_parent().move_child(_card_row, _buttons.get_index())
	for child in _card_row.get_children():
		child.queue_free()
	_card_row.visible = not cards.is_empty()
	for i in cards.size():
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 6)
		_card_row.add_child(column)
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		card.custom_minimum_size = CARD_SIZE
		card.focus_mode = Control.FOCUS_NONE
		column.add_child(card)
		var thing: Resource = cards[i]
		var line := ""
		if thing is MonsterData:
			card.set_monster(thing)
		elif thing is GearData:
			card.set_gear(thing)
			line = Readable.plain(thing.description)
		elif thing is ItemData:
			card.set_item(thing)
			line = Readable.plain(thing.description)
		if i < hints.size() and hints[i] != "":
			line = hints[i]
		if pickable:
			card.pressed.connect(_on_pressed.bind(i))
		else:
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if line != "":
			var hint := Label.new()
			hint.text = line
			hint.theme_type_variation = &"MutedLabel"
			hint.custom_minimum_size.x = CARD_SIZE.x
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(hint)


func _ready() -> void:
	hide()
	JournalTheme.paper($Center/Panel)


## Shows the dialog and returns the chosen option index once picked.
## `highlight` = index of the option drawn as the green confirm button (-1: none).
## `column_monsters` (optional): one monster per column, drawn big above
## it, with a ➜ between the first two (Evolve / Training compares).
## `option_icons` (optional): a texture per button (e.g. the branch symbols).
func ask(title: String, body: String, options: PackedStringArray, columns: PackedStringArray = PackedStringArray(), highlight := -1, column_monsters: Array = [], option_icons: Array = [], compare := true, _keep_cards := false) -> int:
	if not _keep_cards:
		_option_offset = 0
		if _card_row:
			_card_row.hide()
	for node in _column_icons:
		# Put a wrapped label back into its card before dropping the wrapper.
		if node is VBoxContainer:
			var label: Node = node.get_child(1)
			node.remove_child(label)
			node.get_parent().add_child(label)
		node.get_parent().remove_child(node)
		node.queue_free()
	_column_icons.clear()
	_title.text = title
	_body.text = body
	_body.visible = body != ""
	for extra in _extra_columns:
		extra.queue_free()
	_extra_columns.clear()
	_columns.visible = columns.size() >= 2
	if columns.size() >= 2:
		_left.text = Readable.on_parchment(columns[0])
		_right.text = Readable.on_parchment(columns[1])
		for i in range(2, columns.size()):
			# Copy the right card (panel + label) for each extra column.
			var card: Control = _right.get_parent().duplicate()
			(card.get_child(0) as RichTextLabel).text = Readable.on_parchment(columns[i])
			_columns.add_child(card)
			_extra_columns.append(card)
		if column_monsters.size() >= 2:
			_add_column_sprites(column_monsters, compare)
	for child in _buttons.get_children():
		child.queue_free()
	for i in options.size():
		var button := Button.new()
		button.text = options[i]
		button.custom_minimum_size = Vector2(120, 38)
		if i < option_icons.size() and option_icons[i] is Texture2D:
			button.icon = option_icons[i]
			button.expand_icon = false
			button.add_theme_constant_override(&"icon_max_width", 24)
		if i == highlight:
			button.theme_type_variation = &"GreenButton"
		button.pressed.connect(_on_pressed.bind(i + _option_offset))
		_buttons.add_child(button)
	show()
	return await chosen


## `compare` false (a choice between options, e.g. leader branches): no ➜
## between the columns and a smaller sprite, centered.
func _add_column_sprites(monsters: Array, compare := true) -> void:
	var labels: Array[RichTextLabel] = [_left, _right]
	for i in range(2, _columns.get_child_count()):
		var extra := _columns.get_child(i)
		if extra is PanelContainer and extra.get_child(0) is RichTextLabel:
			labels.append(extra.get_child(0))
	for i in mini(labels.size(), monsters.size()):
		# The card holds one label; put a VBox (sprite + label) in its place.
		var label := labels[i]
		var card := label.get_parent()
		var box := VBoxContainer.new()
		card.remove_child(label)
		card.add_child(box)
		box.add_child(MonsterIcon.big(monsters[i], SPRITE_SCALE if compare else 2))
		box.add_child(label)
		_column_icons.append(box)
	if compare and monsters.size() == 2:
		var arrow := Label.new()
		arrow.text = "➜"
		arrow.add_theme_font_size_override(&"font_size", 28)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_columns.add_child(arrow)
		_columns.move_child(arrow, 1)
		_column_icons.append(arrow)


func _on_pressed(index: int) -> void:
	hide()
	chosen.emit(index)
