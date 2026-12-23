class_name TeamView
extends Control
## GDD Team & backpack view, opened from the map, Rest and Event screens.
## View only: the team in board placement with each monster's gear, the
## bench, the gear backpack and the run status (lives, Gold, leader level,
## evolution progress, active synergies).

@onready var _board: TeamBoard = %Board
## Live picture of the team on the act's ground (Chronicle 2026-12-23).
var _showcase := TeamShowcase.new()
@onready var _status: RichTextLabel = %Status
@onready var _backpack_title: Label = %BackpackTitle
@onready var _backpack: HFlowContainer = %Backpack
@onready var _close_button: Button = %CloseButton
@onready var _dim: Control = %Dim


func _ready() -> void:
	hide()
	# Worn leather backpack (Chronicle 2026-12-23): the gear list sits on leather.
	var leather := PanelContainer.new()
	# Keeps the game kit (leather chips) inside the paper side page.
	leather.theme = preload("res://resources/ui/game_theme.tres")
	leather.theme_type_variation = &"LeatherPanel"
	_backpack.add_sibling(leather)
	_backpack.reparent(leather)
	_board.add_sibling(_showcase)
	_showcase.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_showcase.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_board.hide()
	# Leather frame with the run status on a paper page (Chronicle 2026-12-23).
	var panel: PanelContainer = $Panel
	panel.theme_type_variation = &"LeatherPanel"
	_close_button.theme_type_variation = &"LeatherButton"
	var side: VBoxContainer = $Panel/VBox/Body/Side
	var page := PanelContainer.new()
	page.custom_minimum_size.x = side.custom_minimum_size.x
	side.add_sibling(page)
	side.reparent(page, false)
	side.custom_minimum_size.x = 0.0
	JournalTheme.paper(page)
	page.get_theme_stylebox(&"panel").set_content_margin_all(18.0)
	_status.fit_content = true
	# The window fits its content, centred.
	for side_name in ["offset_left", "offset_right", "offset_top", "offset_bottom"]:
		panel.set(side_name, 0.0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_close_button.pressed.connect(hide)
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			hide())


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func open() -> void:
	_showcase.show_roster(RunState.roster)
	_status.text = Readable.on_parchment(_status_text())
	_backpack_title.text = "GEAR BACKPACK %d/%d" % [RunState.gear_inventory.size(), GameData.balance.backpack_size]
	for child in _backpack.get_children():
		child.queue_free()
	for piece in RunState.gear_inventory:
		var chip := Button.new()
		chip.theme_type_variation = &"LeatherChipButton"
		chip.custom_minimum_size.y = GearPanel.SLOT_SIZE.y  # room for the stitching
		chip.focus_mode = Control.FOCUS_NONE
		chip.text = piece.display_name
		chip.icon = PillMaker.item_badge(&"gear", piece.icon, 2)
		RichTip.set_tip(chip, MonsterInfo.describe_gear_bb(piece))
		chip.add_theme_color_override(&"font_color", GearPanel.TIER_COLORS[piece.tier - 1])
		chip.add_theme_font_size_override(&"font_size", 13)
		_backpack.add_child(chip)
	show()


static func _status_text() -> String:
	var leader := RunState.leader
	var lines: PackedStringArray = []
	lines.append("[b]♥ %d / %d lives   ·   [color=#f2c14e]%d[/color] [img width=16 height=16]res://Sprites/UI/icons/gold.png[/img][/b]" % [RunState.lives, RunState.max_lives, RunState.gold])
	lines.append("Leader: %s · Lv %d" % [leader.current_form().monster.display_name, leader.level])
	if leader.stage() < 3:
		lines.append("[color=#9aa1b9]Evolution: %s %d / %d[/color]" % [leader.data.condition_text(), RunState.leader_progress(), leader.next_goal()])
	lines.append("")
	lines.append("[b]Active synergies[/b]")
	var any := false
	for entry in SynergyRules.evaluate(RunState.roster.fielded()):
		if entry.tier < 0:
			continue
		any = true
		lines.append("%s  %d  (tier %d)" % [entry.synergy.display_name, entry.count, entry.tier + 1])
	if not any:
		lines.append("[color=#9aa1b9]None[/color]")
	# Consumable items (used from a monster's actions in Preparation).
	if not RunState.items.is_empty():
		lines.append("")
		lines.append("[b]Items[/b]")
		for kind in ItemData.Kind.values():
			var count := RunState.item_count(kind)
			if count > 0:
				var item := GameData.item_of_kind(kind)
				lines.append("%s ×%d  [color=#9aa1b9]%s[/color]" % [item.display_name, count, Readable.plain(item.description)])
	return "\n".join(lines)
