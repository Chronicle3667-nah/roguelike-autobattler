class_name HubShopMenu
extends RefCounted
## Hub Shop: sells items for the next run with Summoner Essence.
## Consumable items are not defined in the GDD yet, so nothing is on sale.


static func build(panel: AreaPanel) -> void:
	panel.add_label("No items are for sale yet.")
