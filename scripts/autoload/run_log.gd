extends Node
## GDD round 5 run log: every action of the run as plain text lines, and
## where each monster and gear piece came from. The run end screen's
## "Save run log" button writes it to a file for playtesters; the balance
## bot reads `acquisitions`. Autoloaded as RunLog.

const LOG_DIR := "user://run_logs/"

## "[A1 R3 Battle] Summoned Ember Pup (Gate, 1 Gold)" lines, oldest first.
var lines: PackedStringArray = []
## {kind: "monster" / "gear" / "item", name, source, act, row} per acquisition.
var acquisitions: Array[Dictionary] = []


## Clears the log for a new run.
func start(leader_name: String) -> void:
	lines.clear()
	acquisitions.clear()
	add("Run started with %s" % leader_name)


func add(text: String) -> void:
	lines.append("%s %s" % [_where(), text])


## Logs where a monster, gear piece or item came from (Gate, node reward,
## shop, event, quest, drop, ...).
func acquired(kind: String, display_name: String, source: String) -> void:
	acquisitions.append({"kind": kind, "name": display_name, "source": source, "act": RunState.act + 1, "row": _row() + 1})
	add("Got %s %s (%s)" % [kind, display_name, source])


## Writes the log to user://run_logs/ and returns the file's full path
## ("" when it can't be written).
func save() -> String:
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	var path := LOG_DIR + "run_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string("\n".join(lines) + "\n")
	file.close()
	return ProjectSettings.globalize_path(path)


func _row() -> int:
	return RunState.current_node.row if RunState.current_node else 0


## "[A1 R3 Battle]": act, map row and node type of the current node.
func _where() -> String:
	var node := RunState.current_node
	var type: String = MapNode.Type.keys()[node.type].capitalize() if node else "Map"
	return "[A%d R%d %s]" % [RunState.act + 1, _row() + 1, type]
