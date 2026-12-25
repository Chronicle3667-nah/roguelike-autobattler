class_name VillageMood
extends RefCounted
## The village's time of day (Chronicle 2026-12-24): warm late afternoon,
## bright midday or dusk with the lamps lit. Picked by sitting on the bench
## at the end of the sea dock; saved in MetaProgress.village_mood. The far
## layer has its own picture per mood (tools/make_village_backdrop.py); the
## rest of the street is tinted.

const ORDER: Array[StringName] = [&"afternoon", &"midday", &"dusk"]
const NAMES := {&"afternoon": "Afternoon", &"midday": "Midday", &"dusk": "Dusk"}
## Tint for everything in front of the far layer.
const TINT := {
	&"afternoon": Color(1.0, 0.93, 0.82),
	&"midday": Color(1, 1, 1),
	&"dusk": Color(0.62, 0.58, 0.8),
}
## The lake / sea colour of each far picture (the dock's sea matches it).
const SEA := {
	&"afternoon": Color8(96, 128, 166),
	&"midday": Color8(70, 128, 186),
	&"dusk": Color8(48, 54, 96),
}
const GLINT := {
	&"afternoon": Color8(255, 210, 140),
	&"midday": Color8(170, 206, 236),
	&"dusk": Color8(240, 130, 100),
}
## How bright the lamp glows are (0 = off).
const LAMPS := {&"afternoon": 0.35, &"midday": 0.0, &"dusk": 1.0}


static func current() -> StringName:
	return MetaProgress.village_mood if ORDER.has(MetaProgress.village_mood) else ORDER[0]
