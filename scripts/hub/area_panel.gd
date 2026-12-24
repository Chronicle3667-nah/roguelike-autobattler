class_name AreaPanel
extends Control
## The menu window for a hub area. Area menus (scripts/hub/menus) fill it
## through a builder callable that is re-run by refresh() after a change.

signal closed

@onready var _title: Label = %Title
@onready var _content: VBoxContainer = %Content
@onready var _close_button: Button = %CloseButton
@onready var _corner_label: Label = %CornerLabel

var _builder: Callable


func _ready() -> void:
	hide()
	_close_button.pressed.connect(close)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open(title: String, builder: Callable) -> void:
	set_style(&"")
	_title.text = title
	_builder = builder
	show()
	refresh()


func refresh() -> void:
	for child in _content.get_children():
		child.queue_free()
	_corner_label.text = ""
	_builder.call(self)


## Window look for one menu (e.g. the Summoner Altar's arcane kit);
## open() resets it to the default.
func set_style(variation: StringName, button_variation := &"") -> void:
	($Panel as PanelContainer).theme_type_variation = variation
	($Panel as PanelContainer).remove_theme_stylebox_override(&"panel")
	_close_button.theme_type_variation = button_variation
	for key in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		_close_button.remove_theme_stylebox_override(key)
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		_close_button.remove_theme_color_override(key)
	_close_button.show()


## A window look given as a stylebox (the Gate's stone portal), and whether
## the bottom Close button shows (menus with their own Back hide it).
func set_box(box: StyleBox, show_close := true) -> void:
	($Panel as PanelContainer).add_theme_stylebox_override(&"panel", box)
	_close_button.visible = show_close


## The bottom Close button, for menus that restyle it (the Blacksmith's
## iron plate). set_style() on the next open() clears the overrides.
func close_button() -> Button:
	return _close_button


## Small text at the right end of the title line (e.g. the Essence count).
func set_corner_text(text: String) -> void:
	_corner_label.text = text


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


func add_control(control: Control) -> Control:
	_content.add_child(control)
	return control


## Two columns: a wide left one and a detail column of `right_width` on the
## right (GDD Research Center / Blacksmith / leader select layout).
func add_split(right_width: float) -> Array[VBoxContainer]:
	var split := HBoxContainer.new()
	split.add_theme_constant_override(&"separation", 16)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = right_width
	right.add_theme_constant_override(&"separation", 8)
	split.add_child(right)
	return [left, right]


func add_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	_content.add_child(row)
	return row
