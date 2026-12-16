extends Control
## Event node. Picks one of the MVP event types (names are GDD placeholders):
## Treasure, Evolution, Recruit, Ambush, Special shop, Forge, Trade-off altar,
## Salvage camp, Blessing and Wandering tamer. Also shows the Rest node (before a boss) and the Treasure node.

enum EventType { TREASURE, EVOLUTION, RECRUIT, AMBUSH, SPECIAL_SHOP, FORGE, TRADE_OFF_ALTAR, SALVAGE_CAMP, BLESSING, WANDERING_TAMER }

const TREASURE_PIECES := 2
## GDD Rest node: pick 1 free gear piece out of this many.
const REST_GEAR_CHOICES := 3
const RECRUIT_CHOICES := 3
## GDD Blessing: pick 1 of this many.
const BLESSING_CHOICES := 3
## Chance an Ambush is an elite fight.
const AMBUSH_ELITE_CHANCE := 0.3

var _event: EventType

@onready var _title: Label = %Title
@onready var _description: Label = %Description
@onready var _options: VBoxContainer = %Options
@onready var _reward_dialog: RewardDialog = %RewardDialog


func _ready() -> void:
	if not RunState.active:
		RunState.start_run(GameData.leaders[0])
		RunState.current_node = RunState.act_map.rows[0][0]
	if RunState.current_node and RunState.current_node.type == MapNode.Type.REST:
		_rest()
		return
	# A Treasure map node always opens the Treasure event.
	if RunState.current_node and RunState.current_node.type == MapNode.Type.TREASURE:
		_event = EventType.TREASURE
	else:
		_event = (RunState.rng.randi() % EventType.size()) as EventType
	match _event:
		EventType.TREASURE:
			_treasure()
		EventType.EVOLUTION:
			_evolution()
		EventType.RECRUIT:
			_recruit()
		EventType.AMBUSH:
			_ambush()
		EventType.SPECIAL_SHOP:
			_special_shop()
		EventType.FORGE:
			_forge()
		EventType.TRADE_OFF_ALTAR:
			_trade_off_altar()
		EventType.SALVAGE_CAMP:
			_salvage_camp()
		EventType.BLESSING:
			_blessing()
		EventType.WANDERING_TAMER:
			_wandering_tamer()


func _treasure() -> void:
	_title.text = "Treasure"
	var found: PackedStringArray = []
	var components := GameData.gear_of_tier(1)
	for i in TREASURE_PIECES:
		var piece := components[RunState.rng.randi() % components.size()]
		RunState.gear_inventory.append(piece)
		found.append(piece.display_name)
	_description.text = "You find a hidden cache: %s." % ", ".join(found)
	_add_option("Take it and move on", RunState.complete_node)


func _evolution() -> void:
	_title.text = "Evolution"
	_description.text = "A strange shrine offers to evolve one of your monsters for free."
	var any := false
	for unit in RunState.roster.units:
		if unit.is_leader or unit.data.next_form == null:
			continue
		any = true
		var button := _add_option("Evolve %s -> %s" % [unit.data.display_name, unit.data.next_form.display_name], func() -> void:
			RunState.evolve_single(unit)
			RunState.complete_node())
		button.tooltip_text = "Evolved:\n" + MonsterInfo.describe(unit.data.next_form)
	if not any:
		_description.text += "\nYou have no monster that can evolve."
	_add_option("Leave", RunState.complete_node)


func _recruit() -> void:
	_title.text = "Recruit"
	_description.text = "A wild monster wants to join you."
	var options: Array[MonsterData] = []
	for i in RECRUIT_CHOICES:
		options.append(GameData.roll_monster(RunState.rng, RunState.rarity_bonus(minf(RunState.depth() * 0.015, 0.25)), true))
	_reward_dialog.open("Recruit: pick 1 monster", options, -1, RunState.gold, RunState.roster.free_bench_index() == -1)
	var picked: Resource = await _reward_dialog.picked
	if picked is MonsterData:
		RunState.add_reward_monster(picked)
	RunState.complete_node()


func _ambush() -> void:
	var elite := RunState.rng.randf() < AMBUSH_ELITE_CHANCE
	_title.text = "Ambush!"
	_description.text = "Monsters jump out of hiding%s!" % (", led by an elite" if elite else "")
	_add_option("Fight", RunState.start_battle.bind(WaveFactory.Encounter.AMBUSH_ELITE if elite else WaveFactory.Encounter.AMBUSH))


func _special_shop() -> void:
	_title.text = "Special Shop"
	_description.text = "A travelling merchant offers rare gear at a discount."
	_add_option("Browse", func() -> void:
		RunState.special_shop = true
		get_tree().change_scene_to_file(RunState.SHOP_SCENE))
	_add_option("Leave", RunState.complete_node)


## GDD Rest node: restore 1 life, or pick 1 free gear piece out of 3.
func _rest() -> void:
	_title.text = "Rest"
	_description.text = "Recover before the boss. Choose one."
	var life := _add_option("Restore 1 life (%d / %d)" % [RunState.lives, RunState.max_lives], func() -> void:
		RunState.restore_life()
		RunState.complete_node())
	life.disabled = RunState.lives >= RunState.max_lives
	_add_option("Pick 1 free gear piece", _rest_gear)


func _rest_gear() -> void:
	_offer_gear_pick("Pick 1 gear piece.", GameData.gear_choices(RunState.rng, 1, REST_GEAR_CHOICES))


## Replaces the options with one button per piece; picking one ends the node.
func _offer_gear_pick(text: String, choices: Array[GearData]) -> void:
	_clear_options()
	_description.text = text
	for piece in choices:
		var button := _add_option("%s - %s" % [piece.display_name, MonsterInfo.stats_text(piece)], func() -> void:
			RunState.gear_inventory.append(piece)
			RunState.complete_node())
		button.tooltip_text = MonsterInfo.describe_gear(piece)


func _clear_options() -> void:
	for child in _options.get_children():
		child.queue_free()


## GDD Forge: trade 2 components for a random tier 2 piece, or reroll one
## piece into another of the same tier.
func _forge() -> void:
	_title.text = "Forge"
	_description.text = "A smith offers to work your gear. Choose one."
	var components := RunState.gear_inventory.filter(func(g: GearData) -> bool: return g.tier == 1)
	var trade := _add_option("Trade 2 components for a random tier 2 piece", _forge_pick_first)
	trade.disabled = components.size() < 2
	var reroll := _add_option("Reroll a gear piece into another of the same tier", _forge_pick_reroll)
	reroll.disabled = RunState.gear_inventory.is_empty()
	_add_option("Leave", RunState.complete_node)


func _forge_pick_first() -> void:
	_pick_inventory("Pick the first component to trade.", func(g: GearData) -> bool: return g.tier == 1, func(first: GearData) -> void:
		_pick_inventory("Pick the second component.", func(g: GearData) -> bool: return g.tier == 1 and g != first or (g == first and RunState.gear_inventory.count(first) > 1), func(second: GearData) -> void:
			var result := RunState.forge_trade(first, second)
			_finish("The smith hands you a %s." % result.display_name if result else "The trade failed.")))


func _forge_pick_reroll() -> void:
	_pick_inventory("Pick the piece to reroll.", func(_g: GearData) -> bool: return true, func(piece: GearData) -> void:
		var result := RunState.forge_reroll(piece)
		_finish("Your %s became a %s." % [piece.display_name, result.display_name] if result else "Nothing happened."))


## GDD Trade-off altar: sacrifice a monster for a gear pick. Common gives a
## tier 2 pick (1 of 3); Rare or Mythical gives a tier 3 pick (1 of 3).
func _trade_off_altar() -> void:
	_title.text = "Trade-off Altar"
	_description.text = "Sacrifice a monster for gear. Commons give a tier 2 pick, Rares and Mythicals a tier 3 pick. Its gear returns to you."
	for unit in RunState.roster.units:
		if unit.is_leader:
			continue
		var tier := 2 if unit.data.rarity == GameEnums.Rarity.COMMON else 3
		var button := _add_option("Sacrifice %s (tier %d pick)" % [unit.data.display_name, tier], func() -> void:
			RunState.sacrifice(unit)
			_offer_gear_pick("Pick 1 tier %d piece." % tier, GameData.gear_choices(RunState.rng, tier, GameData.balance.gear_pick_choices)))
		button.tooltip_text = MonsterInfo.describe(unit.data, unit)
	_add_option("Leave", RunState.complete_node)


## GDD Salvage camp: break one tier 2 or 3 piece back into its components.
func _salvage_camp() -> void:
	_title.text = "Salvage Camp"
	_description.text = "Break one tier 2 or 3 piece back into its components (unequipped pieces only)."
	for piece in RunState.gear_inventory.duplicate():
		if piece.tier < 2 or piece.recipe.is_empty():
			continue
		var button := _add_option("Break %s into %s" % [piece.display_name, MonsterInfo.recipe_text(piece)], func() -> void:
			RunState.salvage_gear(piece)
			_finish("You get back: %s." % MonsterInfo.recipe_text(piece)))
		button.tooltip_text = MonsterInfo.describe_gear(piece)
	_add_option("Leave", RunState.complete_node)


## GDD Blessing: pick 1 of 3 blessings for the rest of the run.
func _blessing() -> void:
	_title.text = "Blessing"
	_description.text = "A shrine offers a blessing for the rest of the run. Pick 1."
	var types: Array = Blessing.Type.values().filter(func(t: int) -> bool: return not RunState.blessings.has(t))
	for i in mini(BLESSING_CHOICES, types.size()):
		var type: Blessing.Type = types.pop_at(RunState.rng.randi() % types.size())
		_add_option(Blessing.text(type), func() -> void:
			RunState.add_blessing(type)
			RunState.complete_node())
	if RunState.blessings.size() == Blessing.Type.size():
		_description.text = "You already carry every blessing."
		_add_option("Leave", RunState.complete_node)


## GDD Wandering tamer: trade a monster for a random monster of the same
## rarity, one form higher. Form 3 monsters and Mythicals can't be traded.
func _wandering_tamer() -> void:
	_title.text = "Wandering Tamer"
	_description.text = "A tamer offers to trade one of your monsters for a random monster of the same rarity, one form higher. Form 3 monsters and Mythicals can't be traded. Its gear returns to you."
	for unit in RunState.roster.units:
		if not RunState.can_tamer_trade(unit):
			continue
		var button := _add_option("Trade %s (Form %d)" % [unit.data.display_name, unit.data.form], func() -> void:
			var result := RunState.tamer_trade(unit)
			_finish("The tamer hands you a %s." % result.display_name))
		button.tooltip_text = MonsterInfo.describe(unit.data, unit)
	_add_option("Leave", RunState.complete_node)


## Lists inventory pieces passing `filter`; `on_pick` gets the chosen one.
func _pick_inventory(text: String, filter: Callable, on_pick: Callable) -> void:
	_clear_options()
	_description.text = text
	var seen := {}
	for piece in RunState.gear_inventory:
		if seen.has(piece) or not filter.call(piece):
			continue
		seen[piece] = true
		var button := _add_option(piece.display_name, on_pick.bind(piece))
		button.tooltip_text = MonsterInfo.describe_gear(piece)
	_add_option("Leave", RunState.complete_node)


func _finish(text: String) -> void:
	_clear_options()
	_description.text = text
	_add_option("Continue", RunState.complete_node)


func _add_option(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(360, 40)
	button.pressed.connect(action)
	_options.add_child(button)
	return button
