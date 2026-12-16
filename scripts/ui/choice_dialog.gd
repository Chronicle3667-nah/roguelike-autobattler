class_name ChoiceDialog
extends Control
## A modal message with a row of choice buttons. Optionally shows two
## columns side by side (bbcode; used for the evolution comparison view).
## The last option named "Cancel" is drawn as a plain button; a first
## option that confirms (Evolve, Train, Continue...) is drawn green.

signal chosen(index: int)

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _columns: HBoxContainer = %Columns
@onready var _left: RichTextLabel = %LeftColumn
@onready var _right: RichTextLabel = %RightColumn
@onready var _buttons: HFlowContainer = %Buttons


func _ready() -> void:
	hide()


## Shows the dialog and returns the chosen option index once picked.
## `highlight` = index of the option drawn as the green confirm button (-1: none).
func ask(title: String, body: String, options: PackedStringArray, columns: PackedStringArray = PackedStringArray(), highlight := -1) -> int:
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
		button.custom_minimum_size = Vector2(120, 38)
		if i == highlight:
			button.theme_type_variation = &"GreenButton"
		button.pressed.connect(_on_pressed.bind(i))
		_buttons.add_child(button)
	show()
	return await chosen


func _on_pressed(index: int) -> void:
	hide()
	chosen.emit(index)
