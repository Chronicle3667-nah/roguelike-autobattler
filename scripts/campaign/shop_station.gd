class_name ShopStation
extends VBoxContainer
## One tab of the shop's middle panel (GDD Shop node: Training, Evolve or
## Mutate). Two large boxes side by side: BEFORE ➜ AFTER for Training and
## Evolve (drop a monster on the panel; AFTER shows the result), or the two
## sacrifice slots for Mutate. Then the price line and Cancel + the green
## action button ("Train · 10 Gold").

signal confirmed(units: Array[MonsterInstance], price: int)
## The monsters in the station changed (the shop greys them in the team).
signal units_changed

const SPRITE_SCALE := 3
const BOX_BG := Color("#12141c")
const BOX_BORDER := Color("#3a3f55")

## How many monsters the station takes (2 for Mutate).
@export var capacity := 1
## Confirm button text; the price is added after it.
@export var confirm_text := "Confirm"
## Box headers, e.g. ["BEFORE", "AFTER"] or ["SACRIFICE 1", "SACRIFICE 2"].
var box_titles := PackedStringArray(["BEFORE", "AFTER"])
## unit -> String: why the monster can't use this station ("" = it can).
var validate: Callable
## units -> {"columns": PackedStringArray, "price": int, "monsters": Array
## (optional, the box sprites), "summary": String (optional), "blocked":
## String (optional, disables the action)}
var describe: Callable

var _units: Array[MonsterInstance] = []
var _price := 0
var _icons: Array[MonsterIcon] = []
var _texts: Array[RichTextLabel] = []
var _headers: Array[Label] = []
var _link: Label

@onready var _summary: RichTextLabel = %Summary
@onready var _compare: HBoxContainer = %Compare
@onready var _price_label: Label = %PriceLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _cancel_button: Button = %CancelButton


func _ready() -> void:
	for i in 2:
		if i == 1:
			_link = Label.new()
			_link.add_theme_font_size_override(&"font_size", 26)
			_link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_compare.add_child(_link)
		_compare.add_child(_make_box(i))
	_confirm_button.pressed.connect(func() -> void: confirmed.emit(_units.duplicate(), _price))
	_cancel_button.pressed.connect(clear)
	clear()


## A large box: header, big sprite, then the text (scrolls if it must).
func _make_box(index: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = BOX_BG
	style.border_color = BOX_BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var header := Label.new()
	header.theme_type_variation = &"HeaderLabel"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(header)
	_headers.append(header)
	var icon := MonsterIcon.big(null, SPRITE_SCALE)
	box.add_child(icon)
	_icons.append(icon)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	text.add_theme_font_size_override(&"normal_font_size", 12)
	text.add_theme_font_size_override(&"bold_font_size", 14)
	box.add_child(text)
	_texts.append(text)
	return panel


func has_unit(unit: MonsterInstance) -> bool:
	return _units.has(unit)


func clear() -> void:
	_units.clear()
	units_changed.emit()
	_show_boxes()
	_summary.hide()
	_price_label.text = ""
	_confirm_button.hide()
	_cancel_button.hide()


## Re-reads the loaded monsters (after Gold or team changes) or clears the station.
func refresh() -> void:
	var units := _units.duplicate()
	clear()
	for unit in units:
		if RunState.roster.units.has(unit) and validate.call(unit) == "":
			add_unit(unit)


func add_unit(unit: MonsterInstance) -> void:
	if _units.has(unit):
		return
	var problem: String = validate.call(unit)
	if problem != "":
		_refuse(unit, problem)
		return
	if _units.size() >= capacity:
		_units.clear()
	_units.append(unit)
	units_changed.emit()
	_cancel_button.show()
	if _units.size() < capacity:
		# Waiting for the next sacrifice.
		_show_boxes()
		_price_label.text = "Drag %d more monster here." % (capacity - _units.size())
		_confirm_button.hide()
		return
	var info: Dictionary = describe.call(_units)
	_price = info.price
	var monsters: Array = info.get("monsters", _units.map(func(u: MonsterInstance) -> MonsterData: return u.data))
	for i in 2:
		_headers[i].text = box_titles[i]
		_icons[i].monster = monsters[i]
		_icons[i].mutated = i < _units.size() and capacity > 1 and _units[i].is_mutated()
		_icons[i].show()
		_texts[i].text = info.columns[i]
	var summary: String = info.get("summary", "")
	_summary.text = "[center][color=#9aa1b9]%s[/color][/center]" % summary
	_summary.visible = summary != ""
	var blocked: String = info.get("blocked", "")
	GoldText.apply(_price_label, blocked if blocked != "" else ("Price: %d{g}" % _price if _price > 0 else "Free"))
	_confirm_button.disabled = blocked != "" or RunState.gold < _price
	GoldText.apply(_confirm_button, "%s · %d{g}" % [confirm_text, _price] if _price > 0 else confirm_text)
	_confirm_button.show()


## A monster that can't use this station (fully trained, can't evolve, the
## leader for Mutate): shown in the first box with the reason as the prompt.
func _refuse(unit: MonsterInstance, problem: String) -> void:
	_units.clear()
	units_changed.emit()
	_show_boxes()
	_headers[0].text = box_titles[0]
	_icons[0].monster = unit.data
	_icons[0].show()
	_texts[0].text = "[center][b]%s[/b]\n[color=#9aa1b9]%s[/color][/center]" % [unit.data.display_name, MonsterInfo.subtitle(unit.data)]
	_summary.hide()
	_price_label.text = "%s: %s" % [unit.data.display_name, problem]
	_confirm_button.hide()
	_cancel_button.show()


## Boxes before the station is full: the loaded monsters, empty drop hints.
func _show_boxes() -> void:
	if _texts.is_empty():
		return
	_link.text = "+" if capacity > 1 else "➜"
	_link.add_theme_color_override(&"font_color", MutationMark.COLOR if capacity > 1 else Color("#efe6cf"))
	for i in 2:
		_headers[i].text = box_titles[i]
		var unit: MonsterInstance = _units[i] if i < _units.size() else null
		# Training / Evolve: AFTER stays empty until BEFORE is filled.
		var droppable := capacity > 1 or i == 0
		_icons[i].visible = unit != null
		_icons[i].monster = unit.data if unit else null
		_icons[i].mutated = unit != null and unit.is_mutated()
		if unit:
			_texts[i].text = "[center][b]%s[/b]\n[color=#9aa1b9]%s[/color][/center]" % [unit.data.display_name, MonsterInfo.subtitle(unit.data)]
		else:
			_texts[i].text = "\n\n[center][color=#6b7086]%s[/color][/center]" % ("Drag a monster here" if droppable else "The result shows here")


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	# Refused monsters are taken too, to show why they can't be used.
	return data is Dictionary and data.get("type") == "unit"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	add_unit(data.unit)
