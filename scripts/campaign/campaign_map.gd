extends Control
## Campaign map screen: shows the act map and lets the player pick the next node.

const THEME_COLORS := {
	GameEnums.Element.FIRE: Color(0.25, 0.1, 0.08),
	GameEnums.Element.WATER: Color(0.07, 0.12, 0.25),
	GameEnums.Element.WIND: Color(0.1, 0.2, 0.14),
	GameEnums.Element.EARTH: Color(0.2, 0.15, 0.08),
	GameEnums.Element.THUNDER: Color(0.2, 0.2, 0.06),
}

@onready var _background: ColorRect = %Background
@onready var _act_label: Label = %ActLabel
@onready var _status_label: Label = %StatusLabel
@onready var _legend: HFlowContainer = %Legend
@onready var _scroll: ScrollContainer = %Scroll
@onready var _canvas: MapCanvas = %MapCanvas


func _ready() -> void:
	if not RunState.active:
		RunState.start_run(GameData.leaders[0])
	var map := RunState.act_map
	_background.color = THEME_COLORS[map.theme]
	_act_label.text = "Act %d / %d  ·  %s map" % [map.act + 1, GameData.balance.acts_per_run, GameEnums.element_name(map.theme)]
	_status_label.text = "Gold: %d    Lives: %d / %d    Leader Lv %d" % [RunState.gold, RunState.lives, RunState.max_lives, RunState.leader.level]
	_canvas.build(map)
	_build_legend()
	_canvas.node_selected.connect(RunState.enter_node)
	# Scroll so the player's current row is in view (wait one frame for layout).
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_canvas.current_row_y() - _scroll.size.y * 0.6)


## GDD: the map screen shows the node color and icon legend.
func _build_legend() -> void:
	for type: MapNode.Type in MapNodeView.TYPE_COLORS:
		var icon := MapNodeView.new()
		icon.custom_minimum_size = Vector2(26, 26)
		icon.setup(type, MapNodeView.State.LEGEND, "")
		var label := Label.new()
		var node := MapNode.new()
		node.type = type
		label.text = node.label() + "   "
		_legend.add_child(icon)
		_legend.add_child(label)
