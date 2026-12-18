extends Control
## Attached by RichTip.set_tip to script-less controls (buttons, slots) so
## their hover tooltip uses the rich, inspect-style text.


func _make_custom_tooltip(_for_text: String) -> Object:
	return RichTip.build(self)
