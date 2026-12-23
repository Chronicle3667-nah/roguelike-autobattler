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
## Pause the battle for the leader's ultimate cutscene (never at 2x speed).
var ultimate_cutscenes := true
## Display › Text size: index into TextScale.STEPS. Default Large on
## touch screens (mobile), Normal on Windows.
var text_size := -1
## Icons ("⚔ Attack") whose name has been shown once already.
var seen_icons: PackedStringArray = []

signal text_mode_changed
signal text_size_changed


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		master_volume = config.get_value("audio", "master_volume", master_volume)
		default_speed = config.get_value("gameplay", "default_speed", default_speed)
		show_full_text = config.get_value("gameplay", "show_full_text", show_full_text)
		ultimate_cutscenes = config.get_value("gameplay", "ultimate_cutscenes", ultimate_cutscenes)
		seen_icons = config.get_value("gameplay", "seen_icons", seen_icons)
		text_size = config.get_value("display", "text_size", text_size)
	if text_size >= TextScale.STEPS.size():
		text_size = TextScale.STEPS.size() - 1  # old Extra large saves become Large
	if text_size < 0:
		text_size = 1 if TouchSupport.is_touch() else 0
	_apply()
	TextScale.apply(TextScale.STEPS[text_size], get_tree())


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply()
	save()


## Applies at once, no restart.
func set_text_size(index: int) -> void:
	text_size = clampi(index, 0, TextScale.STEPS.size() - 1)
	TextScale.apply(TextScale.STEPS[text_size], get_tree())
	save()
	text_size_changed.emit()


func set_default_speed(value: float) -> void:
	default_speed = value
	save()


func set_show_full_text(value: bool) -> void:
	show_full_text = value
	save()
	text_mode_changed.emit()


func set_ultimate_cutscenes(value: bool) -> void:
	ultimate_cutscenes = value
	save()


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
	config.set_value("gameplay", "ultimate_cutscenes", ultimate_cutscenes)
	config.set_value("gameplay", "seen_icons", seen_icons)
	config.set_value("display", "text_size", text_size)
	config.save(PATH)


func _apply() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, master_volume <= 0.0)
