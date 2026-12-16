extends Node2D
## Hub lakeside village (GDD Hub page): the summoner walks between areas
## (WASD or joystick), interacts with them (F or Enter) and can teleport
## with the map menu (M or tap the minimap). Areas open their menus in the
## shared AreaPanel. HUD: Essence top-left, area name top-center, minimap
## top-right and the interact prompt above the nearby building.

const VILLAGE_NAME := "Lakeside Village"
## Gap between a building's top edge and the interact prompt.
const PROMPT_GAP := 34.0

## Area id -> menu builder (see scripts/hub/menus).
var _menus := {
	MetaProgress.AREA_LIBRARY: LibraryMenu.build,
	MetaProgress.AREA_BUILDER_HOUSE: BuilderHouseMenu.build,
	MetaProgress.AREA_RESEARCH_CENTER: ResearchCenterMenu.build,
	MetaProgress.AREA_BLACKSMITH: BlacksmithMenu.build,
	MetaProgress.AREA_SHOP: HubShopMenu.build,
	MetaProgress.AREA_SUMMONER_ALTAR: SummonerAltarMenu.build,
	MetaProgress.AREA_GATE: GateMenu.build,
}
var _areas: Array[HubArea] = []
var _nearby: HubArea
## On-screen joystick and buttons, only on touch screens.
var _touch: TouchControls

@onready var _summoner: Summoner = %Summoner
@onready var _area_root: Node2D = %Areas
@onready var _area_panel: AreaPanel = %AreaPanel
@onready var _map_menu: PanelContainer = %MapMenu
@onready var _map_buttons: VBoxContainer = %MapButtons
@onready var _minimap: Minimap = %Minimap
@onready var _village_map: VillageMap = %VillageMap
@onready var _essence_label: Label = %EssenceLabel
@onready var _area_label: Label = %AreaLabel
@onready var _prompt: PanelContainer = %Prompt
@onready var _prompt_label: Label = %PromptLabel
@onready var _hint_label: Label = %HintLabel
@onready var _guide_label: Label = %GuideLabel
@onready var _choice_dialog: ChoiceDialog = %ChoiceDialog


func _ready() -> void:
	for child in _area_root.get_children():
		if child is HubArea:
			_areas.append(child)
			child.body_entered.connect(_on_area_entered.bind(child))
			child.body_exited.connect(_on_area_exited.bind(child))
	var area_positions: Array[Vector2] = []
	for area in _areas:
		if area.area_id != MetaProgress.AREA_SUMMONER_ALTAR:
			area_positions.append(area.position)
	_village_map.connect_areas(area_positions)
	_summoner.walkable = VillageMap.is_walkable
	_minimap.setup(_areas, _summoner, VillageMap.BOUNDS)
	_minimap.tapped.connect(_on_minimap_tapped)
	_map_menu.hide()
	if TouchSupport.is_touch():
		_touch = TouchControls.new()
		_area_panel.get_parent().add_child(_touch)
		# Below the area panel and dialogs so those cover it.
		_touch.get_parent().move_child(_touch, _map_menu.get_index())
		_touch.interact_pressed.connect(_on_touch_interact)
		_area_panel.visibility_changed.connect(_update_touch_visibility)
		_choice_dialog.visibility_changed.connect(_update_touch_visibility)
	_area_panel.closed.connect(_on_panel_closed)
	MetaProgress.essence_changed.connect(func(_amount: int) -> void: _update_labels())
	MetaProgress.changed.connect(_update_labels)
	_update_labels()
	_update_hint()


## Keeps the interact prompt above the nearby building on screen.
func _process(_delta: float) -> void:
	if not _prompt.visible or _nearby == null:
		return
	var top := _nearby.position - Vector2(0, _nearby.size.y / 2.0 + PROMPT_GAP)
	var screen := get_viewport().get_canvas_transform() * top
	_prompt.position = screen - Vector2(_prompt.size.x / 2.0, _prompt.size.y)


func _unhandled_input(event: InputEvent) -> void:
	if _area_panel.visible or _choice_dialog.visible:
		return
	if event.is_action_pressed(&"interact") and _nearby:
		_open_area(_nearby)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"open_map"):
		_toggle_map_menu()
		get_viewport().set_input_as_handled()


func _on_touch_interact() -> void:
	if _area_panel.visible or _choice_dialog.visible:
		return
	if _nearby:
		_open_area(_nearby)
	else:
		_hint_label.text = "Walk up to a building first."


func _on_minimap_tapped() -> void:
	if not (_area_panel.visible or _choice_dialog.visible):
		_toggle_map_menu()


func _update_touch_visibility() -> void:
	_touch.visible = not (_area_panel.visible or _choice_dialog.visible)


func _open_area(area: HubArea) -> void:
	if not area.is_unlocked():
		_hint_label.text = "%s is locked. Build it at the Builder House." % area.display_name
		return
	# GDD: at the very start the player is guided to pick a leader first.
	if area.area_id == MetaProgress.AREA_GATE and not MetaProgress.has_starting_leader():
		_hint_label.text = "Choose your first leader at the Summoner Altar first."
		return
	_map_menu.hide()
	_summoner.can_move = false
	_prompt.hide()
	_area_panel.open(area.display_name, _menus[area.area_id])


func _on_panel_closed() -> void:
	_summoner.can_move = true
	_update_labels()
	_update_hint()


func _toggle_map_menu() -> void:
	_map_menu.visible = not _map_menu.visible
	if not _map_menu.visible:
		return
	for child in _map_buttons.get_children():
		child.queue_free()
	for area in _areas:
		if not area.is_unlocked():
			continue
		var button := Button.new()
		button.text = area.display_name
		button.pressed.connect(_teleport_to.bind(area))
		_map_buttons.add_child(button)


func _teleport_to(area: HubArea) -> void:
	_summoner.position = area.position + Vector2(0, area.size.y / 2.0 + 30.0)
	_map_menu.hide()


func _on_area_entered(body: Node2D, area: HubArea) -> void:
	if body == _summoner:
		_nearby = area
		_update_hint()


func _on_area_exited(body: Node2D, area: HubArea) -> void:
	if body == _summoner and _nearby == area:
		_nearby = null
		_update_hint()


func _update_hint() -> void:
	_hint_label.text = ""
	_area_label.text = _nearby.display_name if _nearby else VILLAGE_NAME
	_prompt.visible = _nearby != null and not (_area_panel.visible or _choice_dialog.visible)
	if _nearby:
		_prompt_label.text = "%s Use %s" % ["[Enter]" if _touch else "[F]", _nearby.display_name]
		_prompt.reset_size()


func _update_labels() -> void:
	_essence_label.text = "✦ Essence %d" % MetaProgress.essence
	# GDD: at the very start the player is guided to pick a leader first.
	_guide_label.visible = not MetaProgress.has_starting_leader()
	if _touch:
		_guide_label.text = "Walk to the Summoner Altar on the island with the joystick and tap Enter to choose your first leader."
	else:
		_guide_label.text = "Walk to the Summoner Altar on the island (WASD) and press F to choose your first leader."
