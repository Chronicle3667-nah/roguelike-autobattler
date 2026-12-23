class_name NotePin
extends TextureRect
## Brass push pin at the top center of a pinned note (kit v2, Chronicle
## 2026-12-23). Kept apart from the note texture so the 9-slice never
## stretches it.

const TEXTURE := preload("res://Sprites/UI/kit_v2/pin_x2.png")


static func attach(target: Control) -> NotePin:
	var pin := NotePin.new()
	pin.texture = TEXTURE
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pin.offset_left = -TEXTURE.get_width() / 2.0
	pin.offset_right = TEXTURE.get_width() / 2.0
	pin.offset_top = 2.0
	pin.offset_bottom = 2.0 + TEXTURE.get_height()
	if target is Container:
		# A container would stretch the pin to fill it: hang it on a holder.
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin.offset_top -= 10.0
		pin.offset_bottom -= 10.0
		holder.add_child(pin)
		target.add_child(holder)
		return pin
	target.add_child(pin)
	return pin
