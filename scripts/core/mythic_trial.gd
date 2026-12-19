class_name MythicTrial
extends RefCounted
## GDD Mythic Trial (the only way to get a Mythical): its own map node, one
## per act in rows 3 to 6 (round 6), with never more than one active quest.
## It names a Mythical and a task; finishing the task brings the Mythical
## for free, failing it loses nothing. A quest stays active until it is
## finished or failed (or the run ends).

enum Task {
	## Win the next 3 battles without losing a life.
	THREE_CLEAN_BATTLES,
	## Win a battle with 3+ monsters of the Mythical's element on the field.
	ELEMENT_FIELD,
	## Beat the next elite.
	NEXT_ELITE,
	## Clear the act boss with the leader alive on the field.
	BOSS_LEADER_ALIVE,
}

const CLEAN_BATTLES := 3
const ELEMENT_COUNT := 3

var monster: MonsterData
var task: Task
## THREE_CLEAN_BATTLES: battles won so far.
var progress := 0
## The task is done; the Mythical joins once a bench slot is free.
var done := false


## True when the trial node can start a quest (none active, Mythicals exist).
static func can_offer() -> bool:
	return RunState.trial == null and GameData.has_pool(GameEnums.Rarity.MYTHICAL, 1)


## A random Mythical and task. The act boss task is left out in the final
## act (its boss ends the run).
static func roll(rng: RandomNumberGenerator) -> MythicTrial:
	var trial := MythicTrial.new()
	trial.monster = GameData.random_of(rng, GameEnums.Rarity.MYTHICAL, 1)
	var tasks: Array = Task.values()
	if RunState.act >= GameData.balance.acts_per_run - 1:
		tasks.erase(Task.BOSS_LEADER_ALIVE)
	trial.task = tasks[rng.randi() % tasks.size()]
	return trial


func task_text() -> String:
	match task:
		Task.THREE_CLEAN_BATTLES:
			return "Win the next %d battles without losing a life (%d / %d)" % [CLEAN_BATTLES, progress, CLEAN_BATTLES]
		Task.ELEMENT_FIELD:
			return "Win a battle with %d+ %s monsters on the field" % [ELEMENT_COUNT, GameEnums.element_name(monster.element)]
		Task.NEXT_ELITE:
			return "Beat the next elite"
		_:
			return "Clear the act boss with your leader alive on the field"


## A battle node was cleared. `lives_lost` in it, the fielded team and
## whether the leader ended the last wave alive on the field. Returns true
## when this finished the task.
func on_battle_cleared(encounter: WaveFactory.Encounter, lives_lost: int, fielded: Array[MonsterInstance], leader_alive: bool) -> bool:
	if done:
		return false
	match task:
		Task.THREE_CLEAN_BATTLES:
			if lives_lost == 0:
				progress += 1
			done = progress >= CLEAN_BATTLES
		Task.ELEMENT_FIELD:
			var count := fielded.filter(func(unit: MonsterInstance) -> bool: return unit.elements().has(monster.element)).size()
			done = count >= ELEMENT_COUNT
		Task.NEXT_ELITE:
			done = encounter == WaveFactory.Encounter.ELITE or encounter == WaveFactory.Encounter.AMBUSH_ELITE
		Task.BOSS_LEADER_ALIVE:
			if encounter == WaveFactory.Encounter.ACT_BOSS:
				done = leader_alive
				return done
	return done


## A wave was lost. Returns true when this failed the task.
func on_life_lost() -> bool:
	return task == Task.THREE_CLEAN_BATTLES and not done


## The act boss was cleared without finishing the boss task: failed.
func failed_at_boss(encounter: WaveFactory.Encounter) -> bool:
	return task == Task.BOSS_LEADER_ALIVE and encounter == WaveFactory.Encounter.ACT_BOSS and not done
