shader_type canvas_item;

// Subtle Indoor Room Atmosphere Wash + Storybook Vignette (Godot 4)
// Attach to a fullscreen ColorRect inside a CanvasLayer (layer = 5, below $UI, mouse_filter = IGNORE)
// while the player is inside a HubRoom.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform int room_theme : hint_range(0, 3) = 0; // 0=Builder, 1=Library, 2=Research, 3=Altar
uniform float vignette_strength : hint_range(0.0, 0.5) = 0.26;
uniform float wash_strength : hint_range(0.0, 0.35) = 0.14;

void fragment() {
    vec2 uv = SCREEN_UV;
    vec3 col = texture(screen_texture, uv).rgb;

    float top_glow = clamp(1.0 - uv.y * 1.15, 0.0, 1.0);
    vec3 wash_col;
    vec3 vig_col;
    if (room_theme == 0) {
        wash_col = vec3(0.24, 0.16, 0.06); // warm honey sunbeams
        vig_col  = vec3(0.12, 0.08, 0.06);
    } else if (room_theme == 1) {
        wash_col = vec3(0.08, 0.12, 0.22); // cool tall-window reading hall
        vig_col  = vec3(0.06, 0.06, 0.12);
    } else if (room_theme == 2) {
        wash_col = vec3(0.08, 0.18, 0.16); // crisp teal conservatory glow
        vig_col  = vec3(0.06, 0.10, 0.09);
    } else {
        wash_col = vec3(0.14, 0.07, 0.24); // starry violet temple incense
        vig_col  = vec3(0.05, 0.03, 0.11);
    }

    col += wash_col * top_glow * wash_strength;

    float dist = length((uv - vec2(0.5)) * vec2(1.15, 1.0));
    float vig = smoothstep(0.45, 0.94, dist) * vignette_strength;
    col = mix(col, vig_col, vig);

    COLOR = vec4(col, 1.0);
}
