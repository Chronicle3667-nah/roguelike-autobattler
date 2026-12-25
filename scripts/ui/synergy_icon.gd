class_name SynergyIcon
extends Control
## Synergy icon: the hand-drawn synergy badge (PillMaker.badge), the same one
## the monster cards show. Greyed while the synergy is inactive.

var synergy: SynergyData:
	set(value):
		synergy = value
		queue_redraw()
var active := true


func _draw() -> void:
	if synergy == null:
		return
	var is_element := synergy.kind == SynergyData.Kind.ELEMENT
	var path := Readable.element_icon_path(synergy.archetype as GameEnums.Element) if is_element else Readable.class_icon_path(synergy.archetype as GameEnums.MonsterClass)
	var color: Color = GameEnums.element_color(synergy.archetype) if is_element else MonsterCard.CLASS_COLORS.get(synergy.archetype, Color.GRAY)
	var side := minf(size.x, size.y)
	var rect := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
	draw_texture_rect(PillMaker.badge(color, path, active), rect, false)
