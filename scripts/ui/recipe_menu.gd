class_name RecipeMenu
extends Control
## GDD recipe menu, opened from the backpack's Recipes button. Starts from a
## component: the 7 components are listed on the left; picking one (or
## hovering / long-pressing a backpack piece while the menu is open) shows on
## the right everything it can make, with the other piece needed and the
## result's effect. Tier 3 results list the tier 2 pieces they need.

const GOLD := "#f2c14e"
const MUTED := "#9aa1b9"

var _buttons := {}  # GearData -> Button

@onready var _components: VBoxContainer = %Components
@onready var _results: RichTextLabel = %Results
@onready var _close_button: Button = %CloseButton


## Paper kit (Chronicle 2026-12-23): the window is a parchment page, the
## component list paper plates, all text in ink.
const PAGE_THEME := preload("res://resources/ui/page_theme.tres")
const INK := Color("#231b17")
const AMBER := Color("#8a5a12")


func _ready() -> void:
	hide()
	var panel: PanelContainer = $Panel
	panel.theme = PAGE_THEME
	for label: Label in [$Panel/VBox/Header/Title, $Panel/VBox/Body/Components/ComponentsTitle]:
		label.add_theme_color_override(&"font_color", INK if label.name == "Title" else AMBER)
		label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0))
	_results.add_theme_color_override(&"default_color", INK)
	_close_button.pressed.connect(hide)
	var group := ButtonGroup.new()
	for piece in GameData.gear_of_tier(1):
		var button := Button.new()
		button.text = piece.display_name
		GearIcon.apply(button, piece, 2)
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(show_piece.bind(piece))
		_components.add_child(button)
		_buttons[piece] = button


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func open(piece: GearData = null) -> void:
	show()
	show_piece(piece if piece else GameData.gear_of_tier(1)[0])


## A component shows what it makes; a tier 2 piece shows its recipe and the
## tier 3 gear that uses it.
func show_piece(piece: GearData) -> void:
	if _buttons.has(piece):
		_buttons[piece].set_pressed_no_signal(true)
	var lines: PackedStringArray = []
	var tier_2: Array[GearData] = []
	if piece.tier == 1:
		lines.append("[b]%s makes[/b]" % piece.display_name)
		for result in GameData.gear_of_tier(2):
			if not result.recipe.has(piece) or _is_extra_emblem(result):
				continue
			tier_2.append(result)
			var other: PackedStringArray = []
			var rest := result.recipe.duplicate()
			rest.erase(piece)
			for part in rest:
				other.append(GearIcon.bb(part) + part.display_name)
			lines.append("+ %s  =  %s[color=%s]%s[/color]\n[color=%s]%s %s[/color]" % [" + ".join(other), GearIcon.bb(result), GOLD, _result_name(result), MUTED, MonsterInfo.stats_bbcode(result), Readable.format(_result_effect(result))])
		lines.append("+ 2 more %s  =  [color=%s]Element Emblem[/color]\n[color=%s]Choose an element when crafting; counts as that element.[/color]" % [piece.display_name, GOLD, MUTED])
	else:
		lines.append("[b]%s[/b]  [color=%s](tier %d)[/color]\n%s = %s\n[color=%s]%s %s[/color]" % [piece.display_name, MUTED, piece.tier, MonsterInfo.recipe_text(piece), piece.display_name, MUTED, MonsterInfo.stats_bbcode(piece), Readable.format(piece.description)])
		tier_2.append(piece)
	var tier_3: PackedStringArray = []
	for result in GameData.gear_of_tier(3):
		if result.recipe_any_three_same:
			continue
		for part in result.recipe:
			if tier_2.has(part):
				tier_3.append("%s  =  %s[color=%s]%s[/color]\n[color=%s]%s[/color]" % [MonsterInfo.recipe_text(result), GearIcon.bb(result), GOLD, result.display_name, MUTED, Readable.format(result.description)])
				break
	if not tier_3.is_empty():
		lines.append("\n[b]Tier 3 that uses these[/b]")
		lines.append_array(tier_3)
	_results.text = Readable.on_parchment("\n\n".join(lines))


## The 5 Class Emblems share one recipe; list it once as "Class Emblem".
func _is_extra_emblem(piece: GearData) -> bool:
	return piece.has_effect(GearData.Effect.SECOND_CLASS) and piece.granted_class != GameEnums.MonsterClass.BEAST


func _result_name(piece: GearData) -> String:
	return "Class Emblem" if piece.has_effect(GearData.Effect.SECOND_CLASS) else piece.display_name


func _result_effect(piece: GearData) -> String:
	return "Choose a class when crafting; counts as that class." if piece.has_effect(GearData.Effect.SECOND_CLASS) else piece.description
