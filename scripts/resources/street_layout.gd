class_name StreetLayout
extends Resource
## The hub street from west to east (GDD Hub page, "Gate in the middle").
## Adding a block here grows the street, the minimap and the map.

@export var blocks: Array[StreetBlock] = []
## Space between two fronts, in world pixels.
@export var gap := 60.0
## Empty street before the first and after the last front.
@export var margin := 260.0
## The sea dock past the last front (Chronicle 2026-12-24), in world pixels.
@export var dock_length := 640.0


## Left and right edge of every block, in street order.
func spans() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var x := margin
	for block in blocks:
		result.append(Vector2(x, x + block.size.x))
		x += block.size.x + gap
	return result


## Total street length, margins and the dock included.
func length() -> float:
	return dock_start() + dock_length


## Where the cobbled street ends and the sea dock starts.
func dock_start() -> float:
	var total := margin * 2.0 - gap
	for block in blocks:
		total += block.size.x + gap
	return total


## The place block for a hub area, or null.
func place(area_id: StringName) -> StreetBlock:
	for block in blocks:
		if block.area_id == area_id:
			return block
	return null


## Centre x of a block.
func center_of(block: StreetBlock) -> float:
	var span: Vector2 = spans()[blocks.find(block)]
	return (span.x + span.y) / 2.0


func places() -> Array[StreetBlock]:
	return blocks.filter(func(block: StreetBlock) -> bool: return block.is_place())
