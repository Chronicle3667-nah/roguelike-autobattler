class_name MonsterCard
extends Button
## A clickable monster card (UI layout "Monster card", option B): trait
## icons stacked top-left (element, then class; names on hover), form stars
## top-right, the sprite filling the middle, then the name (in its rarity
## color), the Key line (wraps, never clipped) and the price. Full passive and skill text stay in the inspect
## panel (GDD readability).
## Used by the Summoning Gate, wave rewards, shops and the codex.

var monster: MonsterData
## Set instead of `monster` on a gear card (set_gear).
var gear: GearData
## False where the inspect panel shows the info instead of a tooltip.
var show_tooltip := true

@onready var _rarity_label: Label = %RarityLabel
@onready var _icon: MonsterIcon = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _traits: VBoxContainer = %Traits
@onready var _traits_pill: PanelContainer = %TraitsPill
@onready var _stars_pill: PanelContainer = %StarsPill
@onready var _stars: RichTextLabel = %Stars
@onready var _price_label: Label = %PriceLabel
@onready var _content: VBoxContainer = $Content

## Card height at Normal text size; bigger text makes the card taller.
const BASE_HEIGHT := 132.0
## Frame margins above and below the content.
const FRAME_Y := 41.0


## Card names: the large Alagard font, one line. A name too long for the card
## gets a proportionally smaller size, so it never wraps into the sprite area.
## Drawn from the outlines (no fixed bitmap size) so any size stays even.
const NAME_SIZE := 16
const NAME_MIN_SIZE := 9
static var _name_font: FontFile
## Key line: the small Romulus font. The ★ is glued to the first word; if a
## word doesn't fit the card width the line shrinks in proportion instead of
## breaking it mid-word.
const KEY_SIZE := 16
static var _key_font: FontFile
## Gear cards: the gear sprite in the sprite area and its stats as icons.
var _gear_sprite: TextureRect
var _gear_stats: RichTextLabel


func _ready() -> void:
	if _name_font == null:
		_name_font = (load("res://Fonts/alagard_pixel.tres") as FontFile).duplicate()
		_name_font.fixed_size = 0
		_name_font.clear_cache()  # the copy carries glyphs cached at the fixed size
	_traits_pill.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_stars_pill.add_theme_stylebox_override(&"panel", _star_tab_style())
	_name_label.add_theme_font_override(&"font", _name_font)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_name_label.clip_text = true
	_name_label.set_meta(TextScale.FIXED, true)
	if _key_font == null:
		_key_font = (load("res://Fonts/romulus_pixel.tres") as FontFile).duplicate()
		_key_font.fixed_size = 0
		_key_font.clear_cache()
	_rarity_label.add_theme_font_override(&"font", _key_font)
	_rarity_label.set_meta(TextScale.FIXED, true)
	GameSettings.text_size_changed.connect(_fit_height)
	resized.connect(_fit_height)


func set_monster(data: MonsterData, price_text := "") -> void:
	monster = data
	gear = null
	disabled = false
	if not is_node_ready():
		await ready
	_show_gear_parts(false)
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
	if show_tooltip:
		RichTip.set_tip(self, MonsterInfo.describe_bb(data))
	else:
		remove_meta(RichTip.META)
		tooltip_text = ""
	_fit_height()


## Gear on the same card kit: sprite in the middle, name, stats as icons
## ("+150❤"), tier badge top-right and the price on its own bottom row.
func set_gear(piece: GearData, price_text := "") -> void:
	monster = null
	gear = piece
	disabled = false
	if not is_node_ready():
		await ready
	_show_gear_parts(true)
	_icon.monster = null
	_gear_sprite.texture = GearIcon.texture(piece, 3)
	_name_label.text = piece.display_name
	_name_label.modulate = Color.WHITE
	_rarity_label.text = ""
	_rarity_label.visible = false
	_gear_stats.text = "[center]%s[/center]" % Readable.on_parchment(MonsterInfo.stats_bbcode(piece).trim_suffix("."))
	_show_traits(null)
	_stars_pill.visible = true
	_stars.text = "[center][color=#231b17]T%d[/color][/center]" % piece.tier
	GoldText.apply(_price_label, price_text)
	_price_label.visible = price_text != ""
	RichTip.set_tip(self, MonsterInfo.describe_gear_bb(piece))
	_fit_height()


## Items (healing, mutation) on the same card kit (Chronicle 2026-12-23): the
## item on its medallion (green healing, purple mutation), its name and
## what it does under it.
func set_item(item: ItemData, price_text := "") -> void:
	monster = null
	gear = null
	disabled = false
	if not is_node_ready():
		await ready
	_show_gear_parts(true)
	_icon.monster = null
	_gear_sprite.texture = PillMaker.item_data_badge(item, 2)
	_name_label.text = item.display_name
	_name_label.modulate = Color.WHITE
	_rarity_label.text = ""
	_rarity_label.visible = false
	_gear_stats.text = "[center]%s[/center]" % Readable.on_parchment(Readable.format(item.description))
	_show_traits(null)
	_stars_pill.visible = false
	GoldText.apply(_price_label, price_text)
	_price_label.visible = price_text != ""
	RichTip.set_tip(self, "[b]%s[/b]\n%s" % [item.display_name, Readable.format(item.description)])
	_fit_height()


func _show_gear_parts(on: bool) -> void:
	if on and _gear_sprite == null:
		_gear_sprite = TextureRect.new()
		_gear_sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_gear_sprite.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_gear_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.add_child(_gear_sprite)
		_gear_stats = RichTextLabel.new()
		_gear_stats.bbcode_enabled = true
		_gear_stats.fit_content = true
		_gear_stats.scroll_active = false
		_gear_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_gear_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gear_stats.add_theme_color_override(&"default_color", RichTip.INK)
		_content.add_child(_gear_stats)
		_content.move_child(_gear_stats, _rarity_label.get_index() + 1)
	if _gear_sprite:
		_gear_sprite.visible = on
		_gear_stats.visible = on


## Grows the card so the wrapped name, Key line and price never clip
## (Settings › Display › Text size).
func _fit_height() -> void:
	if not is_node_ready():
		return
	await get_tree().process_frame
	_fit_name()
	_fit_key()
	# The pixel fonts carry empty space above the letters: pull the name, Key
	# lines and price closer together so the sprite gets the room.
	var tight := -floori(3 * TextScale.factor)
	_content.add_theme_constant_override(&"separation", tight)
	# ...but keep the price clear of the Key line above it.
	_price_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_price_label.custom_minimum_size.y = _price_label.get_line_height() - tight
	var line_gap := -floori(2 * TextScale.factor)
	_rarity_label.add_theme_constant_override(&"line_spacing", line_gap)
	var height := FRAME_Y + _icon.custom_minimum_size.y
	height += _name_label.custom_minimum_size.y + tight
	if _rarity_label.visible and _rarity_label.text != "":
		var lines := _rarity_label.get_line_count()
		height += tight + _rarity_label.get_line_height() * lines + line_gap * (lines - 1)
	if _gear_stats and _gear_stats.visible:
		height += tight + _gear_stats.get_content_height()
	if _price_label.visible:
		height += tight + _price_label.custom_minimum_size.y
	var target := maxf(BASE_HEIGHT, ceilf(height))
	if not is_equal_approx(custom_minimum_size.y, target):
		custom_minimum_size.y = target


## Name size: the scaled base size, or smaller in proportion so the whole
## name fits on one line.
func _fit_name() -> void:
	var base := TextScale.size(NAME_SIZE)
	var room := size.x - 22.0
	var width := _name_font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x
	var fitted := base
	if room > 0.0 and width > room:
		fitted = maxi(NAME_MIN_SIZE, floori(base * room / width))
		while fitted > NAME_MIN_SIZE and _name_font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > room:
			fitted -= 1
	_name_label.add_theme_font_size_override(&"font_size", fitted)
	# Same row height for every name, so every sprite gets the same room.
	_name_label.custom_minimum_size.y = ceilf(_name_font.get_height(base))


func _fit_key() -> void:
	var base := TextScale.size(KEY_SIZE)
	var room := size.x - 22.0
	var fitted := base
	if room > 0.0:
		while fitted > NAME_MIN_SIZE and _widest_word(_rarity_label.text, fitted) > room:
			fitted -= 1
	_rarity_label.add_theme_font_size_override(&"font_size", fitted)


func _widest_word(text: String, font_size: int) -> float:
	var widest := 0.0
	for word in text.split(" ", false):
		widest = maxf(widest, _key_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest


## Unseen codex entry: a dark silhouette of the sprite, name hidden.
func set_unknown(data: MonsterData) -> void:
	monster = null
	gear = null
	if not is_node_ready():
		await ready
	_show_gear_parts(false)
	_rarity_label.text = ""
	_icon.monster = data
	_icon.silhouette = true
	_name_label.text = "???"
	_name_label.modulate = Color.WHITE
	_show_traits(null)
	_price_label.text = ""
	_price_label.visible = false
	remove_meta(RichTip.META)
	tooltip_text = "Not seen yet"
	disabled = true


func clear() -> void:
	monster = null
	gear = null
	if not is_node_ready():
		await ready
	_show_gear_parts(false)
	_rarity_label.text = ""
	_icon.monster = null
	_name_label.text = ""
	_show_traits(null)
	_price_label.text = ""
	remove_meta(RichTip.META)
	tooltip_text = ""
	disabled = true


## Placeholder pill behind the trait icons and the stars (Chronicle's card
## sketch; frame kit v2 will bring the art: Sprites/UI/icons_todo.md).
## Class colours for the trait pills (my picks; elements use GameEnums).
const CLASS_COLORS := {
	GameEnums.MonsterClass.BEAST: Color("#c8793a"),
	GameEnums.MonsterClass.AQUATIC: Color("#2fa3a8"),
	GameEnums.MonsterClass.AVIAN: Color("#8fb8de"),
	GameEnums.MonsterClass.DRACONIC: Color("#9a5cc6"),
	GameEnums.MonsterClass.REPTILIAN: Color("#5f9e3a"),
}


## A pill in the trait's colour: light tint inside, darker rim.
static func _trait_pill_style(color: Color) -> StyleBoxFlat:
	var box := _pill_style()
	box.bg_color = color.lerp(Color("#f3e7c9"), 0.45)
	box.border_color = color.darkened(0.45)
	return box


## Hand-drawn star pill (kit mix, tools/make_kit_mix.py): gold-rimmed parchment tab.
static func _star_tab_style() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = preload("res://Sprites/UI/kit_mix/tab.png")
	box.set_texture_margin_all(4.0)
	box.set_content_margin_all(3.0)
	box.content_margin_left = 4.0
	box.content_margin_right = 4.0
	return box


static func _pill_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#5a4632")
	box.border_color = Color("#2e2218")
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.set_content_margin_all(2)
	return box


## Trait icons top-left and form stars top-right (none for `null` or a leader form).
func _show_traits(data: MonsterData) -> void:
	for child in _traits.get_children():
		child.queue_free()
	_stars.text = ""
	_traits_pill.visible = data != null
	_stars_pill.visible = data != null and not MonsterInfo.is_leader_form(data)
	if data == null:
		return
	var traits := [[Readable.element_icon_path(data.element), GameEnums.element_name(data.element), GameEnums.element_color(data.element)],
		[Readable.class_icon_path(data.monster_class), GameEnums.class_name_of(data.monster_class), CLASS_COLORS[data.monster_class]]]
	for entry in traits:
		# Hand-drawn synergy badge: medallion in the trait color, icon baked in.
		var icon := TextureRect.new()
		icon.texture = PillMaker.badge(entry[2], entry[0])
		icon.custom_minimum_size = Vector2(PillMaker.CIRCLE, PillMaker.CIRCLE)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.tooltip_text = entry[1]
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		_traits.add_child(icon)
	if not MonsterInfo.is_leader_form(data):
		_stars.text = MonsterInfo.form_stars_bb(data)


## Inspect-style hover text (RichTip) instead of plain words.
func _make_custom_tooltip(_for_text: String) -> Object:
	return RichTip.build(self)
