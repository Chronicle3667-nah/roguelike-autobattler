class_name GoldText
extends TextureRect
## Shows the gold coin icon inside a Label's or Button's text, in place of the
## word "Gold". Write the text with the {g} marker where the coin goes:
##   GoldText.apply(label, "%d{g}" % price)      -> "8 (coin)"
## The marker becomes a gap of spaces and a coin child sits on top of it.
## If other code later sets the text directly, the coin hides itself.

const COIN := "res://Sprites/UI/icons/gold.png"
const MARK := "{g}"
const NODE_NAME := "GoldCoin"

var _shown_text := ""
var _prefix := ""
var _pad := ""


## Sets `text` on a Label or Button, drawing the coin where {g} is.
static func apply(control: Control, text: String) -> void:
	var coin := control.get_node_or_null(NODE_NAME) as GoldText
	if not text.contains(MARK) or not (control is Label or control is Button):
		control.set(&"text", text.replace(MARK, " Gold"))
		if coin:
			coin.hide()
		return
	if coin == null:
		coin = GoldText.new()
		coin.name = NODE_NAME
		coin.texture = load(COIN)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		control.add_child(coin, false, Node.INTERNAL_MODE_FRONT)
		control.resized.connect(coin._place)
	coin._setup(control, text)


func _setup(control: Control, text: String) -> void:
	var font := control.get_theme_font(&"font")
	var font_size := control.get_theme_font_size(&"font_size")
	var px := _coin_px(font_size)
	var space_w := maxf(font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 1.0)
	_pad = " ".repeat(int(ceil((px + 2.0) / space_w)))
	var at := text.find(MARK)
	_prefix = text.substr(0, at)
	_shown_text = text.substr(0, at) + _pad + text.substr(at + MARK.length()).replace(MARK, "")
	control.set(&"text", _shown_text)
	size = Vector2(px, px)
	show()
	_place.call_deferred()


func _process(_delta: float) -> void:
	var parent := get_parent() as Control
	if visible and parent and String(parent.get(&"text")) != _shown_text:
		hide()


static func _coin_px(font_size: int) -> float:
	return 16.0 if font_size < 20 else 32.0


## Puts the coin over the gap, following the control's alignment.
func _place() -> void:
	var control := get_parent() as Control
	if control == null or not visible:
		return
	var font := control.get_theme_font(&"font")
	var font_size := control.get_theme_font_size(&"font_size")
	var lines := _shown_text.split("\n")
	var before_lines := _prefix.split("\n")
	var line_index := before_lines.size() - 1
	var line_prefix := before_lines[line_index]
	var line_w := font.get_string_size(lines[line_index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var prefix_w := font.get_string_size(line_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pad_w := font.get_string_size(_pad, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var line_h := font.get_height(font_size)
	var box: StyleBox
	var h_align := HORIZONTAL_ALIGNMENT_CENTER
	var v_align := VERTICAL_ALIGNMENT_CENTER
	if control is Label:
		var label := control as Label
		box = label.get_theme_stylebox(&"normal")
		h_align = label.horizontal_alignment
		v_align = label.vertical_alignment
		line_h += label.get_theme_constant(&"line_spacing")
	else:
		var button := control as Button
		box = button.get_theme_stylebox(&"normal")
		h_align = button.alignment
	var area := Rect2(Vector2.ZERO, control.size)
	if box:
		area = area.grow_individual(-box.get_margin(SIDE_LEFT), -box.get_margin(SIDE_TOP), -box.get_margin(SIDE_RIGHT), -box.get_margin(SIDE_BOTTOM))
	if control is Button and (control as Button).icon:
		var shift := (control as Button).icon.get_width() + control.get_theme_constant(&"h_separation")
		area.position.x += shift
		area.size.x -= shift
	var x := area.position.x
	match h_align:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (area.size.x - line_w) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += area.size.x - line_w
	var total_h := line_h * lines.size()
	var y := area.position.y
	match v_align:
		VERTICAL_ALIGNMENT_CENTER:
			y += (area.size.y - total_h) / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			y += area.size.y - total_h
	position = Vector2(x + prefix_w + (pad_w - size.x) / 2.0, y + line_index * line_h + (line_h - size.y) / 2.0).round()
