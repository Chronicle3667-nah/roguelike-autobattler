class_name ItemBagIntake
extends RefCounted
## GDD item bag: a new healing item goes into the bag while it has room.
## When it is full, the same prompt as the full gear backpack asks: use it
## now (between waves only), swap it for one in the bag (that one is
## discarded), or leave it.


## Puts `item` in the bag, asking over `host` when it is full. `use_now`
## (between waves only) uses the item and returns true when it was used.
## Returns true when the item was taken (bagged, swapped in or used).
static func receive(item: ItemData, host: Node, source: String, use_now := Callable()) -> bool:
	if RunState.bag_has_room():
		RunState.bag.append(item)
		RunLog.acquired("item", item.display_name, source)
		return true
	while true:
		var answer: Array = await ItemBagFullDialog.ask(host, item, use_now.is_valid())
		match answer[0]:
			"use":
				if await use_now.call(item):
					RunLog.acquired("item", item.display_name, source + ", used at once")
					return true
			"swap":
				RunLog.add("Discarded %s for %s" % [RunState.bag[answer[1]].display_name, item.display_name])
				RunState.bag[answer[1]] = item
				RunLog.acquired("item", item.display_name, source)
				return true
			_:
				return false
	return false
