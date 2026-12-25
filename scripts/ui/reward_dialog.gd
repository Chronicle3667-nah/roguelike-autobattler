class_name RewardDialog
extends Control
## "Pick 1 of N" dialog with a Gold reroll. Used for wave rewards (monsters,
## and sometimes gear components), elite rewards and the Recruit event.
## GDD: board dimmed, reward cards in the center, each with a hint line under
## it (synergy change, or who can use the gear), Reroll below, and a Hide
## button that hides the overlay for a look at the board.

## `choice` is a MonsterData, a GearData, an ItemData, or null when skipped.
signal picked(choice: Resource)
signal reroll_requested

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
const CARD_SIZE := Vector2(150, 150)

@onready var _overlay: Control = %Overlay
@onready var _title: Label = %Title
@onready var _cards: HBoxContainer = %Cards
@onready var _reroll_button: Button = %RerollButton
@onready var _hide_button: Button = %HideButton
@onready var _skip_button: Button = %SkipButton
@onready var _show_button: Button = %ShowButton


func _ready() -> void:
	hide()
	# The title, cards and buttons on a paper sheet (Chronicle 2026-12-23).
	var vbox: VBoxContainer = $Overlay/Center/VBox
	var sheet := PanelContainer.new()
	$Overlay/Center.add_child(sheet)
	vbox.reparent(sheet, false)
	JournalTheme.paper(sheet)
	JournalTheme.paper(_show_button)
	_reroll_button.pressed.connect(reroll_requested.emit)
	_skip_button.pressed.connect(_on_pick.bind(null))
	_hide_button.pressed.connect(_set_hidden.bind(true))
	_show_button.pressed.connect(_set_hidden.bind(false))


## `options` holds MonsterData and GearData; `hints` one line per option.
## `reroll_cost` < 0 hides the reroll button. Skip is shown only when the
## bench is full, so a pick is never lost by accident (gear can still be taken).
func open(title: String, options: Array, reroll_cost: int, gold: int, bench_full: bool, hints: PackedStringArray = PackedStringArray()) -> void:
	_title.text = title
	for child in _cards.get_children():
		child.queue_free()
	for i in options.size():
		var option: Resource = options[i]
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 6)
		_cards.add_child(column)
		if option is ItemData:
			# A mutation item (boss chest, purple) or a healing item (green),
			# on the same card kit as monsters and gear.
			var item_card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
			item_card.custom_minimum_size = CARD_SIZE
			column.add_child(item_card)
			item_card.set_item(option)
			item_card.pressed.connect(_on_pick.bind(option))
		elif option is GearData:
			var gear_card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
			gear_card.custom_minimum_size = CARD_SIZE
			column.add_child(gear_card)
			gear_card.set_gear(option)
			gear_card.pressed.connect(_on_pick.bind(option))
		else:
			var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
			card.custom_minimum_size = CARD_SIZE
			column.add_child(card)
			card.set_monster(option)
			card.disabled = bench_full
			card.pressed.connect(_on_pick.bind(option))
		var hint := Label.new()
		hint.text = hints[i] if i < hints.size() else ""
		# Gear and items also say what they do (Chronicle 2026-12-23).
		if option is GearData or option is ItemData:
			var what := Readable.plain(option.description)
			if what != "" and what != hint.text:
				hint.text = what if hint.text == "" else "%s\n%s" % [hint.text, what]
		hint.theme_type_variation = &"MutedLabel"
		hint.custom_minimum_size.x = CARD_SIZE.x
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(hint)
	_reroll_button.visible = reroll_cost >= 0
	GoldText.apply(_reroll_button, "Reroll (Free)" if reroll_cost == 0 else "Reroll (%d{g})" % reroll_cost)
	_reroll_button.disabled = gold < reroll_cost
	_skip_button.visible = bench_full
	_skip_button.text = "Bench full - skip"
	_set_hidden(false)
	show()


## Gear picks (elite / boss chests, events, camp search) on
## the same card screen as "Wave cleared! Pick 1": one card per piece with
## its short description under it. Returns the picked piece.
static func pick_gear(parent: Node, title: String, choices: Array[GearData]) -> GearData:
	return await pick(parent, title, choices) as GearData


## Gear and mutation item picks (the boss chest mixes both). Returns the
## picked option.
static func pick(parent: Node, title: String, choices: Array) -> Resource:
	var dialog: RewardDialog = load("res://scenes/ui/reward_dialog.tscn").instantiate()
	parent.add_child(dialog)
	var hints := PackedStringArray()
	for option: Resource in choices:
		if option is ItemData:
			hints.append("Mutation item")
		else:
			# Components share one long generic text; a short line is enough.
			hints.append("Component · tier 1" if option.tier == 1 else Readable.plain(option.description))
	dialog.open(title, choices, -1, 0, false, hints)
	var choice: Resource = await dialog.picked
	dialog.queue_free()
	return choice if choice else choices[0]


func _set_hidden(hidden: bool) -> void:
	_overlay.visible = not hidden
	_show_button.visible = hidden


func _on_pick(choice: Resource) -> void:
	hide()
	picked.emit(choice)
