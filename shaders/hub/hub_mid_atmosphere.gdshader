shader_type canvas_item;

// Atmospheric Aerial-Perspective Depth Haze for Mid Layer (mid.png / mid_fortress.png)
// Pushes the meadow trees or Kingdom Fortress Wall subtly back into the sky atmosphere
// so foreground buildings, props, and characters pop cleanly!

uniform int mood : hint_range(0, 2) = 0; // 0 = Afternoon, 1 = Midday, 2 = Dusk
uniform float haze_amount : hint_range(0.0, 0.45) = 0.18;

bool is_emissive(vec3 c) {
    return (c.r > 0.85 && c.g > 0.52 && c.b < 0.62);
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }

    vec3 col = tex.rgb;
    if (!is_emissive(col)) {
        vec3 haze_col;
        vec3 mult;
        if (mood == 0) {
            haze_col = vec3(0.95, 0.76, 0.62); // warm afternoon horizon mist
            mult = vec3(1.0, 0.96, 0.94);
        } else if (mood == 1) {
            haze_col = vec3(0.72, 0.86, 0.97); // crisp midday sky air
            mult = vec3(0.99, 1.02, 1.05);
        } else {
            haze_col = vec3(0.38, 0.30, 0.54); // deep violet dusk mist
            mult = vec3(0.62, 0.54, 0.78);
        }
        // Slightly stronger mist toward upper silhouette, grounded darker near road base
        float vertical_haze = haze_amount * mix(1.15, 0.65, UV.y);
        col = mix(col * mult, haze_col, vertical_haze);
    } else if (mood == 2) {
        col = min(col * 1.15, vec3(1.0));
    }

    COLOR = vec4(col, tex.a) * COLOR;
}
