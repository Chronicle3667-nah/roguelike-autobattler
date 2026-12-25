class_name LeaderTree
extends Control
## GDD leader branch tree: the base form, the melee and ranged forms, then
## the attack and support version of each, drawn with the forms themselves
## and joined by lines. Clicking a form selects it.

signal form_selected(form: LeaderFormData)

## Room kept between a form name and the box edge.
const EDGE_GAP := 8.0
const NODE_SIZE := 52.0
## Wide enough that form names stay on one line and clear the node below.
const LABEL_WIDTH := 136.0

var _centers: Array[Vector2] = []
var _links: Array[Vector2i] = []


func build(leader: LeaderData, selected: LeaderFormData) -> void:
	for child in get_children():
		child.queue_free()
	custom_minimum_size = Vector2(470, 364)
	# Outer columns sit so their names clear the box edge.
	var left_x := LABEL_WIDTH / 2.0 + EDGE_GAP
	var right_x := custom_minimum_size.x - LABEL_WIDTH / 2.0 - EDGE_GAP
	var column_x: Array[float] = [left_x, (left_x + right_x) / 2.0, right_x]
	# Column, vertical slot (0..1) and parent index of each form.
	var forms := [leader.base_form, leader.melee_form, leader.ranged_form,
		leader.melee_fighter_form, leader.melee_support_form, leader.ranged_fighter_form, leader.ranged_support_form]
	var layout := [[0, 0.5, -1], [1, 0.25, 0], [1, 0.75, 0], [2, 0.1, 1], [2, 0.36, 1], [2, 0.64, 2], [2, 0.9, 2]]
	_centers.clear()
	_links.clear()
	for i in forms.size():
		var form: LeaderFormData = forms[i]
		var center := Vector2(column_x[layout[i][0]], 10.0 + NODE_SIZE / 2.0 + layout[i][1] * (custom_minimum_size.y - NODE_SIZE - 50.0))
		_centers.append(center)
		if layout[i][2] >= 0:
			_links.append(Vector2i(layout[i][2], i))
		if form == null:
			continue
		var item := FormButton.new()
		item.setup(form.monster, form == selected, NODE_SIZE, LABEL_WIDTH)
		item.button.theme_type_variation = &"ArcaneNodeButton"  # arcane summoner kit
		item.position = center - Vector2(LABEL_WIDTH / 2.0, NODE_SIZE / 2.0)
		item.pressed.connect(form_selected.emit.bind(form))
		add_child(item)
	queue_redraw()


## Arcane kit evolution lines (Chronicle 2026-12-23): square elbow paths,
## an ink outline round a violet core, a silver joint at each end and a
## glowing rune diamond at the bend.
const LINE_INK := Color("#0e0b1a")
const LINE_CORE := Color("#6a48c8")
const LINE_HI := Color("#9a6bff")
const JOINT := Color("#a0acc4")
const JOINT_HI := Color("#e2e8f4")


func _draw() -> void:
	for link in _links:
		var from := _centers[link.x] + Vector2(NODE_SIZE / 2.0, 0)
		var to := _centers[link.y] - Vector2(NODE_SIZE / 2.0, 0)
		var mid_x := roundf((from.x + to.x) / 2.0)
		var path := PackedVector2Array([from, Vector2(mid_x, from.y), Vector2(mid_x, to.y), to])
		draw_polyline(path, LINE_INK, 6.0)
		draw_polyline(path, LINE_CORE, 2.0)
		draw_line(path[2] + Vector2(1, 0), path[3], LINE_HI, 1.0)
		for end in [from, to]:
			draw_rect(Rect2(end - Vector2(3, 3), Vector2(6, 6)), LINE_INK)
			draw_rect(Rect2(end - Vector2(2, 2), Vector2(4, 4)), JOINT)
			draw_rect(Rect2(end - Vector2(2, 2), Vector2(2, 2)), JOINT_HI)
		var bend := Vector2(mid_x, to.y)
		var diamond := PackedVector2Array([bend + Vector2(0, -5), bend + Vector2(5, 0), bend + Vector2(0, 5), bend + Vector2(-5, 0)])
		draw_colored_polygon(diamond, LINE_INK)
		var inner := PackedVector2Array([bend + Vector2(0, -3), bend + Vector2(3, 0), bend + Vector2(0, 3), bend + Vector2(-3, 0)])
		draw_colored_polygon(inner, LINE_HI)
