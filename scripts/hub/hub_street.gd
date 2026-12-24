class_name HubStreet
extends Node2D
## The hub street (GDD Hub page): builds one StreetFront per block of the
## StreetLayout, west to east, on the ground line y 0, draws the road, and
## sends a few villagers walking past the NPC houses.

const ROAD_DEPTH := 400.0
## The signpost to the sea shore, this far before the street's east end.
const SHORE_SIGN_X := 110.0
const VILLAGERS := 2
## Where the summoner and villagers walk: on the cobbles, this far in front
## of the buildings (Chronicle 2026-12-24).
const WALK_Y := 60.0

@export var layout: StreetLayout

var fronts: Array[StreetFront] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	VillageArt.warm()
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
		villager.position.y = WALK_Y + 6.0
		add_child(villager)
	# Crates and barrels against the kerb, behind the walkers.
	var props := Node2D.new()
	props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	props.draw.connect(_draw_kerb_props.bind(props))
	add_child(props)
	move_child(props, fronts.size())


## Street lamps: in every other gap between two buildings, so never in
## front of a door.
func lamps_x() -> Array[float]:
	var result: Array[float] = []
	var spans := layout.spans()
	for i in range(0, spans.size() - 1, 2):
		result.append(spans[i].y + layout.gap / 2.0)
	return result


## Crates and a barrel in the other gaps, standing just in front of the kerb.
func _draw_kerb_props(canvas: Node2D) -> void:
	var crate := VillageArt.tex("crate")
	var barrel := VillageArt.tex("barrel")
	var spans := layout.spans()
	for i in range(1, spans.size() - 1, 4):
		var x := spans[i].y + layout.gap / 2.0
		canvas.draw_texture(crate, Vector2(x - crate.get_width() + 6.0, 16.0 - crate.get_height()))
		canvas.draw_texture(barrel, Vector2(x + 8.0, 16.0 - barrel.get_height()))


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


## The signpost at the east end: Interact goes down to the sea shore
## (Chronicle 2026-12-24).
func shore_sign_x() -> float:
	return length() - SHORE_SIGN_X


## Interact targets of every front, and the way to the sea shore.
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"x": shore_sign_x(), "top": -VillageArt.size_of("shore_sign").y - 8.0, "label": "Go to the sea shore", "id": &"shore", "reach": 90.0}]
	for front in fronts:
		for target in front.targets():
			target["front"] = front
			result.append(target)
	return result


## Cobbled road, and the signpost to the sea shore at the east end.
func _draw() -> void:
	var total := length()
	var road_edge := VillageArt.tex("road_edge")
	var sign := VillageArt.tex("shore_sign")
	draw_texture_rect(VillageArt.tex("road"), Rect2(-1024, 0, total + 2048, ROAD_DEPTH), true)
	draw_texture_rect(road_edge, Rect2(-1024, 0, total + 2048, road_edge.get_height()), true)
	draw_texture(sign, Vector2(shore_sign_x() - sign.get_width() / 2.0, -sign.get_height()))
