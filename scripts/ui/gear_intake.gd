class_name GearIntake
extends RefCounted
## GDD backpack limit: new gear goes into the backpack while it has room.
## When it is full, the player chooses: equip the piece on a monster, swap
## it for a backpack piece (the old piece is discarded), or leave it.


static func has_room() -> bool:
	return RunState.gear_inventory.size() < GameData.balance.backpack_size


## Adds `piece` to the backpack, asking through `dialog` when it is full.
static func receive(piece: GearData, dialog: ChoiceDialog) -> void:
	if has_room():
		RunState.gear_inventory.append(piece)
		return
	var slots := GameData.balance.gear_slots
	while true:
		var targets: Array[MonsterInstance] = []
		for unit in RunState.roster.units:
			if unit.gear.size() < slots:
				targets.append(unit)
		var options := PackedStringArray()
		var actions: Array[String] = []
		if not targets.is_empty():
			options.append("Equip on a monster")
			actions.append("equip")
		options.append("Swap for a backpack piece")
		actions.append("swap")
		options.append("Leave it")
		actions.append("leave")
		var body := "%s: %s %s\nThe backpack holds %d pieces." % [piece.display_name, MonsterInfo.stats_text(piece), piece.description, GameData.balance.backpack_size]
		var answer := await dialog.ask("Backpack full", body, options)
		match actions[answer]:
			"equip":
				var names := PackedStringArray()
				for unit in targets:
					names.append("%s (%d / %d)" % [unit.data.display_name, unit.gear.size(), slots])
				names.append("Back")
				var pick := await dialog.ask("Equip %s on" % piece.display_name, "", names)
				if pick < targets.size():
					targets[pick].gear.append(piece)
					RunState.roster.changed.emit()
					return
			"swap":
				var names := PackedStringArray()
				for owned in RunState.gear_inventory:
					names.append(owned.display_name)
				names.append("Back")
				var pick := await dialog.ask("Discard which piece for %s?" % piece.display_name, "The discarded piece is lost.", names)
				if pick < RunState.gear_inventory.size():
					RunState.gear_inventory[pick] = piece
					return
			_:
				return
