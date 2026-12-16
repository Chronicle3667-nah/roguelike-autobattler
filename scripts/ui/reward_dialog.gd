class_name RewardDialog
extends Control
## "Pick 1 of N" dialog with a Gold reroll. Used for wave rewards (monsters,
## and sometimes gear components), elite rewards and the Recruit event.

## `choice` is a MonsterData, a GearData, or null when skipped.
signal picked(choice: Resource)
signal reroll_requested

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")

@onready var _title: Label = %Title
@onready var _cards: HBoxContainer = %Cards
@onready var _reroll_button: Button = %RerollButton
@onready var _skip_button: Button = %SkipButton


func _ready() -> void:
	hide()
	_reroll_button.pressed.connect(reroll_requested.emit)
	_skip_button.pressed.connect(_on_pick.bind(null))


## `options` holds MonsterData and GearData. `reroll_cost` < 0 hides the
## reroll button. Skip is shown only when the bench is full, so a pick is
## never lost by accident (gear cards can still be taken).
func open(title: String, options: Array, reroll_cost: int, gold: int, bench_full: bool) -> void:
	_title.text = title
	for child in _cards.get_children():
		child.queue_free()
	for option in options:
		if option is GearData:
			var button := Button.new()
			button.custom_minimum_size = Vector2(150, 150)
			button.text = "%s\n(gear, tier %d)\n%s" % [option.display_name, option.tier, MonsterInfo.stats_text(option)]
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.tooltip_text = MonsterInfo.describe_gear(option)
			button.pressed.connect(_on_pick.bind(option))
			_cards.add_child(button)
			continue
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		_cards.add_child(card)
		card.set_monster(option)
		card.disabled = bench_full
		card.pressed.connect(_on_pick.bind(option))
	_reroll_button.visible = reroll_cost >= 0
	_reroll_button.text = "Reroll (Free)" if reroll_cost == 0 else "Reroll (%d Gold)" % reroll_cost
	_reroll_button.disabled = gold < reroll_cost
	_skip_button.visible = bench_full
	_skip_button.text = "Bench full - skip"
	show()


func _on_pick(choice: Resource) -> void:
	hide()
	picked.emit(choice)
