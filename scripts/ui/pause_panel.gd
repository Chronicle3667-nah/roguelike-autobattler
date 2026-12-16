class_name PausePanel
extends Control
## GDD Pause & Settings: a side panel sliding in from the right with Resume,
## the Settings tabs (Audio · Gameplay · Controls) and Quit. Pauses the game
## tree while open. Runs are not saved mid-run yet, so quitting ends the
## session.

const SLIDE_SECONDS := 0.2
const PANEL_WIDTH := 340.0
const ACTIONS := {
	&"move_up": "Move up", &"move_down": "Move down", &"move_left": "Move left",
	&"move_right": "Move right", &"interact": "Interact", &"open_map": "Village map",
}

@onready var _dim: Control = %Dim
@onready var _panel: PanelContainer = %Panel
@onready var _resume_button: Button = %ResumeButton
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _speed_option: OptionButton = %SpeedOption
@onready var _controls_label: Label = %ControlsLabel
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	_resume_button.pressed.connect(close)
	_quit_button.pressed.connect(func() -> void: get_tree().quit())
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close())
	_volume_slider.value = GameSettings.master_volume
	_volume_slider.value_changed.connect(GameSettings.set_master_volume)
	_speed_option.selected = 1 if GameSettings.default_speed > 1.5 else 0
	_speed_option.item_selected.connect(func(index: int) -> void: GameSettings.set_default_speed(2.0 if index == 1 else 1.0))
	_controls_label.text = _controls_text()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	show()
	get_tree().paused = true
	_panel.offset_left = 0.0
	create_tween().tween_property(_panel, "offset_left", -PANEL_WIDTH, SLIDE_SECONDS).set_trans(Tween.TRANS_SINE)


func close() -> void:
	get_tree().paused = false
	var tween := create_tween()
	tween.tween_property(_panel, "offset_left", 0.0, SLIDE_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(hide)


func _controls_text() -> String:
	var lines: PackedStringArray = []
	for action: StringName in ACTIONS:
		var keys: PackedStringArray = []
		for event in InputMap.action_get_events(action):
			keys.append(event.as_text().replace(" (Physical)", ""))
		lines.append("%s: %s" % [ACTIONS[action], ", ".join(keys)])
	lines.append("")
	lines.append("Drag monsters to place them; drop one on the Summoning Gate to sell it.")
	lines.append("Hover (hold on touch screens) to inspect.")
	return "\n".join(lines)
