class_name GearPanel
extends PanelContainer
## Unequipped gear. Press and drag a piece onto a monster to equip it.
## Tick pieces and press Combine to craft them into stronger gear.
## Recipes opens the list of every recipe; hovering a piece shows what it makes.

signal gear_drag_started(gear: GearData)
signal combine_requested(indices: Array[int])

@onready var _list: VBoxContainer = %GearList
@onready var _combine_button: Button = %CombineButton
@onready var _recipes_button: Button = %RecipesButton
@onready var _recipe_dialog: AcceptDialog = %RecipeDialog
@onready var _recipe_text: Label = %RecipeText

var _checks: Array[CheckBox] = []


func _ready() -> void:
	_combine_button.pressed.connect(_on_combine_pressed)
	_recipes_button.pressed.connect(_on_recipes_pressed)


func show_gear(inventory: Array[GearData]) -> void:
	for child in _list.get_children():
		child.queue_free()
	_checks.clear()
	for i in inventory.size():
		var piece := inventory[i]
		var row := HBoxContainer.new()
		var check := CheckBox.new()
		check.tooltip_text = "Select for combining"
		check.toggled.connect(func(_on: bool) -> void: _update_combine())
		row.add_child(check)
		_checks.append(check)
		var button := Button.new()
		button.text = piece.display_name
		button.tooltip_text = MonsterInfo.describe_gear(piece) + "\nDrag onto a monster to equip."
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.button_down.connect(gear_drag_started.emit.bind(piece))
		row.add_child(button)
		_list.add_child(row)
	_update_combine()


func _selected() -> Array[int]:
	var indices: Array[int] = []
	for i in _checks.size():
		if _checks[i].button_pressed:
			indices.append(i)
	return indices


func _update_combine() -> void:
	var count := _selected().size()
	_combine_button.disabled = count < 2 or count > 3


func _on_combine_pressed() -> void:
	combine_requested.emit(_selected())


func _on_recipes_pressed() -> void:
	_recipe_text.text = MonsterInfo.all_recipes_text()
	_recipe_dialog.popup_centered()
