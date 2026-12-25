class_name MapBackdrop
extends Control
## Behind the event, rest and run end screens (Chronicle 2026-12-23): the
## act's parchment map, darkened, covering the screen.

const DIM := Color(0, 0, 0, 0.62)

var _sheet: Texture2D


static func add_to(screen: Control) -> MapBackdrop:
	var backdrop := MapBackdrop.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(backdrop)
	screen.move_child(backdrop, 0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var element: GameEnums.Element = RunState.act_map.theme if RunState.act_map else GameEnums.Element.FIRE
	backdrop._sheet = load("res://Sprites/UI/map/sheet_%s.png" % ActBanner.NAMES[element])
	var old := screen.get_node_or_null("Background")
	if old:
		old.hide()
	return backdrop


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1d1510"))
	if _sheet:
		var tex := _sheet.get_size()
		var k := maxf(size.x / tex.x, size.y / tex.y)
		var drawn := tex * k
		draw_texture_rect(_sheet, Rect2((size - drawn) / 2.0, drawn), false)
	draw_rect(Rect2(Vector2.ZERO, size), DIM)
