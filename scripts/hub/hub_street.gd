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

## Light pools on the road in front of glowing buildings (art pack, see
## HubLighting): building art, colour at dusk, and its strength in the
## afternoon (0: dusk only). Plus a violet aura around the Altar's crystal.
const POOLS := {
	&"builder_house": [Color(1.0, 0.78, 0.36), 0.24, 0.0],
	&"library": [Color(1.0, 0.78, 0.36), 0.24, 0.0],
	&"research_center": [Color(0.47, 0.88, 0.91), 0.22, 0.0],
	&"summoning_gate": [Color(0.96, 0.28, 0.19), 0.44, 0.16],
	&"summoner_altar": [Color(0.68, 0.38, 0.98), 0.36, 0.0],
	&"blacksmith": [Color(1.0, 0.54, 0.17), 0.44, 0.20],
	&"shop": [Color(1.0, 0.78, 0.35), 0.30, 0.0],
}
const LAMP_POOL := Color(1.0, 0.75, 0.33, 0.40)

@export var layout: StreetLayout

var fronts: Array[StreetFront] = []
## Cast shadows, under the fronts; light pools, over the road.
var _shadows: Node2D
var _pools: Node2D
var _kerb: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	VillageArt.warm()
	_shadows = Node2D.new()
	_shadows.draw.connect(_draw_shadows)
	add_child(_shadows)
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
	_kerb = Node2D.new()
	_kerb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kerb.draw.connect(_draw_kerb_props.bind(_kerb))
	add_child(_kerb)
	move_child(_kerb, fronts.size() + 1)
	_pools = Node2D.new()
	add_child(_pools)
	move_child(_pools, fronts.size() + 2)
	MetaProgress.changed.connect(apply_lighting)


## Shaders, shadows and light pools for the time of day (art pack only).
func apply_lighting() -> void:
	var on := HubLighting.on()
	material = HubLighting.street(&"lit_flat") if on else null
	_kerb.material = HubLighting.street(&"lit") if on else null
	_shadows.material = HubLighting.street(&"shadow") if on else null
	# No cast shadows at midday (Chronicle 2026-12-24).
	_shadows.visible = on and VillageMood.current() != &"midday"
	for front in fronts:
		front.material = HubLighting.street(&"lit") if on and front.is_unlocked() else null
	for pool in _pools.get_children():
		pool.queue_free()
	if on:
		var dusk := VillageMood.current() == &"dusk"
		var afternoon := VillageMood.current() == &"afternoon"
		for x in lamps_x():
			if dusk:
				_pools.add_child(HubLighting.pool(Vector2(x, 104), LAMP_POOL))
		for front in fronts:
			if not POOLS.has(front.block.art) or not front.is_unlocked():
				continue
			var spec: Array = POOLS[front.block.art]
			var strength: float = spec[1] if dusk else (spec[2] if afternoon else 0.0)
			if strength <= 0.0:
				continue
			_pools.add_child(HubLighting.pool(Vector2(front.position.x, 12), Color(spec[0], strength)))
			if front.block.art == &"summoner_altar":
				_pools.add_child(HubLighting.pool(Vector2(front.position.x, -404), Color(spec[0], strength), Vector2(1.4, 1.4)))
	_shadows.queue_redraw()


## Cast shadows of the built fronts, the lamps, the crates and the sign.
func _draw_shadows() -> void:
	for front in fronts:
		if front.is_unlocked():
			HubLighting.draw_shadow(_shadows, VillageArt.pack(front.block.art), Vector2(front.position.x, 0), HubLighting.SHADOW_BUILDING)
	var lamp := VillageArt.pack("lamp")
	for x in lamps_x():
		HubLighting.draw_shadow(_shadows, lamp, Vector2(x, 100), HubLighting.SHADOW_LAMP)
	var spans := layout.spans()
	for i in range(1, spans.size() - 1, 4):
		var x := spans[i].y + layout.gap / 2.0
		var crate := VillageArt.pack("crate")
		HubLighting.draw_shadow(_shadows, crate, Vector2(x - crate.get_width() / 2.0 + 6.0, 16), HubLighting.SHADOW_CRATE)
		HubLighting.draw_shadow(_shadows, VillageArt.pack("barrel"), Vector2(x + 8.0 + 18.0, 16), HubLighting.SHADOW_CRATE)
	HubLighting.draw_shadow(_shadows, VillageArt.pack("shore_sign"), Vector2(shore_sign_x(), 0), HubLighting.SHADOW_SIGN)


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
