class_name GearPanel
extends PanelContainer
## GDD gear backpack: unequipped gear in 8 slots (n / 8), with the Recipes
## button in its header. Press and drag a piece onto a monster to equip it.
## Tap pieces to select them, then Combine crafts them into stronger gear.
## Equipped gear dragged here (from the inspect panel) is unequipped.
## Mutation items (Twist Serum, Graft Stone) sit after the gear in purple;
## they don't count towards the 8 and are dragged onto a monster to use.

signal gear_drag_started(gear: GearData)
signal item_drag_started(item: ItemData)
signal item_hovered(item: ItemData)
signal combine_requested(indices: Array[int])
signal recipes_pressed
signal gear_hovered(gear: GearData)
signal unequip_requested(unit: MonsterInstance, piece: GearData)

const SLOT_SIZE := Vector2(48, 48)
const TIER_COLORS: Array[Color] = [Color("#9aa1b9"), Color("#5b9bff"), Color("#f2c14e")]

## Inventory indices picked for combining.
var _selected: Array[int] = []
var _inventory: Array[GearData] = []
var _items: Array = []

@onready var _slots: GridContainer = %Slots
@onready var _combine_button: Button = %CombineButton
@onready var _recipes_button: Button = %RecipesButton
@onready var _hint: Label = %Hint


func _ready() -> void:
	_place_recipes_button()
	GameSettings.text_size_changed.connect(_place_recipes_button)
	_combine_button.pressed.connect(func() -> void: combine_requested.emit(_selected.duplicate()))
	_recipes_button.pressed.connect(recipes_pressed.emit)
	_update_combine()


func show_gear(inventory: Array[GearData], items: Array = []) -> void:
	_items = items
	_inventory = inventory
	_selected = _selected.filter(func(i: int) -> bool: return i < inventory.size())
	for child in _slots.get_children():
		child.queue_free()
	var capacity := GameData.balance.backpack_size
	for i in maxi(capacity, inventory.size() + items.size()):
		if i < inventory.size():
			_slots.add_child(_gear_slot(i, inventory[i]))
		elif i < inventory.size() + items.size():
			_slots.add_child(_item_slot(items[i - inventory.size()]))
		else:
			var empty := PanelContainer.new()
			empty.theme_type_variation = &"SlotPanel"
			empty.custom_minimum_size = SLOT_SIZE
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_slots.add_child(empty)
	_update_combine()


func clear_selection() -> void:
	_selected.clear()
	show_gear(_inventory, _items)


func _gear_slot(index: int, piece: GearData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT_SIZE
	# The gear sprite fills the slot; the name is on hover.
	GearIcon.apply(button, piece, 2)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = piece.display_name
	button.theme_type_variation = &"SlotButton"
	button.autowrap_mode = TextServer.AUTOWRAP_WORD
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.button_pressed = _selected.has(index)
	button.add_theme_font_size_override(&"font_size", 10)
	button.add_theme_color_override(&"font_color", TIER_COLORS[piece.tier - 1])
	button.button_down.connect(gear_drag_started.emit.bind(piece))
	button.toggled.connect(func(on: bool) -> void:
		if on and not _selected.has(index):
			_selected.append(index)
		elif not on:
			_selected.erase(index)
		_update_combine())
	button.mouse_entered.connect(gear_hovered.emit.bind(piece))
	return button


func _item_slot(item: ItemData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT_SIZE
	# Last word only ("Serum", "Stone"): the slot is small.
	button.text = item.display_name.get_slice(" ", item.display_name.get_slice_count(" ") - 1)
	button.theme_type_variation = &"SlotButton"
	button.autowrap_mode = TextServer.AUTOWRAP_WORD
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "%s: %s" % [item.display_name, Readable.plain(item.description)]
	button.add_theme_font_size_override(&"font_size", 10)
	button.add_theme_color_override(&"font_color", MutationMark.COLOR)
	button.button_down.connect(item_drag_started.emit.bind(item))
	button.mouse_entered.connect(item_hovered.emit.bind(item))
	return button


func _update_combine() -> void:
	var count := _selected.size()
	_combine_button.visible = count >= 2
	_combine_button.disabled = count > 3
	_combine_button.text = "Combine %d pieces" % count


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type") == "equipped_gear"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	unequip_requested.emit(data.unit, data.piece)


## Recipes sits beside the hint at Normal text size; with bigger text the
## hint needs the full width, so the button gets its own row below it.
func _place_recipes_button() -> void:
	var footer := %Hint.get_parent()
	var row := footer if TextScale.factor <= 1.0 else footer.get_parent()
	if _recipes_button.get_parent() != row:
		_recipes_button.reparent(row)
	_recipes_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
