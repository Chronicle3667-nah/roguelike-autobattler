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
const MONSTER_OFFERS := 5
const GEAR_OFFERS := 3
## Special shop: chance each gear offer is tier 3 instead of tier 2.
const SPECIAL_TIER_3_CHANCE := 0.33

var _monsters: Array[MonsterData] = []
var _gear: Array[GearData] = []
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
		_monsters.append(GameData.roll_gate_monster(rng, bonus, RunState.gate_unlocked_forms))
	# Special shop: tier 2 gear, and it may also offer tier 3 (Element Emblems
	# are left out: their stats come from the components used to craft them).
	var tier_3 := GameData.gear_of_tier(3).filter(func(g: GearData) -> bool: return not g.recipe_any_three_same)
	for i in GEAR_OFFERS:
		var pool := GameData.gear_of_tier(1)
		if RunState.special_shop:
			pool = tier_3 if rng.randf() < SPECIAL_TIER_3_CHANCE else GameData.gear_of_tier(2)
		_gear.append(pool[rng.randi() % pool.size()])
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
	_leave_button.pressed.connect(_on_leave)
	_build_sell()
	_refresh()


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
		_gear_row.add_child(_gear_button(i))
	_team_board.show_roster(RunState.roster)
	_backpack_label.text = "BACKPACK %d / %d" % [RunState.gear_inventory.size(), GameData.balance.backpack_size]
	_fill_backpack_row()
	_training.refresh()
	_evolve.refresh()
	_mutate.refresh()


func _gear_button(index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(128, 70)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_NONE
	var piece := _gear[index]
	if piece == null:
		button.text = "Sold"
		button.disabled = true
		return button
	var price := _price(_gear_price(piece))
	GoldText.apply(button, "%s\n%d{g}" % [piece.display_name, price])
	GearIcon.apply(button, piece, 2)
	button.tooltip_text = MonsterInfo.describe_gear(piece)
	button.disabled = RunState.gold < price
	button.pressed.connect(_buy_gear.bind(index))
	# Drag onto a team monster to buy and equip in one go.
	button.set_drag_forwarding(func(_at: Vector2) -> Variant:
		if _gear[index] == null or RunState.gold < price:
			return null
		button.set_drag_preview(GearIcon.drag_preview(piece))
		return {"type": "shop_gear", "index": index}, Callable(), Callable())
	return button


func _buy_monster(index: int) -> void:
	var price := _price(_monsters[index].summon_price)
	if RunState.roster.free_bench_index() == -1:
		_message.text = "Bench is full."
		return
	if RunState.spend_gold(price):
		RunState.add_monster(_monsters[index])
		_monsters[index] = null
		_refresh()


func _buy_gear(index: int) -> void:
	if not GearIntake.has_room():
		_message.text = "The backpack is full: drag the piece onto a monster to equip it instead."
		return
	if RunState.spend_gold(_price(_gear_price(_gear[index]))):
		RunState.gear_inventory.append(_gear[index])
		_gear[index] = null
		_refresh()


func _can_equip_offer(data: Variant, unit: MonsterInstance) -> bool:
	return data is Dictionary and data.get("type") == "shop_gear" and _gear[data.index] != null \
		and unit.gear.size() < GameData.balance.gear_slots


func _buy_and_equip(data: Variant, unit: MonsterInstance) -> void:
	var piece := _gear[data.index]
	if RunState.spend_gold(_price(_gear_price(piece))):
		unit.gear.append(piece)
		RunState.roster.changed.emit()
		_gear[data.index] = null
		_message.text = "%s equipped on %s." % [piece.display_name, unit.data.display_name]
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
	_tabs.set_tab_tooltip(1, "Costs %d× the monster's summon price." % balance.shop_evolve_price_multiplier)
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
	return {
		"columns": MonsterInfo.compare_bbcode(unit.data, unit.data.next_form),
		"monsters": [unit.data, unit.data.next_form],
		"price": _price(unit.data.summon_price * GameData.balance.shop_evolve_price_multiplier),
	}


func _on_evolve(units: Array[MonsterInstance], price: int) -> void:
	var unit := units[0]
	if RunState.spend_gold(price):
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
	var prices := GameData.balance.mutation_prices
	var info := {
		"columns": PackedStringArray([Mutation.passive_bbcode(first), Mutation.passive_bbcode(second)]),
		"price": prices[mini(_mutations, prices.size() - 1)],
		"columns_title": "Inherits one passive (50 / 50)",
		"summary": Mutation.pool_text(first, second),
	}
	if _mutations >= prices.size():
		info.blocked = "Max %d mutations per shop" % prices.size()
	elif Mutation.candidates(first, second).is_empty():
		info.blocked = "No monster has these traits"
	return info


func _on_mutate(units: Array[MonsterInstance], price: int) -> void:
	if _mutations >= GameData.balance.mutation_prices.size() or not RunState.spend_gold(price):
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
	_backpack_label.add_sibling(_backpack_row)


func _fill_backpack_row() -> void:
	for child in _backpack_row.get_children():
		child.queue_free()
	for i in RunState.gear_inventory.size():
		var piece := RunState.gear_inventory[i]
		var slot := Button.new()
		if _sell_zone.has_gear(i):
			# In the Sell basket: shown dimmed, can't be dragged again.
			slot.modulate = Color(1, 1, 1, 0.3)
		slot.theme_type_variation = &"SlotButton"
		slot.custom_minimum_size = GearPanel.SLOT_SIZE
		slot.focus_mode = Control.FOCUS_NONE
		GearIcon.apply(slot, piece, 2)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.tooltip_text = MonsterInfo.describe_gear(piece)
		slot.set_drag_forwarding(func(_at: Vector2) -> Variant:
			slot.set_drag_preview(GearIcon.drag_preview(piece))
			return {"type": "backpack_gear", "index": i}, Callable(), Callable())
		_backpack_row.add_child(slot)
	for item in RunState.items:
		var slot := Button.new()
		slot.theme_type_variation = &"SlotButton"
		slot.custom_minimum_size = GearPanel.SLOT_SIZE
		slot.focus_mode = Control.FOCUS_NONE
		slot.text = item.display_name.get_slice(" ", item.display_name.get_slice_count(" ") - 1)
		slot.clip_text = true
		slot.add_theme_font_size_override(&"font_size", 10)
		slot.add_theme_color_override(&"font_color", MutationMark.COLOR)
		slot.tooltip_text = "%s: %s" % [item.display_name, item.description]
		slot.set_drag_forwarding(func(_at: Vector2) -> Variant:
			return {"type": "backpack_item", "item": item}, Callable(), Callable())
		_backpack_row.add_child(slot)


## Sells everything in the basket: monsters at their full form price (their
## gear back to the backpack), gear at half its shop price.
func _sell_all() -> void:
	var gold := _sell_zone.total_gold()
	var count := _sell_zone.units.size() + _sell_zone.gear_indices.size()
	# Gear first, highest index first, so the other indices stay valid.
	var indices := _sell_zone.gear_indices.duplicate()
	indices.sort()
	indices.reverse()
	for index in indices:
		RunState.sell_gear(index)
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
