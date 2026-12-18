class_name RichTip
extends RefCounted
## Hover tooltips with the inspect panel's look: stat icons, colored
## keywords, skill/passive tags (BBCode) instead of plain words.
## RichTip.set_tip(control, bbcode) stores the text on the control; a
## control without a script gets RichTipHost, which builds the tooltip.
## Controls with their own script call RichTip.build(self) from
## _make_custom_tooltip.

const META := &"rich_tip"
## Tooltip text width at Normal text size; grows with Settings › Text size.
const WIDTH := 300.0
const INK := Color("#231b17")
const HOST := preload("res://scripts/ui/rich_tip_host.gd")


static func set_tip(control: Control, bbcode: String) -> void:
	control.set_meta(META, bbcode)
	# Plain copy: keeps tooltips working where no custom one is built.
	control.tooltip_text = strip(bbcode)
	if control.get_script() == null:
		control.set_script(HOST)


## The tooltip control for `control`, or null for a plain one.
static func build(control: Control) -> Control:
	if not control.has_meta(META):
		return null
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH * TextScale.factor
	label.add_theme_color_override(&"default_color", INK)
	label.text = Readable.on_parchment(control.get_meta(META))
	# Keep the last line clear of the tooltip frame's bottom border.
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_bottom", 8)
	margin.add_theme_constant_override(&"margin_top", 2)
	margin.add_child(label)
	return margin


## BBCode without its tags (images dropped).
static func strip(bbcode: String) -> String:
	var no_img := RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*\\[/img\\]").sub(bbcode, "", true)
	return RegEx.create_from_string("\\[[^\\]]*\\]").sub(no_img, "", true).strip_edges()
