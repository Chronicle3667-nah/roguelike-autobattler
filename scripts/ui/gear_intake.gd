class_name GearIntake
extends RefCounted
## GDD backpack limit: new gear goes into the backpack while it has room.
## When it is full, the full-backpack prompt asks: equip the piece on a
## monster, swap it for a backpack piece (the old piece is discarded), or
## leave it. `dialog` asks which monster to equip.


static func has_room() -> bool:
	return RunState.gear_inventory.size() < GameData.balance.backpack_size


## Adds `piece` to the backpack, asking through `dialog` when it is full.
## `source` names where it came from (run log); "" for returned gear.
static func receive(piece: GearData, dialog: ChoiceDialog, source := "") -> void:
	if source != "":
		RunLog.acquired("gear", piece.display_name, source)
	if has_room():
		RunState.gear_inventory.append(piece)
		return
	var slots := GameData.balance.gear_slots
	while true:
		var targets: Array[MonsterInstance] = []
		for unit in RunState.roster.units:
			if unit.gear.size() < slots:
				targets.append(unit)
		var answer: Array = await BackpackFullDialog.ask(dialog.get_parent(), piece, not targets.is_empty())
		match answer[0]:
			"equip":
				var cards: Array = []
				var hints := PackedStringArray()
				for unit in targets:
					cards.append(unit.data)
					hints.append("Gear %d / %d" % [unit.gear.size(), slots])
				var pick := await dialog.ask_cards("Equip %s on" % piece.display_name, "", cards, PackedStringArray(["Back"]), true, -1, hints)
				if pick < targets.size():
					targets[pick].gear.append(piece)
					RunState.roster.changed.emit()
					return
			"swap":
				RunState.gear_inventory[answer[1]] = piece
				return
			_:
				return
