class_name ResearchCenterMenu
extends RefCounted
## Monster Research Center: the codex of seen monsters (GDD UI page).
## Lists base forms only, sorted by element, with an element and class filter
## bar on top. Clicking a monster shows its full info with a Choose button.
## Chosen monsters come into the next run and use capacity by rarity.

const MONSTER_CARD_SCENE := preload("res://scenes/ui/monster_card.tscn")
const ALL := -1

## Menu state kept while the panel refreshes.
static var element_filter := ALL
static var class_filter := ALL
static var selected: MonsterData


static func build(panel: AreaPanel) -> void:
	var used := MetaProgress.research_used()
	var capacity := MetaProgress.research_capacity()
	panel.add_label("Capacity used: %d / %d (Common 1, Rare 2, Mythical 3). Only base forms can be brought." % [used, capacity])
	var monsters := MetaProgress.seen_base_forms()
	if monsters.is_empty():
		panel.add_label("No monsters seen yet. Monsters count as seen once met as an enemy or offered in the Summoning Gate.")
		return
	_filter_bar(panel, GameEnums.Element.keys(), element_filter, func(value: int) -> void: element_filter = value)
	_filter_bar(panel, GameEnums.MonsterClass.keys(), class_filter, func(value: int) -> void: class_filter = value)
	monsters = monsters.filter(func(m: MonsterData) -> bool:
		return (element_filter == ALL or m.element == element_filter) and (class_filter == ALL or m.monster_class == class_filter))
	monsters.sort_custom(func(a: MonsterData, b: MonsterData) -> bool:
		if a.element != b.element:
			return a.element < b.element
		return a.display_name < b.display_name)
	var row := panel.add_row()
	for monster in monsters:
		var card: MonsterCard = MONSTER_CARD_SCENE.instantiate()
		row.add_child(card)
		var chosen := MetaProgress.codex_picks.has(monster.id)
		card.set_monster(monster, "Chosen" if chosen else "Cost %d" % MetaProgress.research_cost(monster))
		card.modulate = Color(1, 1, 0.6) if chosen else Color.WHITE
		card.pressed.connect(func() -> void:
			selected = monster
			panel.refresh())
	if selected and monsters.has(selected):
		_info(panel, selected, used, capacity)


## A row of toggle buttons: "All" plus one per name. `on_pick` gets ALL or the index.
static func _filter_bar(panel: AreaPanel, names: Array, current: int, on_pick: Callable) -> void:
	var row := panel.add_row()
	for i in range(ALL, names.size()):
		var button := Button.new()
		button.text = "All" if i == ALL else String(names[i]).capitalize()
		button.toggle_mode = true
		button.button_pressed = i == current
		button.pressed.connect(func() -> void:
			on_pick.call(i)
			panel.refresh())
		row.add_child(button)


## Full info of the clicked monster: evolution line, stats, skill, passive,
## specialty and attacks of each form, then the Choose button.
static func _info(panel: AreaPanel, monster: MonsterData, used: int, capacity: int) -> void:
	var line: PackedStringArray = []
	var form := monster
	while form:
		line.append(form.display_name)
		form = form.next_form
	panel.add_label("Evolution line: " + "  ->  ".join(line), 18, Color(1, 0.85, 0.4))
	form = monster
	while form:
		panel.add_label(MonsterInfo.describe(form))
		form = form.next_form
	var chosen := MetaProgress.codex_picks.has(monster.id)
	var cost := MetaProgress.research_cost(monster)
	if chosen:
		panel.add_button("Remove from the next run", func() -> void:
			MetaProgress.toggle_research_pick(monster)
			panel.refresh())
	else:
		panel.add_button("Choose (%d capacity)" % cost, func() -> void:
			MetaProgress.toggle_research_pick(monster)
			panel.refresh(), used + cost > capacity)