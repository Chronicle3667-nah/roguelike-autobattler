shader_type canvas_item;

// Directional Ground Cast Shadow Shader for Hub World Buildings & Props (Godot 4)
// Place a duplicate Sprite2D (same texture, z_index = -1, flipped vertically & scaled Y ~ 0.16..0.24)
// anchored at the building/prop's ground-line foot (y = 0) with this shader attached!

uniform int mood : hint_range(0, 2) = 0; // 0 = Afternoon, 1 = Midday, 2 = Dusk
uniform float skew_x : hint_range(-1.0, 1.0) = 0.32;
uniform float shadow_opacity : hint_range(0.0, 0.8) = 0.42;

void vertex() {
    // Skew top of the flattened shadow (which extends downward onto the street) along sun direction
    float dir_skew = (mood == 1) ? 0.08 : ((mood == 2) ? -0.18 : skew_x);
    VERTEX.x += (1.0 - UV.y) * dir_skew * 90.0;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.25) {
        discard;
    }

    // Crisp 2-step retro shadow falloff (stronger right under base, softer further onto cobbles)
    float fade = 1.0 - UV.y;
    float step_fade = (fade < 0.45) ? 1.0 : 0.58;

    vec3 sh_col;
    float op = shadow_opacity;
    if (mood == 0) {
        sh_col = vec3(0.16, 0.10, 0.14); // warm plum-umber afternoon shadow
    } else if (mood == 1) {
        sh_col = vec3(0.11, 0.12, 0.18); // crisp slate midday shadow
        op *= 0.88;
    } else {
        sh_col = vec3(0.07, 0.06, 0.15); // deep twilight indigo shadow
        op *= 0.72;
    }

    COLOR = vec4(sh_col, step_fade * op);
}
