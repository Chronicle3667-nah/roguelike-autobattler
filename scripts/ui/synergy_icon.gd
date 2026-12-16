class_name SynergyIcon
extends Control
## Placeholder synergy icon: a disc in the element's colour, or a gray disc
## with the class initial (until icon art exists).

var synergy: SynergyData:
	set(value):
		synergy = value
		queue_redraw()
var active := true


func _draw() -> void:
	if synergy == null:
		return
	var center := size / 2.0
	var radius := minf(size.x, size.y) / 2.0 - 1.0
	var color := Color(0.55, 0.58, 0.68)
	if synergy.kind == SynergyData.Kind.ELEMENT:
		color = GameEnums.element_color(synergy.archetype as GameEnums.Element)
	if not active:
		color = color.darkened(0.45)
	draw_circle(center, radius, color)
	if synergy.kind == SynergyData.Kind.CLASS:
		var letter := synergy.display_name.left(1)
		var font := get_theme_default_font()
		var text_size := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_string(font, center + Vector2(-text_size.x / 2.0, 4.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.1, 0.1, 0.14))
