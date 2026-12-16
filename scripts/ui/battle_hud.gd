class_name BattleHud
extends Control
## Battle screen UI layout (TFT-like): Gold / lives / wave top left, speed
## and pause top right, synergy tracker left, gear right, Summoning Gate bar
## bottom with View enemy / Ready above it. Owns pause and battle speed.

signal ready_pressed
signal view_enemy_pressed

@onready var gate_bar: GateBar = %GateBar
@onready var gear_panel: GearPanel = %GearPanel
@onready var synergy_tracker: SynergyTracker = %SynergyTracker
@onready var choice_dialog: ChoiceDialog = %ChoiceDialog
@onready var reward_dialog: RewardDialog = %RewardDialog
@onready var _gold_label: Label = %GoldLabel
@onready var _lives_label: Label = %LivesLabel
@onready var _wave_label: Label = %WaveLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _prep_buttons: HBoxContainer = %PrepButtons
@onready var _field_cap_label: Label = %FieldCapLabel
@onready var _view_enemy_button: Button = %ViewEnemyButton
@onready var _ready_button: Button = %ReadyButton
@onready var _speed_button: Button = %SpeedButton
@onready var _pause_button: Button = %PauseButton
@onready var _info_panel: PanelContainer = %InfoPanel
@onready var _info_label: Label = %InfoLabel
@onready var _message_label: Label = %MessageLabel

var _message_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ready_button.pressed.connect(ready_pressed.emit)
	_view_enemy_button.pressed.connect(view_enemy_pressed.emit)
	_speed_button.pressed.connect(_on_speed_pressed)
	_pause_button.pressed.connect(_on_pause_pressed)
	_info_panel.hide()
	_message_label.hide()
	_update_speed_text()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false


func set_preparation(is_preparation: bool) -> void:
	gate_bar.visible = is_preparation
	_prep_buttons.visible = is_preparation
	# Always shown in Preparation: it also holds the Recipes button.
	gear_panel.visible = is_preparation
	if not is_preparation:
		_info_panel.hide()


func update_status(gold: int, lives: int, max_lives: int, wave_text: String) -> void:
	_gold_label.text = "Gold: %d" % gold
	_lives_label.text = "Lives: %d / %d" % [lives, max_lives]
	_wave_label.text = wave_text


func update_field_cap(count: int, cap: int) -> void:
	_field_cap_label.text = "Field %d / %d" % [count, cap]


## seconds < 0 hides the timer (untimed waves).
func set_timer(seconds: float) -> void:
	_timer_label.visible = seconds >= 0.0
	_timer_label.text = "Time: %d" % ceili(seconds)


func set_view_enemy_text(viewing_enemy: bool) -> void:
	_view_enemy_button.text = "View my side" if viewing_enemy else "View enemy side"


func show_info(text: String) -> void:
	_info_panel.visible = text != ""
	_info_label.text = text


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


func _on_pause_pressed() -> void:
	get_tree().paused = not get_tree().paused
	_pause_button.text = "▶ Resume" if get_tree().paused else "⏸ Pause"
