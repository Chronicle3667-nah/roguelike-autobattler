class_name AreaPanel
extends Control
## The menu window for a hub area. Area menus (scripts/hub/menus) fill it
## through a builder callable that is re-run by refresh() after a change.

signal closed

@onready var _title: Label = %Title
@onready var _content: VBoxContainer = %Content
@onready var _close_button: Button = %CloseButton

var _builder: Callable


func _ready() -> void:
	hide()
	_close_button.pressed.connect(close)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open(title: String, builder: Callable) -> void:
	_title.text = title
	_builder = builder
	show()
	refresh()


func refresh() -> void:
	for child in _content.get_children():
		child.queue_free()
	_builder.call(self)


func close() -> void:
	hide()
	closed.emit()


func add_label(text: String, font_size := 16, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate = color
	_content.add_child(label)
	return label


func add_button(text: String, action: Callable, disabled := false, tooltip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	_content.add_child(button)
	return button


func add_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	_content.add_child(row)
	return row
