extends Control
## GDD Rest node: a campfire scene with the team around the fire and two big
## choices: Rest (restore 1 life) or Search the camp (pick 1 of 3 free gear).

## GDD: pick 1 free gear piece out of this many.
const GEAR_CHOICES := 3

@onready var _campfire: CampfireView = %Campfire
@onready var _rest_button: Button = %RestButton
@onready var _search_button: Button = %SearchButton
@onready var _team_view: TeamView = %TeamView
@onready var _choice_dialog: ChoiceDialog = %ChoiceDialog


func _ready() -> void:
	if not RunState.active:
		RunState.start_run(GameData.leaders[0])
		RunState.current_node = RunState.act_map.rows[0][0]
	var team := RunState.roster.fielded()
	var leader := RunState.roster.leader()
	if leader and not team.has(leader):
		team.append(leader)
	_campfire.team = team
	_rest_button.text = "Rest by the fire\nRestore 1 life (%d / %d)" % [RunState.lives, RunState.max_lives]
	_rest_button.disabled = RunState.lives >= RunState.max_lives
	_rest_button.pressed.connect(func() -> void:
		RunState.restore_life()
		RunState.complete_node())
	_search_button.pressed.connect(_search)
	%TeamButton.pressed.connect(_team_view.open)


func _search() -> void:
	var choices := GameData.gear_choices(RunState.rng, 1, GEAR_CHOICES)
	var names := PackedStringArray()
	var lines := PackedStringArray()
	for piece in choices:
		names.append(piece.display_name)
		lines.append("%s: %s %s" % [piece.display_name, MonsterInfo.stats_text(piece), Readable.plain(piece.description)])
	var answer := await _choice_dialog.ask("Search the camp", "\n".join(lines), names)
	await GearIntake.receive(choices[answer], _choice_dialog)
	RunState.complete_node()
