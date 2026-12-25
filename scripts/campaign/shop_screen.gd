extends Control
## Shop node (and the Special shop event), GDD layout: monster and gear offers
## on the left, the Training, Evolve and Mutate stations in the middle, the
## team on the right. Drag gear onto a monster to buy and equip it. Drag a monster
## into Training or Evolve to see before vs after with the price, then
## Confirm or Cancel. Evolve costs 2x the summon price; Training 10/15/20 Gold.
## Mutate takes 2 monsters: 8 Gold for the first mutation here, 12 for the
## second, max 2 per shop.
## Under the gear offers, a Sell basket: drag in every monster and backpack
## gear piece you don't need, then one prompt sells them all (or Cancel).

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
## 8 offers fill the counter in two rows of 4 (Chronicle 2026-12-24; was 5).
const MONSTER_OFFERS := 8
const GEAR_OFFERS := 3
## Sometimes (balance.shop_item_chance) one gear offer slot holds a
## mutation item instead: Twist Serum or Graft Stone, 50/50.
## Act 3 Special shop: chance each gear offer is tier 3 instead of tier 2.
const SPECIAL_TIER_3_CHANCE := 0.33

var _monsters: Array[MonsterData] = []
var _gear: Array[GearData] = []
## The mutation item offered in gear slot `_item_slot` (-1: none this visit).
var _item_offer: ItemData
var _item_slot := -1
## GDD: every shop has 1 healing slot (null once bought).
var _heal_offer: ItemData
## Mutations made in this shop visit.
var _mutations := 0
var _sell_zone: SellZone
## Backpack row in the team panel (gear can be dragged from it to Sell).
var _backpack_row: HFlowContainer

@onready var _title: Label = %Title
@onready var _gold_label: Label = %GoldLabel
@onready var _monster_grid: GridContainer = %MonsterGrid
@onready var _gear_row: HBoxContainer = %GearRow
@onready var _training: ShopStation = %TrainingStation
@onready var _evolve: ShopStation = %EvolveStation
@onready var _mutate: ShopStation = %MutateStation
@onready var _tabs: TabBar = %StationTabs
@onready var _choice_dialog: ChoiceDialog = %ChoiceDialog
@onready var _team_board: TeamBoard = %TeamBoard
@onready var _backpack_label: Label = %BackpackLabel
@onready var _leave_button: Button = %LeaveButton
@onready var _message: Label = %Message


func _ready() -> void:
	if not RunState.active:
		RunState.start_run(GameData.leaders[0])
		RunState.current_node = RunState.act_map.rows[0][0]
	_title.text = "Special Shop (discounted)" if RunState.special_shop else "Shop"
	var rng := RunState.rng
	for i in MONSTER_OFFERS:
		# Shop offers follow the Gate rule: evolved forms only once unlocked this run.
		var bonus := RunState.rarity_bonus(minf(RunState.depth() * 0.015, 0.25) + (0.1 if RunState.special_shop else 0.0))
		_monsters.append(GameData.roll_gate_monster(rng, bonus, RunState.act))
	for i in GEAR_OFFERS:
		var pool := _gear_pool(rng)
		_gear.append(pool[rng.randi() % pool.size()])
	if rng.randf() < GameData.balance.shop_item_chance:
		_item_slot = rng.randi() % GEAR_OFFERS
		_item_offer = RunState.random_mutation_item()
		_gear[_item_slot] = null
	_heal_offer = RunState.random_healing_item()
	_training.validate = _training_problem
	_training.describe = _training_info
	_training.confirmed.connect(_on_train)
	_evolve.validate = _evolve_problem
	_evolve.describe = _evolve_info
	_evolve.confirmed.connect(_on_evolve)
	_training.confirm_text = "Train"
	_evolve.confirm_text = "Evolve"
	_mutate.confirm_text = "Mutate"
	_mutate.box_titles = PackedStringArray(["SACRIFICE 1", "SACRIFICE 2"])
	_setup_tabs()
	_team_board.dimmed = func(unit: MonsterInstance) -> bool: return _training.has_unit(unit) or _evolve.has_unit(unit) or _mutate.has_unit(unit) or (_sell_zone != null and _sell_zone.has_unit(unit))
	for station: ShopStation in [_training, _evolve, _mutate]:
		station.units_changed.connect(func() -> void: _team_board.show_roster(RunState.roster))
	_mutate.validate = _mutate_problem
	_mutate.describe = _mutate_info
	_mutate.confirmed.connect(_on_mutate)
	_team_board.draggable = true
	_team_board.accept_drop = _can_equip_offer
	_team_board.on_drop = _buy_and_equip
	_team_board.unit_pressed.connect(_ask_unequip)
	_leave_button.pressed.connect(_on_leave)
	_build_sell()
	_style_stall()
	_refresh()


## Merchant's stall look (Chronicle 2026-12-24, tools/make_shop_ui.py): a
## striped awning with the name and Gold on a hanging wooden sign, the goods
## on a wooden counter, the team on a paper page with the board kit, and a
## wooden Leave button.
func _style_stall() -> void:
	var cream := Color("#fae8b4")
	var shade := Color(0, 0, 0, 0.6)
	var header: HBoxContainer = $Layout/Header
	var awning := PanelContainer.new()
	var cloth := StyleBoxTexture.new()
	cloth.texture = load("res://Sprites/UI/shop/awning.png")
	cloth.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	awning.add_theme_stylebox_override(&"panel", cloth)
	awning.custom_minimum_size.y = 44.0
	awning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Across the whole screen top, behind the layout.
	add_child(awning)
	move_child(awning, 1)
	awning.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	awning.offset_bottom = 44.0
	# Name and Gold on a hanging sign under it.
	var sign := PanelContainer.new()
	var wood := StyleBoxTexture.new()
	wood.texture = load("res://Sprites/UI/village/sign.png")
	wood.texture_margin_left = 12.0
	wood.texture_margin_right = 12.0
	wood.texture_margin_top = 18.0
	wood.texture_margin_bottom = 8.0
	wood.content_margin_left = 22.0
	wood.content_margin_right = 22.0
	wood.content_margin_top = 16.0
	wood.content_margin_bottom = 6.0
	sign.add_theme_stylebox_override(&"panel", wood)
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header.add_child(sign)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	sign.add_child(row)
	_title.reparent(row, false)
	_gold_label.reparent(row, false)
	_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_title.add_theme_color_override(&"font_color", cream)
	_title.add_theme_color_override(&"font_outline_color", shade)
	_title.add_theme_constant_override(&"outline_size", 4)
	_gold_label.add_theme_color_override(&"font_outline_color", shade)
	_gold_label.add_theme_constant_override(&"outline_size", 4)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	($Layout as VBoxContainer).offset_top = 34.0
	# Goods on a wooden counter.
	var counter := StyleBoxTexture.new()
	counter.texture = load("res://Sprites/UI/shop/counter.png")
	counter.set_texture_margin_all(16.0)
	counter.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	counter.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	counter.set_content_margin_all(16.0)
	counter.content_margin_top = 18.0
	($Layout/Body/Offers as PanelContainer).add_theme_stylebox_override(&"panel", counter)
	for label: Label in [$Layout/Body/Offers/Scroll/VBox/MonstersTitle, $Layout/Body/Offers/Scroll/VBox/GearTitle, $Layout/Body/Offers/Scroll/VBox/GearHint]:
		label.add_theme_color_override(&"font_color", cream if label.name != "GearHint" else Color("#e6d3a8"))
		label.add_theme_color_override(&"font_outline_color", shade)
		label.add_theme_constant_override(&"outline_size", 4)
	# The team on a paper page with the battle board kit.
	var team: PanelContainer = $Layout/Body/Team
	JournalTheme.paper(team)
	team.get_theme_stylebox(&"panel").set_content_margin_all(20.0)
	_team_board.kit = true
	_backpack_row.get_parent().theme = preload("res://resources/ui/game_theme.tres")
	# Wooden Leave button.
	for state in ["normal", "hover", "pressed", "disabled"]:
		var plank := StyleBoxTexture.new()
		plank.texture = load("res://Sprites/UI/shop/plank_%s.png" % state)
		plank.set_texture_margin_all(12.0)
		plank.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		plank.content_margin_left = 18.0
		plank.content_margin_right = 18.0
		plank.content_margin_top = 6.0 + (2.0 if state == "pressed" else 0.0)
		plank.content_margin_bottom = 10.0 - (2.0 if state == "pressed" else 0.0)
		_leave_button.add_theme_stylebox_override(state, plank)
	_leave_button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		_leave_button.add_theme_color_override(key, cream)
	_leave_button.add_theme_color_override(&"font_outline_color", shade)
	_leave_button.add_theme_constant_override(&"outline_size", 4)


## GDD round 5 shop gear by act: act 1 sells components only; from act 2
## shops also sell tier 2 (half the offers) and the Special shop sells tier
## 2; tier 3 only in act 3 Special shops. Element Emblems are left out:
## their stats come from the components used to craft them.
func _gear_pool(rng: RandomNumberGenerator) -> Array[GearData]:
	var act := RunState.act
	if act == 0:
		return GameData.gear_of_tier(1)
	if not RunState.special_shop:
		return GameData.gear_of_tier(1 if rng.randf() < 0.5 else 2)
	if act >= 2 and rng.randf() < SPECIAL_TIER_3_CHANCE:
		var tier_3: Array[GearData] = []
		tier_3.assign(GameData.gear_of_tier(3).filter(func(g: GearData) -> bool: return not g.recipe_any_three_same))
		return tier_3
	return GameData.gear_of_tier(2)


## Applies the Special shop discount and the Library "Fair price" perk.
func _price(base: int) -> int:
	var balance := GameData.balance
	var discount := balance.special_shop_discount if RunState.special_shop else 0.0
	if MetaProgress.perk_levels[MetaProgress.PERK_FAIR_PRICE] > 0:
		discount += balance.fair_price_discount
	return maxi(1, roundi(base * (1.0 - discount)))


func _refresh() -> void:
	GoldText.apply(_gold_label, "%d{g}" % RunState.gold)
	for child in _monster_grid.get_children():
		child.queue_free()
	for i in _monsters.size():
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		_monster_grid.add_child(card)
		if _monsters[i] == null:
			card.clear()
			continue
		var price := _price(_monsters[i].summon_price)
		card.set_monster(_monsters[i], "%d{g}" % price)
		card.disabled = RunState.gold < price
		card.pressed.connect(_buy_monster.bind(i))
	for child in _gear_row.get_children():
		child.queue_free()
	for i in _gear.size():
		_gear_row.add_child(_item_button() if i == _item_slot else _gear_button(i))
	_gear_row.add_child(_heal_button())
	_team_board.show_roster(RunState.roster)
	_backpack_label.text = "BACKPACK %d / %d · BAG %d / %d" % [RunState.gear_inventory.size(), GameData.balance.backpack_size, RunState.bag.size(), GameData.balance.item_bag_size]
	_fill_backpack_row()
	_training.refresh()
	_evolve.refresh()
	_mutate.refresh()


func _gear_button(index: int) -> Button:
	# Paper cards like the monsters (Chronicle 2026-12-24).
	var card := _offer_card()
	var piece := _gear[index]
	if piece == null:
		card.clear()
		card.disabled = true
		return card
	var price := _price(_gear_price(piece))
	card.set_gear(piece, "%d{g}" % price)
	card.disabled = RunState.gold < price
	card.pressed.connect(_buy_gear.bind(index))
	# Drag onto a team monster to buy and equip in one go.
	card.set_drag_forwarding(func(_at: Vector2) -> Variant:
		if _gear[index] == null or RunState.gold < price:
			return null
		card.set_drag_preview(GearIcon.drag_preview(piece))
		return {"type": "shop_gear", "index": index}, Callable(), Callable())
	return card


func _offer_card() -> MonsterCard:
	var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
	card.custom_minimum_size = Vector2(118, 150)
	card.focus_mode = Control.FOCUS_NONE
	return card


## The mutation item offer: bought into the backpack (items don't count
## towards its 8 gear slots).
## Shop gear/item button content: sprite, the name on its own (wrapping)
## line, and the price on a separate bottom row, so they never overlap.
## Returns the name label.
func _card_content(button: Button, sprite: Texture2D, title: String, price: int) -> Label:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 6
	box.offset_right = -6
	box.offset_top = 4
	box.offset_bottom = -4
	box.add_theme_constant_override(&"separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	if sprite:
		var icon := TextureRect.new()
		icon.texture = sprite
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
	var name_label := Label.new()
	name_label.text = title
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	var price_label := Label.new()
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(price_label)
	GoldText.apply(price_label, "%d{g}" % price)
	# Grow the button to fit (bigger text sizes, long names).
	box.minimum_size_changed.connect(func() -> void:
		if is_instance_valid(button):
			button.custom_minimum_size.y = maxf(70.0, box.get_combined_minimum_size().y + 8.0))
	return name_label


func _item_button() -> Button:
	var button := _offer_card()
	if _item_offer == null:
		button.clear()
		button.disabled = true
		return button
	var item := _item_offer
	var price := _price(GameData.balance.shop_item_price)
	button.set_item(item, "%d{g}" % price)
	button.disabled = RunState.gold < price
	button.pressed.connect(func() -> void:
		if RunState.spend_gold(price):
			RunState.add_item(item, "shop")
			_item_offer = null
			_refresh())
	return button


## The healing slot: bought into the item bag. When the bag is full the
## full-bag prompt asks first, and Gold is only spent if the item is taken.
func _heal_button() -> Button:
	var button := _offer_card()
	if _heal_offer == null:
		button.clear()
		button.disabled = true
		return button
	var item := _heal_offer
	var price := _price(item.price)
	button.set_item(item, "%d{g}" % price)
	button.disabled = RunState.gold < price
	button.pressed.connect(func() -> void:
		if RunState.gold < price:
			return
		if await ItemBagIntake.receive(item, self, "shop"):
			RunState.spend_gold(price)
			_heal_offer = null
		_refresh())
	return button


func _buy_monster(index: int) -> void:
	var price := _price(_monsters[index].summon_price)
	if RunState.roster.free_bench_index() == -1:
		_message.text = "Bench is full."
		return
	if RunState.spend_gold(price):
		RunState.add_monster(_monsters[index], "shop")
		_monsters[index] = null
		_refresh()


func _buy_gear(index: int) -> void:
	if not GearIntake.has_room():
		_message.text = "The backpack is full: drag the piece onto a monster to equip it instead."
		return
	if RunState.spend_gold(_price(_gear_price(_gear[index]))):
		RunState.gear_inventory.append(_gear[index])
		RunLog.acquired("gear", _gear[index].display_name, "shop")
		_gear[index] = null
		_refresh()


func _can_equip_offer(data: Variant, unit: MonsterInstance) -> bool:
	if not data is Dictionary:
		return false
	if data.get("type") == "backpack_gear":
		var piece := _gear_at(null, data.index)
		return piece != null and (unit.gear.size() < GameData.balance.gear_slots or _combine_slot(piece, unit) >= 0)
	return data.get("type") == "shop_gear" and _gear[data.index] != null \
		and unit.gear.size() < GameData.balance.gear_slots


func _buy_and_equip(data: Variant, unit: MonsterInstance) -> void:
	if data.get("type") == "backpack_gear":
		await _equip_from_backpack(data.index, unit)
		return
	var piece := _gear[data.index]
	if RunState.spend_gold(_price(_gear_price(piece))):
		unit.gear.append(piece)
		RunState.roster.changed.emit()
		RunLog.acquired("gear", piece.display_name, "shop")
		_gear[data.index] = null
		_message.text = "%s equipped on %s." % [piece.display_name, unit.data.display_name]
		_refresh()


# --- Backpack gear in the shop: equip, combine, unequip (as in battle prep) ---

func _gear_at(unit: MonsterInstance, index: int) -> GearData:
	var list: Array[GearData] = unit.gear if unit else RunState.gear_inventory
	return list[index] if index >= 0 and index < list.size() else null


## Index of a piece `unit` holds that `piece` combines with, or -1.
func _combine_slot(piece: GearData, unit: MonsterInstance) -> int:
	for i in unit.gear.size():
		if RunState.combine_result(piece, unit.gear[i]):
			return i
	return -1


## Backpack piece dropped on a team monster: combines with a piece it holds
## (TFT style) or is equipped.
func _equip_from_backpack(index: int, unit: MonsterInstance) -> void:
	var piece := _gear_at(null, index)
	if piece == null:
		return
	var slot := _combine_slot(piece, unit)
	if slot >= 0:
		await _combine(null, index, unit, slot)
		return
	if RunState.equip_gear(piece, unit):
		_message.text = "%s equipped on %s." % [piece.display_name, unit.data.display_name]
	_refresh()


## Combines two pieces (null unit = the backpack); asks for the emblem's
## class / element when needed.
func _combine(source_unit: MonsterInstance, source_index: int, target_unit: MonsterInstance, target_index: int) -> bool:
	var source := _gear_at(source_unit, source_index)
	var target := _gear_at(target_unit, target_index)
	if source == null or target == null or (source_unit == target_unit and source_index == target_index):
		return false
	var result := RunState.combine_result(source, target)
	if result == null:
		_message.text = "No recipe for %s + %s." % [source.display_name, target.display_name]
		return false
	var choice := -1
	if result.has_effect(GearData.Effect.SECOND_CLASS) or result.recipe_any_three_same:
		var keys: Array = GameEnums.MonsterClass.keys() if result.has_effect(GearData.Effect.SECOND_CLASS) else GameEnums.Element.keys()
		var names := PackedStringArray()
		for key in keys:
			names.append(String(key).capitalize())
		choice = await _choice_dialog.ask("Class Emblem" if result.has_effect(GearData.Effect.SECOND_CLASS) else "Element Emblem", "Choose what this emblem grants.", names)
	var made := RunState.combine_pieces(source_unit, source_index, target_unit, target_index, choice)
	if made:
		_message.text = "Crafted %s." % made.display_name
	_refresh()
	return made != null


## Clicking a team monster that holds gear: pick a piece to put back in the
## backpack.
## Clicking a team monster: Evolve when 3 copies are on the team (free, as
## in battle prep), and Unequip gear.
func _ask_unequip(unit: MonsterInstance) -> void:
	if unit == null:
		return
	if RunState.roster.can_evolve(unit):
		var next := unit.data.next_form
		var options := PackedStringArray(["Evolve"])
		if not unit.gear.is_empty():
			options.append("Unequip gear")
		options.append("Cancel")
		var answer := await _choice_dialog.ask("Evolve %s?" % unit.data.display_name, "Combines 3 copies into 1 %s." % next.display_name, options, MonsterInfo.compare_bbcode(unit.data, next), 0, [unit.data, next])
		if answer == 0:
			var name := unit.data.display_name
			_evolve.clear()
			RunState.evolve(unit)
			_message.text = "%s evolved (3 copies combined)!" % name
			_refresh()
			return
		if options[answer] != "Unequip gear":
			return
	if unit.gear.is_empty():
		return
	var answer := await _choice_dialog.ask_cards("Unequip gear", "Pick a piece to take off %s. It goes back to your backpack." % unit.data.display_name, unit.gear, PackedStringArray(["Cancel"]), true)
	if answer < 0 or answer >= unit.gear.size():
		return
	if not GearIntake.has_room():
		_message.text = "The backpack is full."
		return
	RunState.unequip_gear(unit.gear[answer], unit)
	_refresh()


## GDD: shop gear prices by tier.
func _gear_price(piece: GearData) -> int:
	return GameData.balance.shop_gear_prices[piece.tier - 1]


# --- Stations ---

## One middle panel: Training · Evolve · Mutate tabs (rules on hover; the
## price is on the action button). Dropping a monster on a tab switches to
## it and fills it.
func _setup_tabs() -> void:
	var balance := GameData.balance
	_tabs.set_tab_tooltip(0, "+%d%% all stats for the run, up to %d times." % [roundi(balance.training_percent), balance.training_costs.size()])
	_tabs.set_tab_tooltip(1, "Common Form 1 → 2: %d Gold · Form 2 → 3: %d · Rare: %d. 3 copies on your team combine for free." % [balance.shop_evolve_common_prices[0], balance.shop_evolve_common_prices[1], balance.shop_evolve_rare_price])
	_tabs.set_tab_tooltip(2, "Two monsters (not the leader) become one new mutated monster. Their gear goes back to the backpack; their mutations (if any) are lost.")
	_tabs.tab_changed.connect(_show_station)
	_tabs.set_drag_forwarding(Callable(),
		func(at: Vector2, data: Variant) -> bool:
			var index := _tabs.get_tab_idx_at_point(at)
			return index >= 0 and data is Dictionary and data.get("type") == "unit",
		func(at: Vector2, data: Variant) -> void:
			var index := _tabs.get_tab_idx_at_point(at)
			_tabs.current_tab = index
			_stations()[index].add_unit(data.unit))
	_show_station(0)


func _stations() -> Array[ShopStation]:
	return [_training, _evolve, _mutate]


func _show_station(index: int) -> void:
	for i in 3:
		_stations()[i].visible = i == index


func _training_problem(unit: MonsterInstance) -> String:
	return "" if RunState.training_cost(unit) >= 0 else "already fully trained (%d / %d)" % [unit.training, GameData.balance.training_costs.size()]


func _training_info(units: Array[MonsterInstance]) -> Dictionary:
	var unit := units[0]
	var percent := GameData.balance.training_percent
	return {
		"columns": MonsterInfo.compare_bbcode(unit.data, unit.data, (unit.training + 1) * percent, unit.training * percent),
		"monsters": [unit.data, unit.data],
		"price": RunState.training_cost(unit),
	}


func _on_train(units: Array[MonsterInstance], _price_paid: int) -> void:
	var unit := units[0]
	if RunState.train(unit):
		_message.text = "%s trained (%d / %d)." % [unit.data.display_name, unit.training, GameData.balance.training_costs.size()]
		_refresh()


func _evolve_problem(unit: MonsterInstance) -> String:
	return "the leader evolves through its own goals" if unit.is_leader else ("" if unit.data.next_form != null else "already in its final form")


func _evolve_info(units: Array[MonsterInstance]) -> Dictionary:
	var unit := units[0]
	# 3 copies on the team: the usual free evolution (combines the copies).
	var copies := RunState.roster.can_evolve(unit)
	return {
		"columns": MonsterInfo.compare_bbcode(unit.data, unit.data.next_form),
		"monsters": [unit.data, unit.data.next_form],
		"price": 0 if copies else _price(GameData.balance.shop_evolve_price(unit.data)),
		"summary": "3 copies on your team: combines them for free." if copies else "",
	}


func _on_evolve(units: Array[MonsterInstance], price: int) -> void:
	var unit := units[0]
	if RunState.roster.can_evolve(unit):
		var name := unit.data.display_name
		_evolve.clear()
		RunState.evolve(unit)
		_message.text = "%s evolved (3 copies combined)!" % name
		_refresh()
	elif RunState.spend_gold(price):
		RunState.evolve_single(unit)
		_message.text = "%s evolved!" % unit.data.display_name
		_evolve.clear()
		_refresh()


func _mutate_problem(unit: MonsterInstance) -> String:
	return "" if not unit.is_leader else "the leader can't be sacrificed"


## Trait pool, the 50 / 50 inherited passive preview and the price.
func _mutate_info(units: Array[MonsterInstance]) -> Dictionary:
	var first := units[0].data
	var second := units[1].data
	var balance := GameData.balance
	var info := {
		"columns": PackedStringArray([Mutation.passive_bbcode(first), Mutation.passive_bbcode(second)]),
		# GDD round 7: the two sacrificed monsters' prices added.
		"price": balance.mutation_price(first) + balance.mutation_price(second),
		"columns_title": "Inherits one passive (50 / 50)",
		"summary": Mutation.pool_text(first, second),
	}
	if _mutations >= balance.mutations_per_shop:
		info.blocked = "Max %d mutations per shop" % balance.mutations_per_shop
	elif Mutation.candidates(first, second).is_empty():
		info.blocked = "No monster has these traits"
	return info


func _on_mutate(units: Array[MonsterInstance], price: int) -> void:
	if _mutations >= GameData.balance.mutations_per_shop or not RunState.spend_gold(price):
		return
	_mutations += 1
	_mutate.clear()
	var result := await MutationFlow.run(units[0], units[1], GameData.balance.mutation_offers, MutationFlow.perk_rerolls(), self, _choice_dialog)
	_message.text = "%s joins, carrying %s's passive." % [result.data.display_name, result.mutation.display_name]
	_refresh()


# --- Selling ---

func _build_sell() -> void:
	# The basket fills the offers panel under the gear.
	_sell_zone = SellZone.new()
	_sell_zone.price_of_unit = func(unit: MonsterInstance) -> int: return unit.data.summon_price
	_sell_zone.price_of_gear = func(index: int) -> int: return RunState.gear_sell_price(RunState.gear_inventory[index])
	_gear_row.get_parent().add_child(_sell_zone)
	_sell_zone.sell_pressed.connect(_sell_all)
	_sell_zone.contents_changed.connect(func() -> void:
		_team_board.show_roster(RunState.roster)
		_fill_backpack_row())
	_sell_zone.refused.connect(func(reason: String) -> void: _message.text = reason)
	# Backpack row under the team.
	_backpack_label.theme_type_variation = &"HeaderLabel"
	_backpack_row = HFlowContainer.new()
	_backpack_row.add_theme_constant_override(&"h_separation", 4)
	_backpack_row.add_theme_constant_override(&"v_separation", 4)
	# Worn leather backpack (Chronicle 2026-12-23).
	var leather := PanelContainer.new()
	leather.theme_type_variation = &"LeatherPanel"
	leather.add_child(_backpack_row)
	_backpack_label.add_sibling(leather)


func _fill_backpack_row() -> void:
	for child in _backpack_row.get_children():
		child.queue_free()
	for i in RunState.gear_inventory.size():
		var piece := RunState.gear_inventory[i]
		var slot := Button.new()
		if _sell_zone.has_gear(i):
			# In the Sell basket: shown dimmed, can't be dragged again.
			slot.modulate = Color(1, 1, 1, 0.3)
		slot.theme_type_variation = &"LeatherSlotButton"
		slot.custom_minimum_size = GearPanel.SLOT_SIZE
		slot.focus_mode = Control.FOCUS_NONE
		slot.icon = PillMaker.item_badge(&"gear", piece.icon, 2)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		RichTip.set_tip(slot, MonsterInfo.describe_gear_bb(piece))
		slot.set_drag_forwarding(func(_at: Vector2) -> Variant:
			slot.set_drag_preview(GearIcon.drag_preview(piece))
			return {"type": "backpack_gear", "index": i},
			# Another backpack piece dropped here combines with this one.
			func(_at: Vector2, data: Variant) -> bool:
				return data is Dictionary and data.get("type") == "backpack_gear" and data.index != i \
					and RunState.combine_result(_gear_at(null, data.index), piece) != null,
			func(_at: Vector2, data: Variant) -> void:
				_combine(null, data.index, null, i))
		_backpack_row.add_child(slot)
	for item_index in RunState.items.size():
		var item := RunState.items[item_index]
		var slot := Button.new()
		if _sell_zone.has_item(item_index):
			slot.modulate = Color(1, 1, 1, 0.3)
		slot.theme_type_variation = &"LeatherSlotButton"
		slot.custom_minimum_size = GearPanel.SLOT_SIZE
		slot.focus_mode = Control.FOCUS_NONE
		slot.icon = PillMaker.item_data_badge(item)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.clip_text = true
		slot.add_theme_font_size_override(&"font_size", 10)
		slot.add_theme_color_override(&"font_color", MutationMark.COLOR)
		RichTip.set_tip(slot, "[b]%s[/b]\n%s" % [item.display_name, Readable.format(item.description)])
		slot.set_drag_forwarding(func(_at: Vector2) -> Variant:
			return {"type": "backpack_item", "item": item, "index": item_index}, Callable(), Callable())
		_backpack_row.add_child(slot)
	# The item bag (healing items, green) after the backpack.
	for bag_index in RunState.bag.size():
		var item := RunState.bag[bag_index]
		var slot := Button.new()
		if _sell_zone.has_bag_item(bag_index):
			slot.modulate = Color(1, 1, 1, 0.3)
		slot.theme_type_variation = &"LeatherHealSlotButton"
		slot.custom_minimum_size = GearPanel.BAG_SLOT_SIZE
		slot.focus_mode = Control.FOCUS_NONE
		slot.icon = PillMaker.item_data_badge(item)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.clip_text = true
		slot.add_theme_font_size_override(&"font_size", 10)
		slot.add_theme_color_override(&"font_color", ItemBagFullDialog.COLOR)
		RichTip.set_tip(slot, "[b]%s[/b]\n%s\nSells for %d Gold." % [item.display_name, Readable.format(item.description), RunState.bag_sell_price(item)])
		slot.set_drag_forwarding(func(_at: Vector2) -> Variant:
			return {"type": "bag_item", "index": bag_index}, Callable(), Callable())
		_backpack_row.add_child(slot)


## Sells everything in the basket: monsters at their full form price (their
## gear back to the backpack), gear at half its shop price, mutation items at
## balance.item_sell_price.
func _sell_all() -> void:
	var gold := _sell_zone.total_gold()
	var count := _sell_zone.units.size() + _sell_zone.gear_indices.size() + _sell_zone.item_indices.size() + _sell_zone.bag_indices.size()
	# Gear first, highest index first, so the other indices stay valid.
	var indices := _sell_zone.gear_indices.duplicate()
	indices.sort()
	indices.reverse()
	for index in indices:
		RunState.sell_gear(index)
	var item_indices := _sell_zone.item_indices.duplicate()
	item_indices.sort()
	item_indices.reverse()
	for index in item_indices:
		RunState.sell_item(index)
	var bag_indices := _sell_zone.bag_indices.duplicate()
	bag_indices.sort()
	bag_indices.reverse()
	for index in bag_indices:
		RunState.sell_bag_item(index)
	for unit in _sell_zone.units:
		for station: ShopStation in [_training, _evolve, _mutate]:
			if station.has_unit(unit):
				station.clear()
		RunState.sell(unit)
	_sell_zone.clear()
	GoldText.apply(_message, "Sold %d for %d{g}." % [count, gold])
	_refresh()


func _on_leave() -> void:
	RunState.special_shop = false
	RunState.complete_node()
