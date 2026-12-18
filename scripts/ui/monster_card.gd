class_name MonsterCard
extends Button
## A clickable monster card (UI layout "Monster card", option B): trait
## icons stacked top-left (element, then class; names on hover), form stars
## top-right, the sprite filling the middle, then the name (in its rarity
## color), the Key line (wraps, never clipped) and the price. Full passive and skill text stay in the inspect
## panel (GDD readability).
## Used by the Summoning Gate, wave rewards, shops and the codex.

var monster: MonsterData
## False where the inspect panel shows the info instead of a tooltip.
var show_tooltip := true

@onready var _rarity_label: Label = %RarityLabel
@onready var _icon: MonsterIcon = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _traits: VBoxContainer = %Traits
@onready var _stars: RichTextLabel = %Stars
@onready var _price_label: Label = %PriceLabel

## Card height at Normal text size; bigger text makes the card taller.
const BASE_HEIGHT := 132.0
## Frame margins above and below the content.
const FRAME_Y := 17.0


func _ready() -> void:
	GameSettings.text_size_changed.connect(_fit_height)
	resized.connect(_fit_height)


func set_monster(data: MonsterData, price_text := "") -> void:
	monster = data
	disabled = false
	if not is_node_ready():
		await ready
	# Gold "★ key" line. (The pixel font only draws at 12 px or whole
	# multiples, so it can't go smaller than the name.)
	_rarity_label.text = MonsterInfo.key_text(data)
	_rarity_label.add_theme_color_override(&"font_color", MonsterInfo.KEY_COLOR)
	_rarity_label.visible = _rarity_label.text != ""
	_icon.monster = data
	_icon.silhouette = false
	_name_label.text = data.display_name
	_name_label.modulate = GameEnums.rarity_color(data.rarity)
	_show_traits(data)
	GoldText.apply(_price_label, price_text)
	_price_label.visible = price_text != ""
	tooltip_text = MonsterInfo.describe(data) if show_tooltip else ""
	_fit_height()


## Grows the card so the wrapped name, Key line and price never clip
## (Settings › Display › Text size).
func _fit_height() -> void:
	if not is_node_ready():
		return
	await get_tree().process_frame
	var height := FRAME_Y + _icon.custom_minimum_size.y
	for label: Label in [_name_label, _rarity_label, _price_label]:
		if label.visible and label.text != "":
			height += label.get_line_height() * label.get_line_count()
	var target := maxf(BASE_HEIGHT, ceilf(height))
	if not is_equal_approx(custom_minimum_size.y, target):
		custom_minimum_size.y = target


## Unseen codex entry: a dark silhouette of the sprite, name hidden.
func set_unknown(data: MonsterData) -> void:
	monster = null
	if not is_node_ready():
		await ready
	_rarity_label.text = ""
	_icon.monster = data
	_icon.silhouette = true
	_name_label.text = "???"
	_name_label.modulate = Color.WHITE
	_show_traits(null)
	_price_label.text = ""
	_price_label.visible = false
	tooltip_text = "Not seen yet"
	disabled = true


func clear() -> void:
	monster = null
	if not is_node_ready():
		await ready
	_rarity_label.text = ""
	_icon.monster = null
	_name_label.text = ""
	_show_traits(null)
	_price_label.text = ""
	tooltip_text = ""
	disabled = true


## Trait icons top-left and form stars top-right (none for `null` or a leader form).
func _show_traits(data: MonsterData) -> void:
	for child in _traits.get_children():
		child.queue_free()
	_stars.text = ""
	if data == null:
		return
	var traits := [[Readable.element_icon_path(data.element), GameEnums.element_name(data.element)],
		[Readable.class_icon_path(data.monster_class), GameEnums.class_name_of(data.monster_class)]]
	for entry in traits:
		var icon := TextureRect.new()
		icon.texture = load(entry[0])
		icon.custom_minimum_size = Vector2(16, 16)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.tooltip_text = entry[1]
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		_traits.add_child(icon)
	if not MonsterInfo.is_leader_form(data):
		_stars.text = "[right]%s[/right]" % MonsterInfo.form_stars_bb(data)
