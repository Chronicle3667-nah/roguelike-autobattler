class_name GateBar
extends PanelContainer
## GDD Summoning Gate bar along the bottom: the leader panel (portrait,
## level, Upgrade, evolution progress and ultimate charge) on the left, 6
## monster cards, then Gold, Refresh and Lock stacked on the right.
## Hovering a card lifts it and runs the synergy preview. Dropping a monster
## here sells it. During battle the bar is dimmed and locked; the leader
## portrait stays active to cast the ultimate.

signal summon_pressed(index: int)
signal refresh_pressed
signal upgrade_pressed
signal lock_toggled(locked: bool)
## Hovering a monster card (synergy preview and inspect panel).
signal offer_hovered(index: int)
signal offer_unhovered
signal leader_hovered
signal ultimate_pressed

const OFFER_SIZE := 6
const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
## Pixels a hovered card lifts.
const LIFT := 8.0
const BATTLE_DIM := 0.45

var _cards: Array[MonsterCard] = []
var _ultimate_ready := false
var _glow := 0.0

@onready var _portrait: Button = %Portrait
@onready var _leader_icon: MonsterIcon = %LeaderIcon
@onready var _leader_name: Label = %LeaderName
@onready var _leader_level: Label = %LeaderLevel
@onready var _upgrade_button: Button = %UpgradeButton
@onready var _evolution_bar: ProgressBar = %EvolutionBar
@onready var _evolution_label: Label = %EvolutionLabel
@onready var _ultimate_bar: ProgressBar = %UltimateBar
@onready var _ultimate_label: Label = %UltimateLabel
@onready var _card_row: HBoxContainer = %CardRow
@onready var _gold_label: Label = %GoldLabel
@onready var _refresh_button: Button = %RefreshButton
@onready var _lock_button: Button = %LockButton
@onready var _right_stack: Control = _gold_label.get_parent()


func _ready() -> void:
	for i in OFFER_SIZE:
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		card.show_tooltip = false
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.focus_mode = Control.FOCUS_NONE
		_card_row.add_child(card)
		card.pressed.connect(summon_pressed.emit.bind(i))
		card.mouse_entered.connect(_on_card_entered.bind(card, i))
		card.mouse_exited.connect(_on_card_exited.bind(card))
		_cards.append(card)
	_refresh_button.pressed.connect(refresh_pressed.emit)
	_lock_button.toggled.connect(func(on: bool) -> void:
		_lock_button.text = "Locked" if on else "Lock"
		lock_toggled.emit(on))
	_upgrade_button.pressed.connect(upgrade_pressed.emit)
	_portrait.mouse_entered.connect(leader_hovered.emit)
	_portrait.pressed.connect(ultimate_pressed.emit)
	set_ultimate(0.0, false, "")


func _process(delta: float) -> void:
	# The portrait glows while the ultimate is ready.
	_glow = fmod(_glow + delta * 3.0, TAU) if _ultimate_ready else 0.0
	_portrait.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.6, 1.4, 0.6), (sin(_glow) + 1.0) / 2.0) if _ultimate_ready else Color.WHITE


func _on_card_entered(card: MonsterCard, index: int) -> void:
	if card.monster and _card_row.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		create_tween().tween_property(card, "position:y", -LIFT, 0.08)
	offer_hovered.emit(index)


func _on_card_exited(card: MonsterCard) -> void:
	create_tween().tween_property(card, "position:y", 0.0, 0.08)
	offer_unhovered.emit()


## `offer` holds null for already-summoned cards.
func show_offer(offer: Array[MonsterData], gold: int) -> void:
	_gold_label.text = "%d Gold" % gold
	for i in OFFER_SIZE:
		var monster: MonsterData = offer[i] if i < offer.size() else null
		if monster:
			_cards[i].set_monster(monster, "%d Gold" % monster.summon_price)
			_cards[i].disabled = gold < monster.summon_price
		else:
			_cards[i].clear()
	var cost := RunState.refresh_cost()
	_refresh_button.text = "Refresh\n%s" % ("Free" if cost == 0 else "%d Gold" % cost)
	_refresh_button.disabled = gold < cost


func set_locked(locked: bool) -> void:
	_lock_button.set_pressed_no_signal(locked)
	_lock_button.text = "Locked" if locked else "Lock"


func show_leader(leader: LeaderState, progress: int, level_cost: int, gold: int, field_count: int, field_cap: int) -> void:
	var form := leader.current_form()
	_leader_icon.monster = form.monster
	_leader_name.text = form.monster.display_name
	_leader_level.text = "Leader · Lv %d · Field %d / %d" % [leader.level, field_count, field_cap]
	if leader.stage() < 3:
		_evolution_bar.max_value = leader.next_goal()
		_evolution_bar.value = progress
		_evolution_label.text = "%s %d / %d" % [leader.data.condition_text(), progress, leader.next_goal()]
	else:
		_evolution_bar.max_value = 1
		_evolution_bar.value = 1
		_evolution_label.text = "Fully evolved"
	if level_cost < 0:
		_upgrade_button.text = "Max level"
		_upgrade_button.disabled = true
	else:
		_upgrade_button.text = "Upgrade · %d Gold" % level_cost
		_upgrade_button.disabled = gold < level_cost


## Ultimate charge 0..1. `text` overrides the bar label (e.g. "Ultimate at Lv 10").
func set_ultimate(charge: float, ready_to_cast: bool, text: String) -> void:
	_ultimate_bar.value = charge
	_ultimate_ready = ready_to_cast
	_ultimate_label.text = text if text != "" else ("Ultimate ready - tap the portrait" if ready_to_cast else "Ultimate %d%%" % roundi(charge * 100.0))


## Battle: cards, Refresh, Lock and Upgrade are dimmed and locked.
func set_battle(in_battle: bool) -> void:
	var filter := Control.MOUSE_FILTER_IGNORE if in_battle else Control.MOUSE_FILTER_STOP
	_card_row.mouse_filter = filter
	for card in _cards:
		card.mouse_filter = filter
		card.position.y = 0.0
	for control: Control in [_card_row, _right_stack, _upgrade_button]:
		control.modulate.a = BATTLE_DIM if in_battle else 1.0
	_refresh_button.mouse_filter = filter
	_lock_button.mouse_filter = filter
	_upgrade_button.mouse_filter = filter


func contains_screen_point(screen_pos: Vector2) -> bool:
	return visible and get_global_rect().has_point(screen_pos)
