class_name MonsterToken
extends Node2D
## A monster on the preparation board (player roster or enemy preview).
## Shows gear pips, an evolve marker and, for enemies, damage carried over.

var unit: MonsterInstance
var is_enemy := false
var can_evolve := false
var hp_fraction := 1.0
var is_elite := false
var is_boss := false

var _visual: MonsterVisual


func setup(monster_unit: MonsterInstance, enemy := false) -> void:
	unit = monster_unit
	is_enemy = enemy
	_visual = MonsterVisual.new()
	_visual.flip_h = enemy
	add_child(_visual)
	refresh()


func refresh() -> void:
	var size_factor := 1.35 if is_boss else (1.15 if is_elite else 1.0)
	_visual.scale = Vector2.ONE * BattleUnit.SPRITE_SCALE * size_factor
	_visual.aura = unit.is_mutated()
	_visual.set_monster(unit.data)
	if not is_enemy:
		hp_fraction = unit.hp_fraction
	# Dead monsters (GDD step 2) stay on the board greyed out.
	modulate = Color(0.45, 0.45, 0.45, 0.6) if unit.is_dead() and not is_enemy else Color.WHITE
	queue_redraw()


const CROWN := preload("res://Sprites/UI/icons16/crown.png")


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if unit.is_leader:
		# A crown over the leader's head (Chronicle 2026-12-23).
		draw_texture(CROWN, Vector2(-8, -36))
	for i in unit.gear.size():
		draw_circle(Vector2(-10 + i * 10, 26), 3.5, Color(0.9, 0.75, 0.3))
	if can_evolve:
		draw_string(font, Vector2(14, -16), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 1, 0.4))
	if hp_fraction < 1.0:
		draw_rect(Rect2(-17, -30, 34, 4), Color(0.1, 0.1, 0.1))
		draw_rect(Rect2(-17, -30, 34 * hp_fraction, 4), Color(0.95, 0.3, 0.3) if is_enemy else Color(0.3, 0.9, 0.3))
	if is_elite or is_boss:
		draw_string(font, Vector2(-14, 36), "BOSS" if is_boss else "ELITE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 0.4, 0.4))
	if unit.is_mutated():
		var reach := 16.0 * absf(_visual.scale.x)
		MutationMark.draw_icon(self, Vector2(-reach - 4.0, -reach + 10.0), 12)
