class_name LibraryMenu
extends RefCounted
## Library (GDD UI page, bookshelf): one book per perk on the shelves, with
## its levels as gold rings and the next Essence cost; the open book on the
## right shows what the perk does, its level costs and the Unlock button
## (same pattern as Research / Blacksmith). Perks are bought with Summoner
## Essence. The last book opens the icon legend (GDD readability).
## Grand library look (Chronicle 2026-12-24, tools/make_library_ui.py).

const DETAIL_WIDTH := 440.0
const DIR := "res://Sprites/UI/library/"
const CREAM := Color("#fae8b4")
const BOOK_SIZE := Vector2(120, 160)
const LEGEND := &"icon_legend"

static var selected: StringName = MetaProgress.PERK_EXTRA_LIFE


static func build(panel: AreaPanel) -> void:
	_style_window(panel)
	var columns := panel.add_split(DETAIL_WIDTH)
	# Perks as books on two shelves; the last book is the icon legend.
	var books: Array[Button] = []
	var perks := _perks()
	for i in perks.size():
		books.append(_book(panel, perks[i]))
	books.append(_legend_book(panel))
	for shelf_index in 2:
		var shelf := PanelContainer.new()
		var back := StyleBoxTexture.new()
		back.texture = load(DIR + "shelf.png")
		back.texture_margin_left = 6.0
		back.texture_margin_right = 6.0
		back.texture_margin_top = 4.0
		back.texture_margin_bottom = 18.0
		back.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		back.content_margin_left = 14.0
		back.content_margin_right = 14.0
		back.content_margin_top = 18.0
		back.content_margin_bottom = 16.0
		shelf.add_theme_stylebox_override(&"panel", back)
		shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
		columns[0].add_child(shelf)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.size_flags_vertical = Control.SIZE_SHRINK_END
		shelf.add_child(row)
		for book in books.slice(shelf_index * 4, shelf_index * 4 + 4):
			row.add_child(book)
	if selected == LEGEND:
		_legend(columns[1])
	else:
		_detail(panel, columns[1], _perk_info(selected))


## Carved wood frame with arched niches around red velvet, a leather Close
## and the Essence count on a hanging ribbon bookmark.
static func _style_window(panel: AreaPanel) -> void:
	var box := StyleBoxTexture.new()
	box.texture = load(DIR + "frame.png")
	box.set_texture_margin_all(32.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(36.0)
	box.content_margin_top = 34.0
	panel.set_box(box)
	leather(panel.close_button())
	var ribbon := StyleBoxTexture.new()
	ribbon.texture = load(DIR + "bookmark.png")
	ribbon.texture_margin_left = 8.0
	ribbon.texture_margin_right = 8.0
	ribbon.texture_margin_top = 6.0
	ribbon.texture_margin_bottom = 14.0
	ribbon.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	ribbon.content_margin_left = 16.0
	ribbon.content_margin_right = 16.0
	ribbon.content_margin_top = 6.0
	ribbon.content_margin_bottom = 16.0
	panel.set_corner_sign("Essence %d" % MetaProgress.essence, load("res://Sprites/UI/icons/essence.png"), ribbon)


## Gold-tooled leather look for a button (Unlock, Close).
static func leather(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var plate := StyleBoxTexture.new()
		plate.texture = load(DIR + "button_%s.png" % state)
		plate.set_texture_margin_all(8.0)
		plate.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		plate.content_margin_left = 12.0
		plate.content_margin_right = 12.0
		plate.content_margin_top = 4.0
		plate.content_margin_bottom = 6.0
		button.add_theme_stylebox_override(state, plate)
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(key, CREAM)
	button.add_theme_color_override(&"font_disabled_color", Color("#b0a8a0"))


## One perk as a book standing face out on the shelf: its cover shows the
## icon and name, the levels as gold rings and the next cost. The selected
## book is pulled up out of the row.
static func _book(panel: AreaPanel, info: Dictionary) -> Button:
	var perk: StringName = info.id
	var book := _cover(perk, perk == selected)
	book.pressed.connect(func() -> void:
		selected = perk
		panel.refresh())
	var box := book.get_child(0) as VBoxContainer
	box.add_child(_icon(perk))
	box.add_child(_spine_label(info.name, 13))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	var rings := LevelRings.new()
	rings.level = MetaProgress.perk_levels[perk]
	rings.levels = MetaProgress.perk_max_level(perk)
	box.add_child(rings)
	var cost := MetaProgress.perk_cost(perk)
	var next := _spine_label("✦ %d" % cost if cost >= 0 else "Maxed", 12)
	next.add_theme_color_override(&"font_color", Color("#f0cc6e") if cost >= 0 else Color("#a8e0a0"))
	box.add_child(next)
	return book


static func _legend_book(panel: AreaPanel) -> Button:
	var book := _cover(LEGEND, selected == LEGEND)
	book.pressed.connect(func() -> void:
		selected = LEGEND
		panel.refresh())
	var box := book.get_child(0) as VBoxContainer
	box.add_child(_icon(LEGEND))
	box.add_child(_spine_label("Icon legend", 13))
	return book


## The perk's own pixel icon (tools/make_library_ui.py).
static func _icon(id: StringName) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(DIR + "icon_%s.png" % id)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func _spine_label(text: String, font_size: int) -> Label:
	var label := _label(text, font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", CREAM)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override(&"outline_size", 4)
	return label


## A book standing face out: its front cover in the colours of perk `id`'s
## icon (tools/make_library_ui.py); pulled up when chosen.
static func _cover(id: StringName, chosen: bool) -> Button:
	var book := Button.new()
	book.toggle_mode = true
	book.button_pressed = chosen
	book.focus_mode = Control.FOCUS_NONE
	book.custom_minimum_size = BOOK_SIZE
	for state in ["normal", "hover", "pressed"]:
		var spine := StyleBoxTexture.new()
		spine.texture = load(DIR + "cover_%s.png" % id)
		# Drawn at the book's exact size, so no slicing.
		if state == "hover":
			spine.modulate_color = Color(1.15, 1.15, 1.15)
		if state == "pressed":
			# Pulled out of the row.
			spine.expand_margin_top = 12.0
			spine.expand_margin_bottom = -12.0
		book.add_theme_stylebox_override(state, spine)
	book.add_theme_stylebox_override(&"hover_pressed", book.get_theme_stylebox(&"pressed"))
	book.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Inside the gold border, right of the binding.
	box.offset_left = 24
	box.offset_right = -10
	box.offset_top = 16 - (12 if chosen else 0)
	box.offset_bottom = -16 - (12 if chosen else 0)
	box.add_theme_constant_override(&"separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(box)
	return book


## The open book on the right: a left and a right page.
static func _open_book(right: VBoxContainer) -> Array[VBoxContainer]:
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override(&"separation", 0)
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spread)
	var pages: Array[VBoxContainer] = []
	for side in ["left", "right"]:
		var page := PanelContainer.new()
		JournalTheme.paper(page)
		var box := JournalTheme.page_box(side)
		box.set_content_margin_all(22.0)
		page.add_theme_stylebox_override(&"panel", box)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spread.add_child(page)
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 8)
		page.add_child(column)
		pages.append(column)
	return pages


## The icon legend on one open page, scrolling inside it.
static func _legend(right: VBoxContainer) -> void:
	var page := PanelContainer.new()
	JournalTheme.paper(page)
	var box := JournalTheme.page_box("right")
	box.set_content_margin_all(22.0)
	page.add_theme_stylebox_override(&"panel", box)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(page)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 40.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override(&"normal_font_size", 13)
	text.add_theme_font_size_override(&"bold_font_size", 13)
	text.text = Readable.on_parchment(Readable.legend_bb())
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


## The open book: name, what it does and the current value on the left
## page; the level costs and the leather Unlock button on the right page.
static func _detail(panel: AreaPanel, right: VBoxContainer, info: Dictionary) -> void:
	var perk: StringName = info.id
	var pages := _open_book(right)
	var title := HBoxContainer.new()
	title.add_theme_constant_override(&"separation", 8)
	title.add_child(_icon(perk))
	var name := _label(info.name, 18)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(name)
	pages[0].add_child(title)
	pages[0].add_child(_label(info.text, 13))
	pages[0].add_child(_label(info.now, 12, &"MutedLabel"))
	pages[1].add_child(_label("LEVELS", 13, &"HeaderLabel"))
	var level_costs := MetaProgress.perk_costs(perk)
	for i in level_costs.size():
		var owned: bool = i < MetaProgress.perk_levels[perk]
		pages[1].add_child(_label("Level %d · ✦ %d%s" % [i + 1, level_costs[i], "  ✓" if owned else ""], 13))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages[1].add_child(spacer)
	var cost := MetaProgress.perk_cost(perk)
	var button := Button.new()
	button.custom_minimum_size.y = 44.0
	button.focus_mode = Control.FOCUS_NONE
	button.icon = load(DIR + "quill.png")
	leather(button)
	if cost < 0:
		button.text = "Maxed"
		button.disabled = true
	else:
		button.text = "Unlock · ✦ %d" % cost
		button.disabled = MetaProgress.essence < cost
		button.pressed.connect(func() -> void:
			MetaProgress.buy_perk(perk)
			panel.refresh())
	pages[1].add_child(button)
	for page in pages:
		JournalTheme.ink_colors(page)
	# Cream text on the leather again (ink_colors darkens light text).
	leather(button)


static func _label(text: String, font_size: int, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if variation != &"":
		label.theme_type_variation = variation
	return label
