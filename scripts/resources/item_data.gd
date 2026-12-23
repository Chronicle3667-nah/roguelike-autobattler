class_name ItemData
extends Resource
## A consumable item, used during the Preparation phase (GDD Gear & items).

enum Kind {
	## Switches a mutated monster's inherited passive to the other sacrificed monster's.
	TWIST_SERUM,
	## Moves a mutation to another monster, including the leader.
	GRAFT_STONE,
	## GDD healing item: heals one monster (balance.potion_heal of max HP).
	POTION,
	## GDD healing item: one row or the whole team, the player picks.
	MENDING_MIST,
	## GDD healing item: brings one dead monster back (balance.revive_hp).
	REVIVE_EMBER,
}

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.TWIST_SERUM
## Shop price (healing items; mutation items use balance.shop_item_price).
@export var price: int = 0


## Healing items live in the 3-slot item bag and are used between waves.
func is_healing() -> bool:
	return kind == Kind.POTION or kind == Kind.MENDING_MIST or kind == Kind.REVIVE_EMBER
