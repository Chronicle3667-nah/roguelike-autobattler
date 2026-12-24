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
## The wooden corner sign (Builder House Essence), made on first use.
var _corner_sign: PanelContainer
var _corner_sign_label: Label


func _ready() -> void:
	hide()
	_close_button.pressed.connect(close)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open(title: String, builder: Callable) -> void:
	set_style(&"")
	if _corner_sign:
		_corner_sign.hide()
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


## The corner text on the village's wooden sign with an icon (Builder
## House Essence; Chronicle 2026-12-24). open() hides it again.
func set_corner_sign(text: String, icon: Texture2D, box: StyleBox = null) -> void:
	if _corner_sign == null:
		_corner_sign = PanelContainer.new()
		var wood := StyleBoxTexture.new()
		wood.texture = load("res://Sprites/UI/village/sign.png")
		wood.texture_margin_left = 12.0
		wood.texture_margin_right = 12.0
		wood.texture_margin_top = 18.0
		wood.texture_margin_bottom = 8.0
		wood.content_margin_left = 18.0
		wood.content_margin_right = 18.0
		wood.content_margin_top = 14.0
		wood.content_margin_bottom = 4.0
		_corner_sign.add_theme_stylebox_override(&"panel", wood)
		_corner_sign.set_meta(&"wood", wood)
		_corner_sign.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_corner_sign.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_corner_sign.grow_vertical = Control.GROW_DIRECTION_BOTH
		_title.add_child(_corner_sign)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		_corner_sign.add_child(row)
		var image := TextureRect.new()
		image.texture = icon
		image.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(image)
		_corner_sign_label = Label.new()
		_corner_sign_label.add_theme_color_override(&"font_color", Color("#fae8b4"))
		_corner_sign_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
		_corner_sign_label.add_theme_constant_override(&"outline_size", 4)
		row.add_child(_corner_sign_label)
	if box:
		# Another look than the wooden sign (the Library's bookmark).
		_corner_sign.add_theme_stylebox_override(&"panel", box)
	elif _corner_sign.has_meta(&"wood"):
		_corner_sign.add_theme_stylebox_override(&"panel", _corner_sign.get_meta(&"wood"))
	_corner_sign_label.text = text
	_corner_sign.show()
	_corner_sign.reset_size()
	_corner_sign.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
	_corner_sign.offset_top -= 10.0
	_corner_sign.offset_bottom -= 10.0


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
