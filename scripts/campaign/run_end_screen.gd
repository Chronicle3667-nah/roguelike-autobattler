extends Control
## GDD run end summary: Victory/Defeat banner, run stats (leader, nodes,
## waves, lives, Gold, summons, evolutions, MVP), the final team in its board
## placement with gear, Essence earned, Save run log (GDD round 5: writes
## every run action to a file) and Back to hub.

@onready var _banner: Label = %Banner
@onready var _stats: GridContainer = %Stats
@onready var _team_board: TeamBoard = %TeamBoard
@onready var _essence: Label = %Essence
@onready var _notes: Label = %Notes


func _ready() -> void:
	var result := RunState.last_result
	var won: bool = result.get("won", false)
	_banner.text = "Victory" if won else "Defeat"
	_banner.modulate = Color("#6fdc8c") if won else Color("#e5533d")
	var leader := RunState.leader
	var mvp := RunState.mvp()
	var rows := [
		["Leader", "%s · Lv %d" % [leader.current_form().monster.display_name, leader.level] if leader else "-"],
		["Nodes cleared", str(RunState.nodes_cleared)],
		["Waves won", str(RunState.waves_won)],
		["Lives left", "%d / %d" % [maxi(RunState.lives, 0), RunState.max_lives]],
		["Gold earned", str(RunState.gold_earned)],
		["Monsters summoned", str(RunState.monsters_summoned)],
		["Evolutions", str(RunState.evolutions_made)],
		["MVP", "%s (%d damage)" % [mvp.data.display_name, roundi(RunState.run_damage[mvp])] if mvp else "-"],
	]
	for row in rows:
		var name_label := Label.new()
		name_label.text = row[0]
		name_label.theme_type_variation = &"MutedLabel"
		var value := Label.new()
		value.text = row[1]
		_stats.add_child(name_label)
		_stats.add_child(value)
	_team_board.show_roster(RunState.roster)
	_essence.text = "+%d Summoner Essence" % result.get("essence", 0)
	var notes: PackedStringArray = result.get("notes", PackedStringArray())
	_notes.text = "\n".join(notes)
	_notes.visible = not notes.is_empty()
	%BackButton.pressed.connect(func() -> void: get_tree().change_scene_to_file(RunState.HUB_SCENE))
	%SaveLogButton.pressed.connect(_save_log)


func _save_log() -> void:
	var path := RunLog.save()
	var button: Button = %SaveLogButton
	button.disabled = true
	button.text = "Saved" if path != "" else "Couldn't save"
	button.tooltip_text = path
