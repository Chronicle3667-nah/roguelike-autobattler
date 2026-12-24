shader_type canvas_item;

// Subtle Full-Screen Storybook Cohesion Post-Process (CanvasLayer ColorRect, mouse_filter = IGNORE)
// Gently unifies all Hub World layers with atmospheric sun-bloom, subtle palette harmony, and soft vignette!

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform int mood : hint_range(0, 2) = 0; // 0 = Afternoon, 1 = Midday, 2 = Dusk
uniform float vignette_strength : hint_range(0.0, 0.5) = 0.22;
uniform float sun_wash_strength : hint_range(0.0, 0.3) = 0.13;

void fragment() {
    vec4 src = texture(screen_texture, SCREEN_UV);
    vec3 col = src.rgb;

    // 1. Soft upper-left atmospheric directional sun/sky wash
    float ul_dist = length((SCREEN_UV - vec2(0.18, 0.08)) * vec2(1.0, 1.35));
    float wash = clamp(1.0 - ul_dist * 0.92, 0.0, 1.0);
    wash = wash * wash;

    if (mood == 0) {
        // Warm golden-peach afternoon sun glaze
        col = mix(col, col + vec3(0.24, 0.14, 0.05), wash * sun_wash_strength);
    } else if (mood == 1) {
        // Crisp bright sky-white midday sunlight
        col = mix(col, col + vec3(0.10, 0.13, 0.16), wash * sun_wash_strength * 0.7);
    } else {
        // Subtle twilight indigo atmosphere from top sky
        float sky_grad = clamp(1.0 - SCREEN_UV.y * 1.15, 0.0, 1.0);
        col = mix(col, col + vec3(0.06, 0.03, 0.14), sky_grad * sun_wash_strength);
    }

    // 2. Gentle warm/cool storybook edge vignette
    vec2 centered = (SCREEN_UV - vec2(0.5)) * vec2(1.15, 1.0);
    float vig = smoothstep(0.45, 0.92, length(centered));
    vec3 vig_col = (mood == 2) ? vec3(0.05, 0.04, 0.12) : vec3(0.14, 0.09, 0.08);
    col = mix(col, vig_col, vig * vignette_strength);

    COLOR = vec4(col, 1.0);
}
