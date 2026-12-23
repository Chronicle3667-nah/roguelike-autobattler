shader_type canvas_item;
// GDD Mutation look: a purple aura that follows the sprite's outline.
// The quad is grown by `glow_texels` on every side so the aura is not cut
// at the texture edge; each transparent pixel then looks for the nearest
// opaque texel around it: within `outline_texels` it is a solid edge,
// further out a glow that fades to nothing at `glow_texels`.

uniform vec4 aura_color : source_color = vec4(0.706, 0.420, 1.0, 1.0);
uniform float outline_texels = 1.0;
uniform float glow_texels = 3.0;
// Canvas units per texture pixel (1 for a Sprite2D, rect size / texture size in UI).
uniform float vertex_per_texel = 1.0;
// Off for animation strips: their frames have room for the glow already.
uniform bool grow_quad = true;

void vertex() {
	if (grow_quad) {
		vec2 grow = (UV * 2.0 - 1.0) * glow_texels;
		VERTEX += grow * vertex_per_texel;
		UV += grow * TEXTURE_PIXEL_SIZE;
	}
}

bool inside(vec2 uv) {
	return uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0;
}

void fragment() {
	if (inside(UV) && texture(TEXTURE, UV).a > 0.5) {
		// The sprite itself (COLOR already holds texture * modulate).
	} else {
		float nearest = 99.0;
		int reach = int(ceil(glow_texels));
		for (int x = -reach; x <= reach; x++) {
			for (int y = -reach; y <= reach; y++) {
				vec2 sample_uv = UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE;
				if (inside(sample_uv) && texture(TEXTURE, sample_uv).a > 0.5) {
					nearest = min(nearest, length(vec2(float(x), float(y))));
				}
			}
		}
		if (nearest <= outline_texels + 0.5) {
			COLOR = aura_color;
		} else if (nearest <= glow_texels + 0.5) {
			float fade = 1.0 - (nearest - outline_texels) / (glow_texels - outline_texels + 1.0);
			COLOR = vec4(aura_color.rgb, aura_color.a * 0.6 * fade);
		} else {
			COLOR = vec4(0.0);
		}
	}
}
