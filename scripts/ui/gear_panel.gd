class_name GearPanel
extends PanelContainer
## GDD gear backpack: unequipped gear in 8 slots, with the Recipes button
## (look-up only) below. Press and drag a piece onto a monster to equip it,
## or onto another piece to combine them (GDD drag-to-combine, like TFT).
## Equipped gear dragged here (from the inspect panel) combines with the
## piece it lands on, or is unequipped.
## Mutation items (Twist Serum, Graft Stone) sit after the gear in purple;
## they don't count towards the 8 and are dragged onto a monster to use.
## Under them, the 3-slot item bag (GDD healing items, in green): drag one
## onto a monster between waves to use it.

signal gear_drag_started(gear: GearData, index: int)
signal item_drag_started(item: ItemData)
signal item_hovered(item: ItemData)
## Equipped gear dropped on backpack piece `target_index`.
signal combine_requested(source_unit: MonsterInstance, source_index: int, target_index: int)
signal recipes_pressed
signal gear_hovered(gear: GearData)
signal unequip_requested(unit: MonsterInstance, piece: GearData)
## Equipped gear dropped on the discard zone (backpack drags are resolved
## by the battle screen through discard_at).
signal discard_requested(unit: MonsterInstance, piece: GearData)

const DISCARD_COLOR := Color("#e06c5a")

const SLOT_SIZE := Vector2(48, 48)
## Item bag slots: 3 across the width of 4 backpack slots, so names fit.
const BAG_SLOT_SIZE := Vector2(65, 48)
const TIER_COLORS: Array[Color] = [Color("#9aa1b9"), Color("#5b9bff"), Color("#f2c14e")]

var _inventory: Array[GearData] = []
var _items: Array = []
var _bag_row: HBoxContainer

@onready var _slots: GridContainer = %Slots
@onready var _recipes_button: Button = %RecipesButton
@onready var _hint: Label = %Hint


func _ready() -> void:
	_style_discard_zone()
	_place_recipes_button()
	GameSettings.text_size_changed.connect(_place_recipes_button)
	_recipes_button.pressed.connect(recipes_pressed.emit)
	_bag_row = HBoxContainer.new()
	_bag_row.add_theme_constant_override(&"separation", 4)
	_slots.add_sibling(_bag_row)


func show_gear(inventory: Array[GearData], items: Array = []) -> void:
	_items = items
	_inventory = inventory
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
			empty.theme_type_variation = &"LeatherSlot"
			empty.custom_minimum_size = SLOT_SIZE
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_slots.add_child(empty)


## The item bag: healing items, then empty slots up to its size.
func show_bag(bag: Array) -> void:
	for child in _bag_row.get_children():
		child.queue_free()
	for i in maxi(GameData.balance.item_bag_size, bag.size()):
		if i < bag.size():
			var button := _item_slot(bag[i])
			button.add_theme_color_override(&"font_color", ItemBagFullDialog.COLOR)
			button.custom_minimum_size = BAG_SLOT_SIZE
			button.theme_type_variation = &"LeatherHealSlotButton"
			_bag_row.add_child(button)
		else:
			var empty := PanelContainer.new()
			empty.theme_type_variation = &"LeatherHealSlot"
			empty.custom_minimum_size = BAG_SLOT_SIZE
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty.tooltip_text = "Item bag (healing items)"
			_bag_row.add_child(empty)


## Backpack gear index under `screen_pos`, or -1.
func slot_at(screen_pos: Vector2) -> int:
	if not is_visible_in_tree():
		return -1
	for i in mini(_inventory.size(), _slots.get_child_count()):
		var slot: Control = _slots.get_child(i)
		if not slot.is_queued_for_deletion() and slot.get_global_rect().has_point(screen_pos):
			return i
	return -1


## True when `screen_pos` is over the discard zone (Chronicle: drag a gear
## piece there to throw it away for no Gold; selling stays in the shop).
func discard_at(screen_pos: Vector2) -> bool:
	return is_visible_in_tree() and _hint.get_global_rect().has_point(screen_pos)


## The old drag-instruction line becomes the discard drop zone: dashed red
## box like the shop's Sell basket.
func _style_discard_zone() -> void:
	# Worn leather kit (Chronicle 2026-12-23): a sunken oxblood leather pocket.
	var box := StyleBoxTexture.new()
	box.texture = preload("res://Sprites/UI/leather/x2/discard.png")
	box.set_texture_margin_all(12.0)
	box.set_content_margin_all(6.0)
	box.content_margin_left = 4.0
	box.content_margin_right = 4.0
	_hint.add_theme_stylebox_override(&"normal", box)
	_hint.add_theme_color_override(&"font_color", Color("#f2b8a0"))
	_hint.custom_minimum_size.y = 36
	_hint.tooltip_text = "Drop a gear piece here to discard it (no Gold). Sell gear in a shop instead to get Gold."
	_hint.mouse_filter = Control.MOUSE_FILTER_PASS


func slot_rect(index: int) -> Rect2:
	return _slots.get_child(index).get_global_rect()


## The short bright flash of a freshly combined piece.
func flash_slot(index: int) -> void:
	if index < 0 or index >= _slots.get_child_count():
		return
	var slot: Control = _slots.get_child(index)
	slot.modulate = Color(2.2, 2.0, 1.3)
	slot.create_tween().tween_property(slot, "modulate", Color.WHITE, 0.45)


func _gear_slot(index: int, piece: GearData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT_SIZE
	# The gear sprite on a grey metal medallion; the name is on hover.
	button.icon = PillMaker.item_badge(&"gear", piece.icon, 2)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = piece.display_name
	button.theme_type_variation = &"LeatherSlotButton"
	button.autowrap_mode = TextServer.AUTOWRAP_WORD
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 10)
	button.add_theme_color_override(&"font_color", TIER_COLORS[piece.tier - 1])
	button.button_down.connect(gear_drag_started.emit.bind(piece, index))
	# Equipped gear dropped on this piece combines with it.
	button.set_drag_forwarding(Callable(), _can_drop_data, func(_at: Vector2, data: Variant) -> void:
		combine_requested.emit(data.unit, data.index, index))
	button.mouse_entered.connect(gear_hovered.emit.bind(piece))
	return button


func _item_slot(item: ItemData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT_SIZE
	# Item icon on its medallion (purple mutation, green healing); name on hover.
	button.icon = PillMaker.item_data_badge(item)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.theme_type_variation = &"LeatherSlotButton"
	button.autowrap_mode = TextServer.AUTOWRAP_WORD
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	RichTip.set_tip(button, "[b]%s[/b]\n%s" % [item.display_name, Readable.format(item.description)])
	button.add_theme_font_size_override(&"font_size", 10)
	button.add_theme_color_override(&"font_color", MutationMark.COLOR)
	button.button_down.connect(item_drag_started.emit.bind(item))
	button.mouse_entered.connect(item_hovered.emit.bind(item))
	return button


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type") == "equipped_gear"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if discard_at(get_global_mouse_position()):
		discard_requested.emit(data.unit, data.piece)
		return
	unequip_requested.emit(data.unit, data.piece)


## Recipes sits beside the hint at Normal text size; with bigger text the
## hint needs the full width, so the button gets its own row below it.
func _place_recipes_button() -> void:
	var footer := %Hint.get_parent()
	var row := footer if TextScale.factor <= 1.0 else footer.get_parent()
	if _recipes_button.get_parent() != row:
		_recipes_button.reparent(row)
	_recipes_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
