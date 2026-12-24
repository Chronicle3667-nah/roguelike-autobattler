class_name StreetLayout
extends Resource
## The hub street from west to east (GDD Hub page, "Gate in the middle").
## Adding a block here grows the street, the minimap and the map.

@export var blocks: Array[StreetBlock] = []
## Space between two fronts, in world pixels.
@export var gap := 60.0
## Empty street before the first and after the last front.
@export var margin := 260.0


## Left and right edge of every block, in street order.
func spans() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var x := margin
	for block in blocks:
		result.append(Vector2(x, x + block.size.x))
		x += block.size.x + gap
	return result


## Total street length, margins included.
func length() -> float:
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
