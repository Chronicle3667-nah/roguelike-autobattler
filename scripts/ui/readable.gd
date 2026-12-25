class_name Readable
extends RefCounted
## GDD "Readability: icons and colors": one place that knows every stat icon,
## attack-kind color and status keyword, and turns plain description text
## ("+12% Attack. In frontline: melee hits burn ...") into icon BBCode for
## RichTextLabels, or into plain icon text for tooltips.
## Icons are the 16x16 pixel icons in Sprites/UI (a few temporary
## placeholders). Bright colors suit the dark slate panels; on_parchment()
## turns them into the darker shades for parchment panels.

const ICONS := "res://Sprites/UI/icons/"
const ICONS_V1 := "res://Sprites/UI/icons_v1/"
## Temporary pixel placeholders until those icons are drawn.
const ICONS_TEMP := "res://Sprites/UI/icons_placeholder/"
## Inline icon size: the 32 px icons at half size, about the text height.
const ICON_PX := 16

## Each style: [icon path, bright color (dark slate panels), name,
## dark color (parchment panels)].
const STAT_ICONS := {
	GameEnums.Stat.HP: [ICONS + "heart.png", "#ff6b6b", "HP", "#b8323a"],
	GameEnums.Stat.ATTACK: [ICONS + "attack.png", "#ff9a3c", "Attack", "#b5541a"],
	GameEnums.Stat.DEFENSE: [ICONS + "defense.png", "#6aa8ff", "Defense", "#2c5f9e"],
	GameEnums.Stat.SPEED: [ICONS + "move_speed.png", "#4fd1c5", "Speed", "#1f7f78"],
	GameEnums.Stat.ATTACK_SPEED: [ICONS + "attack_speed.png", "#ffd84a", "Attack speed", "#8f6c00"],
	GameEnums.Stat.RANGE: [ICONS + "range.png", "#7be07b", "Range", "#3d8a2e"],
	GameEnums.Stat.SKILL_RATE: [ICONS + "skill_rate.png", "#c08bff", "Skill bar", "#7b45b8"],
}

enum Kind { MELEE, RANGED, SKILL, ULTIMATE }
const KIND_STYLE := {
	Kind.MELEE: [ICONS + "melee.png", "#ffffff", "Melee", "#2b2620"],
	Kind.RANGED: [ICONS + "ranged.png", "#7fd3ff", "Ranged", "#2f6ea8"],
	Kind.SKILL: [ICONS + "skill.png", "#ff6bd6", "Skill", "#b0267f"],
	Kind.ULTIMATE: [ICONS + "ultimate.png", "#ffd84a", "Ultimate", "#9a6b00"],
}

## Damage number colors (battle) that are not an attack kind.
const DOT_COLOR := Color("#ff9a3c")
const POISON_COLOR := Color("#b6f05a")
const HEAL_COLOR := Color("#5ee08a")
const SHIELD_COLOR := Color("#c7d3e6")

## Status keyword -> [icon path, bright color, name, rule shown on hover, dark color].
const STATUS := {
	&"burn": [ICONS + "burn.png", "#ff9a3c", "Burn", "Takes damage every second for a few seconds (10% of the attacker's Attack per second unless stated). A new burn refreshes the old one.", "#c0441c"],
	&"stun": [ICONS + "stun.png", "#ffe066", "Stun", "Can't move, attack or fill its skill bar. Afterwards it can't be stunned again for 1.5 s.", "#8f6c00"],
	&"slow": [ICONS + "slow.png", "#9fd4ff", "Slow", "Moves slower for a few seconds.", "#2f6ea8"],
	&"shield": [ICONS + "shield.png", "#c7d3e6", "Shield", "Absorbs damage before HP is lost.", "#4f6683"],
	&"heal": [ICONS + "heal.png", "#5ee08a", "Heal", "Restores HP, up to max HP.", "#2e8a4e"],
	&"poison": [ICONS + "poison.png", "#b6f05a", "Poison", "Takes damage over time.", "#5d8a12"],
	&"chain": [ICONS + "chain.png", "#ffd84a", "Chain", "Jumps to a new nearby enemy for 50% of the damage.", "#8f6c00"],
	&"splash": [ICONS + "splash.png", "#ff9a3c", "Splash", "Also hits enemies around the target.", "#c0441c"],
	&"thorns": [ICONS + "thorns.png", "#7be07b", "Thorns", "Attackers that hit it take damage back.", "#3d7a2e"],
}

const ROW_FRONT := [ICONS + "row_front.png", "#e6804d", "Frontline", "#9c4a1e"]
const ROW_BACK := [ICONS + "row_back.png", "#66b3ff", "Backline", "#2f6ea8"]
const INACTIVE_COLOR := "#6b7086"
const UP_COLOR := "#5ee08a"
const DOWN_COLOR := "#ff8080"
const DIM_COLOR := "#6b7086"
## Kit-style pill behind tags (Melee, Ranged, Skill, rows): parchment fill,
## 1 px border and text in the tag's dark color. Same on every panel.
const PILL_FILL := "#f3e7c9"
const INACTIVE_DARK := "#8a7f6a"
## Word joiner: no line break between a number, its icon and its word.
const JOIN := "\u2060"
const NBSP := "\u00a0"
## Rarity word colors (bright, for slate; parchment shades below).
const RARITY_COLORS := ["#b8bfcc", "#5fa8ff", "#d38bff"]
## Bright (slate panel) color -> darker shade for parchment panels.
const PARCHMENT_EXTRA := {
	"#b8bfcc": "#6e6455", "#5fa8ff": "#2c5f9e", "#d38bff": "#7b2fa8",
	"#5ee08a": "#2e8a4e", "#ff8080": "#b8323a", "#6b7086": "#8a7f6a",
	"#9aa1b9": "#6e6455", "#b48cff": "#7b45b8", "#f2c14e": "#9a6b00",
	"#e6804d": "#9c4a1e", "#66b3ff": "#2f6ea8",
}

## Words a stat can be written as in data text -> stat.
const STAT_WORDS := {
	"max HP": GameEnums.Stat.HP, "HP": GameEnums.Stat.HP, "attack speed": GameEnums.Stat.ATTACK_SPEED,
	"Attack speed": GameEnums.Stat.ATTACK_SPEED, "Attack": GameEnums.Stat.ATTACK,
	"Defense": GameEnums.Stat.DEFENSE, "Speed": GameEnums.Stat.SPEED, "Range": GameEnums.Stat.RANGE,
	"faster skill bar": GameEnums.Stat.SKILL_RATE, "skill bar": GameEnums.Stat.SKILL_RATE, "Skill bar": GameEnums.Stat.SKILL_RATE,
}

## How the row part of a passive is shown.
enum RowState { UNKNOWN, ACTIVE, INACTIVE }

static var _token: RegEx
static var _row_line: RegEx


static func _regexes() -> void:
	if _token:
		return
	var stat := "max HP|HP|[Aa]ttack speed|Attack|Defense|Speed|Range|faster skill bar|[Ss]kill bar"
	# 1: a number with its stat ("+12% Attack", "+20 px Range").
	# 2: a stat word alone.  3: an attack kind.  4: a status keyword.
	_token = RegEx.create_from_string(
		"(?<num>[+-]?\\d+(?:\\.\\d+)?%?)\\s*(?:px/s |px )?(?<nstat>" + stat + ")\\b"
		+ "|\\b(?<stat>" + stat + ")\\b"
		+ "|\\b(?<kind>[Mm]elee|[Rr]anged|[Ss]kill|[Uu]ltimate)\\b"
		+ "|\\b(?<status>(?i:burn(?:s|ing|ed)?|stun(?:s|ning|ned)?|slow(?:s|ed|ing)?|shield(?:s|ed)?|heal(?:s|ing|ed)?|chain(?:s|ed)?|splash(?:es)?|thorns?|poison(?:s|ed)?))\\b")
	_row_line = RegEx.create_from_string("^In (frontline|backline):\\s*")


static func full_text() -> bool:
	return GameSettings.show_full_text


# --- Icons ---

## Inline 16 px icon on the text line (with its name as the hover text).
## Evolution form as gold stars with a dark outline: filled up to `form`,
## dim up to `max_form` (★★☆).
const STAR_COLOR := "#f2c14e"
const STAR_OUTLINE := "#3a2800"
const STAR_DIM := "#8c8064"


const STAR_ICON := "res://Sprites/UI/icons16/form_star.png"
const STAR_EMPTY_ICON := "res://Sprites/UI/icons16/form_star_empty.png"


## Star icons at a fixed 16 px: they don't grow with Settings › Text size.
static func stars_bb(form: int, max_form: int) -> String:
	max_form = maxi(max_form, form)
	var star := "[img width=16 height=16]%s[/img]"
	return (star % STAR_ICON).repeat(form) + (star % STAR_EMPTY_ICON).repeat(max_form - form)


## Synergy trait icons (same art as the synergy tracker), name on hover.
static func element_icon_path(element: GameEnums.Element) -> String:
	return ICONS + GameEnums.Element.keys()[element].to_lower() + ".png"


static func class_icon_path(monster_class: GameEnums.MonsterClass) -> String:
	return ICONS + GameEnums.MonsterClass.keys()[monster_class].to_lower() + ".png"


## Icons for the given elements and classes; `words` adds each name in its
## trait color after the icon (where there is room).
static func traits_bb(elements: Array, classes: Array, words := false) -> String:
	var parts: PackedStringArray = []
	for element in elements:
		var name := GameEnums.element_name(element)
		var bb := icon_bb(element_icon_path(element), name)
		if words:
			bb += JOIN + "[color=#%s]%s[/color]" % [GameEnums.element_color(element).to_html(false), name]
		parts.append(bb)
	for monster_class in classes:
		var name := GameEnums.class_name_of(monster_class)
		var bb := icon_bb(class_icon_path(monster_class), name)
		if words:
			bb += JOIN + name
		parts.append(bb)
	return ("  " if words else " ").join(parts)


static func icon_bb(path: String, tooltip := "") -> String:
	var tip := " tooltip=\"%s\"" % tooltip if tooltip != "" else ""
	return "[img width=%d height=%d%s]%s[/img]" % [ICON_PX, ICON_PX, tip, path]


static func icon_texture(path: String) -> Texture2D:
	return load(path) as Texture2D


# --- Stats ---

## Plain stat name ("Attack"), for Labels and tooltips that can't show icons.
static func stat_label(s: GameEnums.Stat) -> String:
	return STAT_ICONS[s][2]


static func stat_color(s: GameEnums.Stat) -> Color:
	return Color(STAT_ICONS[s][1])


static func stat_texture(s: GameEnums.Stat) -> Texture2D:
	return icon_texture(STAT_ICONS[s][0])


## The stat's icon (plus its name with Show full text on).
static func stat_icon_bb(s: GameEnums.Stat) -> String:
	var style: Array = STAT_ICONS[s]
	var text := icon_bb(style[0], style[2])
	if full_text():
		text += "%s[color=%s]%s[/color]" % [JOIN, style[1], style[2]]
	return text


## "+12%⚔": the number bold in the stat's color, joined to its icon.
static func stat_value_bb(s: GameEnums.Stat, number: String) -> String:
	return "[b][color=%s]%s[/color][/b]%s%s" % [STAT_ICONS[s][1], number, JOIN, stat_icon_bb(s)]


# --- Tags ---

## Kit-style pill: parchment fill, 1 px border and bold text in `color`.
## An inline one-cell table, so it never breaks across lines.
## Preview switch for small inline bookmarks on keywords (pill kind "B").
## Off until Chronicle picks it (2026-12-23).
static var inline_tags := false


static func pill(text: String, color: String, icon := "") -> String:
	if inline_tags:
		var fill := Color(color)
		if fill.get_luminance() > 0.45:
			fill = fill.darkened(0.3)
		return "[img tooltip=\"%s\"]%s[/img]" % [text, PillMaker.path_color(fill, text, icon, &"inline")]
	# Plain tag (Chronicle 2026-12-18: no box or border): icon + bold colored word.
	return (icon_bb(icon) + JOIN if icon != "" else "") + "[b][color=%s]%s[/color][/b]" % [color, text]


static func kind_color(kind: Kind) -> Color:
	return Color(KIND_STYLE[kind][1])


const KIND_PILL := {Kind.MELEE: &"melee", Kind.RANGED: &"ranged", Kind.SKILL: &"skill", Kind.ULTIMATE: &"ultimate"}


## Name pill, e.g. [Ranged · Fireball]: pixel-art pill image (PillMaker).
static func kind_tag(kind: Kind, detail := "") -> String:
	var style: Array = KIND_STYLE[kind]
	return pill_bb(KIND_PILL[kind], style[2] + (" · " + detail if detail != "" else ""), style[0])


## Rarity gem icon + the rarity word in its color (Common grey, Rare blue, Mythical purple).
static func rarity_bb(rarity: int) -> String:
	var key: String = GameEnums.Rarity.keys()[rarity].to_lower()
	var name := GameEnums.rarity_name(rarity)
	return "%s%s[b][color=%s]%s[/color][/b]" % [icon_bb(ICONS + "rarity_%s.png" % key, name), JOIN, RARITY_COLORS[rarity], name]


## Pixel-art pill as an inline image; the text shows on hover too.
static func pill_bb(style: StringName, text: String, icon := "") -> String:
	return "[img tooltip=\"%s\"]%s[/img]" % [text, PillMaker.path(style, text, icon)]


# --- Statuses ---

## Bold icon + word in the status color, with its rule on hover.
static func status_bb(key: StringName, word := "") -> String:
	var style: Array = STATUS[key]
	return "[hint=\"%s\"]%s%s[b][color=%s]%s[/color][/b][/hint]" % [style[3], icon_bb(style[0]), JOIN, style[1], word if word != "" else style[2]]


static func _status_key(word: String) -> StringName:
	var lower := word.to_lower()
	for key: StringName in STATUS:
		if lower.begins_with(String(key)):
			return key
	return &""


# --- Whole texts ---

## Description text -> BBCode with icons, colored numbers, kind tags and
## status keywords. `row_state` lights or greys the "In frontline:" part.
static func format(text: String, row_state := RowState.UNKNOWN) -> String:
	_regexes()
	var lines: PackedStringArray = []
	for line in text.split("\n"):
		var row_match := _row_line.search(line)
		if row_match == null:
			lines.append(_tokens(line, true))
			continue
		var style: Array = ROW_FRONT if row_match.get_string(1) == "frontline" else ROW_BACK
		var rest := line.substr(row_match.get_end())
		match row_state:
			RowState.ACTIVE:
				lines.append("%s %s [color=%s][b]active[/b][/color]" % [pill(style[2], style[3], style[0]), _tokens(rest, true), UP_COLOR])
			RowState.INACTIVE:
				# Greyed out: grey pill and plain grey text.
				lines.append("%s [color=%s]%s  inactive[/color]" % [pill(style[2], INACTIVE_DARK, style[0]), INACTIVE_COLOR, rest])
			_:
				lines.append("%s %s" % [pill(style[2], style[3], style[0]), _tokens(rest, true)])
	return "\n".join(lines)


## Plain text for Labels and tooltips (they can't show icons): the data
## text already names every stat in words.
static func plain(text: String) -> String:
	return text


static func _tokens(text: String, colored: bool) -> String:
	if not colored:
		return text
	var out := ""
	var last := 0
	for m in _token.search_all(text):
		out += text.substr(last, m.get_start() - last)
		last = m.get_end()
		if m.get_string("num") != "":
			out += stat_value_bb(STAT_WORDS[m.get_string("nstat")], m.get_string("num"))
		elif m.get_string("stat") != "":
			out += stat_icon_bb(STAT_WORDS[m.get_string("stat")])
		elif m.get_string("kind") != "":
			var word := m.get_string("kind")
			var kind: Kind = Kind.MELEE
			match word.to_lower():
				"ranged": kind = Kind.RANGED
				"skill": kind = Kind.SKILL
				"ultimate": kind = Kind.ULTIMATE
			out += pill(word, KIND_STYLE[kind][3], KIND_STYLE[kind][0])
		else:
			out += status_bb(_status_key(m.get_string("status")), m.get_string("status"))
	return out + text.substr(last)


## Passive text for a monster's row: lit when it stands in the wanted row,
## greyed out with "inactive" when it doesn't, neutral when not on the board.
static func row_state_for(passive: PassiveData, unit: MonsterInstance) -> RowState:
	if unit == null or passive == null or passive.preferred_row == GameEnums.Row.NONE or unit.row() == GameEnums.Row.NONE:
		return RowState.UNKNOWN
	return RowState.ACTIVE if unit.row() == passive.preferred_row else RowState.INACTIVE


# --- Parchment ---

## The same BBCode for a light parchment panel: every bright color becomes
## its darker shade (GDD: colored bold text only, no boxes, darker shades).
static func on_parchment(bb: String) -> String:
	var map := _parchment_map()
	var re := RegEx.create_from_string("color=(#[0-9a-fA-F]{6})")
	var out := ""
	var last := 0
	for m in re.search_all(bb):
		out += bb.substr(last, m.get_start() - last)
		last = m.get_end()
		var hex := m.get_string(1).to_lower()
		out += "color=" + map.get(hex, hex)
	return out + bb.substr(last)


static var _map: Dictionary = {}


static func _parchment_map() -> Dictionary:
	if not _map.is_empty():
		return _map
	_map = PARCHMENT_EXTRA.duplicate()
	for style: Array in STAT_ICONS.values():
		_map[style[1]] = style[3]
	for style: Array in STATUS.values():
		_map[style[1]] = style[4]
	for style: Array in KIND_STYLE.values():
		if style[1] != "#ffffff":
			_map[style[1]] = style[3]
	return _map


# --- Change arrows ---

## "52 ▲12" / "6% ▼2": the icon, the new value in the stat's color, a green
## or red arrow and the difference; unchanged values are dimmed.
## `plain_unchanged`: an unchanged value keeps its stat color instead of dimming.
static func change_bb(s: GameEnums.Stat, before: float, after: float, suffix := "", decimals := 0, plain_unchanged := false) -> String:
	var fmt := "%." + str(decimals) + "f"
	var value := (fmt % after) + suffix
	var diff := after - before
	if absf(diff) < pow(10.0, -decimals) / 2.0:
		return "%s%s[color=%s]%s[/color]" % [stat_icon_bb(s), JOIN, STAT_ICONS[s][1] if plain_unchanged else DIM_COLOR, value]
	var arrow := "[b][color=%s]%s%s[/color][/b]" % [UP_COLOR if diff > 0 else DOWN_COLOR, "▲" if diff > 0 else "▼", fmt % absf(diff)]
	return "%s%s[b][color=%s]%s[/color][/b]%s%s" % [stat_icon_bb(s), JOIN, UP_COLOR if diff > 0 else DOWN_COLOR, value, JOIN, arrow]


## The one-page icon legend (pause menu and Library).
static func legend_bb() -> String:
	var lines: PackedStringArray = ["[b]Stats[/b]"]
	for s: GameEnums.Stat in STAT_ICONS:
		lines.append("%s  [color=%s]%s[/color]" % [icon_bb(STAT_ICONS[s][0]), STAT_ICONS[s][1], STAT_ICONS[s][2]])
	lines.append("\n[b]Attacks and damage numbers[/b]")
	var tags: PackedStringArray = []
	for kind: Kind in KIND_STYLE:
		tags.append(kind_tag(kind))
	lines.append("  ".join(tags))
	lines.append("[color=#%s]Burn and other damage over time[/color] · [color=#%s]Poison[/color] · [color=#%s]+Heal[/color] · [color=#%s](Shield)[/color]" % [DOT_COLOR.to_html(false), POISON_COLOR.to_html(false), HEAL_COLOR.to_html(false), SHIELD_COLOR.to_html(false)])
	lines.append("\n[b]Effects[/b] (hover for the rule)")
	for key: StringName in STATUS:
		lines.append("%s  [color=#9aa1b9]%s[/color]" % [status_bb(key), STATUS[key][3]])
	lines.append("\n[b]Rows[/b]")
	lines.append("%s / %s: the row part of a passive. Lit when the monster stands in that row, grey with \"inactive\" when not." % [pill(ROW_FRONT[2], ROW_FRONT[3], ROW_FRONT[0]), pill(ROW_BACK[2], ROW_BACK[3], ROW_BACK[0])])
	lines.append("[color=%s]▲[/color] / [color=%s]▼[/color]: a value goes up or down (Evolve, Training)." % [UP_COLOR, DOWN_COLOR])
	return "\n".join(lines)
