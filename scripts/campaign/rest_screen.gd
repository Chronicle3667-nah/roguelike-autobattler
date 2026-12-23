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
	# Night camp on the act's ground (Chronicle 2026-12-23): choices as paper
	# cards over the darkened act map.
	MapBackdrop.add_to(self)
	$Layout/Choices.theme = JournalTheme.get_theme()
	%TeamButton.theme_type_variation = &"ArcaneButton"
	$Layout/Subtitle.add_theme_color_override(&"font_color", Color("#f4e6c4"))


func _search() -> void:
	var choices := GameData.gear_choices(RunState.rng, 1, GEAR_CHOICES)
	var piece := await RewardDialog.pick_gear(self, "Search the camp: pick 1", choices)
	await GearIntake.receive(piece, _choice_dialog, "rest")
	RunState.complete_node()
