extends Node
## Player settings (GDD Settings menu: audio, default battle speed, key
## bindings). Saved to user://settings.cfg and applied on start.

const PATH := "user://settings.cfg"

## Master volume, 0..1.
var master_volume := 1.0
## Battle speed each battle starts at (1 or 2).
var default_speed := 1.0
## GDD readability: "Show full text" brings back written stat names next to icons.
var show_full_text := false
## Icons ("⚔ Attack") whose name has been shown once already.
var seen_icons: PackedStringArray = []

signal text_mode_changed


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		master_volume = config.get_value("audio", "master_volume", master_volume)
		default_speed = config.get_value("gameplay", "default_speed", default_speed)
		show_full_text = config.get_value("gameplay", "show_full_text", show_full_text)
		seen_icons = config.get_value("gameplay", "seen_icons", seen_icons)
	_apply()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply()
	save()


func set_default_speed(value: float) -> void:
	default_speed = value
	save()


func set_show_full_text(value: bool) -> void:
	show_full_text = value
	save()
	text_mode_changed.emit()


## Marks an icon as seen; true the first time (its name should be shown).
func mark_icon_seen(icon_name: String) -> bool:
	if seen_icons.has(icon_name):
		return false
	seen_icons.append(icon_name)
	save()
	return true


func save() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("gameplay", "default_speed", default_speed)
	config.set_value("gameplay", "show_full_text", show_full_text)
	config.set_value("gameplay", "seen_icons", seen_icons)
	config.save(PATH)


func _apply() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, master_volume <= 0.0)
