class_name WaveData
extends RefCounted
## One enemy wave. Enemy HP persists here so a lost wave restarts with
## defeated enemies still dead and survivors still damaged (GDD lives rules).


class EnemySpawn:
	var instance: MonsterInstance
	var is_elite := false
	var is_boss := false
	## Fraction of max HP left; 1.0 = full. 0 = defeated.
	var hp_fraction := 1.0


var enemies: Array[EnemySpawn] = []
## Normal waves have a time limit; elite and boss waves do not.
var timed := true
var has_elite := false
var has_boss := false
## Enemy Attack / HP multiplier from campaign depth.
var stat_scale := 1.0
## Extra multiplier for the boss in this wave (act boss or final boss).
var boss_multiplier := 1.0
## Seconds before a draw; only used when `timed`.
var time_limit := 75.0


func living_enemies() -> Array[EnemySpawn]:
	var result: Array[EnemySpawn] = []
	result.assign(enemies.filter(func(e: EnemySpawn) -> bool: return e.hp_fraction > 0.0))
	return result
