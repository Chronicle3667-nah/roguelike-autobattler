class_name InspectPanel
extends PanelContainer
## GDD inspect panel: the fixed panel on the right that replaces tooltips.
## Shows a monster (portrait, rarity / form / role, element + class, stats,
## skill, passive and equipped gear), a gear piece or a synergy. Filled on
## hover on PC and on long-press on mobile; it keeps the last thing shown.

## Equipped gear dropped on another equipped piece (drag-to-combine).
signal gear_combine_requested(source_unit: MonsterInstance, source_index: int, target_unit: MonsterInstance, target_index: int)

const EMPTY_TEXT := "Hover a monster, Gate card, gear piece or synergy to inspect it."
const EMPTY_TEXT_TOUCH := "Hold a monster, Gate card, gear piece or synergy to inspect it."

@onready var _portrait: MonsterIcon = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _sub_label: RichTextLabel = %SubLabel
@onready var _tags_label: RichTextLabel = %TagsLabel
@onready var _stats: GridContainer = %Stats
@onready var _body: RichTextLabel = %Body
@onready var _gear_title: Label = %GearTitle
@onready var _gear_row: HFlowContainer = %GearRow
@onready var _hint: Label = %Hint
@onready var _mutation_box: PanelContainer = %MutationBox
@onready var _mutation_text: RichTextLabel = %MutationText

## GDD readability: the first time an icon appears its name shows here.
## Gold Key line above the name (GDD readability).
var _key_label: Label
## Gear sprite in the portrait spot when a gear piece is shown.
var _gear_sprite: TextureRect


func _ready() -> void:
	_gear_sprite = TextureRect.new()
	_gear_sprite.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_gear_sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gear_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.add_sibling(_gear_sprite)
	_make_scroll()
	_key_label = Label.new()
	_key_label.add_theme_font_size_override(&"font_size", 13)
	_key_label.add_theme_color_override(&"font_color", MonsterInfo.KEY_COLOR)
	_key_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Full width above the portrait row, so the name column keeps its room.
	var header := _name_label.get_parent().get_parent()
	header.add_sibling(_key_label)
	header.get_parent().move_child(_key_label, header.get_index())
	GameSettings.text_mode_changed.connect(_refresh_last)
	_place_header()
	GameSettings.text_size_changed.connect(_place_header)
	# Purple-bordered box for the mutation section (GDD inspect panel).
	var style := StyleBoxFlat.new()
	style.bg_color = Color(MutationMark.COLOR, 0.12)
	style.border_color = MutationMark.COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	_mutation_box.add_theme_stylebox_override(&"panel", style)
	clear_info()


func clear_info() -> void:
	_show_header(null, "Inspect", "", "")
	_set_stats([])
	_body.text = EMPTY_TEXT_TOUCH if TouchSupport.is_touch() else EMPTY_TEXT
	_set_gear(null, false)
	_hint.text = ""


## `gear_draggable`: equipped gear chips can be dragged to the backpack.
func show_monster(monster: MonsterData, unit: MonsterInstance = null, gear_draggable := false) -> void:
	_last = show_monster.bind(monster, unit, gear_draggable)
	_show_header(monster, monster.display_name, MonsterInfo.subtitle(monster), MonsterInfo.tags_bbcode(monster, unit))
	_name_label.modulate = GameEnums.rarity_color(monster.rarity)
	_set_stats(MonsterInfo.stat_rows(monster))
	# The mutation is a purple pill inside the scrolling body (after the
	# passive), not a box over the panel.
	_body.text = MonsterInfo.body_bbcode(monster, unit, true)
	_mutation_box.hide()
	_portrait.mutated = unit != null and unit.is_mutated()
	_set_gear(unit, gear_draggable)
	_hint.text = "Drag gear off to unequip." if gear_draggable and unit and not unit.gear.is_empty() else ""
	_apply_parchment()


## Leader: its current form plus the unlocked team passives and the ultimate.
func show_leader(leader: LeaderState, unit: MonsterInstance = null, gear_draggable := false) -> void:
	var form := leader.current_form()
	show_monster(form.monster, unit, gear_draggable)
	_last = show_leader.bind(leader, unit, gear_draggable)
	var extra: PackedStringArray = []
	for unlocked in leader.unlocked_forms():
		extra.append("%s\n%s" % [Readable.pill_bb(&"team", "Team passive · " + unlocked.team_bonus_name, Readable.ICONS + "team_passive.png"), Readable.format(unlocked.team_bonus_description)])
	if form.ultimate:
		extra.append("%s [color=#9aa1b9](Lv 10)[/color]\n%s" % [Readable.kind_tag(Readable.Kind.ULTIMATE, form.ultimate.display_name), Readable.format(form.ultimate.description)])
	extra.append("[color=#9aa1b9]Evolution: %s (%d / %d)[/color]" % [leader.data.condition_text(), RunState.leader_progress(), leader.next_goal()] if leader.stage() < 3 else "[color=#9aa1b9]Fully evolved[/color]")
	_body.text += "\n\n" + "\n\n".join(extra)
	_apply_parchment()


func show_gear(piece: GearData) -> void:
	_last = show_gear.bind(piece)
	_show_header(null, piece.display_name, "Gear · Tier %d" % piece.tier, MonsterInfo.stats_bbcode(piece))
	_gear_sprite.texture = GearIcon.texture(piece, 3)
	_gear_sprite.custom_minimum_size = _portrait.custom_minimum_size
	_gear_sprite.show()
	_set_stats([])
	var text := Readable.format(piece.description)
	if not piece.recipe.is_empty() or piece.recipe_any_three_same:
		text += "\n\n[b]Recipe[/b]  " + (MonsterInfo.recipe_bbcode(piece) if not piece.recipe_any_three_same else "3 of the same component")
	var makes := MonsterInfo.combinations_bbcode(piece)
	if makes != "":
		text += "\n\n[b]Combines into[/b]\n" + makes
	_body.text = text
	_set_gear(null, false)
	_hint.text = "Drag onto a monster to equip, or onto another piece to combine."
	_apply_parchment()


## A mutation item (Twist Serum, Graft Stone).
func show_item(item: ItemData) -> void:
	_show_header(null, item.display_name, "Item · %d carried" % RunState.item_count(item.kind), "")
	_name_label.modulate = MutationMark.COLOR
	_set_stats([])
	_last = show_item.bind(item)
	_body.text = Readable.format(item.description)
	_set_gear(null, false)
	_hint.text = "Drag onto a mutated monster to use it." if item.kind == ItemData.Kind.TWIST_SERUM else "Drag onto the monster that should get a mutation (the leader too)."
	_apply_parchment()


func show_synergy(synergy: SynergyData, count: int, tier: int) -> void:
	_show_header(null, synergy.display_name, "Synergy · %d different monsters" % count, "")
	_set_stats([])
	var tiers: PackedStringArray = []
	for i in synergy.thresholds.size():
		# Classes have one tier with an effect instead of a number.
		var value := "Effect on" if synergy.kind == SynergyData.Kind.CLASS else str(synergy.tier_values[i])
		if synergy.secondary_values[i] > 0.0:
			value += " / %s" % synergy.secondary_values[i]
		var line := "(%d) %s" % [synergy.thresholds[i], value]
		tiers.append("[color=#f2c14e]%s  < active[/color]" % line if i == tier else line)
	_last = show_synergy.bind(synergy, count, tier)
	_body.text = "%s\n\n%s" % [Readable.format(synergy.description), "\n".join(tiers)]
	_set_gear(null, false)
	_hint.text = ""
	_apply_parchment()


## Last show_* call, redone when "Show full text" changes.
var _last: Callable


func _refresh_last() -> void:
	if _last.is_valid() and visible:
		_last.call()


## The panel is parchment: switch the readability colors to their darker
## shades (GDD: colored bold text only on parchment).
func _apply_parchment() -> void:
	for label: RichTextLabel in [_body, _tags_label, _mutation_text, _sub_label]:
		label.text = Readable.on_parchment(label.text)


func _show_header(monster: MonsterData, title: String, subtitle: String, tags: String) -> void:
	_mutation_box.hide()
	_portrait.mutated = false
	_portrait.monster = monster
	_portrait.visible = monster != null
	_gear_sprite.hide()
	_name_label.text = title
	_name_label.modulate = Color.WHITE
	_key_label.text = MonsterInfo.key_text(monster)
	_key_label.visible = _key_label.text != ""
	_sub_label.text = subtitle
	_sub_label.visible = subtitle != ""
	_tags_label.text = tags
	_tags_label.visible = tags != ""


## Name beside the portrait, centred on the same line as the sprite (a box
## as tall as the portrait); a long name wraps onto more lines.
## (At Normal the name heads the title column as before.)
func _fit_name() -> void:
	var wide := TextScale.factor > 1.0
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.clip_text = false
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if wide else VERTICAL_ALIGNMENT_TOP
	_name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL if wide else Control.SIZE_FILL


## Bigger text: only the name stays beside the portrait; the rarity/form
## line and the trait tags take the full width below it instead of a narrow
## column, so less room is lost around the sprite.
func _place_header() -> void:
	var titles := _name_label.get_parent()
	var header := titles.get_parent()
	var vbox := header.get_parent()
	var wide := TextScale.factor > 1.0
	for label: Control in [_sub_label, _tags_label]:
		var target: Node = vbox if wide else titles
		if label.get_parent() != target:
			label.reparent(target, false)
	if wide:
		vbox.move_child(_sub_label, header.get_index() + 1)
		vbox.move_child(_tags_label, header.get_index() + 2)
	else:
		titles.move_child(_sub_label, _name_label.get_index() + 1)
		titles.move_child(_tags_label, _name_label.get_index() + 2)
	# Name and sprite share one centre line.
	(titles as Control).size_flags_vertical = Control.SIZE_FILL
	# A little more air between the sprite and the name at bigger text.
	(header as Control).add_theme_constant_override(&"separation", 16 if wide else 8)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The two trait tags stay side by side: they keep the Normal text size
	# (16 px, the font's crisp size) at every setting.
	_tags_label.set_meta(TextScale.FIXED, true)
	_tags_label.add_theme_font_size_override(&"normal_font_size", 16)
	_fit_name()


## The stats and the text below them scroll together (one scroll bar), so
## at bigger text sizes more of the info fits in the fixed-size panel.
var _scroll: ScrollContainer


func _make_scroll() -> void:
	var vbox := _stats.get_parent()
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_scroll)
	vbox.move_child(_scroll, _stats.get_index())
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override(&"separation", vbox.get_theme_constant(&"separation"))
	_scroll.add_child(inner)
	for node: Control in [_stats, _body]:
		node.reparent(inner, false)
	_body.fit_content = true
	_body.scroll_active = false
	_body.size_flags_vertical = Control.SIZE_FILL


func _set_stats(rows: Array) -> void:
	if _scroll:
		_scroll.scroll_vertical = 0
	for child in _stats.get_children():
		child.queue_free()
	_stats.visible = not rows.is_empty()
	# Three stats a row; two when the text is bigger, so the panel keeps its width.
	_stats.columns = 6 if TextScale.factor <= 1.0 and not Readable.full_text() else 4
	for row in rows:
		# Pixel stat icon (its name on hover, or beside it with Show full text).
		var icon_box := HBoxContainer.new()
		icon_box.add_theme_constant_override(&"separation", 3)
		icon_box.tooltip_text = row[0]
		icon_box.mouse_filter = Control.MOUSE_FILTER_PASS
		var icon := TextureRect.new()
		icon.texture = Readable.stat_texture(row[2])
		icon.custom_minimum_size = Vector2.ONE * Readable.ICON_PX
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_child(icon)
		if Readable.full_text():
			var name_label := Label.new()
			name_label.text = row[0]
			name_label.add_theme_font_size_override(&"font_size", 11)
			name_label.add_theme_color_override(&"font_color", Color(Readable.STAT_ICONS[row[2]][3]))
			icon_box.add_child(name_label)
		var value := Label.new()
		value.text = row[1]
		value.add_theme_font_size_override(&"font_size", 12)
		value.add_theme_color_override(&"font_color", Color(Readable.STAT_ICONS[row[2]][3]))
		_stats.add_child(icon_box)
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
			chip.setup(unit.gear[i], unit, draggable, i)
			chip.combine_dropped.connect(func(source_unit: MonsterInstance, source_index: int, target: GearChip) -> void:
				gear_combine_requested.emit(source_unit, source_index, target.unit, target.index))
		else:
			chip.setup(null, unit, false)
		_gear_row.add_child(chip)


## The shown monster's own equipped piece under `screen_pos`, or null.
func gear_chip_at(screen_pos: Vector2) -> GearChip:
	if not _gear_row.is_visible_in_tree():
		return null
	for chip: GearChip in _gear_row.get_children():
		if chip.draggable and not chip.is_queued_for_deletion() and chip.get_global_rect().has_point(screen_pos):
			return chip
	return null


## Flashes the shown monster's piece at `index` (just combined).
func flash_gear(unit: MonsterInstance, index: int) -> void:
	for chip: GearChip in _gear_row.get_children():
		if chip.unit == unit and chip.index == index and not chip.is_queued_for_deletion():
			chip.flash()
