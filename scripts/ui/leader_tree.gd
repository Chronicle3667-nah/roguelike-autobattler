class_name LeaderTree
extends Control
## GDD leader branch tree: the base form, the melee and ranged forms, then
## the attack and support version of each, drawn with the forms themselves
## and joined by lines. Clicking a form selects it.

signal form_selected(form: LeaderFormData)

const COLUMN_X: Array[float] = [0.1, 0.48, 0.86]
const NODE_SIZE := 52.0
## Wide enough that form names stay on one line and clear the node below.
const LABEL_WIDTH := 116.0

var _centers: Array[Vector2] = []
var _links: Array[Vector2i] = []


func build(leader: LeaderData, selected: LeaderFormData) -> void:
	for child in get_children():
		child.queue_free()
	custom_minimum_size = Vector2(410, 390)
	# Column, vertical slot (0..1) and parent index of each form.
	var forms := [leader.base_form, leader.melee_form, leader.ranged_form,
		leader.melee_fighter_form, leader.melee_support_form, leader.ranged_fighter_form, leader.ranged_support_form]
	var layout := [[0, 0.5, -1], [1, 0.25, 0], [1, 0.75, 0], [2, 0.1, 1], [2, 0.36, 1], [2, 0.64, 2], [2, 0.9, 2]]
	_centers.clear()
	_links.clear()
	for i in forms.size():
		var form: LeaderFormData = forms[i]
		var center := Vector2(COLUMN_X[layout[i][0]] * custom_minimum_size.x, 10.0 + NODE_SIZE / 2.0 + layout[i][1] * (custom_minimum_size.y - NODE_SIZE - 50.0))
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


func _draw() -> void:
	for link in _links:
		draw_line(_centers[link.x] + Vector2(NODE_SIZE / 2.0, 0), _centers[link.y] - Vector2(NODE_SIZE / 2.0, 0), Color("#41496a"), 2.0)
