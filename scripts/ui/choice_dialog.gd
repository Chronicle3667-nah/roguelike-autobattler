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


func _ready() -> void:
	hide()
	JournalTheme.paper($Center/Panel)


## Shows the dialog and returns the chosen option index once picked.
## `highlight` = index of the option drawn as the green confirm button (-1: none).
## `column_monsters` (optional): one monster per column, drawn big above
## it, with a ➜ between the first two (Evolve / Training compares).
## `option_icons` (optional): a texture per button (e.g. the branch symbols).
func ask(title: String, body: String, options: PackedStringArray, columns: PackedStringArray = PackedStringArray(), highlight := -1, column_monsters: Array = [], option_icons: Array = [], compare := true) -> int:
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
		button.pressed.connect(_on_pressed.bind(i))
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
