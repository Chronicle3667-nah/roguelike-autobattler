class_name LibraryMenu
extends RefCounted
## Library (GDD UI page, bookshelf list): one row per perk with level pips,
## current level and the next Essence cost; the detail panel on the right
## shows what the perk does, its level costs and the Unlock button (same
## pattern as Research / Blacksmith). Perks are bought with Summoner Essence.
## The last shelf row opens the icon legend (GDD readability).

const DETAIL_WIDTH := 320.0
const LIST_HEIGHT := 430.0
const PIP_FILLED := "●"
const PIP_EMPTY := "○"
const LEGEND := &"icon_legend"

static var selected: StringName = MetaProgress.PERK_EXTRA_LIFE


static func build(panel: AreaPanel) -> void:
	panel.set_corner_text("✦ Summoner Essence: %d" % MetaProgress.essence)
	var columns := panel.add_split(DETAIL_WIDTH)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns[0].add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for perk in _perks():
		list.add_child(_row(panel, perk))
	list.add_child(_legend_row(panel))
	if selected == LEGEND:
		_legend(columns[1])
	else:
		_detail(panel, columns[1], _perk_info(selected))


## Shelf row for the icon legend.
static func _legend_row(panel: AreaPanel) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = selected == LEGEND
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 44.0
	button.text = "📖  Icon legend"
	button.pressed.connect(func() -> void:
		selected = LEGEND
		panel.refresh())
	return button


static func _legend(right: VBoxContainer) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT - 20.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override(&"normal_font_size", 13)
	text.add_theme_font_size_override(&"bold_font_size", 13)
	text.text = Readable.legend_bb()
	scroll.add_child(text)


## Perk texts: id, icon, name, short effect, full description, current value.
static func _perks() -> Array[Dictionary]:
	var balance := GameData.balance
	var reroll_levels: int = MetaProgress.perk_levels[MetaProgress.PERK_MUTATION_REROLL]
	return [
		{"id": MetaProgress.PERK_EXTRA_LIFE, "icon": "❤", "name": "Extra life", "short": "+1 max life",
			"text": "+1 max life per level (up to %d lives)." % balance.max_lives_cap, "now": "Max lives: %d" % MetaProgress.max_lives()},
		{"id": MetaProgress.PERK_FORGE_CAPACITY, "icon": "⚒", "name": "Forge capacity", "short": "+1 Blacksmith capacity",
			"text": "+1 Blacksmith capacity per level, so you can bring more gear into a run.", "now": "Blacksmith capacity: %d" % MetaProgress.blacksmith_capacity()},
		{"id": MetaProgress.PERK_MUTATION_REROLL, "icon": MutationMark.ICON, "name": "Free mutation reroll", "short": "+1 free reroll",
			"text": "Each level gives 1 free reroll of the offered monsters when mutating. Max %d." % balance.mutation_reroll_perk_costs.size(), "now": "Free rerolls: %d" % reroll_levels},
		{"id": MetaProgress.PERK_RESEARCH_CAPACITY, "icon": "📖", "name": "Research capacity", "short": "+1 Research capacity",
			"text": "+1 Research Center capacity per level, so you can bring more monsters into a run.", "now": "Research capacity: %d" % MetaProgress.research_capacity()},
		{"id": MetaProgress.PERK_FREE_REFRESH, "icon": "🔄", "name": "Free first refresh", "short": "First refresh each node is free",
			"text": "The first Summoning Gate refresh or reward reroll in each node is free.", "now": _owned(MetaProgress.PERK_FREE_REFRESH)},
		{"id": MetaProgress.PERK_FAIR_PRICE, "icon": "💰", "name": "Fair price", "short": "Shop -%d%%" % roundi(balance.fair_price_discount * 100.0),
			"text": "Shop prices are %d%% lower." % roundi(balance.fair_price_discount * 100.0), "now": _owned(MetaProgress.PERK_FAIR_PRICE)},
		{"id": MetaProgress.PERK_ESSENCE_BONUS, "icon": "✦", "name": "Essence bonus", "short": "+%d%% Essence" % roundi(balance.essence_bonus_percent),
			"text": "+%d%% Summoner Essence from every run." % roundi(balance.essence_bonus_percent), "now": _owned(MetaProgress.PERK_ESSENCE_BONUS)},
	]


static func _perk_info(perk: StringName) -> Dictionary:
	for info in _perks():
		if info.id == perk:
			return info
	return _perks()[0]


static func _owned(perk: StringName) -> String:
	return "Owned" if MetaProgress.has_perk(perk) else "Not owned"


## Level pips, e.g. "●●○" for level 2 of 3.
static func _pips(perk: StringName) -> String:
	var level: int = MetaProgress.perk_levels[perk]
	var levels := MetaProgress.perk_max_level(perk)
	return PIP_FILLED.repeat(level) + PIP_EMPTY.repeat(levels - level)


## One shelf row: icon, name and short effect | pips and level | next cost.
static func _row(panel: AreaPanel, info: Dictionary) -> Button:
	var perk: StringName = info.id
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = perk == selected
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 52.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func() -> void:
		selected = perk
		panel.refresh())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 14)
	button.add_child(margin)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var name_box := VBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	name_box.add_theme_constant_override(&"separation", 0)
	name_box.add_child(_label("%s  %s" % [info.icon, info.name], 15))
	name_box.add_child(_label(info.short, 12, &"MutedLabel"))
	row.add_child(name_box)
	var level_box := VBoxContainer.new()
	level_box.custom_minimum_size.x = 110.0
	level_box.alignment = BoxContainer.ALIGNMENT_CENTER
	level_box.add_theme_constant_override(&"separation", 0)
	var pips := _label(_pips(perk), 16, &"GoldLabel")
	level_box.add_child(pips)
	level_box.add_child(_label("%d / %d" % [MetaProgress.perk_levels[perk], MetaProgress.perk_max_level(perk)], 12, &"MutedLabel"))
	row.add_child(level_box)
	var cost := MetaProgress.perk_cost(perk)
	var next := _label("Next: ✦ %d" % cost if cost >= 0 else "Maxed", 14)
	next.custom_minimum_size.x = 100.0
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next.modulate = Color(0.62, 0.83, 1) if cost >= 0 else Color(0.6, 1, 0.6)
	row.add_child(next)
	return button


## Detail panel: name, description, current value, level costs, Unlock.
static func _detail(panel: AreaPanel, right: VBoxContainer, info: Dictionary) -> void:
	var perk: StringName = info.id
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	box.add_child(_label("%s  %s" % [info.icon, info.name], 20))
	box.add_child(_label(info.text, 14))
	box.add_child(_label(info.now, 13, &"MutedLabel"))
	box.add_child(_label("LEVELS", 13, &"HeaderLabel"))
	var costs := PackedStringArray()
	var level_costs := MetaProgress.perk_costs(perk)
	for i in level_costs.size():
		costs.append("%d: ✦ %d%s" % [i + 1, level_costs[i], " ✓" if i < MetaProgress.perk_levels[perk] else ""])
	box.add_child(_label("  ·  ".join(costs), 13))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var cost := MetaProgress.perk_cost(perk)
	var button := Button.new()
	button.custom_minimum_size.y = 44.0
	button.focus_mode = Control.FOCUS_NONE
	if cost < 0:
		button.text = "Fully upgraded"
		button.disabled = true
	else:
		button.text = "Unlock level %d · ✦ %d" % [MetaProgress.perk_levels[perk] + 1, cost]
		button.theme_type_variation = &"GreenButton"
		button.disabled = MetaProgress.essence < cost
		button.pressed.connect(func() -> void:
			MetaProgress.buy_perk(perk)
			panel.refresh())
	box.add_child(button)


static func _label(text: String, font_size: int, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if variation != &"":
		label.theme_type_variation = variation
	return label
