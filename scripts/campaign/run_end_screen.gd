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
	_style_page(won)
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
	var icons := ["crown", "node_battle", "atk_melee", "", "gold_coin", "cl_beast", "form_star", "key_star"]
	for i in rows.size():
		var row: Array = rows[i]
		var name_label := Label.new()
		name_label.text = row[0]
		name_label.theme_type_variation = &"MutedLabel"
		if icons[i] != "" or i == 3:
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override(&"separation", 6)
			var icon := TextureRect.new()
			icon.texture = load("res://Sprites/UI/icons/heart.png") if i == 3 else load("res://Sprites/UI/icons16/%s.png" % icons[i])
			icon.custom_minimum_size = Vector2(16, 16)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cell.add_child(icon)
			cell.add_child(name_label)
			var value_label := Label.new()
			value_label.text = row[1]
			_stats.add_child(cell)
			_stats.add_child(value_label)
			continue
		var value := Label.new()
		value.text = row[1]
		_stats.add_child(name_label)
		_stats.add_child(value)
	_box_sides()
	# The final team in the live showcase box, like Team & backpack.
	var showcase := TeamShowcase.new()
	# No act ground in the box on the result page (Chronicle 2026-12-23).
	showcase.plain = true
	showcase.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_team_board.add_sibling(showcase)
	_team_board.hide()
	showcase.show_roster(RunState.roster)
	_essence.text = "+%d Summoner Essence" % result.get("essence", 0)
	var notes: PackedStringArray = result.get("notes", PackedStringArray())
	_notes.text = "\n".join(notes)
	_notes.visible = not notes.is_empty()
	%BackButton.pressed.connect(func() -> void: get_tree().change_scene_to_file(RunState.HUB_SCENE))
	%SaveLogButton.pressed.connect(_save_log)


## A journal page on the darkened act map with a ribbon banner: gold for
## Victory, torn dark red for Defeat (Chronicle 2026-12-23).
func _style_page(won: bool) -> void:
	MapBackdrop.add_to(self)
	var panel: PanelContainer = $Center/Panel
	panel.theme = JournalTheme.get_theme()
	var page := StyleBoxTexture.new()
	page.texture = load("res://Sprites/UI/kit_mix/x2/page.png")
	page.set_texture_margin_all(28.0)
	page.set_content_margin_all(30.0)
	panel.add_theme_stylebox_override(&"panel", page)
	var ribbon := PanelContainer.new()
	var box := StyleBoxTexture.new()
	box.texture = load("res://Sprites/UI/map/banner_%s.png" % ("victory" if won else "defeat"))
	box.texture_margin_left = 28.0
	box.texture_margin_right = 28.0
	box.texture_margin_top = 12.0
	box.texture_margin_bottom = 12.0
	box.content_margin_left = 48.0
	box.content_margin_right = 48.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 12.0
	ribbon.add_theme_stylebox_override(&"panel", box)
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_banner.add_sibling(ribbon)
	_banner.reparent(ribbon, false)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override(&"font_color", Color("#3a2408") if won else Color("#ffe6d8"))
	_essence.text = _essence.text
	var essence_row := HBoxContainer.new()
	essence_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var icon := TextureRect.new()
	icon.texture = load("res://Sprites/UI/icons/essence.png")
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_essence.add_sibling(essence_row)
	essence_row.add_child(icon)
	_essence.reparent(essence_row, false)


## The stats side and the final team side each in a paper box; a big
## leader (its current, evolved form) heads the stats (Chronicle 2026-12-23).
func _box_sides() -> void:
	var row: HBoxContainer = $Center/Panel/VBox/Row
	var team_column: VBoxContainer = $Center/Panel/VBox/Row/TeamColumn
	var left := PanelContainer.new()
	left.theme_type_variation = &"CardPanel"
	row.add_child(left)
	row.move_child(left, 0)
	var left_box := VBoxContainer.new()
	left_box.add_theme_constant_override(&"separation", 10)
	left.add_child(left_box)
	var leader := RunState.leader
	if leader:
		var form := leader.current_form().monster
		var big := MonsterIcon.big(form, 4)
		left_box.add_child(big)
		var name := Label.new()
		name.text = "%s · Lv %d" % [form.display_name, leader.level]
		name.theme_type_variation = &"HeaderLabel"
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left_box.add_child(name)
	_stats.reparent(left_box, false)
	var right := PanelContainer.new()
	right.theme_type_variation = &"CardPanel"
	row.add_child(right)
	team_column.reparent(right, false)
	team_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _save_log() -> void:
	var path := RunLog.save()
	var button: Button = %SaveLogButton
	button.disabled = true
	button.text = "Saved" if path != "" else "Couldn't save"
	button.tooltip_text = path
