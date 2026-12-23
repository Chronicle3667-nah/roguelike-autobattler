class_name PausePanel
extends Control
## GDD Pause & Settings: a side panel sliding in from the right with Resume,
## the Settings tabs (Audio · Gameplay · Controls · Display) and Quit. Pauses the game
## tree while open. Runs are not saved mid-run yet, so quitting ends the
## session.

const SLIDE_SECONDS := 0.2
const PANEL_WIDTH := 340.0
const ACTIONS := {
	&"move_left": "Walk left", &"move_right": "Walk right", &"run": "Run (hold)",
	&"interact": "Interact", &"open_map": "Village map",
}

@onready var _dim: Control = %Dim
@onready var _panel: PanelContainer = %Panel
@onready var _resume_button: Button = %ResumeButton
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _speed_option: OptionButton = %SpeedOption
@onready var _controls_label: Label = %ControlsLabel
@onready var _text_size_option: OptionButton = %TextSizeOption
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	JournalTheme.paper(_panel)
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
	for step_name in TextScale.NAMES:
		_text_size_option.add_item(step_name)
	_text_size_option.selected = GameSettings.text_size
	# Applies at once; the preview line below shows the new size.
	_text_size_option.item_selected.connect(func(index: int) -> void:
		GameSettings.set_text_size(index)
		_panel.offset_left = -_panel_width())
	_add_cutscene_toggle()
	_add_readability()


func _add_cutscene_toggle() -> void:
	var cutscenes := CheckBox.new()
	cutscenes.text = "Ultimate cutscenes"
	cutscenes.tooltip_text = "Skipped at 2× speed"
	cutscenes.button_pressed = GameSettings.ultimate_cutscenes
	cutscenes.toggled.connect(GameSettings.set_ultimate_cutscenes)
	_speed_option.get_parent().add_child(cutscenes)


## GDD readability: "Show full text" in Gameplay, and an Icons tab with the
## one-page legend.
func _add_readability() -> void:
	var full_text := CheckBox.new()
	full_text.text = "Show full text (stat names next to icons)"
	full_text.button_pressed = GameSettings.show_full_text
	full_text.toggled.connect(GameSettings.set_show_full_text)
	_speed_option.get_parent().add_child(full_text)
	var tabs: TabContainer = _speed_option.get_parent().get_parent()
	var scroll := ScrollContainer.new()
	scroll.name = "Icons"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	tabs.move_child(scroll, tabs.get_tab_count() - 2)
	var legend := RichTextLabel.new()
	legend.bbcode_enabled = true
	legend.fit_content = true
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.add_theme_font_size_override(&"normal_font_size", 12)
	legend.add_theme_font_size_override(&"bold_font_size", 12)
	legend.text = Readable.legend_bb()
	scroll.add_child(legend)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	show()
	get_tree().paused = true
	_panel.offset_left = 0.0
	create_tween().tween_property(_panel, "offset_left", -_panel_width(), SLIDE_SECONDS).set_trans(Tween.TRANS_SINE)


## The panel widens with the text size so its tabs and lines still fit.
func _panel_width() -> float:
	return PANEL_WIDTH * (1.0 + (TextScale.factor - 1.0) * 0.7)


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
