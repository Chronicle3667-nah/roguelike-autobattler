class_name HubRoom
extends Node2D
## A one-screen interior (GDD Hub page, indoor places): Research Center,
## Builder House, Library and the Summoner Altar hall. The summoner walks in
## from the door (west side), walks to a station and presses F to open its
## menu; leaving is by the door or Back. The floor is the room's y 0 and the
## room spans x 0..WIDTH. Placeholder drawing until interior art exists.

const WIDTH := 1280.0
const HEIGHT := 720.0
## Floor line, from the top of the screen.
const FLOOR_Y := 560.0
const DOOR_X := 110.0
const REACH := 60.0
const WALL := Color(0.24, 0.2, 0.26)
const FLOOR := Color(0.36, 0.27, 0.19)
const OUTLINE := Color(0, 0, 0, 0.45)
const WOOD := Color(0.45, 0.31, 0.18)
## Altar hall: statue x positions (one per leader, left to right) and the monolith.
const STATUE_XS: Array[float] = [270.0, 430.0, 850.0, 1010.0, 1170.0]
const MONOLITH_X := 640.0
const STONE_SHADER := "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tfloat g = dot(c.rgb, vec3(0.3, 0.59, 0.11)) * 0.8 + 0.1;\n\tCOLOR = vec4(vec3(g), c.a);\n}"

var area_id: StringName
var display_name := ""
## Stations: [{x, label, menu (StringName), arg}], x in room space.
var stations: Array[Dictionary] = []

var _statues: Array[Sprite2D] = []
var _statue_leaders: Array[LeaderData] = []
var _shown_unlocked := {}
var _beam := 0.0
var _beam_to := Vector2.ZERO


func setup(id: StringName, title: String) -> void:
	area_id = id
	display_name = title
	stations.clear()
	match id:
		MetaProgress.AREA_RESEARCH_CENTER:
			stations.append({"x": 520.0, "label": "Research desk", "menu": id})
			stations.append({"x": 960.0, "label": "Codex shelves", "menu": id})
		MetaProgress.AREA_BUILDER_HOUSE:
			stations.append({"x": 700.0, "label": "Blueprint table", "menu": id})
		MetaProgress.AREA_LIBRARY:
			# GDD: one shelf of perk books per perk group.
			var shelves := [["Life", MetaProgress.PERK_EXTRA_LIFE], ["Capacity", MetaProgress.PERK_FORGE_CAPACITY], ["Rerolls", MetaProgress.PERK_MUTATION_REROLL], ["Gold", MetaProgress.PERK_FAIR_PRICE], ["Essence", MetaProgress.PERK_ESSENCE_BONUS]]
			for i in shelves.size():
				stations.append({"x": 330.0 + i * 190.0, "label": "%s shelf" % shelves[i][0], "menu": id, "arg": shelves[i][1]})
		MetaProgress.AREA_SUMMONER_ALTAR:
			# Statues are decoration; the monolith opens the leader menu.
			stations.append({"x": MONOLITH_X, "label": "Monolith: leaders", "menu": id})
			_make_statues()
	queue_redraw()


## Stations as interact targets in world space (the room's position added).
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.append({"x": position.x + DOOR_X, "top": position.y - 150.0, "label": "Leave", "id": &"leave", "reach": REACH})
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
				queue_redraw(), 0.0, 1.0, 0.8)
			tween.tween_callback(func() -> void:
				_shown_unlocked[leader.id] = true
				_style_statue(i))
			tween.tween_method(func(value: float) -> void:
				_beam = value
				queue_redraw(), 1.0, 0.0, 0.7)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, -FLOOR_Y, WIDTH, FLOOR_Y), WALL if area_id != MetaProgress.AREA_SUMMONER_ALTAR else Color(0.17, 0.14, 0.24))
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT - FLOOR_Y), FLOOR)
	draw_rect(Rect2(0, 0, WIDTH, 6), FLOOR.darkened(0.35))
	# Door back to the street.
	draw_rect(Rect2(DOOR_X - 34, -130, 68, 130), Color(0.1, 0.07, 0.05))
	draw_circle(Vector2(DOOR_X, -130), 34.0, Color(0.1, 0.07, 0.05))
	match area_id:
		MetaProgress.AREA_RESEARCH_CENTER:
			_draw_research()
		MetaProgress.AREA_BUILDER_HOUSE:
			_draw_builder()
		MetaProgress.AREA_LIBRARY:
			_draw_library()
		MetaProgress.AREA_SUMMONER_ALTAR:
			_draw_altar()


func _box(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
	draw_rect(rect, OUTLINE, false, 3.0)


func _shelf(x: float, width: float, height: float, colors: Array) -> void:
	_box(Rect2(x - width / 2.0, -height, width, height), WOOD)
	var rows := int(height / 60.0)
	for r in rows:
		var y := -height + 12 + r * 60.0
		for b in int(width / 18.0) - 1:
			draw_rect(Rect2(x - width / 2.0 + 10 + b * 18, y, 14, 44), colors[(b + r) % colors.size()])
		draw_rect(Rect2(x - width / 2.0, y + 44, width, 6), WOOD.darkened(0.3))


func _draw_research() -> void:
	_box(Rect2(440, -90, 160, 90), WOOD)
	_box(Rect2(470, -120, 50, 30), Color(0.85, 0.85, 0.75))
	draw_circle(Vector2(570, -108), 14.0, Color(0.5, 0.8, 0.9))
	for i in 3:
		_shelf(860.0 + i * 100.0, 90.0, 300.0, [Color(0.6, 0.3, 0.3), Color(0.3, 0.5, 0.4), Color(0.3, 0.4, 0.65), Color(0.7, 0.6, 0.3)])


func _draw_builder() -> void:
	# Blueprint table with the street drawn on it.
	_box(Rect2(560, -100, 280, 100), WOOD)
	_box(Rect2(575, -124, 250, 28), Color(0.28, 0.45, 0.7))
	for i in 8:
		draw_rect(Rect2(585 + i * 29, -120 + (i % 3) * 4, 20, 18 - (i % 3) * 4), Color(0.85, 0.9, 1.0, 0.8))
	_box(Rect2(950, -200, 120, 200), WOOD.darkened(0.15))
	for i in 4:
		draw_line(Vector2(960, -180 + i * 45), Vector2(1060, -180 + i * 45), Color(0.6, 0.6, 0.62), 4.0)


func _draw_library() -> void:
	var colors := [[Color(0.8, 0.3, 0.35)], [Color(0.4, 0.6, 0.85)], [Color(0.7, 0.5, 0.95)], [Color(0.95, 0.78, 0.3)], [Color(0.6, 0.85, 1.0)]]
	for i in stations.size():
		_shelf(stations[i].x, 140.0, 320.0, colors[i] + [Color(0.5, 0.4, 0.3)])


func _draw_altar() -> void:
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
