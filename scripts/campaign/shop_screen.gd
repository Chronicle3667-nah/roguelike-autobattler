extends Control
## Shop node (and the Special shop event), GDD layout: monster and gear offers
## on the left, the Training and Evolve stations in the middle, the team on
## the right. Drag gear onto a monster to buy and equip it. Drag a monster
## into Training or Evolve to see before vs after with the price, then
## Confirm or Cancel. Evolve costs 2x the summon price; Training 10/15/20 Gold.

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
const MONSTER_OFFERS := 5
const GEAR_OFFERS := 3
## Special shop: chance each gear offer is tier 3 instead of tier 2.
const SPECIAL_TIER_3_CHANCE := 0.33

var _monsters: Array[MonsterData] = []
var _gear: Array[GearData] = []

@onready var _title: Label = %Title
@onready var _gold_label: Label = %GoldLabel
@onready var _monster_grid: GridContainer = %MonsterGrid
@onready var _gear_row: HBoxContainer = %GearRow
@onready var _training: ShopStation = %TrainingStation
@onready var _evolve: ShopStation = %EvolveStation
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
	_training.setup("TRAINING · +%d%% all stats, up to %d times" % [roundi(GameData.balance.training_percent), GameData.balance.training_costs.size()], "Drag a monster here to train it.")
	_training.validate = _training_problem
	_training.describe = _training_info
	_training.confirmed.connect(_on_train)
	_evolve.setup("EVOLVE · %d× the summon price" % GameData.balance.shop_evolve_price_multiplier, "Drag a monster here to evolve it.")
	_evolve.validate = _evolve_problem
	_evolve.describe = _evolve_info
	_evolve.confirmed.connect(_on_evolve)
	_team_board.draggable = true
	_team_board.accept_drop = _can_equip_offer
	_team_board.on_drop = _buy_and_equip
	_leave_button.pressed.connect(_on_leave)
	_refresh()


## Applies the Special shop discount and the Library "Fair price" perk.
func _price(base: int) -> int:
	var balance := GameData.balance
	var discount := balance.special_shop_discount if RunState.special_shop else 0.0
	if MetaProgress.perk_levels[MetaProgress.PERK_FAIR_PRICE] > 0:
		discount += balance.fair_price_discount
	return maxi(1, roundi(base * (1.0 - discount)))


func _refresh() -> void:
	_gold_label.text = "%d Gold" % RunState.gold
	for child in _monster_grid.get_children():
		child.queue_free()
	for i in _monsters.size():
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		_monster_grid.add_child(card)
		if _monsters[i] == null:
			card.clear()
			continue
		var price := _price(_monsters[i].summon_price)
		card.set_monster(_monsters[i], "%d Gold" % price)
		card.disabled = RunState.gold < price
		card.pressed.connect(_buy_monster.bind(i))
	for child in _gear_row.get_children():
		child.queue_free()
	for i in _gear.size():
		_gear_row.add_child(_gear_button(i))
	_team_board.show_roster(RunState.roster)
	_backpack_label.text = "Backpack %d / %d" % [RunState.gear_inventory.size(), GameData.balance.backpack_size]
	_training.refresh()
	_evolve.refresh()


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
	button.text = "%s\n%d Gold" % [piece.display_name, price]
	button.tooltip_text = MonsterInfo.describe_gear(piece)
	button.disabled = RunState.gold < price
	button.pressed.connect(_buy_gear.bind(index))
	# Drag onto a team monster to buy and equip in one go.
	button.set_drag_forwarding(func(_at: Vector2) -> Variant:
		if _gear[index] == null or RunState.gold < price:
			return null
		var preview := Label.new()
		preview.text = piece.display_name
		button.set_drag_preview(preview)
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

func _training_problem(unit: MonsterInstance) -> String:
	return "" if RunState.training_cost(unit) >= 0 else "Fully trained"


func _training_info(unit: MonsterInstance) -> Dictionary:
	var percent := GameData.balance.training_percent
	return {
		"columns": MonsterInfo.compare_bbcode(unit.data, unit.data, (unit.training + 1) * percent, unit.training * percent),
		"price": RunState.training_cost(unit),
	}


func _on_train(unit: MonsterInstance, _price_paid: int) -> void:
	if RunState.train(unit):
		_message.text = "%s trained (%d / %d)." % [unit.data.display_name, unit.training, GameData.balance.training_costs.size()]
		_refresh()


func _evolve_problem(unit: MonsterInstance) -> String:
	return "" if not unit.is_leader and unit.data.next_form != null else "Can't evolve"


func _evolve_info(unit: MonsterInstance) -> Dictionary:
	return {
		"columns": MonsterInfo.compare_bbcode(unit.data, unit.data.next_form),
		"price": _price(unit.data.summon_price * GameData.balance.shop_evolve_price_multiplier),
	}


func _on_evolve(unit: MonsterInstance, price: int) -> void:
	if RunState.spend_gold(price):
		RunState.evolve_single(unit)
		_message.text = "%s evolved!" % unit.data.display_name
		_evolve.clear()
		_refresh()


func _on_leave() -> void:
	RunState.special_shop = false
	RunState.complete_node()
