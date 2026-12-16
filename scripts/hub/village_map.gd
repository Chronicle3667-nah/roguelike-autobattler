class_name VillageMap
extends Node2D
## GDD lakeside village (placeholder drawing until art exists): a lake in the
## middle with the Summoner Altar on a central island, 4 bridges (N, E, S,
## W) that each stop at a small islet with a decoration (fishing hut, garden,
## lighthouse, shrine), and a ring road around the lake with a path out to
## every area. Houses and docks on the south shore around the spawn.
## Also answers where the summoner can walk (not on the water).

const LAKE_CENTER := Vector2(800, 560)
const LAKE_RADIUS := 250.0
const ISLAND_RADIUS := 95.0
const ISLET_RADIUS := 34.0
const BRIDGE_HALF_WIDTH := 24.0
const ROAD_RADIUS := 320.0
const ROAD_WIDTH := 44.0
const PATH_WIDTH := 30.0
const SPAWN := Vector2(800, 1010)
## World area the summoner stays inside.
const BOUNDS := Rect2(0, 0, 1600, 1150)

const GRASS := Color(0.3, 0.45, 0.25)
const ROAD := Color(0.55, 0.47, 0.34)
const WATER := Color(0.16, 0.38, 0.6)
const WOOD := Color(0.48, 0.33, 0.2)

## Islet decorations: direction, name.
const ISLETS := [[Vector2.UP, "Fishing hut"], [Vector2.RIGHT, "Garden"], [Vector2.DOWN, "Lighthouse"], [Vector2.LEFT, "Shrine"]]
const HOUSES: Array[Vector2] = [Vector2(600, 1030), Vector2(1000, 1030), Vector2(520, 960), Vector2(1080, 960)]
const DOCKS := Rect2(900, 700, 26, 110)

var _path_targets: Array[Vector2] = []


## Draws a path from the ring road out to each area.
func connect_areas(positions: Array[Vector2]) -> void:
	_path_targets = positions
	queue_redraw()


static func islet_center(direction: Vector2) -> Vector2:
	return LAKE_CENTER + direction * (LAKE_RADIUS + ISLAND_RADIUS) / 2.0


## Land, the island, the bridges and the islets are walkable; the lake isn't.
static func is_walkable(point: Vector2) -> bool:
	if not BOUNDS.has_point(point):
		return false
	var offset := point - LAKE_CENTER
	var distance := offset.length()
	if distance > LAKE_RADIUS or distance < ISLAND_RADIUS:
		return true
	if absf(offset.x) < BRIDGE_HALF_WIDTH or absf(offset.y) < BRIDGE_HALF_WIDTH:
		return true
	for islet in ISLETS:
		if point.distance_to(islet_center(islet[0])) < ISLET_RADIUS:
			return true
	return false


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Ring road and the paths out to the areas.
	for target in _path_targets:
		var start := LAKE_CENTER + (target - LAKE_CENTER).normalized() * ROAD_RADIUS
		draw_line(start, target, ROAD, PATH_WIDTH)
	draw_line(LAKE_CENTER + Vector2(0, ROAD_RADIUS), SPAWN, ROAD, PATH_WIDTH)
	draw_arc(LAKE_CENTER, ROAD_RADIUS, 0, TAU, 128, ROAD, ROAD_WIDTH)
	draw_circle(SPAWN, 46, ROAD)
	# Lake, docks, bridges, islets and the island.
	draw_circle(LAKE_CENTER, LAKE_RADIUS + 8, WATER.lightened(0.25))
	draw_circle(LAKE_CENTER, LAKE_RADIUS, WATER)
	draw_rect(DOCKS, WOOD)
	draw_string(font, DOCKS.position + Vector2(-8, -6), "Docks", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))
	draw_rect(Rect2(LAKE_CENTER.x - BRIDGE_HALF_WIDTH, LAKE_CENTER.y - LAKE_RADIUS - 8, BRIDGE_HALF_WIDTH * 2, (LAKE_RADIUS + 8) * 2), WOOD)
	draw_rect(Rect2(LAKE_CENTER.x - LAKE_RADIUS - 8, LAKE_CENTER.y - BRIDGE_HALF_WIDTH, (LAKE_RADIUS + 8) * 2, BRIDGE_HALF_WIDTH * 2), WOOD)
	for islet in ISLETS:
		var center := islet_center(islet[0])
		draw_circle(center, ISLET_RADIUS, GRASS)
		_draw_decoration(center, islet[1])
		draw_string(font, center + Vector2(-50, ISLET_RADIUS + 14), islet[1], HORIZONTAL_ALIGNMENT_CENTER, 100, 12, Color(1, 1, 1, 0.75))
	draw_circle(LAKE_CENTER, ISLAND_RADIUS, GRASS.lightened(0.08))
	# Houses around the spawn.
	for house in HOUSES:
		draw_rect(Rect2(house - Vector2(30, 18), Vector2(60, 40)), Color(0.62, 0.52, 0.4))
		draw_colored_polygon(PackedVector2Array([house + Vector2(-36, -18), house + Vector2(0, -44), house + Vector2(36, -18)]), Color(0.55, 0.25, 0.2))


func _draw_decoration(center: Vector2, decoration: String) -> void:
	match decoration:
		"Fishing hut":
			draw_rect(Rect2(center - Vector2(14, 8), Vector2(28, 20)), WOOD)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-18, -8), center + Vector2(0, -22), center + Vector2(18, -8)]), WOOD.darkened(0.3))
		"Garden":
			for i in 5:
				draw_circle(center + Vector2(cos(i * 1.26), sin(i * 1.26)) * 14.0, 6, Color(0.9, 0.5, 0.7))
		"Lighthouse":
			draw_rect(Rect2(center - Vector2(8, 22), Vector2(16, 36)), Color(0.92, 0.92, 0.9))
			draw_rect(Rect2(center - Vector2(8, 12), Vector2(16, 6)), Color(0.85, 0.25, 0.2))
			draw_circle(center - Vector2(0, 26), 6, Color(1, 0.9, 0.4))
		"Shrine":
			draw_rect(Rect2(center - Vector2(16, 14), Vector2(32, 5)), Color(0.8, 0.2, 0.2))
			draw_rect(Rect2(center - Vector2(12, 9), Vector2(4, 22)), Color(0.8, 0.2, 0.2))
			draw_rect(Rect2(center + Vector2(8, -9), Vector2(4, 22)), Color(0.8, 0.2, 0.2))
