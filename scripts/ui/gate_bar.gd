class_name GateBar
extends PanelContainer
## The Summoning Gate bar: leader card with the Upgrade button, 6 monster
## cards to summon, and the Refresh button. Dropping a monster here sells it.

signal summon_pressed(index: int)
signal refresh_pressed
signal upgrade_pressed
signal lock_toggled(locked: bool)
## Hovering a monster card (synergy preview).
signal offer_hovered(index: int)
signal offer_unhovered

const OFFER_SIZE := 6
const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")

var _cards: Array[MonsterCard] = []

@onready var _leader_icon: MonsterIcon = %LeaderIcon
@onready var _leader_name: Label = %LeaderName
@onready var _leader_level: Label = %LeaderLevel
@onready var _leader_progress: Label = %LeaderProgress
@onready var _upgrade_button: Button = %UpgradeButton
@onready var _card_row: HBoxContainer = %CardRow
@onready var _refresh_button: Button = %RefreshButton
@onready var _lock_button: Button = %LockButton


func _ready() -> void:
	for i in OFFER_SIZE:
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		_card_row.add_child(card)
		card.pressed.connect(summon_pressed.emit.bind(i))
		card.mouse_entered.connect(offer_hovered.emit.bind(i))
		card.mouse_exited.connect(offer_unhovered.emit)
		_cards.append(card)
	_refresh_button.pressed.connect(refresh_pressed.emit)
	_lock_button.toggled.connect(func(on: bool) -> void:
		_lock_button.text = "Locked" if on else "Lock"
		lock_toggled.emit(on))
	_upgrade_button.pressed.connect(upgrade_pressed.emit)


## `offer` holds null for already-summoned cards.
func show_offer(offer: Array[MonsterData], gold: int) -> void:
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


func show_leader(leader: LeaderState, progress: int, level_cost: int, gold: int) -> void:
	var form := leader.current_form()
	_leader_icon.monster = form.monster
	_leader_name.text = form.monster.display_name
	_leader_level.text = "Lv %d  ·  Field cap %d" % [leader.level, RunState.field_cap()]
	if leader.stage() < 3:
		_leader_progress.text = "%s: %d / %d" % [leader.data.condition_text(), progress, leader.next_goal()]
	else:
		_leader_progress.text = "Fully evolved"
	var tips: PackedStringArray = [MonsterInfo.describe(form.monster)]
	for unlocked in leader.unlocked_forms():
		tips.append("%s: %s" % [unlocked.team_bonus_name, unlocked.team_bonus_description])
	if form.ultimate:
		tips.append("Ultimate (Lv 10) - %s: %s" % [form.ultimate.display_name, form.ultimate.description])
	_leader_name.tooltip_text = "\n".join(tips)
	if level_cost < 0:
		_upgrade_button.text = "Max level"
		_upgrade_button.disabled = true
	else:
		_upgrade_button.text = "Upgrade\n%d Gold" % level_cost
		_upgrade_button.disabled = gold < level_cost


func contains_screen_point(screen_pos: Vector2) -> bool:
	return visible and get_global_rect().has_point(screen_pos)
