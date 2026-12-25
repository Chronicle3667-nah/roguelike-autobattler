class_name HubRoom
extends Node2D
## An interior (GDD Hub page, indoor places and "Interior layouts"): Research
## Center, Builder House, Library and the Summoner Altar hall. Wider than the
## screen, so the camera side-scrolls with the summoner. One door, in the
## middle of the back wall: the summoner comes in there and the room spreads
## into a west wing and an east wing, each with stations and things to look
## at. A slower back-wall layer (arches, banners, lamps) scrolls behind the
## stations. Leaving is by the door or Back. The floor is the room's y 0 and
## the room spans x 0..width. Art: the indoor art pack
## (Sprites/Village/indoor, 2x pixels; animated strips of 6 frames at 8 a
## second), every piece standing on the floor centred on its station. F8
## (VillageArt) switches back to the older shape drawing. Spare floor is kept
## for stations of future features.

## One screen; rooms are wider (ROOM_WIDTHS).
const SCREEN_WIDTH := 1280.0
## Room width per area, in pixels (1.5 to 2 screens).
const ROOM_WIDTHS := {
	&"research_center": 2240.0,
	&"builder_house": 1920.0,
	&"library": 2560.0,
	&"summoner_altar": 2560.0,
}
const HEIGHT := 720.0
## Floor line, from the top of the screen.
const FLOOR_Y := 560.0
const REACH := 60.0
## How fast the back wall scrolls compared with the room (0 = fixed, 1 = with it).
const BACK_SPEED := 0.6
const WALL := Color(0.24, 0.2, 0.26)
const FLOOR := Color(0.36, 0.27, 0.19)
const OUTLINE := Color(0, 0, 0, 0.45)
const WOOD := Color(0.45, 0.31, 0.18)
const CANDLE := Color(1.0, 0.82, 0.45)
## Altar hall: statue x positions (one per leader, left to right: 2 in the
## west wing, 3 in the east) and the monolith right behind the door.
const STATUE_XS: Array[float] = [520.0, 820.0, 1720.0, 2000.0, 2280.0]
const MONOLITH_X := 1450.0
## Builder House: a station that shows what is built and what is left.
const VILLAGE_MODEL := &"village_model"
## Indoor art pack: its pictures, and the ones with an animated strip.
const ART := "res://Sprites/Village/indoor/"
const ART_NAMES: Array[String] = [
	"altar_alcove_empty", "altar_alcove_tablet", "altar_back", "altar_door", "altar_floor",
	"altar_monolith", "altar_pedestal", "altar_pedestal_earth", "altar_pedestal_earth_selected",
	"altar_pedestal_fire", "altar_pedestal_fire_selected", "altar_pedestal_thunder",
	"altar_pedestal_thunder_selected", "altar_pedestal_unlit", "altar_pedestal_water",
	"altar_pedestal_water_selected", "altar_pedestal_wind", "altar_pedestal_wind_selected",
	"builder_back", "builder_blueprint_table", "builder_door", "builder_floor", "builder_lumber",
	"builder_tool_rack", "builder_village_minis", "builder_village_model",
	"builder_village_model_base", "library_back", "library_candle_desk", "library_door",
	"library_floor", "library_librarian_table", "library_reading_nook", "library_shelf_capacity",
	"library_shelf_essence", "library_shelf_gold", "library_shelf_life", "library_shelf_rerolls",
	"research_back", "research_codex_shelves", "research_desk", "research_display_case_back",
	"research_display_case_glass", "research_door", "research_floor", "research_milestone_board",
	"research_milestone_board_lit", "research_milestone_lamps_lit", "research_specimen_jars_empty",
	"research_specimen_jars_full",
]
const ART_ANIMS: Array[String] = [
	"altar_alcove_tablet", "altar_back", "altar_monolith", "altar_pedestal_earth_selected",
	"altar_pedestal_fire_selected", "altar_pedestal_thunder_selected",
	"altar_pedestal_water_selected", "altar_pedestal_wind_selected", "builder_back",
	"builder_blueprint_table", "library_back", "library_candle_desk", "library_librarian_table",
	"library_reading_nook", "research_back", "research_desk", "research_specimen_jars_full",
]
## Milestone board: x of each element's lamp (Fire, Water, Wind, Earth,
## Thunder) from the board's left edge.
const BOARD_LAMPS_X: Array[float] = [36.0, 68.0, 100.0, 132.0, 164.0]
const STONE_SHADER := "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tfloat g = dot(c.rgb, vec3(0.3, 0.59, 0.11)) * 0.8 + 0.1;\n\tCOLOR = vec4(vec3(g), c.a);\n}"

var area_id: StringName
var display_name := ""
## This room's width (ROOM_WIDTHS; one screen if not listed).
var width := SCREEN_WIDTH
## The door, in the middle of the back wall.
var door_x := SCREEN_WIDTH / 2.0
## Stations: [{x, label, menu (StringName), arg}], x in room space.
var stations: Array[Dictionary] = []

var _statues: Array[Sprite2D] = []
var _statue_leaders: Array[LeaderData] = []
var _shown_unlocked := {}
var _beam := 0.0
var _beam_to := Vector2.ZERO
var _back: Node2D
var _specimen: Sprite2D
## In front of the specimen: the display case's glass.
var _front: Node2D
## Art pack layers: cast shadows on the floor, the furniture (lit by the
## room shader), light pools on the floor.
var _shadows: Node2D
var _furniture: Node2D
var _pools: Node2D
var _frame := -1
## The room's keeper (Indoor NPCs reference sheet), if it has one.
var npc: HubNpc
## The summoner's x in the room (the keeper turns to face them).
var player_x := 0.0:
	set(value):
		player_x = value
		if npc:
			npc.player_x = value

const SCHOLAR_LINES: PackedStringArray = [
	"Every monster you meet ends up in a jar here. Figuratively. Mostly.",
	"The milestone board lights up when you've seen a whole element. I've been staring at it for days.",
	"Fire monsters warm the jars. Water ones fog the glass. Fascinating, both.",
	"Bring me something new from the next run, would you?",
	"I named that one in the case myself. Don't ask what.",
]
## Loaded once, before drawing (a texture first loaded while drawing comes
## out as a white box in the Compatibility renderer).
static var _art := {}
static var _anims := {}


func _ready() -> void:
	# Back wall: drawn behind the room, scrolls slower (set_scroll).
	_back = Node2D.new()
	_back.show_behind_parent = true
	_back.draw.connect(_draw_back)
	add_child(_back)
	_shadows = Node2D.new()
	_shadows.draw.connect(_draw_shadows)
	add_child(_shadows)
	_furniture = Node2D.new()
	_furniture.draw.connect(_draw_furniture)
	add_child(_furniture)
	_pools = Node2D.new()
	add_child(_pools)
	_front = Node2D.new()
	_front.z_index = 1
	_front.draw.connect(_draw_front)
	add_child(_front)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_warm_art()


static func _warm_art() -> void:
	if not _art.is_empty():
		return
	for name in ART_NAMES:
		_art[name] = load(ART + name + ".png")
	for name in ART_ANIMS:
		_anims[name] = load(ART + "animated/" + name + "_anim.png")


func _use_art() -> bool:
	return VillageArt.use_pack()


## Draws a picture (its animation frame if it has one) standing on the floor
## centred on x, its bottom `lift` above the floor. `part` (0..1) keeps only
## that much of it from the left.
func _art_at(canvas: CanvasItem, name: String, x: float, lift := 0.0, part := 1.0) -> void:
	var picture: Texture2D = _anims.get(name, _art.get(name))
	if picture == null:
		return
	var frames := VillageArt.FRAMES if _anims.has(name) else 1
	var size := Vector2(picture.get_width() / float(frames), picture.get_height())
	var shown := Vector2(roundf(size.x * part), size.y)
	var at := Vector2(x - size.x / 2.0, -lift - size.y)
	var frame := VillageArt.frame() if frames > 1 else 0
	canvas.draw_texture_rect_region(picture, Rect2(at, shown), Rect2(Vector2(size.x * frame, 0), shown))


func _process(_delta: float) -> void:
	if _use_art() and VillageArt.frame() != _frame:
		_frame = VillageArt.frame()
		_furniture.queue_redraw()
		_back.queue_redraw()


func setup(id: StringName, title: String) -> void:
	area_id = id
	display_name = title
	width = ROOM_WIDTHS.get(id, SCREEN_WIDTH)
	door_x = width / 2.0
	stations.clear()
	for statue in _statues:
		statue.queue_free()
	_statues.clear()
	if _specimen:
		_specimen.queue_free()
		_specimen = null
	if npc:
		npc.queue_free()
		npc = null
	match id:
		MetaProgress.AREA_RESEARCH_CENTER:
			stations.append({"x": 800.0, "label": "Research desk", "menu": id})
			stations.append({"x": 1500.0, "label": "Codex shelves", "menu": id})
			# The Scholar only chats; the desk stays the station.
			_make_npc("scholar", "Scholar", 950.0, SCHOLAR_LINES)
			stations.append({"x": 950.0, "label": "Talk to the Scholar", "talk": true})
			_make_specimen()
		MetaProgress.AREA_BUILDER_HOUSE:
			# The Builder is the station; the blueprint table is look-only.
			_make_npc("builder", "Builder", 750.0)
			stations.append({"x": 750.0, "label": "Talk to the Builder", "menu": id, "talk": true})
			stations.append({"x": 1330.0, "label": "Village model", "menu": VILLAGE_MODEL})
		MetaProgress.AREA_LIBRARY:
			# GDD: the Librarian (beside their table by the door) opens the
			# full perk menu; the shelves (one per perk group) open their
			# perk; the lectern in the west nook holds the icon legend.
			_make_npc("librarian", "Librarian", 1550.0)
			stations.append({"x": 1550.0, "label": "Talk to the Librarian", "menu": id, "arg": &"", "talk": true})
			var shelves := [[720.0, "Life", MetaProgress.PERK_EXTRA_LIFE], [1000.0, "Capacity", MetaProgress.PERK_FORGE_CAPACITY], [1760.0, "Rerolls", MetaProgress.PERK_MUTATION_REROLL], [1990.0, "Gold", MetaProgress.PERK_FAIR_PRICE], [2220.0, "Essence", MetaProgress.PERK_ESSENCE_BONUS]]
			for shelf in shelves:
				stations.append({"x": shelf[0], "label": "%s shelf" % shelf[1], "menu": id, "arg": shelf[2]})
			stations.append({"x": 230.0, "label": "Icon legend", "menu": id, "arg": LibraryMenu.LEGEND})
		MetaProgress.AREA_SUMMONER_ALTAR:
			# Statues are decoration; the monolith opens the leader menu.
			stations.append({"x": MONOLITH_X, "label": "Monolith: leaders", "menu": id})
			_make_statues()
	refresh()


func _make_npc(id: String, title: String, x: float, flavour: PackedStringArray = []) -> void:
	npc = HubNpc.new()
	npc.setup(id, title, flavour)
	# On the walking line, so the summoner meets them face to face.
	npc.position = Vector2(x, HubStreet.WALK_Y - 6.0)
	npc.player_x = player_x
	# In front of the furniture, behind the front layer.
	add_child(npc)
	move_child(npc, _furniture.get_index() + 1)


## Redraws every layer (after the art set or the time of day changes).
func refresh() -> void:
	queue_redraw()
	_back.queue_redraw()
	_front.queue_redraw()
	_furniture.queue_redraw()
	_shadows.queue_redraw()
	_apply_lighting()


## Art pack: the room's shaders and floor light pools (HubLighting).
func _apply_lighting() -> void:
	var on := HubLighting.on() and _art_room() != ""
	_back.material = HubLighting.room(&"wall", area_id) if on else null
	_furniture.material = HubLighting.room(&"furniture", area_id) if on else null
	_shadows.material = HubLighting.room(&"shadow", area_id) if on else null
	_shadows.visible = on
	if npc:
		npc.material = _furniture.material
	for pool in _pools.get_children():
		pool.queue_free()
	if not on:
		return
	var warm := Color(1.0, 0.78, 0.36, 0.30)
	match area_id:
		MetaProgress.AREA_BUILDER_HOUSE:
			_pools.add_child(HubLighting.pool(Vector2(560 + 88, 12), warm))
		MetaProgress.AREA_LIBRARY:
			for x in [240.0 - 106.0, 1440.0 + 48.0, 2440.0]:
				_pools.add_child(HubLighting.pool(Vector2(x, 8), warm))
		MetaProgress.AREA_RESEARCH_CENTER:
			if not MetaProgress.seen_monsters.is_empty():
				_pools.add_child(HubLighting.pool(Vector2(320, 10), Color(0.4, 0.9, 0.6, 0.28)))
			_pools.add_child(HubLighting.pool(Vector2(800 + 46, 10), Color(0.47, 0.88, 0.91, 0.30)))
		MetaProgress.AREA_SUMMONER_ALTAR:
			var violet := Color(0.74, 0.42, 1.0, 0.42)
			_pools.add_child(HubLighting.pool(Vector2(MONOLITH_X, 12), violet))
			_pools.add_child(HubLighting.pool(Vector2(MONOLITH_X, -216), violet, Vector2(1.6, 1.6)))
			for i in _statues.size():
				if MetaProgress.selected_leader == _statue_leaders[i].id and _shown_unlocked.get(_statue_leaders[i].id, false):
					_pools.add_child(HubLighting.pool(Vector2(STATUE_XS[i], 8), Color(1.0, 0.82, 0.34, 0.36)))


## Back wall offset for the camera's room x (its left edge, 0 at the west
## wall): moving it along with part of the scroll makes it look farther away.
func set_scroll(left_edge: float) -> void:
	if _back:
		_back.position.x = left_edge * (1.0 - BACK_SPEED)


## Stations as interact targets in world space (the room's position added).
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.append({"x": position.x + door_x, "top": position.y - 150.0, "label": "Leave", "id": &"leave", "reach": REACH})
	for station in stations:
		var target := station.duplicate()
		target["x"] = position.x + station.x
		target["top"] = position.y - (360.0 if area_id == MetaProgress.AREA_SUMMONER_ALTAR else 170.0)
		target["id"] = &"station"
		target["reach"] = REACH
		result.append(target)
	return result


## Altar hall: one statue of each leader's base form on a pedestal; grey
## stone while locked, in colour (bobbing idle) once unlocked.
func _make_statues() -> void:
	for statue in _statues:
		statue.queue_free()
	_statues.clear()
	_statue_leaders.clear()
	var stone := ShaderMaterial.new()
	stone.shader = Shader.new()
	stone.shader.code = STONE_SHADER
	for i in mini(GameData.leaders.size(), STATUE_XS.size()):
		var leader := GameData.leaders[i]
		var statue := Sprite2D.new()
		statue.texture = leader.base_form.monster.sprite
		statue.scale = Vector2.ONE * 3.0
		statue.position = Vector2(STATUE_XS[i], -90.0 - 48.0)
		statue.set_meta(&"stone", stone)
		add_child(statue)
		_statues.append(statue)
		_statue_leaders.append(leader)
		_shown_unlocked[leader.id] = MetaProgress.unlocked_leaders.has(leader.id)
		_style_statue(i)
	var tween := create_tween().set_loops()
	tween.tween_method(func(t: float) -> void:
		for i in _statues.size():
			if _shown_unlocked.get(_statue_leaders[i].id, false):
				_statues[i].position.y = -138.0 - absf(sin(t + i)) * 4.0, 0.0, TAU, 2.4)


func _style_statue(index: int) -> void:
	var unlocked: bool = _shown_unlocked[_statue_leaders[index].id]
	_statues[index].material = null if unlocked else _statues[index].get_meta(&"stone")


## After the leader menu closes: each newly unlocked leader gets a short
## cutscene, a beam of light on its stone statue that brings it to life.
func refresh_statues() -> void:
	for i in _statues.size():
		var leader := _statue_leaders[i]
		if MetaProgress.unlocked_leaders.has(leader.id) and not _shown_unlocked[leader.id]:
			_beam_to = _statues[i].position
			# Light comes down, the stone turns to colour at its brightest,
			# then the light fades and the idle animation starts.
			var tween := create_tween()
			tween.tween_method(func(value: float) -> void:
				_beam = value
				queue_redraw()
				_front.queue_redraw(), 0.0, 1.0, 0.8)
			tween.tween_callback(func() -> void:
				_shown_unlocked[leader.id] = true
				_style_statue(i)
				refresh())
			tween.tween_method(func(value: float) -> void:
				_beam = value
				queue_redraw()
				_front.queue_redraw(), 1.0, 0.0, 0.7)
	refresh()


## Room name for the art pack's file names.
func _art_room() -> String:
	match area_id:
		MetaProgress.AREA_RESEARCH_CENTER:
			return "research"
		MetaProgress.AREA_BUILDER_HOUSE:
			return "builder"
		MetaProgress.AREA_LIBRARY:
			return "library"
		MetaProgress.AREA_SUMMONER_ALTAR:
			return "altar"
	return ""


func _draw() -> void:
	if _use_art() and _art_room() != "":
		_draw_art()
		return
	_draw_wall_trim(_wall_color())
	draw_rect(Rect2(0, 0, width, HEIGHT - FLOOR_Y), FLOOR)
	draw_rect(Rect2(0, 0, width, 6), FLOOR.darkened(0.35))
	# Door back to the street, in the middle of the back wall.
	draw_rect(Rect2(door_x - 34, -130, 68, 130), Color(0.1, 0.07, 0.05))
	draw_circle(Vector2(door_x, -130), 34.0, Color(0.1, 0.07, 0.05))
	match area_id:
		MetaProgress.AREA_RESEARCH_CENTER:
			_draw_research()
		MetaProgress.AREA_BUILDER_HOUSE:
			_draw_builder()
		MetaProgress.AREA_LIBRARY:
			_draw_library()
		MetaProgress.AREA_SUMMONER_ALTAR:
			_draw_altar()


func _wall_color() -> Color:
	return WALL if area_id != MetaProgress.AREA_SUMMONER_ALTAR else Color(0.17, 0.14, 0.24)


## Back wall layer: the wall colour, tall arches with windows, banners and
## hanging lamps. Wider than the room so it covers the screen while offset.
func _draw_back() -> void:
	if _use_art() and _art_room() != "":
		# Back walls are too wide for one texture as a side-by-side strip, so
		# their 6 frames are stacked top to bottom.
		var wall_art: Texture2D = _anims[_art_room() + "_back"]
		var size := Vector2(wall_art.get_width(), wall_art.get_height() / float(VillageArt.FRAMES))
		_back.draw_texture_rect_region(wall_art, Rect2(Vector2(-400, -FLOOR_Y), size), Rect2(Vector2(0, size.y * VillageArt.frame()), size))
		return
	var wall := _wall_color()
	_back.draw_rect(Rect2(-400, -FLOOR_Y, width + 800, FLOOR_Y), wall)
	var banner_colors := [Color(0.55, 0.2, 0.25), Color(0.2, 0.35, 0.55), Color(0.45, 0.32, 0.6)]
	var x := 180.0
	var i := 0
	while x < width + 200.0:
		# Arch with a window.
		var arch := Rect2(x - 70, -470, 140, 300)
		_back.draw_rect(arch, wall.darkened(0.22))
		_back.draw_circle(Vector2(x, -470), 70.0, wall.darkened(0.22))
		_back.draw_rect(Rect2(x - 40, -440, 80, 170), Color(0.35, 0.45, 0.62, 0.5))
		_back.draw_circle(Vector2(x, -440), 40.0, Color(0.35, 0.45, 0.62, 0.5))
		# Banner and a hanging lamp between arches.
		var mid := x + 200.0
		_back.draw_colored_polygon(PackedVector2Array([Vector2(mid - 26, -500), Vector2(mid + 26, -500), Vector2(mid + 26, -360), Vector2(mid, -380), Vector2(mid - 26, -360)]), banner_colors[i % banner_colors.size()])
		_back.draw_line(Vector2(mid + 100, -FLOOR_Y), Vector2(mid + 100, -330), Color(0, 0, 0, 0.5), 2.0)
		_back.draw_circle(Vector2(mid + 100, -322), 10.0, CANDLE.darkened(0.1))
		_back.draw_circle(Vector2(mid + 100, -322), 22.0, Color(CANDLE, 0.15))
		x += 400.0
		i += 1


## Pillars and a skirting board in front of the back wall.
func _draw_wall_trim(wall: Color) -> void:
	draw_rect(Rect2(0, -40, width, 40), wall.darkened(0.25))
	var x := 120.0
	while x < width:
		if absf(x - door_x) > 120.0:
			draw_rect(Rect2(x - 16, -FLOOR_Y, 32, FLOOR_Y), wall.darkened(0.3))
		x += 400.0


func _box(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
	draw_rect(rect, OUTLINE, false, 3.0)


## West: specimen jars (fill as more monsters are seen), the last seen
## monster on a display stand, the research desk. East: codex shelves and the
## milestone board (one lamp per element, lit when its codex is complete).
func _draw_research() -> void:
	var seen := float(MetaProgress.seen_monsters.size())
	var total := float(maxi(1, GameData.monsters.size()))
	for i in 6:
		var jar := Rect2(170 + i * 50, -70 - (i % 2) * 16, 36, 70 + (i % 2) * 16)
		_box(jar, Color(0.25, 0.3, 0.32, 0.8))
		var fill := clampf(seen / total * 6.0 - i, 0.0, 1.0)
		if fill > 0.0:
			draw_rect(Rect2(jar.position.x + 4, jar.end.y - 4 - (jar.size.y - 8) * fill, jar.size.x - 8, (jar.size.y - 8) * fill), Color(0.35, 0.75, 0.6, 0.85))
	# Display stand for the last monster seen.
	_box(Rect2(500, -60, 90, 60), Color(0.43, 0.38, 0.35))
	draw_rect(Rect2(505, -170, 80, 110), Color(0.7, 0.85, 0.95, 0.18))
	draw_rect(Rect2(505, -170, 80, 110), Color(0.7, 0.85, 0.95, 0.5), false, 2.0)
	var desk := 800.0
	_box(Rect2(desk - 80, -90, 160, 90), WOOD)
	_box(Rect2(desk - 50, -120, 50, 30), Color(0.85, 0.85, 0.75))
	draw_circle(Vector2(desk + 50, -108), 14.0, Color(0.5, 0.8, 0.9))
	for i in 5:
		_shelf(1300.0 + i * 100.0, 90.0, 300.0, [Color(0.6, 0.3, 0.3), Color(0.3, 0.5, 0.4), Color(0.3, 0.4, 0.65), Color(0.7, 0.6, 0.3)])
	# Milestone board.
	var board := Rect2(1880, -330, 200, 150)
	_box(board, WOOD.darkened(0.2))
	_box(Rect2(1975, -180, 10, 180), WOOD.darkened(0.3))
	var elements: Array = GameEnums.Element.values()
	for i in elements.size():
		var element: int = elements[i]
		var at := Vector2(board.position.x + 28 + i * (144.0 / maxf(1, elements.size() - 1)), board.get_center().y)
		var lit := _element_complete(element)
		var color := GameEnums.element_color(element)
		draw_circle(at, 13.0, color if lit else color.darkened(0.7))
		if lit:
			draw_circle(at, 22.0, Color(color, 0.25))


func _element_complete(element: int) -> bool:
	var line := GameData.monsters.filter(func(m: MonsterData) -> bool: return m.summonable and m.element == element)
	return not line.is_empty() and line.all(func(m: MonsterData) -> bool: return MetaProgress.seen_monsters.has(m.id))


## The last monster seen, standing in the display case (bobbing slightly).
func _make_specimen() -> void:
	if MetaProgress.seen_monsters.is_empty():
		return
	var monster := GameData.monster_by_id(MetaProgress.seen_monsters.back())
	if monster == null or monster.sprite == null:
		return
	_specimen = Sprite2D.new()
	_specimen.texture = monster.sprite
	_specimen.scale = Vector2.ONE * 2.5
	_specimen.position = Vector2(545, -110)
	add_child(_specimen)


func _shelf(x: float, shelf_width: float, height: float, colors: Array) -> void:
	_box(Rect2(x - shelf_width / 2.0, -height, shelf_width, height), WOOD)
	var rows := int(height / 60.0)
	for r in rows:
		var y := -height + 12 + r * 60.0
		for b in int(shelf_width / 18.0) - 1:
			draw_rect(Rect2(x - shelf_width / 2.0 + 10 + b * 18, y, 14, 44), colors[(b + r) % colors.size()])
		draw_rect(Rect2(x - shelf_width / 2.0, y + 44, shelf_width, 6), WOOD.darkened(0.3))


## West: lumber and the blueprint table. East: the village model (one little
## building per rebuilt area) and the tool rack.
func _draw_builder() -> void:
	for i in 4:
		_box(Rect2(130, -24 - i * 24, 220, 22), WOOD.lightened(0.1))
	var table := 560.0
	_box(Rect2(table - 140, -100, 280, 100), WOOD)
	_box(Rect2(table - 125, -124, 250, 28), Color(0.28, 0.45, 0.7))
	for i in 8:
		draw_rect(Rect2(table - 115 + i * 29, -120 + (i % 3) * 4, 20, 18 - (i % 3) * 4), Color(0.85, 0.9, 1.0, 0.8))
	# Village model: a green base with a building per area; rebuilt ones in
	# colour, still-ruined ones as grey outlines.
	var model := 1330.0
	_box(Rect2(model - 200, -90, 400, 90), WOOD.darkened(0.1))
	_box(Rect2(model - 190, -110, 380, 22), Color(0.35, 0.5, 0.3))
	var areas := _model_areas()
	for i in areas.size():
		var built: bool = MetaProgress.has_area(areas[i])
		var rect := Rect2(model - 180 + i * (360.0 / areas.size()), -150 - (i % 3) * 10, 360.0 / areas.size() - 8, 40 + (i % 3) * 10)
		if built:
			_box(rect, Color(0.62, 0.5, 0.4).lerp(Color(0.5, 0.55, 0.75), float(i % 2)))
		else:
			draw_rect(rect, Color(0.7, 0.7, 0.7, 0.5), false, 2.0)
	# Tool rack.
	_box(Rect2(1660, -200, 120, 200), WOOD.darkened(0.15))
	for i in 4:
		draw_line(Vector2(1670, -180 + i * 45), Vector2(1770, -180 + i * 45), Color(0.6, 0.6, 0.62), 4.0)


## Places on the street that can be (re)built, in street order.
static func _model_areas() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in [MetaProgress.AREA_BUILDER_HOUSE, MetaProgress.AREA_LIBRARY, MetaProgress.AREA_RESEARCH_CENTER, MetaProgress.AREA_GATE, MetaProgress.AREA_SUMMONER_ALTAR, MetaProgress.AREA_BLACKSMITH, MetaProgress.AREA_SHOP]:
		result.append(id)
	return result


## West: reading nook with the legend lectern, Life and Capacity shelves.
## By the door: the librarian's table. East: Rerolls, Gold and Essence
## shelves, then a candle-lit desk (kept for future lore or tutorials).
func _draw_library() -> void:
	var colors := {MetaProgress.PERK_EXTRA_LIFE: Color(0.8, 0.3, 0.35), MetaProgress.PERK_FORGE_CAPACITY: Color(0.4, 0.6, 0.85), MetaProgress.PERK_MUTATION_REROLL: Color(0.7, 0.5, 0.95), MetaProgress.PERK_FAIR_PRICE: Color(0.95, 0.78, 0.3), MetaProgress.PERK_ESSENCE_BONUS: Color(0.6, 0.85, 1.0)}
	for station in stations:
		var arg: Variant = station.get("arg")
		if colors.has(arg):
			_shelf(station.x, 140.0, 320.0, [colors[arg], Color(0.5, 0.4, 0.3)])
	# Reading nook: rug, armchair, the lectern with the open legend book, candles.
	draw_rect(Rect2(90, -6, 300, 6), Color(0.55, 0.25, 0.25))
	_box(Rect2(300, -80, 70, 80), Color(0.5, 0.25, 0.3))
	_box(Rect2(215, -110, 30, 110), WOOD)
	_box(Rect2(190, -130, 80, 24), WOOD.lightened(0.1))
	draw_rect(Rect2(198, -142, 64, 14), Color(0.92, 0.88, 0.75))
	_candle(Vector2(130, -60))
	# Librarian's table by the door.
	_box(Rect2(1380, -80, 130, 80), WOOD)
	_box(Rect2(1395, -104, 40, 24), Color(0.6, 0.3, 0.3))
	_box(Rect2(1440, -96, 50, 16), Color(0.92, 0.88, 0.75))
	_candle(Vector2(1495, -80))
	# Candle-lit desk at the far east end.
	_box(Rect2(2380, -86, 120, 86), WOOD.darkened(0.1))
	_candle(Vector2(2400, -86))
	_candle(Vector2(2480, -86))


func _candle(at: Vector2) -> void:
	draw_rect(Rect2(at.x - 4, at.y - 18, 8, 18), Color(0.95, 0.92, 0.82))
	draw_circle(at + Vector2(0, -24), 5.0, CANDLE)
	draw_circle(at + Vector2(0, -24), 16.0, Color(CANDLE, 0.2))


func _draw_altar() -> void:
	# West alcove: Ascension records (past runs) on a stone tablet.
	_box(Rect2(120, -260, 180, 260), Color(0.13, 0.11, 0.18))
	_box(Rect2(160, -200, 100, 140), Color(0.45, 0.42, 0.5))
	for i in 5:
		draw_line(Vector2(175, -180 + i * 24), Vector2(245, -180 + i * 24), Color(0.25, 0.22, 0.3), 3.0)
	# East alcove: an empty pedestal kept for future leaders.
	_box(Rect2(2360, -260, 180, 260), Color(0.13, 0.11, 0.18))
	_box(Rect2(2390, -90, 120, 90), Color(0.43, 0.38, 0.35, 0.7))
	for i in _statues.size():
		var x := STATUE_XS[i]
		_box(Rect2(x - 60, -90, 120, 90), Color(0.43, 0.38, 0.35))
		# The selected leader's pedestal glows.
		if MetaProgress.selected_leader == _statue_leaders[i].id:
			draw_rect(Rect2(x - 66, -96, 132, 96), Color(1.0, 0.85, 0.4, 0.28))
			draw_rect(Rect2(x - 60, -90, 120, 90), Color("#f2c14e"), false, 4.0)
			draw_circle(Vector2(x, -4), 70.0, Color(1.0, 0.85, 0.4, 0.12))
	# The glowing monolith.
	var glow := Color(0.7, 0.42, 1.0, 0.25)
	draw_circle(Vector2(MONOLITH_X, -160), 150.0, glow)
	draw_colored_polygon(PackedVector2Array([Vector2(MONOLITH_X - 50, 0), Vector2(MONOLITH_X - 32, -310), Vector2(MONOLITH_X + 32, -310), Vector2(MONOLITH_X + 50, 0)]), Color(0.23, 0.2, 0.31))
	draw_polyline(PackedVector2Array([Vector2(MONOLITH_X - 50, 0), Vector2(MONOLITH_X - 32, -310), Vector2(MONOLITH_X + 32, -310), Vector2(MONOLITH_X + 50, 0)]), Color(0.55, 0.42, 0.75), 3.0)
	draw_circle(Vector2(MONOLITH_X, -200), 16.0, Color(0.85, 0.7, 1.0))
	# Unlock cutscene: a beam of light shines down on the statue.
	if _beam > 0.0:
		var width := 90.0 * _beam + 20.0
		draw_rect(Rect2(_beam_to.x - width / 2.0, -FLOOR_Y, width, FLOOR_Y - 90.0), Color(1.0, 0.95, 0.75, 0.55 * _beam))
		draw_circle(_beam_to, 80.0 * _beam, Color(1.0, 0.95, 0.8, 0.5 * _beam))


## The art pack's room: floor band, the door (on the room, so it stays with
## the Leave prompt while the wall scrolls behind) and the furniture.
func _draw_art() -> void:
	draw_texture_rect(_art[_art_room() + "_floor"], Rect2(0, 0, width, HEIGHT - FLOOR_Y), true)


## Art pack furniture: everything standing on the floor, the door included.
func _draw_furniture() -> void:
	if not _use_art() or _art_room() == "":
		return
	_art_at(_furniture, _art_room() + "_door", door_x)
	match area_id:
		MetaProgress.AREA_BUILDER_HOUSE:
			_art_at(_furniture, "builder_lumber", 240.0)
			_art_at(_furniture, "builder_blueprint_table", 560.0)
			_art_at(_furniture, "builder_tool_rack", 1720.0)
			# Village model: the base, then each landmark built or in ruins
			# (48 x 48 cells: one column per place, row 0 built, row 1 ruined).
			var model := 1330.0
			_art_at(_furniture, "builder_village_model_base", model)
			var minis: Texture2D = _art["builder_village_minis"]
			var areas := _model_areas()
			for i in areas.size():
				var row := 0 if MetaProgress.has_area(areas[i]) else 1
				_furniture.draw_texture_rect_region(minis, Rect2(model - 200 + 24 + i * 50, -150 + 8, 48, 48), Rect2(i * 48, row * 48, 48, 48))
		MetaProgress.AREA_LIBRARY:
			_art_at(_furniture, "library_reading_nook", 240.0)
			var shelves := {MetaProgress.PERK_EXTRA_LIFE: "life", MetaProgress.PERK_FORGE_CAPACITY: "capacity", MetaProgress.PERK_MUTATION_REROLL: "rerolls", MetaProgress.PERK_FAIR_PRICE: "gold", MetaProgress.PERK_ESSENCE_BONUS: "essence"}
			for station in stations:
				var arg: Variant = station.get("arg")
				if shelves.has(arg):
					_art_at(_furniture, "library_shelf_" + shelves[arg], station.x)
			_art_at(_furniture, "library_librarian_table", 1440.0)
			_art_at(_furniture, "library_candle_desk", 2440.0)
		MetaProgress.AREA_RESEARCH_CENTER:
			# Specimen jars: six, filling one by one as more monsters are seen.
			var seen := float(MetaProgress.seen_monsters.size())
			var total := float(maxi(1, GameData.monsters.size()))
			var full := clampi(ceili(seen / total * 6.0), 0, 6)
			_art_at(_furniture, "research_specimen_jars_empty", 320.0)
			if full > 0:
				_art_at(_furniture, "research_specimen_jars_full", 320.0, 0.0, full / 6.0)
			_art_at(_furniture, "research_display_case_back", 545.0)
			_art_at(_furniture, "research_desk", 800.0)
			_art_at(_furniture, "research_codex_shelves", 1500.0)
			# Milestone board: one lamp per element, lit when its codex is complete.
			var board := Vector2(1880, -330)
			_furniture.draw_texture(_art["research_milestone_board"], board)
			var lamps: Texture2D = _art["research_milestone_lamps_lit"]
			for i in BOARD_LAMPS_X.size():
				if _element_complete(i):
					_furniture.draw_texture_rect_region(lamps, Rect2(board + Vector2(BOARD_LAMPS_X[i] - 20, 88 - 20), Vector2(40, 40)), Rect2(i * 40, 0, 40, 40))
		MetaProgress.AREA_SUMMONER_ALTAR:
			_art_at(_furniture, "altar_alcove_tablet", 210.0)
			_art_at(_furniture, "altar_alcove_empty", 2450.0)
			_art_at(_furniture, "altar_monolith", MONOLITH_X)
			# Pedestals: dark while the leader is locked, its element once
			# unlocked, and glowing (animated) for the selected leader.
			for i in _statues.size():
				var leader := _statue_leaders[i]
				var element: String = GameEnums.Element.keys()[leader.element].to_lower()
				var pedestal := "altar_pedestal_unlit"
				if _shown_unlocked.get(leader.id, false):
					pedestal = "altar_pedestal_" + element
					if MetaProgress.selected_leader == leader.id:
						pedestal += "_selected"
				_art_at(_furniture, pedestal, STATUE_XS[i])


## The display case's glass, in front of the monster standing in it.
func _draw_front() -> void:
	if _use_art() and area_id == MetaProgress.AREA_RESEARCH_CENTER:
		_art_at(_front, "research_display_case_glass", 545.0)
	if _use_art():
		_draw_beam(_front)


## Unlock cutscene: a beam of light shines down on the statue.
func _draw_beam(canvas: CanvasItem) -> void:
	if _beam > 0.0:
		var beam_width := 90.0 * _beam + 20.0
		canvas.draw_rect(Rect2(_beam_to.x - beam_width / 2.0, -FLOOR_Y, beam_width, FLOOR_Y - 90.0), Color(1.0, 0.95, 0.75, 0.55 * _beam))
		canvas.draw_circle(_beam_to, 80.0 * _beam, Color(1.0, 0.95, 0.8, 0.5 * _beam))


## Art pack: the still pictures of the furniture standing on the floor, by x
## (for their cast shadows).
func _pieces() -> Array:
	var room := _art_room()
	var result := [[room + "_door", door_x]]
	match area_id:
		MetaProgress.AREA_BUILDER_HOUSE:
			result.append_array([["builder_lumber", 240.0], ["builder_blueprint_table", 560.0], ["builder_village_model_base", 1330.0], ["builder_tool_rack", 1720.0]])
		MetaProgress.AREA_LIBRARY:
			result.append_array([["library_reading_nook", 240.0], ["library_librarian_table", 1440.0], ["library_candle_desk", 2440.0]])
			for x in [720.0, 1000.0, 1760.0, 1990.0, 2220.0]:
				result.append(["library_shelf_life", x])
		MetaProgress.AREA_RESEARCH_CENTER:
			result.append_array([["research_specimen_jars_empty", 320.0], ["research_display_case_back", 545.0], ["research_desk", 800.0], ["research_codex_shelves", 1500.0], ["research_milestone_board", 1980.0]])
		MetaProgress.AREA_SUMMONER_ALTAR:
			result.append_array([["altar_alcove_tablet", 210.0], ["altar_monolith", MONOLITH_X], ["altar_alcove_empty", 2450.0]])
			for x in STATUE_XS.slice(0, _statues.size()):
				result.append(["altar_pedestal", x])
	return result


func _draw_shadows() -> void:
	if not _use_art() or _art_room() == "":
		return
	for piece in _pieces():
		HubLighting.draw_shadow(_shadows, _art.get(piece[0]), Vector2(piece[1], 0), HubLighting.SHADOW_ROOM)
