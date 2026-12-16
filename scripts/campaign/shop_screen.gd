extends Control
## Shop node (and the Special shop event): buy monsters and gear with Gold,
## or evolve a monster for twice the copy's price (GDD Balance page).

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
const MONSTER_OFFERS := 5
const GEAR_OFFERS := 3
## Special shop: chance each gear offer is tier 3 instead of tier 2.
const SPECIAL_TIER_3_CHANCE := 0.33

var _monsters: Array[MonsterData] = []
var _gear: Array[GearData] = []

@onready var _title: Label = %Title
@onready var _gold_label: Label = %GoldLabel
@onready var _monster_row: HBoxContainer = %MonsterRow
@onready var _gear_row: HBoxContainer = %GearRow
@onready var _evolve_list: VBoxContainer = %EvolveList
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
	_gold_label.text = "Gold: %d" % RunState.gold
	for child in _monster_row.get_children():
		child.queue_free()
	for i in _monsters.size():
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		_monster_row.add_child(card)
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
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 60)
		if _gear[i] == null:
			button.text = "Sold"
			button.disabled = true
		else:
			var price := _price(_gear_price(_gear[i]))
			button.text = "%s\n%d Gold" % [_gear[i].display_name, price]
			button.tooltip_text = MonsterInfo.describe_gear(_gear[i])
			button.disabled = RunState.gold < price
			button.pressed.connect(_buy_gear.bind(i))
		_gear_row.add_child(button)
	for child in _evolve_list.get_children():
		child.queue_free()
	for unit in RunState.roster.units:
		if unit.is_leader or unit.data.next_form == null:
			continue
		var cost := _price(unit.data.summon_price * GameData.balance.shop_evolve_price_multiplier)
		var button := Button.new()
		button.text = "Evolve %s -> %s  (%d Gold)" % [unit.data.display_name, unit.data.next_form.display_name, cost]
		button.tooltip_text = "Current:\n%s\n\nEvolved:\n%s" % [MonsterInfo.describe(unit.data), MonsterInfo.describe(unit.data.next_form)]
		button.disabled = RunState.gold < cost
		button.pressed.connect(_evolve.bind(unit, cost))
		_evolve_list.add_child(button)
	# GDD Training: +5% all stats for the run, up to 3 times per monster.
	for unit in RunState.roster.units:
		var cost := RunState.training_cost(unit)
		if cost < 0:
			continue
		var button := Button.new()
		button.text = "Train %s +%d%% all stats (%d / %d, %d Gold)" % [unit.data.display_name, roundi(GameData.balance.training_percent), unit.training, GameData.balance.training_costs.size(), cost]
		button.tooltip_text = MonsterInfo.describe(unit.data, unit)
		button.disabled = RunState.gold < cost
		button.pressed.connect(func() -> void:
			if RunState.train(unit):
				_message.text = "%s trained!" % unit.data.display_name
				_refresh())
		_evolve_list.add_child(button)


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
	if RunState.spend_gold(_price(_gear_price(_gear[index]))):
		RunState.gear_inventory.append(_gear[index])
		_gear[index] = null
		_refresh()


## GDD: shop gear prices by tier.
func _gear_price(piece: GearData) -> int:
	return GameData.balance.shop_gear_prices[piece.tier - 1]


func _evolve(unit: MonsterInstance, cost: int) -> void:
	if RunState.spend_gold(cost):
		RunState.evolve_single(unit)
		_message.text = "%s evolved!" % unit.data.display_name
		_refresh()


func _on_leave() -> void:
	RunState.special_shop = false
	RunState.complete_node()
