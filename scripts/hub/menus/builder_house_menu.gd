class_name BuilderHouseMenu
extends RefCounted
## Builder House blueprint table (GDD Hub page): the village street from
## the shared StreetLayout, locked places drawn as dashed ruins; clicking a
## place shows its function and cost with a Rebuild button.
## GDD: each area costs more than the last (5, 8, 12, 15 in unlock order).

const PLAN_SIZE := Vector2(620, 220)
const DETAIL_WIDTH := 300.0
## GDD Hub page, Areas table.
const AREA_FUNCTIONS := {
	MetaProgress.AREA_LIBRARY: "Unlock perks that help in the next run, including max lives, Blacksmith capacity and free mutation rerolls.",
	MetaProgress.AREA_BUILDER_HOUSE: "Unlock other areas of the hub.",
	MetaProgress.AREA_RESEARCH_CENTER: "View the monster codex and pick base-form monsters to bring into the next run, up to a capacity.",
	MetaProgress.AREA_BLACKSMITH: "Bring gear into the next run, up to a capacity. Free: costs no Summoner Essence.",
	MetaProgress.AREA_SHOP: "Buy items for the next run with Summoner Essence.",
	MetaProgress.AREA_SUMMONER_ALTAR: "Spend Summoner Essence to unlock new leaders.",
	MetaProgress.AREA_GATE: "Start a run.",
}

## The street (set by the hub scene) and the clicked place.
static var layout: StreetLayout
static var selected: StringName = &""


static func build(panel: AreaPanel) -> void:
	panel.set_corner_text("✦ Summoner Essence: %d" % MetaProgress.essence)
	if selected == &"":
		selected = _first_locked()
	var columns := panel.add_split(DETAIL_WIDTH)
	var title := Label.new()
	title.text = "The village street (west → east). Dashed = ruins, still locked. Click one to see it."
	title.theme_type_variation = &"MutedLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	columns[0].add_child(title)
	var plan := StreetStrip.new()
	plan.layout = layout
	plan.custom_minimum_size = PLAN_SIZE
	plan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plan.show_names = true
	plan.clickable = true
	plan.selected = selected
	plan.place_clicked.connect(func(block: StreetBlock) -> void:
		selected = block.area_id
		panel.refresh())
	columns[0].add_child(plan)
	columns[0].add_child(_label("Locked places stand on the street as ruins with a sign. Rebuilding one plays a short build animation the first time you walk past it.", 13, &"MutedLabel"))
	_detail(panel, columns[1])


static func _first_locked() -> StringName:
	for block in layout.places():
		if not MetaProgress.has_area(block.area_id):
			return block.area_id
	return MetaProgress.AREA_BUILDER_HOUSE


## Name, function, cost and the Build button of the clicked area.
static func _detail(panel: AreaPanel, right: VBoxContainer) -> void:
	var area := layout.place(selected)
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	if area == null:
		box.add_child(_label("Click a place on the street.", 14, &"MutedLabel"))
		return
	var unlocked := MetaProgress.has_area(area.area_id)
	box.add_child(_label("BUILT" if unlocked else "RUINS · LOCKED", 12, &"HeaderLabel"))
	box.add_child(_label(area.display_name, 20))
	box.add_child(_label(AREA_FUNCTIONS.get(area.area_id, ""), 14))
	var cost := MetaProgress.next_area_cost()
	if not unlocked:
		box.add_child(_label("Cost: ✦ %d Summoner Essence" % cost, 14, &"GoldLabel"))
		box.add_child(_label("Each area costs more than the last.", 12, &"MutedLabel"))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	if unlocked:
		return
	var button := Button.new()
	button.text = "Rebuild · ✦ %d" % cost
	button.theme_type_variation = &"GreenButton"
	button.custom_minimum_size.y = 44.0
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = MetaProgress.essence < cost
	button.pressed.connect(func() -> void:
		MetaProgress.unlock_area(area.area_id)
		panel.refresh())
	box.add_child(button)


static func _label(text: String, font_size: int, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	if variation != &"":
		label.theme_type_variation = variation
	return label
