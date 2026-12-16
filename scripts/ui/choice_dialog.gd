class_name ChoiceDialog
extends Control
## A modal message with a row of choice buttons. Optionally shows two text
## columns side by side (used for the evolution comparison view).

signal chosen(index: int)

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _columns: HBoxContainer = %Columns
@onready var _left: Label = %LeftColumn
@onready var _right: Label = %RightColumn
@onready var _buttons: HBoxContainer = %Buttons


func _ready() -> void:
	hide()


## Shows the dialog and returns the chosen option index once picked.
func ask(title: String, body: String, options: PackedStringArray, columns: PackedStringArray = PackedStringArray()) -> int:
	_title.text = title
	_body.text = body
	_body.visible = body != ""
	_columns.visible = columns.size() == 2
	if columns.size() == 2:
		_left.text = columns[0]
		_right.text = columns[1]
	for child in _buttons.get_children():
		child.queue_free()
	for i in options.size():
		var button := Button.new()
		button.text = options[i]
		button.custom_minimum_size = Vector2(110, 36)
		button.pressed.connect(_on_pressed.bind(i))
		_buttons.add_child(button)
	show()
	return await chosen


func _on_pressed(index: int) -> void:
	hide()
	chosen.emit(index)
