class_name HubStreet
extends Node2D
## The hub street (GDD Hub page): builds one StreetFront per block of the
## StreetLayout, west to east, on the ground line y 0, draws the road, and
## sends a few villagers walking past the NPC houses.

const ROAD := Color(0.42, 0.35, 0.27)
const ROAD_EDGE := Color(0.3, 0.24, 0.18)
const ROAD_DEPTH := 400.0
const VILLAGERS := 2

@export var layout: StreetLayout

var fronts: Array[StreetFront] = []


func _ready() -> void:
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
	return "Village"


## Interact targets of every front.
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for front in fronts:
		for target in front.targets():
			target["front"] = front
			result.append(target)
	return result


func _draw() -> void:
	var total := length()
	draw_rect(Rect2(-1000, 0, total + 2000, ROAD_DEPTH), ROAD)
	draw_rect(Rect2(-1000, 0, total + 2000, 8), ROAD_EDGE)
	# Cobbles.
	var x := -1000.0
	var row := 0
	while x < total + 1000:
		draw_rect(Rect2(x, 26 + (row % 2) * 30, 36, 12), ROAD.lightened(0.08))
		x += 70.0
		row += 1
