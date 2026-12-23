class_name MutationMark
extends RefCounted
## GDD Mutation look: mutated monsters (and mutant elites) get a purple aura
## that follows the sprite's outline (shaders/mutation_aura.gdshader) and a
## small 🧬 icon, on the board, bench, cards and inspect portrait.

const COLOR := Color("#b48cff")
const AURA_COLOR := Color("#b46bff")
const ICON := "🧬"
const AURA_SHADER := preload("res://shaders/mutation_aura.gdshader")


## A material for one sprite drawn at `vertex_per_texel` canvas units per
## texture pixel (1 for a Sprite2D; the drawn size / texture size in UI).
static func aura_material(vertex_per_texel := 1.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = AURA_SHADER
	material.set_shader_parameter(&"aura_color", AURA_COLOR)
	material.set_shader_parameter(&"vertex_per_texel", vertex_per_texel)
	return material


## The same aura for one frame of an animation strip.
static func strip_aura_material() -> ShaderMaterial:
	var material := aura_material()
	material.set_shader_parameter(&"grow_quad", false)
	return material


static func draw_icon(canvas: CanvasItem, at: Vector2, icon_size := 12) -> void:
	canvas.draw_string(ThemeDB.fallback_font, at, ICON, HORIZONTAL_ALIGNMENT_LEFT, -1, icon_size)
