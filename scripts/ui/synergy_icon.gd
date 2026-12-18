class_name SynergyIcon
extends Control
## Synergy icon: the trait's icon from Sprites/UI/icons (the same art the
## monster menus use inline) on a pill in the trait's color, like the monster
## cards, so light icons (Avian's white feather) stay readable on dark rows.
## Darkened while the synergy is inactive; a "?" pill if the icon is missing.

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
	var tint := Color.WHITE if active else Color(0.45, 0.45, 0.5)
	var side := minf(size.x, size.y)
	var rect := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
	var pill := MonsterCard._trait_pill_style(color)
	pill.draw(get_canvas_item(), rect)
	if not active:
		draw_rect(rect, Color(0, 0, 0, 0.35))
	var inner := rect.grow(-2.0)
	var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
	if texture == null:
		draw_string(get_theme_default_font(), inner.position + Vector2(inner.size.x * 0.3, inner.size.y * 0.8), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(inner.size.y), Color("#2e2218"))
		return
	draw_texture_rect(texture, inner, false, tint)
