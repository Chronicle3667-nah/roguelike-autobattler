shader_type canvas_item;

// Grounded 2-Step Retro Floor Contact Shadow Shader for Indoor Furniture (Godot 4)
// Place a duplicate Sprite2D (same texture, flip_v = true, scale.y = 0.16..0.24, z_index = -1)
// anchored at floor line y = 0 under every table, shelf, pedestal, alcove, and monolith.

uniform int room_theme : hint_range(0, 3) = 0; // 0=Builder, 1=Library, 2=Research, 3=Altar
uniform float shadow_opacity : hint_range(0.0, 0.8) = 0.44;
uniform float skew_x : hint_range(-0.6, 0.6) = 0.16;

void vertex() {
    VERTEX.x += (1.0 - UV.y) * skew_x * 48.0;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.25) {
        discard;
    }

    float d = 1.0 - UV.y;
    float step_a = (d < 0.20) ? 1.25 : ((d < 0.55) ? 0.85 : 0.42);
    vec3 sh_col = (room_theme == 3) ? vec3(0.07, 0.05, 0.14) : vec3(0.12, 0.08, 0.09);

    COLOR = vec4(sh_col, min(0.75, step_a * shadow_opacity));
}
