class_name GameEnums
extends RefCounted
## Shared enums used by resources and gameplay code.

enum Element { FIRE, WATER, WIND, EARTH, THUNDER }
enum MonsterClass { BEAST, AQUATIC, AVIAN, DRACONIC, REPTILIAN }
enum Rarity { COMMON, RARE, MYTHICAL }
enum Stat { ATTACK, DEFENSE, HP, SPEED, ATTACK_SPEED, RANGE, SKILL_RATE }
## Board row a monster stands in. NONE = no preferred row.
enum Row { NONE, FRONT, BACK }
enum Team { PLAYER, ENEMY }
## Where a monster sits on the preparation board.
## LEADER_SLOT_A / B are the Lv 10 special leader slots.
enum Zone { BENCH, FRONT, BACK, LEADER_BENCH, LEADER_SLOT_A, LEADER_SLOT_B }


static func element_name(element: Element) -> String:
	return Element.keys()[element].capitalize()


static func class_name_of(monster_class: MonsterClass) -> String:
	return MonsterClass.keys()[monster_class].capitalize()


static func rarity_name(rarity: Rarity) -> String:
	return Rarity.keys()[rarity].capitalize()


static func stat_name(stat: Stat) -> String:
	return Stat.keys()[stat].capitalize()


## Element colour, also used for placeholder shapes and skill effects.
static func element_color(element: Element) -> Color:
	match element:
		Element.FIRE:
			return Color(0.92, 0.36, 0.2)
		Element.WATER:
			return Color(0.25, 0.52, 0.95)
		Element.WIND:
			return Color(0.55, 0.9, 0.6)
		Element.EARTH:
			return Color(0.62, 0.46, 0.26)
	return Color(0.96, 0.86, 0.25)


static func rarity_color(rarity: Rarity) -> Color:
	match rarity:
		Rarity.RARE:
			return Color(0.35, 0.6, 1.0)
		Rarity.MYTHICAL:
			return Color(1.0, 0.75, 0.2)
	return Color(0.8, 0.8, 0.8)
