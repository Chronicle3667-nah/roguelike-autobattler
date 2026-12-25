class_name TeamBoard
extends VBoxContainer
## The team in its board placement: frontline and backline (6 each) and the
## bench, each monster with its gear markers. Used by the Team & backpack
## view, the shop and the run end summary.

signal unit_hovered(unit: MonsterInstance)
signal unit_pressed(unit: MonsterInstance)

const FRONT_COLOR := Color(0.9, 0.5, 0.3)
const BACK_COLOR := Color(0.4, 0.7, 1.0)
const BENCH_COLOR := Color(0.6, 0.6, 0.65)

var slot_size := 44.0
## Monsters can be dragged out (e.g. into the shop stations).
var draggable := false
## Tooltips where no inspect panel shows the monster.
var show_tooltips := true
## (data, unit) -> bool and (data, unit) -> void, for drops onto a monster.
var accept_drop: Callable
var on_drop: Callable
## (unit) -> bool: monsters shown greyed out (e.g. loaded into a shop station).
var dimmed: Callable
## Draw slots with the battle board kit (field slot marks, purple bench
## sockets, the leader spot) instead of coloured boxes (shop; Chronicle
## 2026-12-24).
var kit := false


func show_roster(roster: Roster) -> void:
	for child in get_children():
		child.queue_free()
	add_theme_constant_override(&"separation", 4)
	_add_row("FRONTLINE", _row_units(roster, GameEnums.Zone.FRONT, Roster.FIELD_ROW_SIZE), FRONT_COLOR)
	_add_row("BACKLINE", _row_units(roster, GameEnums.Zone.BACK, Roster.FIELD_ROW_SIZE), BACK_COLOR)
	_add_row("BENCH", _row_units(roster, GameEnums.Zone.BENCH, roster.bench_size), BENCH_COLOR)
	# The leader outside the field rows: leader bench or the Lv 10 special slots.
	var leader := roster.leader()
	if leader and not [GameEnums.Zone.FRONT, GameEnums.Zone.BACK, GameEnums.Zone.BENCH].has(leader.zone):
		_add_row("LEADER", [leader], Color("#f2c14e"))


## One entry per slot (null = empty).
func _row_units(roster: Roster, zone: GameEnums.Zone, count: int) -> Array:
	var result := []
	for i in count:
		result.append(roster.at(zone, i))
	return result


func _add_row(title: String, slot_units: Array, color: Color) -> void:
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"HeaderLabel"
	label.add_theme_font_size_override(&"font_size", 10)
	add_child(label)
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 4)
	row.add_theme_constant_override(&"v_separation", 4)
	# Up to 6 slots per line (a field row); a longer bench wraps.
	row.custom_minimum_size.x = mini(slot_units.size(), Roster.FIELD_ROW_SIZE) * (slot_size + 4.0)
	add_child(row)
	for slot_unit in slot_units:
		var slot := TeamSlot.new()
		row.add_child(slot)
		slot.kind = title
		slot.setup(slot_unit, self, color)
