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
	MapNode.Type.BATTLE: "Gold for each kill and wave won, a pick of 3 rewards after each wave, sometimes a gear drop.",
	MapNode.Type.ELITE: "Elite waves: extra Gold, a gear component pick and an extra monster pick.",
	MapNode.Type.BOSS: "The act boss guards a chest with a tier 2 gear pick. Beat the final boss to win the run.",
	MapNode.Type.EVENT: "A random event: treasure, evolution, recruits, blessings, trades and more.",
	MapNode.Type.SHOP: "Buy monsters and gear, evolve monsters or train them.",
	MapNode.Type.TREASURE: "Free gear components.",
	MapNode.Type.REST: "Restore 1 life, or pick 1 of 3 free gear pieces.",
}
const PANEL_WIDTH := 300.0
const SLIDE_SECONDS := 0.2

var _selected: MapNode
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


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_node_panel()


func _open_node_panel(node: MapNode) -> void:
	_selected = node
	_type_label.text = node.label()
	_type_label.modulate = MapNodeView.TYPE_COLORS[node.type].lightened(0.3)
	var waves := _canvas.wave_count(node)
	_waves_label.text = "Row %d · %s" % [node.row + 1, "%d waves" % waves if waves > 0 else "no battle"]
	_rewards_label.text = REWARDS[node.type]
	if node.mutant:
		_type_label.modulate = MutationMark.COLOR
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
		_legend.add_child(icon)
		_legend.add_child(label)
