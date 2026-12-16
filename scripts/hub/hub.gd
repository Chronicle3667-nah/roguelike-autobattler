extends Node2D
## Hub village: the summoner walks between areas (WASD), interacts with
## them (F) and can teleport with the map menu (M). Areas open their menus
## in the shared AreaPanel.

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
@onready var _essence_label: Label = %EssenceLabel
@onready var _hint_label: Label = %HintLabel
@onready var _guide_label: Label = %GuideLabel
@onready var _choice_dialog: ChoiceDialog = %ChoiceDialog


func _ready() -> void:
	for child in _area_root.get_children():
		if child is HubArea:
			_areas.append(child)
			child.body_entered.connect(_on_area_entered.bind(child))
			child.body_exited.connect(_on_area_exited.bind(child))
	_minimap.setup(_areas, _summoner, _summoner.bounds)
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
	if MetaProgress.last_run_summary != "":
		var summary := MetaProgress.last_run_summary
		MetaProgress.last_run_summary = ""
		_summoner.can_move = false
		await _choice_dialog.ask("Back in the village", summary, PackedStringArray(["OK"]))
		_summoner.can_move = true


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
	_area_panel.open(area.display_name, _menus[area.area_id])


func _on_panel_closed() -> void:
	_summoner.can_move = true
	_update_labels()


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
	var key := "Tap Enter" if _touch else "F"
	_hint_label.text = "%s: enter %s" % [key, _nearby.display_name] if _nearby else ""


func _update_labels() -> void:
	_essence_label.text = "Summoner Essence: %d" % MetaProgress.essence
	if _touch:
		if not MetaProgress.has_starting_leader():
			_guide_label.text = "Walk to the Summoner Altar with the joystick and tap Enter to choose your first leader."
		else:
			_guide_label.text = "Joystick: move   Enter: go inside   Tap minimap: travel   Hold anything for info"
	elif not MetaProgress.has_starting_leader():
		_guide_label.text = "Walk to the Summoner Altar (WASD) and press F to choose your first leader."
	else:
		_guide_label.text = "WASD: move   F: interact   M or click minimap: map"
