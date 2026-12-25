extends Node2D
## Hub village as a 2D side-view street (GDD Hub page and Controls). The
## summoner walks left / right (A / D or ← / →, Shift to run), F interacts
## with the target in reach: outdoor places (Blacksmith, Shop, Gate) open
## their menu directly; indoor places (Research Center, Builder House,
## Library, Summoner Altar hall) are entered by their door into a wide,
## side-scrolling room with stations (door in the middle; indoors the
## minimap lists the room's stations, click one to go there). M or the minimap opens the map strip for
## fast travel. HUD: minimap top-right, Essence under it, area name
## top-centre, interact prompt above the target.

## Menu builders per hub area (see scripts/hub/menus).
var MENUS := {
	MetaProgress.AREA_LIBRARY: LibraryMenu.build,
	MetaProgress.AREA_BUILDER_HOUSE: BuilderHouseMenu.build,
	MetaProgress.AREA_RESEARCH_CENTER: ResearchCenterMenu.build,
	MetaProgress.AREA_BLACKSMITH: BlacksmithMenu.build,
	MetaProgress.AREA_SHOP: HubShopMenu.build,
	MetaProgress.AREA_SUMMONER_ALTAR: SummonerAltarMenu.build,
	MetaProgress.AREA_GATE: GateMenu.build,
}
## Rooms sit far below the street, out of the street camera's way.
const ROOM_ORIGIN := Vector2(0, 4000)
## The sea shore sits further below, out of the way too.
const SHORE_ORIGIN := Vector2(0, 8000)
## Camera: how far ahead of the summoner it looks, and how fast it follows.
const LOOK_AHEAD := 140.0
const FOLLOW := 4.0
## Ground line, from the top of the screen, on the street.
const STREET_GROUND_Y := 600.0
## A built place's rebuild animation starts when the summoner is this close.
const REBUILD_DISTANCE := 640.0
const FADE_SECONDS := 0.25
const PROMPT_GAP := 12.0

var _layout: StreetLayout
var _room: HubRoom
var _target: Dictionary = {}
var _look := 0.0
## On-screen buttons, only on touch screens.
var _touch: TouchControls
## Indoor minimap: the room's stations (replaces the street strip indoors).
var _room_strip: RoomStrip
## The sea shore, its own little place past the street's east end.
var _shore: SeaShore
## Art pack: a soft colour wash and vignette over the whole picture, under
## the HUD (HubLighting).
var _grade: ColorRect
var _room_grades := {}

@onready var _street: HubStreet = %Street
@onready var _backdrop: Node2D = %Backdrop
@onready var _foreground: Node2D = %Foreground
@onready var _summoner: Summoner = %Summoner
@onready var _camera: Camera2D = %Camera
@onready var _area_panel: AreaPanel = %AreaPanel
@onready var _choice_dialog: ChoiceDialog = %ChoiceDialog
@onready var _minimap: StreetStrip = %Minimap
@onready var _map: Control = %Map
@onready var _map_strip: StreetStrip = %MapStrip
@onready var _essence_label: Label = %EssenceLabel
@onready var _area_label: Label = %AreaLabel
@onready var _prompt: PanelContainer = %Prompt
@onready var _prompt_label: Label = %PromptLabel
## The interact key drawn as a key cap on the prompt tag.
var _key_cap: Label
@onready var _hint_label: Label = %HintLabel
@onready var _guide_label: Label = %GuideLabel
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	_layout = _street.layout
	BuilderHouseMenu.layout = _layout
	for strip in [_minimap, _map_strip]:
		strip.layout = _layout
	_map_strip.show_names = true
	_map_strip.clickable = true
	_map_strip.ink = true
	_map_strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_minimap.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_style_map()
	_minimap.tapped.connect(_toggle_map)
	_style_top_bar()
	_map_strip.place_clicked.connect(_travel_to)
	_room_strip = RoomStrip.new()
	_room_strip.custom_minimum_size = _minimap.custom_minimum_size
	_room_strip.hide()
	_minimap.add_sibling(_room_strip)
	_room_strip.station_clicked.connect(_go_to_station)
	%MapClose.pressed.connect(_toggle_map)
	_map.hide()
	_fade.color.a = 0.0
	var grade_layer := CanvasLayer.new()
	grade_layer.layer = $UI.layer
	add_child(grade_layer)
	move_child(grade_layer, $UI.get_index())
	_grade = ColorRect.new()
	_grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_layer.add_child(_grade)
	_apply_mood()
	# The far picture repeats every 1280 px and has the sun in its middle.
	# Over the whole street it drifts by a fifth of the walk, so shift it
	# by half of that: the sun stays one sun from end to end.
	var far: Parallax2D = $Backdrop/Far
	far.scroll_offset.x = far.scroll_scale.x * (_street.length() - get_viewport_rect().size.x) / 2.0
	# GDD: spawn right in front of the Gate.
	_summoner.position = Vector2(_layout.center_of(_layout.place(MetaProgress.AREA_GATE)), HubStreet.WALK_Y)
	$Foreground/Fore/ForeLayer.set_lamps(_street.lamps_x())
	_enter_street()
	if TouchSupport.is_touch():
		_touch = TouchControls.new()
		$UI.add_child(_touch)
		$UI.move_child(_touch, _map.get_index())
		_touch.interact_pressed.connect(_interact)
	_area_panel.closed.connect(_on_panel_closed)
	MetaProgress.essence_changed.connect(func(_amount: int) -> void: _update_labels())
	MetaProgress.changed.connect(_update_labels)
	_update_labels()


func _process(delta: float) -> void:
	var busy := _menu_open()
	_summoner.can_move = not busy
	if _touch:
		_touch.visible = not busy
	# Camera: follows with a little look-ahead in the walking direction.
	_look = lerpf(_look, signf(_summoner.speed) * LOOK_AHEAD, minf(1.0, delta * 2.0))
	_camera.position = _camera.position.lerp(_camera_goal(), minf(1.0, delta * FOLLOW))
	_minimap.player_x = _summoner.position.x if _room == null else _street_x_of_room()
	if _at_shore():
		_minimap.player_x = _street.length() - 20.0
	_minimap.queue_redraw()
	if _room:
		_room_strip.player_x = _summoner.position.x - _room.position.x
		_room.player_x = _room_strip.player_x
		_room_strip.queue_redraw()
		_room.set_scroll(_camera.position.x - _room.position.x - get_viewport_rect().size.x / 2.0)
	if _at_shore():
		_area_label.text = "Sea shore"
	elif _room == null:
		_area_label.text = _street.area_name_at(_summoner.position.x)
		_check_rebuilds()
	_update_target()
	_update_grade()


func _unhandled_input(event: InputEvent) -> void:
	if _area_panel.visible or _choice_dialog.visible:
		return
	if event.is_action_pressed(&"interact"):
		_interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"open_map"):
		_toggle_map()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		# Compare the art pack with the older hand-drawn village.
		VillageArt.toggle()
		_apply_mood()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") and _map.visible:
		_toggle_map()
		get_viewport().set_input_as_handled()


func _menu_open() -> bool:
	return _area_panel.visible or _choice_dialog.visible or _map.visible or _fade.color.a > 0.0


func _camera_goal() -> Vector2:
	var half := get_viewport_rect().size.x / 2.0
	if _room:
		# Rooms are wider than the screen: follow the summoner (with the
		# look-ahead), kept inside the room's walls.
		var room_x := clampf(_summoner.position.x - _room.position.x + _look, half, maxf(half, _room.width - half))
		return _room.position + Vector2(room_x, HubRoom.HEIGHT / 2.0 - HubRoom.FLOOR_Y)
	if _at_shore():
		var shore_x := clampf(_summoner.position.x - _shore.position.x + _look, half, maxf(half, SeaShore.WIDTH - half))
		return _shore.position + Vector2(shore_x, get_viewport_rect().size.y / 2.0 - STREET_GROUND_Y)
	var x := clampf(_summoner.position.x + _look, half, maxf(half, _street.length() - half))
	return Vector2(x, get_viewport_rect().size.y / 2.0 - STREET_GROUND_Y)


## The nearest interact target in reach, shown with the prompt above it.
func _update_target() -> void:
	_target = {}
	if not _menu_open():
		var targets: Array[Dictionary] = _room.targets() if _room else (_shore.targets() if _at_shore() else _street.targets())
		var best := INF
		for target in targets:
			var distance := absf(target.x - _summoner.position.x)
			if distance <= target.reach and distance < best:
				best = distance
				_target = target
	_prompt.visible = not _target.is_empty()
	if _prompt.visible:
		_key_cap.visible = not _touch
		_prompt_label.text = ("Interact: %s" if _touch else "%s") % _target.label
		_prompt.reset_size()
		var screen := get_viewport().get_canvas_transform() * Vector2(_target.x, _target.top)
		_prompt.position = screen - Vector2(_prompt.size.x / 2.0, _prompt.size.y + PROMPT_GAP)


func _interact() -> void:
	if _menu_open():
		return
	if _target.is_empty():
		_hint_label.text = "Walk up to a door or a station first."
		return
	_hint_label.text = ""
	match _target.id:
		&"leave":
			_fade_then(_enter_street.bind(_room.area_id))
		&"door":
			var block: StreetBlock = _target.front.block
			_fade_then(_enter_room.bind(block))
		&"sign":
			var block: StreetBlock = _target.front.block
			_hint_label.text = "%s is in ruins. Rebuild it at the Builder House for ✦ %d Essence." % [block.display_name, MetaProgress.next_area_cost()]
		&"shore":
			_fade_then(_enter_shore)
		&"shore_leave":
			_fade_then(_leave_shore)
		&"dock":
			_sit_on_bench()
		&"station":
			# A keeper turns, talks, and (if they run the room) opens its menu.
			if _target.get("talk", false) and _room and _room.npc:
				_room.npc.talk()
				if not _target.has("menu"):
					return
			var area_id: StringName = _target.menu if _target.has("menu") else _target.front.block.area_id
			_open_menu(area_id, _target.get("arg"))


func _open_menu(area_id: StringName, arg: Variant = null) -> void:
	# GDD: at the very start the player picks a leader before the first run.
	if area_id == MetaProgress.AREA_GATE and not MetaProgress.has_starting_leader():
		_hint_label.text = "Choose your first leader at the monolith in the Summoner Altar hall first."
		return
	if area_id == HubRoom.VILLAGE_MODEL:
		_show_village_model()
		return
	# The librarian's table (empty arg) opens the menu as it was left.
	if area_id == MetaProgress.AREA_LIBRARY and arg is StringName and arg != &"":
		LibraryMenu.selected = arg
	if area_id == MetaProgress.AREA_SUMMONER_ALTAR:
		SummonerAltarMenu.viewed = null
	var block := _layout.place(area_id)
	_prompt.hide()
	_area_panel.open(block.display_name if block else String(area_id), MENUS[area_id])


func _on_panel_closed() -> void:
	if _room and _room.area_id == MetaProgress.AREA_SUMMONER_ALTAR:
		_room.refresh_statues()
	_update_labels()


## Fades out, runs `action` (move the summoner), fades back in.
func _fade_then(action: Callable) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, FADE_SECONDS)
	tween.tween_callback(action)
	tween.tween_property(_fade, "color:a", 0.0, FADE_SECONDS)


## The dock bench (Chronicle 2026-12-24): sit down and let the time of day
## change.
func _sit_on_bench() -> void:
	_summoner.position.x = _shore.position.x + SeaShore.BENCH_X
	_summoner.sitting = true
	_prompt.hide()
	var options := PackedStringArray()
	for mood in VillageMood.ORDER:
		options.append(VillageMood.NAMES[mood] + (" (now)" if mood == VillageMood.current() else ""))
	options.append("Stand up")
	var pick := await _choice_dialog.ask("Watch the sea", "Sit a while and let the time pass. When should the village wake up?", options)
	if pick < 0 or pick >= VillageMood.ORDER.size() or VillageMood.ORDER[pick] == VillageMood.current():
		return
	MetaProgress.village_mood = VillageMood.ORDER[pick]
	MetaProgress.save_progress()
	_fade_then(_apply_mood)


## Time of day: the far picture, the dock's sea, the lamps and a tint over
## everything else.
func _apply_mood() -> void:
	var tint: Color = VillageMood.TINT[VillageMood.current()]
	for layer in [$Backdrop/Far/FarLayer, $Backdrop/Mid/MidLayer, $Foreground/Fore/ForeLayer]:
		layer.apply_mood()
	# Art pack: shaders light everything for the time of day (the summoner
	# and villagers keep the tint); the hand-drawn set is tinted flat.
	var lit := HubLighting.on()
	var mid: CanvasItem = $Backdrop/Mid/MidLayer
	var fore: CanvasItem = $Foreground/Fore/ForeLayer
	mid.modulate = Color.WHITE if lit else tint
	mid.material = HubLighting.street(&"mid") if lit else null
	fore.self_modulate = Color.WHITE if lit else tint
	fore.material = HubLighting.street(&"lit") if lit else null
	_street.modulate = Color.WHITE if lit else tint
	for child in _street.get_children():
		if child is Villager:
			child.modulate = tint if lit else Color.WHITE
	_street.apply_lighting()
	_summoner.modulate = tint
	_room_grades.clear()
	_update_grade()
	if _shore:
		_shore.apply_mood()
	if _room:
		_room.refresh()
	_street.queue_redraw()
	for child in _street.get_children():
		if child is CanvasItem:
			child.queue_redraw()


## Builder House village model: what is built and what is left.
func _show_village_model() -> void:
	var built := PackedStringArray()
	var left := PackedStringArray()
	for block in _layout.blocks:
		if block.is_place():
			(built if MetaProgress.has_area(block.area_id) else left).append(block.display_name)
	var body := "Built: %s" % (", ".join(built) if not built.is_empty() else "nothing yet")
	body += "\nStill ruins: %s" % (", ".join(left) if not left.is_empty() else "none, the village is rebuilt!")
	_prompt.hide()
	await _choice_dialog.ask("Village model", body, PackedStringArray(["Close"]))


## Indoor minimap click: fade to the station.
func _go_to_station(station: Dictionary) -> void:
	if _room == null or _menu_open():
		return
	_fade_then(func() -> void:
		_summoner.position.x = _room.position.x + station.x
		_snap_camera())


## Into a room; the summoner starts at its door, in the middle.
func _enter_room(block: StreetBlock) -> void:
	if _room == null:
		_room = HubRoom.new()
		_room.position = ROOM_ORIGIN
		add_child(_room)
		move_child(_room, _summoner.get_index())
	_room.setup(block.area_id, block.display_name)
	_room.show()
	_set_street_visible(false)
	_summoner.position = _room.position + Vector2(_room.door_x, HubStreet.WALK_Y)
	_summoner.min_x = _room.position.x + 40.0
	_summoner.max_x = _room.position.x + _room.width - 40.0
	_area_label.text = block.display_name
	_room_strip.room = _room
	_room_strip.show()
	_minimap.hide()
	$UI/MinimapPanel/VBox/MapLabel.text = "ROOM · M: map"
	_snap_camera()


func _snap_camera() -> void:
	_look = 0.0
	_camera.position = _camera_goal()


func _at_shore() -> bool:
	return _shore != null and _shore.visible


## Down to the sea shore from the signpost at the street's east end.
func _enter_shore() -> void:
	if _shore == null:
		_shore = SeaShore.new()
		_shore.position = SHORE_ORIGIN
		add_child(_shore)
		move_child(_shore, _summoner.get_index())
	_shore.apply_mood()
	_shore.show()
	_set_street_visible(false)
	_summoner.sitting = false
	_summoner.position = _shore.position + Vector2(SeaShore.BACK_X + 70.0, 0)
	_summoner.min_x = _shore.position.x + 30.0
	_summoner.max_x = _shore.position.x + SeaShore.WIDTH - 60.0
	_snap_camera()


## Back up to the village, at the signpost.
func _leave_shore() -> void:
	_enter_street()
	_summoner.position = Vector2(_street.shore_sign_x() - 70.0, HubStreet.WALK_Y)
	_snap_camera()


## Back on the street, in front of `area_id` (its door), or where the summoner is.
func _enter_street(area_id: StringName = &"") -> void:
	if _shore:
		_shore.hide()
	_summoner.sitting = false
	if _room:
		_room.hide()
	_room = null
	if _room_strip:
		_room_strip.hide()
		_minimap.show()
		$UI/MinimapPanel/VBox/MapLabel.text = "MAP · M"
	_set_street_visible(true)
	_summoner.min_x = 40.0
	_summoner.max_x = _street.length() - 40.0
	if area_id != &"":
		_summoner.position = Vector2(_layout.center_of(_layout.place(area_id)), HubStreet.WALK_Y)
	_summoner.position.y = HubStreet.WALK_Y
	_snap_camera()


func _set_street_visible(on: bool) -> void:
	for node in [_street, _backdrop, _foreground]:
		node.visible = on


## While indoors, the minimap shows the summoner at the room's door.
func _street_x_of_room() -> float:
	return _layout.center_of(_layout.place(_room.area_id))


## GDD: built places play a short rebuild animation the first time the
## summoner walks past.
func _check_rebuilds() -> void:
	for front in _street.fronts:
		var block := front.block
		if block.is_place() and MetaProgress.has_area(block.area_id) and not MetaProgress.rebuilt_shown.has(block.area_id) \
				and absf(front.position.x - _summoner.position.x) < REBUILD_DISTANCE:
			MetaProgress.mark_rebuilt_shown(block.area_id)
			front.play_rebuild()


func _toggle_map() -> void:
	if _area_panel.visible or _choice_dialog.visible:
		return
	_map.visible = not _map.visible
	_map_strip.player_x = _minimap.player_x
	_map_strip.queue_redraw()


## Village map as an unrolled parchment scroll with wooden rollers
## (Chronicle 2026-12-24, tools/make_village_map_ui.py); a red wax seal in
## the corner closes it.
func _style_map() -> void:
	var paper := StyleBoxTexture.new()
	paper.texture = load("res://Sprites/UI/village_map/scroll.png")
	paper.texture_margin_left = 24.0
	paper.texture_margin_right = 24.0
	paper.texture_margin_top = 12.0
	paper.texture_margin_bottom = 12.0
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.content_margin_left = 44.0
	paper.content_margin_right = 44.0
	paper.content_margin_top = 22.0
	paper.content_margin_bottom = 18.0
	var panel: PanelContainer = $UI/Map/MapPanel
	panel.add_theme_stylebox_override(&"panel", paper)
	var title: Label = $UI/Map/MapPanel/VBox/Title
	title.text = "Village map · pick a place to travel there"
	title.add_theme_color_override(&"font_color", StreetStrip.INK)
	title.add_theme_constant_override(&"outline_size", 0)
	%MapClose.hide()
	var seal := TextureButton.new()
	seal.texture_normal = load("res://Sprites/UI/village_map/seal.png")
	seal.focus_mode = Control.FOCUS_NONE
	seal.tooltip_text = "Close"
	seal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	seal.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	seal.position += Vector2(14, -16)
	seal.pressed.connect(_toggle_map)
	title.add_child(seal)


## Fast travel (GDD): fade out and appear in front of the place, locked or not.
func _travel_to(block: StreetBlock) -> void:
	_map.hide()
	_fade_then(_enter_street.bind(block.area_id))


## Village top bar (Chronicle 2026-12-24, tools/make_village_hud.py): the
## place name on a village ribbon, the minimap on parchment in ink, Essence
## on a wooden sign hanging under it, the interact prompt on a paper tag with
## a key cap.
func _style_top_bar() -> void:
	var cream := Color("#fae8b4")
	var shade := Color(0, 0, 0, 0.6)
	# Place name ribbon.
	var ribbon := StyleBoxTexture.new()
	ribbon.texture = load("res://Sprites/UI/banners/x2/village.png")
	ribbon.texture_margin_left = 52.0
	ribbon.texture_margin_right = 52.0
	ribbon.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	ribbon.content_margin_left = 52.0
	ribbon.content_margin_right = 52.0
	ribbon.content_margin_top = 8.0
	ribbon.content_margin_bottom = 8.0
	var area_pill: PanelContainer = $UI/AreaPill
	area_pill.add_theme_stylebox_override(&"panel", ribbon)
	area_pill.offset_left = -180.0
	area_pill.offset_right = 180.0
	area_pill.offset_bottom = 52.0
	for label: Label in [_area_label]:
		label.add_theme_color_override(&"font_color", cream)
		label.add_theme_color_override(&"font_outline_color", shade)
		label.add_theme_constant_override(&"outline_size", 4)
	# Parchment minimap.
	var paper := _parchment_box()
	paper.set_content_margin_all(10.0)
	paper.content_margin_top = 6.0
	($UI/MinimapPanel as PanelContainer).add_theme_stylebox_override(&"panel", paper)
	var map_label: Label = $UI/MinimapPanel/VBox/MapLabel
	map_label.add_theme_color_override(&"font_color", Color("#6e5a3c"))
	map_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0))
	_minimap.ink = true
	# Essence on a wooden sign.
	var sign := StyleBoxTexture.new()
	sign.texture = load("res://Sprites/UI/village/sign.png")
	sign.texture_margin_left = 12.0
	sign.texture_margin_right = 12.0
	sign.texture_margin_top = 18.0
	sign.texture_margin_bottom = 8.0
	sign.content_margin_left = 16.0
	sign.content_margin_right = 16.0
	sign.content_margin_top = 16.0
	sign.content_margin_bottom = 6.0
	var essence_pill: PanelContainer = $UI/EssencePill
	essence_pill.add_theme_stylebox_override(&"panel", sign)
	essence_pill.offset_top = 82.0
	essence_pill.offset_bottom = 132.0
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 6)
	essence_pill.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load("res://Sprites/UI/icons/essence.png")
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)
	_essence_label.reparent(row, false)
	_essence_label.add_theme_color_override(&"font_color", cream)
	_essence_label.add_theme_color_override(&"font_outline_color", shade)
	_essence_label.add_theme_constant_override(&"outline_size", 4)
	# Interact prompt: paper tag with a key cap.
	var tag := _parchment_box()
	tag.content_margin_left = 8.0
	tag.content_margin_right = 12.0
	tag.content_margin_top = 5.0
	tag.content_margin_bottom = 5.0
	_prompt.add_theme_stylebox_override(&"panel", tag)
	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override(&"separation", 6)
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_child(prompt_row)
	_key_cap = Label.new()
	_key_cap.text = "F"
	_key_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cap := StyleBoxTexture.new()
	cap.texture = load("res://Sprites/UI/village/keycap.png")
	cap.set_texture_margin_all(8.0)
	cap.content_margin_left = 7.0
	cap.content_margin_right = 7.0
	cap.content_margin_top = 1.0
	cap.content_margin_bottom = 7.0
	_key_cap.add_theme_stylebox_override(&"normal", cap)
	_key_cap.add_theme_color_override(&"font_color", Color("#231814"))
	_key_cap.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0))
	prompt_row.add_child(_key_cap)
	_prompt_label.reparent(prompt_row, false)
	_prompt_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt_label.add_theme_color_override(&"font_color", Color("#231814"))
	_prompt_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0))


func _parchment_box() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/village/parchment.png")
	box.set_texture_margin_all(10.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return box


func _update_labels() -> void:
	_essence_label.text = "Essence %d" % MetaProgress.essence
	# GDD: first visit, the guide sends the player to pick a free leader.
	_guide_label.visible = not MetaProgress.has_starting_leader()
	_guide_label.text = "Walk east to the Summoner Altar hall, enter it and %s at the monolith to pick your free first leader." % ("tap Interact" if _touch else "press F")


## The colour wash: the street's (time of day) or the room's.
func _update_grade() -> void:
	_grade.visible = HubLighting.on()
	if not _grade.visible:
		return
	if _room:
		if not _room_grades.has(_room.area_id):
			_room_grades[_room.area_id] = HubLighting.room(&"grade", _room.area_id)
		_grade.material = _room_grades[_room.area_id]
	else:
		_grade.material = HubLighting.street(&"grade")
