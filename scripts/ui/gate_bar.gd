class_name GateBar
extends PanelContainer
## GDD Summoning Gate bar along the bottom: the leader panel (portrait with
## name, level and Upgrade beside it, evolution and ultimate bars below) on
## the left, 6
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
## Touch: holding a bar this long shows its full info (desktop: hover).
const LONG_PRESS := 0.45
const LOCK_ICON := preload("res://Sprites/UI/icons/lock.png")

var _cards: Array[MonsterCard] = []
var _ultimate_ready := false
var _glow := 0.0
## Full text of the evolution and ultimate bars (hover or long press).
var _bar_info := {}
var _info_popup: PanelContainer
var _ultimate_lock: TextureRect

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
	# Cloth banner in the act's element colours (Chronicle 2026-12-23).
	BannerButton.apply(_upgrade_button, RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE, false)
	_upgrade_button.custom_minimum_size.y = 28.0
	_portrait.mouse_entered.connect(leader_hovered.emit)
	_portrait.pressed.connect(ultimate_pressed.emit)
	_ultimate_lock = TextureRect.new()
	_ultimate_lock.texture = LOCK_ICON
	_ultimate_lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ultimate_lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ultimate_lock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ultimate_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ultimate_bar.add_child(_ultimate_lock)
	_setup_bar_info()
	set_ultimate(0.0, false, "")


## The bars show only numbers (or a lock); their full text shows on hover,
## or on a long press on touch screens.
func _setup_bar_info() -> void:
	_info_popup = PanelContainer.new()
	_info_popup.theme_type_variation = &"PillPanel"
	_info_popup.top_level = true
	_info_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_popup.add_child(Label.new())
	_info_popup.hide()
	add_child(_info_popup)
	for bar: ProgressBar in [_evolution_bar, _ultimate_bar]:
		bar.mouse_filter = Control.MOUSE_FILTER_STOP
		bar.gui_input.connect(_on_bar_input.bind(bar))
		bar.mouse_exited.connect(_info_popup.hide)


func _on_bar_input(event: InputEvent, bar: ProgressBar) -> void:
	if not TouchSupport.is_touch() or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		get_tree().create_timer(LONG_PRESS).timeout.connect(func() -> void:
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_show_bar_info(bar))
	else:
		_info_popup.hide()


func _show_bar_info(bar: ProgressBar) -> void:
	var label: Label = _info_popup.get_child(0)
	label.text = _bar_info.get(bar, "")
	_info_popup.reset_size()
	var rect := bar.get_global_rect()
	_info_popup.global_position = Vector2(rect.position.x, rect.position.y - _info_popup.size.y - 6.0)
	_info_popup.show()


func _set_bar_info(bar: ProgressBar, text: String) -> void:
	_bar_info[bar] = text
	bar.tooltip_text = text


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
	GoldText.apply(_gold_label, "%d{g}" % gold)
	for i in OFFER_SIZE:
		var monster: MonsterData = offer[i] if i < offer.size() else null
		if monster:
			_cards[i].set_monster(monster, "%d{g}" % monster.summon_price)
			_cards[i].disabled = gold < monster.summon_price
		else:
			_cards[i].clear()
	var cost := RunState.refresh_cost()
	GoldText.apply(_refresh_button, "Refresh\n%s" % ("Free" if cost == 0 else "%d{g}" % cost))
	_refresh_button.disabled = gold < cost


func set_locked(locked: bool) -> void:
	_lock_button.set_pressed_no_signal(locked)
	_lock_button.text = "Locked" if locked else "Lock"


func show_leader(leader: LeaderState, progress: int, level_cost: int, gold: int, field_count: int, field_cap: int) -> void:
	var form := leader.current_form()
	_leader_icon.monster = form.monster
	_leader_name.text = form.monster.display_name
	# The field count lives on the board (field cap badge), keeping this
	# panel small.
	# Bigger text shortens the labels so the cards keep their room.
	var compact := TextScale.factor > 1.0
	_leader_level.text = ("Lv %d" if compact else "Leader · Lv %d") % leader.level
	if leader.stage() < 3:
		_evolution_bar.max_value = leader.next_goal()
		_evolution_bar.value = progress
		_evolution_label.text = "%d/%d" % [progress, leader.next_goal()]
		_set_bar_info(_evolution_bar, "Evolution: %s %d / %d" % [leader.data.condition_text(), progress, leader.next_goal()])
	else:
		_evolution_bar.max_value = 1
		_evolution_bar.value = 1
		_evolution_label.text = "Max"
		_set_bar_info(_evolution_bar, "Fully evolved")
	if level_cost < 0:
		_upgrade_button.text = "Max level"
		_upgrade_button.disabled = true
	else:
		GoldText.apply(_upgrade_button, ("%d{g}" if compact else "Upgrade · %d{g}") % level_cost)
		_upgrade_button.tooltip_text = "Upgrade the leader: %d Gold" % level_cost
		_upgrade_button.disabled = gold < level_cost


## Ultimate charge 0..1. `text` is the bar's info (e.g. "Ultimate at Lv
## 10"); `locked` chains the bar with a lock icon while it can't charge.
func set_ultimate(charge: float, ready_to_cast: bool, text: String, locked := false) -> void:
	_ultimate_bar.value = charge
	_ultimate_ready = ready_to_cast
	_ultimate_lock.visible = locked
	_ultimate_label.visible = not locked
	_ultimate_label.text = "Ready" if ready_to_cast else "%d%%" % roundi(charge * 100.0)
	var info := text if text != "" else ("Ultimate ready: tap the portrait" if ready_to_cast else "Ultimate %d%%" % roundi(charge * 100.0))
	_set_bar_info(_ultimate_bar, info)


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
