extends Control
## Campaign map screen (GDD UI): the map fills the screen under a top bar
## (act, lives, Gold, leader, Team & backpack, Pause). Clicking a node
## slides the node panel in from the right (type, waves, rewards, Go button,
## legend); clicking anywhere on the map or ✕ slides it away.

const THEME_COLORS := {
	GameEnums.Element.FIRE: Color(0.25, 0.1, 0.08),
	GameEnums.Element.WATER: Color(0.07, 0.12, 0.25),
	GameEnums.Element.WIND: Color(0.1, 0.2, 0.14),
	GameEnums.Element.EARTH: Color(0.2, 0.15, 0.08),
	GameEnums.Element.THUNDER: Color(0.2, 0.2, 0.06),
}
## What each node type gives (GDD reward sources).
const REWARDS := {
	MapNode.Type.BATTLE: "Gold for each wave won. Clearing the node: fixed Gold and a pick of 3 rewards.",
	MapNode.Type.ELITE: "Clearing the node: more Gold, a pick of 3 rewards and an elite component pick.",
	MapNode.Type.BOSS: "Clearing an act boss: Gold, a pick of 3 rewards and a chest with a tier 2 gear pick. Beat the final boss to win the run.",
	MapNode.Type.EVENT: "A random event: treasure, evolution, recruits, blessings, trades and more.",
	MapNode.Type.SHOP: "Buy monsters and gear, evolve monsters or train them.",
	MapNode.Type.TREASURE: "Free gear components or a mutation item.",
	MapNode.Type.REST: "Restore 1 life, or pick 1 of 3 free gear pieces.",
	MapNode.Type.MYTHIC_TRIAL: "A Mythical offers a task. Finish it and the Mythical joins you for free; fail it and nothing is lost. One trial at a time.",
}
const PANEL_WIDTH := 300.0
const SLIDE_SECONDS := 0.2

const INK_AMBER := Color("#8a5a12")

var _selected: MapNode
var _landmark := TextureRect.new()
## Labels added to the top bar in code (Threat), coloured for the banner.
var _extra_labels: Array[Label] = []
var _panel_tween: Tween

@onready var _background: ColorRect = %Background
@onready var _act_label: Label = %ActLabel
@onready var _lives_label: Label = %LivesLabel
@onready var _gold_label: Label = %GoldLabel
@onready var _leader_label: Label = %LeaderLabel
@onready var _legend: GridContainer = %Legend
@onready var _scroll: ScrollContainer = %Scroll
@onready var _canvas: MapCanvas = %MapCanvas
@onready var _node_panel: PanelContainer = %NodePanel
@onready var _type_label: Label = %TypeLabel
@onready var _waves_label: Label = %WavesLabel
@onready var _rewards_label: Label = %RewardsLabel
@onready var _go_button: Button = %GoButton
@onready var _close_button: Button = %CloseButton
@onready var _team_view: TeamView = %TeamView
@onready var _pause_panel: PausePanel = %PausePanel


func _ready() -> void:
	if not RunState.active:
		RunState.start_run(GameData.leaders[0])
	var map := RunState.act_map
	_background.color = THEME_COLORS[map.theme]
	_act_label.text = "Act %d / %d  ·  %s map" % [map.act + 1, GameData.balance.acts_per_run, GameEnums.element_name(map.theme)]
	_lives_label.text = "♥ %d / %d" % [RunState.lives, RunState.max_lives]
	GoldText.apply(_gold_label, "%d{g}" % RunState.gold)
	_leader_label.text = "%s · Lv %d" % [RunState.leader.current_form().monster.display_name, RunState.leader.level]
	_show_threat()
	_show_trial()
	_style_top_bar(map.theme)
	_style_node_panel()
	_canvas.build(map)
	_build_legend()
	_canvas.node_selected.connect(_open_node_panel)
	_canvas.empty_clicked.connect(_close_node_panel)
	_close_button.pressed.connect(_close_node_panel)
	_go_button.pressed.connect(func() -> void: RunState.enter_node(_selected))
	%TeamButton.pressed.connect(_team_view.open)
	%PauseButton.pressed.connect(_pause_panel.open)
	_node_panel.hide()
	# Scroll so the player's current row is in view (wait one frame for layout).
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_canvas.current_row_y() - _scroll.size.y * 0.6)


## The top bar as the act's banner (like the battle bar), with Team &
## backpack and Pause on the arcane kit beside it (Chronicle 2026-12-23).
func _style_top_bar(element: GameEnums.Element) -> void:
	_background.color = Color("#1d1510")
	var bar: PanelContainer = $TopBar
	var banner := ActBanner.new()
	bar.add_child(banner)
	bar.move_child(banner, 0)
	banner.setup(bar, _act_label, element)
	for label in [_lives_label, _leader_label] + _extra_labels:
		label.add_theme_color_override(&"font_color", ActBanner.TEXT[element])
		label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
		label.add_theme_constant_override(&"outline_size", 4)
	_gold_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
	_gold_label.add_theme_constant_override(&"outline_size", 4)
	_act_label.remove_theme_font_size_override(&"font_size")
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 8)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	add_child(buttons)
	buttons.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	buttons.offset_left = -260.0
	buttons.offset_right = -8.0
	buttons.offset_top = 8.0
	buttons.offset_bottom = 48.0
	for button: Button in [%TeamButton, %PauseButton]:
		button.reparent(buttons, false)
	%TeamButton.theme_type_variation = &"ArcaneButton"
	%PauseButton.theme_type_variation = &"ArcaneIconButton"
	bar.offset_top = 8.0
	bar.offset_bottom = 50.0
	bar.offset_right = -270.0
	# Keep the bar and buttons above the map and its side panel.
	move_child(bar, -1)
	move_child(buttons, -1)
	move_child(_team_view, -1)
	move_child(_pause_panel, -1)


## The node panel as a torn parchment note pinned on the map, in ink, with
## the node's landmark at the top (Chronicle 2026-12-23).
func _style_node_panel() -> void:
	var box := StyleBoxTexture.new()
	box.texture = preload("res://Sprites/UI/map/note.png")
	box.set_texture_margin_all(16.0)
	box.set_content_margin_all(22.0)
	box.content_margin_top = 30.0
	_node_panel.add_theme_stylebox_override(&"panel", box)
	_node_panel.offset_top = 62.0
	_node_panel.offset_bottom = -10.0
	NotePin.attach(_node_panel)
	_landmark.custom_minimum_size = Vector2(64, 64)
	_landmark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_type_label.get_parent().add_child(_landmark)
	_type_label.get_parent().move_child(_landmark, 0)
	_type_label.theme_type_variation = &"MixLabel"
	_type_label.label_settings = LabelSettings.new()
	_type_label.label_settings.font_size = 22
	_type_label.label_settings.font = _type_label.get_theme_font(&"font", &"TitleLabel")
	_type_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_waves_label.theme_type_variation = &"MixMutedLabel"
	_rewards_label.theme_type_variation = &"MixLabel"
	for title: Label in [$NodePanel/VBox/RewardsTitle, $NodePanel/VBox/LegendTitle]:
		title.theme_type_variation = &"MixLabel"
		title.add_theme_color_override(&"font_color", INK_AMBER)
		var rule := TextureRect.new()
		rule.texture = preload("res://Sprites/UI/map/rule.png")
		rule.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_sibling(rule)
		title.get_parent().move_child(rule, title.get_index())
	_close_button.theme_type_variation = &"MixButton"
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_go_button.theme_type_variation = &"MixButton"
	_go_button.add_theme_font_size_override(&"font_size", 18)
	_legend.add_theme_constant_override(&"h_separation", 6)
	_legend.add_theme_constant_override(&"v_separation", 4)


## GDD round 6 Threat score, after the act in the top bar.
func _show_threat() -> void:
	var label := Label.new()
	label.text = RunState.threat_text()
	label.tooltip_text = "Threat: the party's power (evolved forms, gear, mutations, Training, Mythicals).\nEnemy Attack and HP rise with it, up to +%d%%." % roundi((GameData.balance.threat_max_multiplier - 1.0) * 100.0)
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	_act_label.add_sibling(label)
	_extra_labels.append(label)


## The active Mythic Trial quest, after the act in the top bar.
func _show_trial() -> void:
	var trial := RunState.trial
	if trial == null:
		return
	var label := Label.new()
	label.text = "Trial: %s" % trial.monster.display_name
	label.tooltip_text = "Mythic Trial: %s.\n%s joins you for free when it's done." % [trial.task_text(), trial.monster.display_name]
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.add_theme_color_override(&"font_color", GameEnums.rarity_color(GameEnums.Rarity.MYTHICAL))
	_act_label.add_sibling(label)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_node_panel()


func _open_node_panel(node: MapNode) -> void:
	_selected = node
	_type_label.text = node.label()
	_type_label.modulate = Color.WHITE
	_type_label.label_settings.font_color = MapNodeView.TYPE_COLORS[node.type].darkened(0.35)
	_landmark.texture = MapNodeView.LANDMARKS[node.type]
	var waves := _canvas.wave_count(node)
	_waves_label.text = "Row %d · %s" % [node.row + 1, "%d waves" % waves if waves > 0 else "no battle"]
	if waves > 0:
		_waves_label.text += "\n" + RunState.threat_text()
	_rewards_label.text = REWARDS[node.type]
	if node.mutant:
		_type_label.label_settings.font_color = MutationMark.COLOR.darkened(0.3)
		_rewards_label.text += "\n\n%s The last wave holds a mutant elite.\nElite drop: Twist Serum or Graft Stone. The elite carries another monster's passive." % MutationMark.ICON
	var reachable := RunState.act_map.available_nodes().has(node)
	_go_button.disabled = not reachable
	_go_button.text = "Go" if reachable else ("Visited" if node.visited else "Not reachable yet")
	if not _node_panel.visible:
		_node_panel.show()
		_slide(-PANEL_WIDTH)


func _close_node_panel() -> void:
	if _node_panel.visible:
		_slide(0.0).tween_callback(_node_panel.hide)


func _slide(left: float) -> Tween:
	if _panel_tween:
		_panel_tween.kill()
	_panel_tween = create_tween().set_parallel(false)
	_panel_tween.tween_property(_node_panel, "offset_left", left, SLIDE_SECONDS).set_trans(Tween.TRANS_SINE)
	_panel_tween.parallel().tween_property(_node_panel, "offset_right", left + PANEL_WIDTH, SLIDE_SECONDS).set_trans(Tween.TRANS_SINE)
	return _panel_tween


## GDD: the node color and icon legend.
func _build_legend() -> void:
	for type: MapNode.Type in MapNodeView.TYPE_COLORS:
		var icon := MapNodeView.new()
		icon.custom_minimum_size = Vector2(24, 24)
		icon.setup(type, MapNodeView.State.LEGEND, "")
		var label := Label.new()
		var node := MapNode.new()
		node.type = type
		label.text = node.label()
		label.add_theme_font_size_override(&"font_size", 12)
		label.theme_type_variation = &"MixLabel"
		_legend.add_child(icon)
		_legend.add_child(label)
