class_name BattleHud
extends Control
## Battle screen UI (GDD UI page, TFT-like): status pill top center, speed
## and pause top right, synergy tracker and gear backpack on the left, the
## inspect panel on the right (the live damage meter during battle), View
## enemy / Begin battle above the Summoning Gate bar along the bottom.
## Next to the status pill: an icon per active blessing and the Ascension
## level (hover / long-press for details).
## Owns pause and battle speed.

signal ready_pressed
signal view_enemy_pressed

## Space between the side columns and the gate bar (6 px bar margin + 8).
const COLUMN_GAP := 14.0

@onready var gate_bar: GateBar = %GateBar
@onready var gear_panel: GearPanel = %GearPanel
@onready var synergy_tracker: SynergyTracker = %SynergyTracker
@onready var inspect_panel: InspectPanel = %InspectPanel
@onready var damage_meter: DamageMeter = %DamageMeter
@onready var recipe_menu: RecipeMenu = %RecipeMenu
@onready var choice_dialog: ChoiceDialog = %ChoiceDialog
@onready var reward_dialog: RewardDialog = %RewardDialog
@onready var pause_panel: PausePanel = %PausePanel
@onready var _status_label: Label = %StatusLabel
@onready var _prep_buttons: HBoxContainer = %PrepButtons
@onready var _view_enemy_button: Button = %ViewEnemyButton
@onready var _ready_button: Button = %ReadyButton
@onready var _speed_button: Button = %SpeedButton
@onready var _pause_button: Button = %PauseButton
@onready var _message_label: Label = %MessageLabel
@onready var _run_mods: PanelContainer = %RunMods
@onready var _run_mod_icons: HBoxContainer = %RunModIcons

var _message_tween: Tween
var _status := ""
var _timer_text := ""

## Battle: the synergies (left) and the damage meter (right) each have a
## tab on their screen edge that slides the panel away and back. The
## choice is kept for the next battle.
const SLIDE_TIME := 0.18
## The columns' horizontal offsets in battle_hud.tscn.
const LEFT_OFFSETS := Vector2(8, 238)
const RIGHT_OFFSETS := Vector2(-258, -8)
var _left_tab: Button
var _right_tab: Button
var _left_hidden := false
var _right_hidden := false
var _left_shift := 0.0
var _right_shift := 0.0
var _in_battle := false


func _ready() -> void:
	# Act banner drawn for the act's element, with its light effect.
	var top: PanelContainer = $TopPill
	var banner := ActBanner.new()
	top.add_child(banner)
	top.move_child(banner, 0)
	var element: GameEnums.Element = RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE
	banner.setup(top, _status_label, element)
	BannerButton.apply(_ready_button, element)
	# Side columns end just above the gate bar, which grows with bigger text.
	gate_bar.resized.connect(func() -> void:
		for column: Control in [$LeftColumn, $RightColumn]:
			column.offset_bottom = -(gate_bar.size.y + COLUMN_GAP))
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The right column (inspect panel) keeps its width at any text size: at
	# bigger text the two buttons under it wrap their words instead of
	# widening it.
	_wrap_prep_buttons()
	GameSettings.text_size_changed.connect(_wrap_prep_buttons)
	_ready_button.pressed.connect(ready_pressed.emit)
	_view_enemy_button.pressed.connect(view_enemy_pressed.emit)
	_speed_button.pressed.connect(_on_speed_pressed)
	_pause_button.pressed.connect(pause_panel.open)
	gear_panel.recipes_pressed.connect(recipe_menu.open)
	_message_label.hide()
	_left_tab = _make_side_tab(true)
	_right_tab = _make_side_tab(false)
	for node: Control in [$LeftColumn, $RightColumn, damage_meter]:
		node.resized.connect(_place_columns, CONNECT_DEFERRED)
	Engine.time_scale = GameSettings.default_speed
	_update_speed_text()
	update_run_mods()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false


## Preparation shows the inspect panel and the prep buttons; Battle swaps in
## the live damage meter and dims the Summoning Gate.
func set_preparation(is_preparation: bool) -> void:
	_prep_buttons.visible = is_preparation
	gate_bar.set_battle(not is_preparation)
	inspect_panel.visible = is_preparation
	damage_meter.visible = not is_preparation
	# The backpack is only used between waves.
	gear_panel.visible = is_preparation
	_in_battle = not is_preparation
	_left_tab.visible = _in_battle
	_right_tab.visible = _in_battle
	# Preparation always shows both columns; a battle restores the last choice.
	_left_shift = _target_shift(true)
	_right_shift = _target_shift(false)
	_place_columns()


func _make_side_tab(left: bool) -> Button:
	var tab := Button.new()
	tab.theme_type_variation = &"ArcaneButton"
	tab.focus_mode = Control.FOCUS_NONE
	tab.custom_minimum_size = Vector2(22, 60)
	tab.size = tab.custom_minimum_size
	tab.visible = false
	add_child(tab)
	tab.draw.connect(func() -> void: _draw_tab_arrow(tab, left))
	tab.pressed.connect(func() -> void: _toggle_side(left))
	_update_tab_tip(tab, left)
	return tab


## A small arrow pointing the way the panel will move.
func _draw_tab_arrow(tab: Button, left: bool) -> void:
	var hidden := _left_hidden if left else _right_hidden
	# Left panel: points left to hide it, right to bring it back (mirrored on the right).
	var dir := 1.0 if hidden == left else -1.0
	var c := tab.size / 2.0
	var col := Color("#ffe8a8") if tab.is_hovered() else Color("#e6d2a0")
	tab.draw_colored_polygon(PackedVector2Array([
		c + Vector2(5 * dir, 0), c + Vector2(-4 * dir, -7), c + Vector2(-4 * dir, 7)]), col)


func _update_tab_tip(tab: Button, left: bool) -> void:
	var hidden := _left_hidden if left else _right_hidden
	var what := "synergies" if left else "battle damage"
	tab.tooltip_text = ("Show " if hidden else "Hide ") + what


func _toggle_side(left: bool) -> void:
	if left:
		_left_hidden = not _left_hidden
	else:
		_right_hidden = not _right_hidden
	var tab := _left_tab if left else _right_tab
	_update_tab_tip(tab, left)
	tab.queue_redraw()
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var prop := "_left_shift" if left else "_right_shift"
	tween.tween_method(func(v: float) -> void:
		set(prop, v)
		_place_columns(), get(prop), _target_shift(left), SLIDE_TIME)


## How far a column slides off its screen edge (0 = in place).
func _target_shift(left: bool) -> float:
	if not _in_battle:
		return 0.0
	if left:
		return -(LEFT_OFFSETS.y + 2.0) if _left_hidden else 0.0
	return -RIGHT_OFFSETS.x + 2.0 if _right_hidden else 0.0


## Puts the side columns at their slide offsets and the tabs against them.
## Only the horizontal offsets move, so the columns keep the widths the
## scene gives them (238 - 8 and -8 - -258) and their anchors.
func _place_columns() -> void:
	var left_col: Control = $LeftColumn
	var right_col: Control = $RightColumn
	left_col.offset_left = LEFT_OFFSETS.x + _left_shift
	left_col.offset_right = LEFT_OFFSETS.y + _left_shift
	right_col.offset_left = RIGHT_OFFSETS.x + _right_shift
	right_col.offset_right = RIGHT_OFFSETS.y + _right_shift
	if _left_tab == null or not _in_battle:
		return
	var left_panel: Control = left_col.get_node("SynergyPanel")
	_left_tab.position = Vector2(left_col.position.x + left_col.size.x, left_col.position.y + minf(left_panel.size.y, 120.0) * 0.5 - 30.0)
	_right_tab.position = Vector2(right_col.position.x - _right_tab.size.x, right_col.position.y + minf(damage_meter.size.y, 120.0) * 0.5 - 30.0)
	_left_tab.position.x = maxf(_left_tab.position.x, 0.0)
	_right_tab.position.x = minf(_right_tab.position.x, size.x - _right_tab.size.x)


## Blessing icons and the Ascension level next to the status pill.
func update_run_mods() -> void:
	for child in _run_mod_icons.get_children():
		child.queue_free()
	for blessing in RunState.blessings:
		_add_run_mod(Blessing.ICONS[blessing], "Blessing - " + Blessing.text(blessing))
	if RunState.ascension_level > 0:
		_add_run_mod("A%d" % RunState.ascension_level, "Ascension %d: %s" % [RunState.ascension_level, Ascension.describe(RunState.ascension_level)])
	_run_mods.visible = not RunState.blessings.is_empty() or RunState.ascension_level > 0


func _add_run_mod(text: String, tooltip: String) -> void:
	var label := Label.new()
	label.text = text
	label.tooltip_text = tooltip
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.add_theme_font_size_override(&"font_size", 15)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_run_mod_icons.add_child(label)


## The status pill: lives · Act › Row · node type · Wave n/m (+ timer).
func update_status(lives: int, max_lives: int, location: String, wave_text: String) -> void:
	_status = "♥ %d/%d   ·   %s   ·   %s" % [lives, max_lives, location, wave_text]
	_refresh_status()


## seconds < 0 hides the timer (untimed waves and Preparation).
func set_timer(seconds: float) -> void:
	_timer_text = "" if seconds < 0.0 else "   ·   %d s" % ceili(seconds)
	_refresh_status()


func _refresh_status() -> void:
	_status_label.text = _status + _timer_text


func set_view_enemy_text(viewing_enemy: bool) -> void:
	_view_enemy_button.text = "My side" if viewing_enemy else "Enemy"


func flash_message(text: String) -> void:
	_message_label.text = text
	_message_label.show()
	_message_label.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(1.4)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.5)
	_message_tween.tween_callback(_message_label.hide)


func is_over_sell_area(screen_pos: Vector2) -> bool:
	return gate_bar.contains_screen_point(screen_pos)


func _on_speed_pressed() -> void:
	Engine.time_scale = 2.0 if is_equal_approx(Engine.time_scale, 1.0) else 1.0
	_update_speed_text()


func _update_speed_text() -> void:
	_speed_button.text = "2×" if Engine.time_scale > 1.5 else "1×"


func _wrap_prep_buttons() -> void:
	var mode := TextServer.AUTOWRAP_WORD_SMART if TextScale.factor > 1.0 else TextServer.AUTOWRAP_OFF
	for button: Button in [_view_enemy_button, _ready_button]:
		button.autowrap_mode = mode
