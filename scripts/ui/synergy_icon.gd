class_name SynergyIcon
extends Control
## Synergy icon: the trait's icon from Sprites/UI/icons (the same art the
## monster menus use inline), darkened while the synergy is inactive.

var synergy: SynergyData:
	set(value):
		synergy = value
		queue_redraw()
var active := true


func _draw() -> void:
	if synergy == null:
		return
	var path := Readable.element_icon_path(synergy.archetype as GameEnums.Element) if synergy.kind == SynergyData.Kind.ELEMENT else Readable.class_icon_path(synergy.archetype as GameEnums.MonsterClass)
	var texture: Texture2D = load(path)
	var side := minf(size.x, size.y)
	var rect := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
	draw_texture_rect(texture, rect, false, Color.WHITE if active else Color(0.45, 0.45, 0.5))
