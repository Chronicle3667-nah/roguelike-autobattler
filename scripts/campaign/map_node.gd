class_name MapNode
extends RefCounted
## One node on an act map.

enum Type { BATTLE, ELITE, EVENT, SHOP, TREASURE, REST, BOSS }

var type: Type = Type.BATTLE
var row := 0
var column := 0
## Nodes reachable from this one (in the next row).
var next: Array[MapNode] = []
var visited := false
## Mutant elite node (GDD: from act 2, some elites are mutated): its elite
## carries another monster's passive and drops a Twist Serum or Graft Stone.
var mutant := false


func label() -> String:
	match type:
		Type.BATTLE:
			return "Battle"
		Type.ELITE:
			return "Mutant elite" if mutant else "Elite"
		Type.EVENT:
			return "Event"
		Type.SHOP:
			return "Shop"
		Type.TREASURE:
			return "Treasure"
		Type.REST:
			return "Rest"
		Type.BOSS:
			return "Boss"
	return ""


func short_label() -> String:
	match type:
		Type.ELITE:
			return "EL"
		Type.EVENT:
			return "?"
		Type.SHOP:
			return "S"
		Type.TREASURE:
			return "T"
		Type.REST:
			return "R"
		Type.BOSS:
			return "BOSS"
	return "B"
