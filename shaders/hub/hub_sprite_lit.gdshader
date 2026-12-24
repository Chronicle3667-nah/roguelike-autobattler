shader_type canvas_item;

// Unified Hub World Sprite Lighting & Time-of-Day Color Grading Shader (Godot 4)
// Apply to Village buildings, street props, cobblestone road, and pier (dock).
// - Harmonizes shadows/highlights to match Afternoon (0), Midday (1), or Dusk (2)
// - Adds subtle upper-left directional rim-lighting so sprites mesh with the sky light
// - Automatically preserves glowing windows, forge flames, crimson runes, and violet crystals!

uniform int mood : hint_range(0, 2) = 0; // 0 = Afternoon, 1 = Midday, 2 = Dusk
uniform float rim_strength : hint_range(0.0, 0.45) = 0.16;
uniform float bottom_ao_px : hint_range(0.0, 24.0) = 6.0;
uniform float bottom_ao_strength : hint_range(0.0, 0.5) = 0.24;

bool is_emissive(vec3 c) {
    // Warm yellow/orange window & fire glow (#FFC860+)
    bool warm = (c.r > 0.82 && c.g > 0.48 && c.b < 0.65);
    // Glowing crimson Summoning Gate portal & runes
    bool red_magic = (c.r > 0.74 && c.g < 0.38 && c.b < 0.36);
    // Glowing violet Ancient Altar crystal & spirit braziers
    bool violet_magic = (c.r > 0.64 && c.b > 0.82 && c.g < 0.72);
    return warm || red_magic || violet_magic;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }

    vec3 col = tex.rgb;
    bool emissive = is_emissive(col);

    if (!emissive) {
        // 1. Subtle ground-contact ambient occlusion along bottom edge of sprite
        float dist_from_bottom = (1.0 - UV.y) / max(TEXTURE_PIXEL_SIZE.y, 0.0001);
        float ao = 1.0 - bottom_ao_strength * (1.0 - smoothstep(0.0, bottom_ao_px, dist_from_bottom));
        col *= ao;

        // 2. Crisp upper-left directional rim-light (checks pixel up-left for transparency)
        vec2 ul_uv = UV + vec2(-TEXTURE_PIXEL_SIZE.x * 2.0, -TEXTURE_PIXEL_SIZE.y * 2.0);
        float ul_a = texture(TEXTURE, clamp(ul_uv, vec2(0.0), vec2(1.0))).a;
        float rim_mask = clamp(1.0 - ul_a, 0.0, 1.0) * step(0.15, max(col.r, max(col.g, col.b)));

        if (mood == 0) {
            // Afternoon: warm golden-peach sunlit highlights + cozy plum-umber shadow lift
            vec3 shadow_tint = vec3(0.96, 0.88, 0.84);
            vec3 hi_tint     = vec3(1.08, 0.99, 0.90);
            float lum = dot(col, vec3(0.299, 0.587, 0.114));
            col *= mix(shadow_tint, hi_tint, smoothstep(0.2, 0.85, lum));
            col = mix(col, vec3(1.0, 0.84, 0.62), rim_mask * rim_strength);
        } else if (mood == 1) {
            // Midday: crisp daylight highlight + subtle cool shadow harmony
            vec3 shadow_tint = vec3(0.95, 0.98, 1.04);
            vec3 hi_tint     = vec3(1.06, 1.07, 1.05);
            float lum = dot(col, vec3(0.299, 0.587, 0.114));
            col *= mix(shadow_tint, hi_tint, smoothstep(0.2, 0.85, lum));
            col = mix(col, vec3(0.98, 0.99, 1.0), rim_mask * rim_strength * 0.85);
        } else {
            // Dusk: rich indigo-violet twilight grading
            vec3 twilight_sh = vec3(0.54, 0.48, 0.74);
            vec3 twilight_hi = vec3(0.76, 0.64, 0.86);
            float lum = dot(col, vec3(0.299, 0.587, 0.114));
            col *= mix(twilight_sh, twilight_hi, smoothstep(0.15, 0.85, lum));
            col = mix(col, vec3(0.86, 0.64, 0.78), rim_mask * rim_strength * 0.7);
        }
    } else if (mood == 2) {
        // Gentle luminous boost for emissive windows/flames/crystals at dusk
        col = min(col * 1.12, vec3(1.0));
    }

    COLOR = vec4(col, tex.a) * COLOR;
}
