class_name GearIcon
extends RefCounted
## Gear sprites (16x16 pixel art) at an integer scale with nearest
## filtering, for buttons, labels and drag previews.

## Scaled copies, by "path:scale".
static var _cache: Dictionary = {}


## The piece's sprite at `pixel_scale` × (null if it has none).
static func texture(piece: GearData, pixel_scale := 2) -> Texture2D:
	if piece == null or piece.icon == null:
		return null
	if pixel_scale == 1:
		return piece.icon
	var key := "%s:%d" % [piece.icon.resource_path, pixel_scale]
	if not _cache.has(key):
		# Button icons draw at the texture's own size, so scale the pixels
		# up once here (nearest) instead of stretching them.
		var image := piece.icon.get_image()
		image.resize(image.get_width() * pixel_scale, image.get_height() * pixel_scale, Image.INTERPOLATE_NEAREST)
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## Puts the sprite on a button (above its text when `above` is true).
static func apply(button: Button, piece: GearData, pixel_scale := 2, above := false) -> void:
	button.icon = texture(piece, pixel_scale)
	button.expand_icon = false
	if above:
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


## Inline BBCode sprite at 1× (16 px), joined to the text after it.
static func bb(piece: GearData) -> String:
	if piece == null or piece.icon == null:
		return ""
	return "[img width=16 height=16]%s[/img]%s" % [piece.icon.resource_path, Readable.JOIN]


## A drag preview: the sprite with the name beside it.
static func drag_preview(piece: GearData) -> Control:
	# Only the small gear sprite, centred on the cursor (like the monster
	# drag ghost), so the slot under it stays visible.
	var holder := Control.new()
	var icon := TextureRect.new()
	icon.texture = texture(piece, 2)
	icon.position = -icon.texture.get_size() / 2.0 if icon.texture else Vector2.ZERO
	icon.modulate.a = 0.9
	holder.add_child(icon)
	return holder
