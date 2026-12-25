shader_type canvas_item;

// Unified Indoor Furniture, Door & Floor Lighting Shader (Godot 4)
// Applies room-coherent warm/cool bounce grading, crisp top-edge lamp rim highlight,
// floor contact AO at the base, and automatic emissive protection for candles, jars,
// crystal ball, milestone lamps, gold pedestal rims, and monolith runes/orb!

uniform int room_theme : hint_range(0, 3) = 0; // 0=Builder, 1=Library, 2=Research, 3=Altar
uniform float rim_strength : hint_range(0.0, 0.4) = 0.15;
uniform float bottom_ao_px : hint_range(0.0, 24.0) = 10.0;

bool is_emissive(vec3 c) {
    bool warm_fire = (c.r > 0.84 && c.g > 0.50 && c.b < 0.65);
    bool teal_glow = (c.g > 0.72 && c.b > 0.58 && c.r < 0.55);
    bool vio_glow  = (c.r > 0.64 && c.b > 0.82 && c.g < 0.74);
    bool gold_rim  = (c.r > 0.86 && c.g > 0.68 && c.b < 0.36);
    return warm_fire || teal_glow || vio_glow || gold_rim;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.05) {
        discard;
    }

    vec3 rgb = tex.rgb;
    // (This Godot does not allow return in fragment(): if / else instead.)
    if (is_emissive(rgb)) {
        COLOR = vec4(min(rgb * 1.10, vec3(1.0)), tex.a);
    } else {

        // Bottom floor contact ambient occlusion
        float px_from_bottom = (1.0 - UV.y) / max(TEXTURE_PIXEL_SIZE.y, 0.0001);
        float ao = 1.0 - 0.28 * (1.0 - clamp(px_from_bottom / max(1.0, bottom_ao_px), 0.0, 1.0));

        // Top-edge overhead lamp rim highlight (1 art px = 2 texture px on 2x assets)
        float up_alpha = texture(TEXTURE, UV + vec2(0.0, -TEXTURE_PIXEL_SIZE.y * 2.0)).a;
        float rim_mask = (up_alpha < 0.15 && max(rgb.r, max(rgb.g, rgb.b)) > 0.16) ? 1.0 : 0.0;

        vec3 sh_tint;
        vec3 hi_tint;
        vec3 rim_col;
        if (room_theme == 0) {
            sh_tint = vec3(0.96, 0.90, 0.84);
            hi_tint = vec3(1.06, 1.00, 0.92);
            rim_col = vec3(1.00, 0.88, 0.68);
        } else if (room_theme == 1) {
            sh_tint = vec3(0.84, 0.86, 0.98);
            hi_tint = vec3(1.02, 0.98, 0.94);
            rim_col = vec3(1.00, 0.86, 0.64);
        } else if (room_theme == 2) {
            sh_tint = vec3(0.88, 0.94, 0.92);
            hi_tint = vec3(1.02, 1.04, 1.00);
            rim_col = vec3(0.84, 0.98, 0.94);
        } else {
            sh_tint = vec3(0.76, 0.70, 0.94);
            hi_tint = vec3(0.96, 0.88, 1.04);
            rim_col = vec3(0.86, 0.74, 1.00);
        }

        float lum = clamp((dot(rgb, vec3(0.299, 0.587, 0.114)) - 0.15) / 0.70, 0.0, 1.0);
        vec3 graded = rgb * mix(sh_tint, hi_tint, lum) * ao;
        graded = mix(graded, rim_col, rim_mask * rim_strength);

        COLOR = vec4(graded, tex.a);
    }
}
