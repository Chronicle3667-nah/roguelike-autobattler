class_name MonsterCard
extends Button
## A clickable monster card: rarity, image, name, archetypes and price.
## Used by the Summoning Gate, wave rewards, shops and the codex.

var monster: MonsterData
## False where the inspect panel shows the info instead of a tooltip.
var show_tooltip := true

@onready var _rarity_label: Label = %RarityLabel
@onready var _icon: MonsterIcon = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _archetype_label: Label = %ArchetypeLabel
@onready var _price_label: Label = %PriceLabel


func set_monster(data: MonsterData, price_text := "") -> void:
	monster = data
	disabled = false
	if not is_node_ready():
		await ready
	_rarity_label.text = GameEnums.rarity_name(data.rarity)
	_rarity_label.modulate = GameEnums.rarity_color(data.rarity)
	_icon.monster = data
	_name_label.text = data.display_name
	_name_label.modulate = GameEnums.rarity_color(data.rarity)
	_archetype_label.text = data.archetype_text()
	_price_label.text = price_text
	_price_label.visible = price_text != ""
	tooltip_text = MonsterInfo.describe(data) if show_tooltip else ""


func clear() -> void:
	monster = null
	if not is_node_ready():
		await ready
	_rarity_label.text = ""
	_icon.monster = null
	_name_label.text = ""
	_archetype_label.text = ""
	_price_label.text = ""
	tooltip_text = ""
	disabled = true
