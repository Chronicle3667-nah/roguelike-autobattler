class_name InspectPanel
extends PanelContainer
## GDD inspect panel: the fixed panel on the right that replaces tooltips.
## Shows a monster (portrait, rarity / form / role, element + class, stats,
## skill, passive and equipped gear), a gear piece or a synergy. Filled on
## hover on PC and on long-press on mobile; it keeps the last thing shown.

const EMPTY_TEXT := "Hover a monster, Gate card, gear piece or synergy to inspect it."
const EMPTY_TEXT_TOUCH := "Hold a monster, Gate card, gear piece or synergy to inspect it."

@onready var _portrait: MonsterIcon = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _sub_label: Label = %SubLabel
@onready var _tags_label: RichTextLabel = %TagsLabel
@onready var _stats: GridContainer = %Stats
@onready var _body: RichTextLabel = %Body
@onready var _gear_title: Label = %GearTitle
@onready var _gear_row: HFlowContainer = %GearRow
@onready var _hint: Label = %Hint


func _ready() -> void:
	clear_info()


func clear_info() -> void:
	_show_header(null, "Inspect", "", "")
	_set_stats([])
	_body.text = EMPTY_TEXT_TOUCH if TouchSupport.is_touch() else EMPTY_TEXT
	_set_gear(null, false)
	_hint.text = ""


## `gear_draggable`: equipped gear chips can be dragged to the backpack.
func show_monster(monster: MonsterData, unit: MonsterInstance = null, gear_draggable := false) -> void:
	_show_header(monster, monster.display_name, MonsterInfo.subtitle(monster), MonsterInfo.tags_bbcode(monster, unit))
	_name_label.modulate = GameEnums.rarity_color(monster.rarity)
	_set_stats(MonsterInfo.stat_rows(monster))
	_body.text = MonsterInfo.body_bbcode(monster, unit)
	_set_gear(unit, gear_draggable)
	_hint.text = "Drag gear off to unequip." if gear_draggable and unit and not unit.gear.is_empty() else ""


## Leader: its current form plus the unlocked team passives and the ultimate.
func show_leader(leader: LeaderState, unit: MonsterInstance = null, gear_draggable := false) -> void:
	var form := leader.current_form()
	show_monster(form.monster, unit, gear_draggable)
	var extra: PackedStringArray = []
	for unlocked in leader.unlocked_forms():
		extra.append("[b]Team passive - %s[/b]\n%s" % [unlocked.team_bonus_name, unlocked.team_bonus_description])
	if form.ultimate:
		extra.append("[b]Ultimate (Lv 10) - %s[/b]\n%s" % [form.ultimate.display_name, form.ultimate.description])
	extra.append("[color=#9aa1b9]Evolution: %s (%d / %d)[/color]" % [leader.data.condition_text(), RunState.leader_progress(), leader.next_goal()] if leader.stage() < 3 else "[color=#9aa1b9]Fully evolved[/color]")
	_body.text += "\n\n" + "\n\n".join(extra)


func show_gear(piece: GearData) -> void:
	_show_header(null, piece.display_name, "Gear · Tier %d" % piece.tier, "[color=#f2c14e]%s[/color]" % MonsterInfo.stats_text(piece))
	_set_stats([])
	var text := piece.description
	if not piece.recipe.is_empty() or piece.recipe_any_three_same:
		text += "\n\n[color=#9aa1b9]Recipe: %s[/color]" % MonsterInfo.recipe_text(piece)
	var makes := MonsterInfo.combinations_text(piece)
	if makes != "":
		text += "\n\n[b]Combines into[/b]\n" + makes
	_body.text = text
	_set_gear(null, false)
	_hint.text = "Drag onto a monster to equip. Tap pieces to select them, then Combine."


func show_synergy(synergy: SynergyData, count: int, tier: int) -> void:
	_show_header(null, synergy.display_name, "Synergy · %d different monsters" % count, "")
	_set_stats([])
	var tiers: PackedStringArray = []
	for i in synergy.thresholds.size():
		var value := str(synergy.tier_values[i])
		if synergy.secondary_values[i] > 0.0:
			value += " / %s" % synergy.secondary_values[i]
		var line := "(%d) %s" % [synergy.thresholds[i], value]
		tiers.append("[color=#f2c14e]%s  < active[/color]" % line if i == tier else line)
	_body.text = "%s\n\n%s" % [synergy.description, "\n".join(tiers)]
	_set_gear(null, false)
	_hint.text = ""


func _show_header(monster: MonsterData, title: String, subtitle: String, tags: String) -> void:
	_portrait.monster = monster
	_portrait.visible = monster != null
	_name_label.text = title
	_name_label.modulate = Color.WHITE
	_sub_label.text = subtitle
	_sub_label.visible = subtitle != ""
	_tags_label.text = tags
	_tags_label.visible = tags != ""


func _set_stats(rows: Array) -> void:
	for child in _stats.get_children():
		child.queue_free()
	_stats.visible = not rows.is_empty()
	for row in rows:
		var label := Label.new()
		label.text = row[0]
		label.theme_type_variation = &"MutedLabel"
		label.add_theme_font_size_override(&"font_size", 12)
		var value := Label.new()
		value.text = row[1]
		value.add_theme_font_size_override(&"font_size", 12)
		_stats.add_child(label)
		_stats.add_child(value)


func _set_gear(unit: MonsterInstance, draggable: bool) -> void:
	for child in _gear_row.get_children():
		child.queue_free()
	var has_unit := unit != null
	_gear_title.visible = has_unit
	_gear_row.visible = has_unit
	if not has_unit:
		return
	var slots := GameData.balance.gear_slots
	_gear_title.text = "GEAR (%d / %d)" % [unit.gear.size(), slots]
	for i in slots:
		var chip := GearChip.new()
		if i < unit.gear.size():
			chip.setup(unit.gear[i], unit, draggable)
		else:
			chip.setup(null, unit, false)
		_gear_row.add_child(chip)
