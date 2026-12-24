class_name HubStreet
extends Node2D
## The hub street (GDD Hub page): builds one StreetFront per block of the
## StreetLayout, west to east, on the ground line y 0, draws the road, and
## sends a few villagers walking past the NPC houses.

const ROAD_DEPTH := 400.0
const ROAD := preload("res://Sprites/Village/backdrop/road.png")
const ROAD_EDGE := preload("res://Sprites/Village/backdrop/road_edge.png")
const DOCK := preload("res://Sprites/Village/backdrop/dock.png")
## The dock picture's top-left, from the dock's start (its deck is at y 0).
const DOCK_OFFSET := Vector2(0, -60)
## The bench on the dock, from the dock's start.
const BENCH_X := 430.0
## The stone landing at the start of the dock (the road ends on it).
const LANDING := 44.0
const VILLAGERS := 2

@export var layout: StreetLayout

var fronts: Array[StreetFront] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var spans := layout.spans()
	for i in layout.blocks.size():
		var front := StreetFront.new()
		front.position = Vector2((spans[i].x + spans[i].y) / 2.0, 0)
		front.setup(layout.blocks[i])
		add_child(front)
		fronts.append(front)
	# Villagers stroll between the houses (decoration for now).
	var houses := fronts.filter(func(front: StreetFront) -> bool: return not front.block.is_place())
	for i in mini(VILLAGERS, houses.size()):
		var villager := Villager.new()
		villager.home_x = houses[i * 2 % houses.size()].position.x
		villager.position.y = 6.0
		add_child(villager)


func length() -> float:
	return layout.length()


func front_of(area_id: StringName) -> StreetFront:
	for front in fronts:
		if front.block.area_id == area_id:
			return front
	return null


## Name for the HUD: the place the summoner stands in front of, else "Village".
func area_name_at(x: float) -> String:
	for front in fronts:
		if absf(front.position.x - x) <= front.block.size.x / 2.0 + layout.gap / 2.0:
			return front.block.display_name if front.block.is_place() else "Village"
	if x > layout.dock_start():
		return "Sea dock"
	return "Village"


## The bench at the end of the sea dock (world x).
func bench_x() -> float:
	return layout.dock_start() + BENCH_X


## Interact targets of every front, and the dock bench.
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"x": bench_x(), "top": -70.0, "label": "Sit and watch the sea", "id": &"dock", "reach": 70.0}]
	for front in fronts:
		for target in front.targets():
			target["front"] = front
			result.append(target)
	return result


## Cobbled road up to the dock's stone landing, then the dock itself (the
## sea around it is DockSea, behind the street).
func _draw() -> void:
	var road_end := layout.dock_start() + LANDING
	draw_texture_rect(ROAD, Rect2(-1024, 0, road_end + 1024, ROAD_DEPTH), true)
	draw_texture_rect(ROAD_EDGE, Rect2(-1024, 0, road_end + 1024, ROAD_EDGE.get_height()), true)
	draw_texture(DOCK, Vector2(layout.dock_start(), 0) + DOCK_OFFSET)
