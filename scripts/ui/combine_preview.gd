class_name CombinePreview
extends Control
## GDD drag-to-combine feedback while a gear piece is dragged over another:
## the target slot gets a gold outline and a tooltip shows the result (icon,
## name, effect); with no recipe the outline is red and the tip says
## "No recipe". Screen-space overlay; it never takes the mouse.

const GOLD := Color("#f2c14e")
const RED := Color("#e5484d")
const TIP_WIDTH := 230.0

var _outline: Panel
var _outline_style: StyleBoxFlat
var _tip: PanelContainer
var _icon: TextureRect
var _text: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline_style = StyleBoxFlat.new()
	_outline_style.draw_center = false
	_outline_style.set_border_width_all(3)
	_outline_style.set_corner_radius_all(4)
	_outline = Panel.new()
	_outline.add_theme_stylebox_override(&"panel", _outline_style)
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_outline)
	_tip = PanelContainer.new()
	_tip.theme_type_variation = &"PillPanel"
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_icon)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size.x = TIP_WIDTH
	_text.add_theme_font_size_override(&"normal_font_size", 12)
	_text.add_theme_font_size_override(&"bold_font_size", 12)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_text)
	_tip.add_child(row)
	add_child(_tip)
	hide_preview()


## Gold outline on `rect` and the result's tip. `choice_note` names the
## pick that follows (Element or Class Emblem).
func show_result(rect: Rect2, result: GearData, choice_note := "") -> void:
	var title := result.display_name if choice_note == "" else choice_note
	_icon.texture = GearIcon.texture(result, 2)
	_icon.show()
	_text.text = "[b]%s[/b]\n%s\n%s" % [title, MonsterInfo.stats_bbcode(result), Readable.format(result.description)]
	_show(rect, GOLD)


## Red outline on `rect` and a "No recipe" tip.
func show_refused(rect: Rect2) -> void:
	_icon.hide()
	_text.text = "[color=#%s]No recipe[/color]" % RED.to_html(false)
	_show(rect, RED)


func hide_preview() -> void:
	_outline.hide()
	_tip.hide()


func _show(rect: Rect2, color: Color) -> void:
	_outline_style.border_color = color
	_outline.position = rect.position - Vector2(3, 3)
	_outline.size = rect.size + Vector2(6, 6)
	_outline.show()
	_tip.show()
	_tip.reset_size()
	# Above the target, kept on screen.
	var screen := get_viewport_rect().size
	var at := Vector2(rect.get_center().x - _tip.size.x / 2.0, rect.position.y - _tip.size.y - 8.0)
	if at.y < 4.0:
		at.y = rect.end.y + 8.0
	_tip.position = at.clamp(Vector2(4, 4), screen - _tip.size - Vector2(4, 4))
