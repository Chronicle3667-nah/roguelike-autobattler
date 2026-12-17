class_name ItemData
extends Resource
## A consumable item, used during the Preparation phase (GDD Gear & items).

enum Kind {
	## Switches a mutated monster's inherited passive to the other sacrificed monster's.
	TWIST_SERUM,
	## Moves a mutation to another monster, including the leader.
	GRAFT_STONE,
}

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.TWIST_SERUM
