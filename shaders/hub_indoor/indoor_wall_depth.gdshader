shader_type canvas_item;

// Indoor Back-Wall Depth & Atmospheric Grading Shader (Godot 4)
// Attach to HubRoom._back (0.6x parallax back wall) so walls softly recede behind furniture
// while keeping hanging lamps, flames, and moonlit windows luminous.

uniform int room_theme : hint_range(0, 3) = 0; // 0=Builder, 1=Library, 2=Research, 3=Altar
uniform float depth_haze : hint_range(0.0, 0.4) = 0.16;
// Frames stacked top to bottom in the texture (the game stacks the 6 back
// wall frames vertically): the shading uses the height within one frame.
uniform float v_frames = 1.0;

bool is_emissive(vec3 c) {
    bool warm_lamp = (c.r > 0.85 && c.g > 0.52 && c.b < 0.65);
    bool violet_m  = (c.r > 0.68 && c.b > 0.84 && c.g < 0.74);
    return warm_lamp || violet_m;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.05) {
        discard;
    }

    vec3 rgb = tex.rgb;
    // (This Godot does not allow return in fragment(): if / else instead.)
    if (is_emissive(rgb)) {
        COLOR = vec4(min(rgb * 1.12, vec3(1.0)), tex.a);
    } else {

        vec3 haze_col;
        vec3 tint_mult;
        if (room_theme == 0) {
            // Builder House: warm honey daylight plaster recess
            haze_col = vec3(0.42, 0.31, 0.22);
            tint_mult = vec3(0.96, 0.92, 0.88);
        } else if (room_theme == 1) {
            // Library: deep cool midnight-blue study depth
            haze_col = vec3(0.16, 0.20, 0.34);
            tint_mult = vec3(0.88, 0.90, 0.98);
        } else if (room_theme == 2) {
            // Research Center: soft mossy-teal conservatory depth
            haze_col = vec3(0.20, 0.30, 0.26);
            tint_mult = vec3(0.90, 0.96, 0.92);
        } else {
            // Summoner Altar Hall: mystical dark indigo-violet temple haze
            haze_col = vec3(0.16, 0.11, 0.28);
            tint_mult = vec3(0.84, 0.80, 0.96);
        }

        // Slightly darker near ceiling and wainscoting base for natural interior falloff
        float v = fract(UV.y * v_frames);
        float v_shade = 1.0 - 0.14 * abs(v - 0.48) * 2.0;
        vec3 out_rgb = mix(rgb * tint_mult * v_shade, haze_col, depth_haze);
        COLOR = vec4(out_rgb, tex.a);
    }
}
