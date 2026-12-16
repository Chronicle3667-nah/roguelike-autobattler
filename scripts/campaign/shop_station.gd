class_name ShopStation
extends PanelContainer
## A shop drop station (GDD shop node: Training or Evolve). Drag a monster
## from the team onto it: a before-vs-after comparison appears with the
## price, then Confirm or Cancel.

signal confirmed(unit: MonsterInstance, price: int)

## unit -> String: why the monster can't use this station ("" = it can).
var validate: Callable
## unit -> {"columns": PackedStringArray, "price": int}
var describe: Callable

var _unit: MonsterInstance
var _price := 0

@onready var _title: Label = %Title
@onready var _hint: Label = %Hint
@onready var _compare: HBoxContainer = %Compare
@onready var _before: RichTextLabel = %Before
@onready var _after: RichTextLabel = %After
@onready var _price_label: Label = %PriceLabel
@onready var _buttons: HBoxContainer = %Buttons
@onready var _confirm_button: Button = %ConfirmButton
@onready var _cancel_button: Button = %CancelButton


func _ready() -> void:
	_confirm_button.pressed.connect(func() -> void: confirmed.emit(_unit, _price))
	_cancel_button.pressed.connect(clear)
	clear()


func setup(title: String, hint: String) -> void:
	_title.text = title
	_hint.text = hint


func clear() -> void:
	_unit = null
	_compare.hide()
	_buttons.hide()
	_price_label.text = ""
	_hint.show()


## Re-reads the loaded monster (after Gold changes) or clears the station.
func refresh() -> void:
	if _unit and validate.call(_unit) == "":
		load_unit(_unit)
	else:
		clear()


func load_unit(unit: MonsterInstance) -> void:
	_unit = unit
	var info: Dictionary = describe.call(unit)
	_price = info.price
	_before.text = info.columns[0]
	_after.text = info.columns[1]
	_price_label.text = "Price: %d Gold" % _price
	_confirm_button.disabled = RunState.gold < _price
	_compare.show()
	_buttons.show()
	_hint.hide()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type") == "unit" and validate.call(data.unit) == ""


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	load_unit(data.unit)
