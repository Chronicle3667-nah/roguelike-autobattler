class_name StreetBlock
extends Resource
## One block of the hub street (GDD Hub page, modular street): a place
## (indoor building, outdoor station or the Gate) or an NPC house. The
## street, the minimap, the map and the Builder House all read the same list.

enum Kind { INDOOR, OUTDOOR, GATE, HOUSE }

@export var kind: Kind = Kind.HOUSE
## Hub area of a place (MetaProgress.AREA_*); empty for NPC houses.
@export var area_id: StringName
@export var display_name: String = ""
## Size of the building front in world pixels (the summoner is about 64 tall).
@export var size := Vector2(200, 280)
## Its picture in the village art pack (Sprites/Village/pack/<art>.png).
@export var art: StringName
## Placeholder colour, for the hand-drawn set.
@export var color := Color(0.3, 0.35, 0.3)


func is_place() -> bool:
	return kind != Kind.HOUSE


func is_indoor() -> bool:
	return kind == Kind.INDOOR
