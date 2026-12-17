shader_type canvas_item;
render_mode unshaded;

#include "res://art/rime.gdshaderinc"
uniform float flow;
uniform float fury;
uniform float impact;
uniform bool animated;

void fragment() {
	// Refract the wave but keep the eyes sharp.
	vec2 tile = UV * vec2(3.0, 2.0);
	vec2 p = fract(tile) - 0.5;
	vec4 water = COLOR;
	vec2 uv = UV;
	if (animated && tile.y < 1.0 && tile.x < 2.0) {
		float a = sin(16.0 * p.y - flow * 3.1 + sin(8.0 * p.x + flow));
		float b = cos(23.0 * p.x + flow * 2.6 + 1.8 * a);
		float radius = length(p);
		float rim = smoothstep(0.08, 0.38, radius);
		vec2 shift = vec2(a, b) * (0.5 + rim + fury) * 0.006;
		uv = (floor(tile) + 0.5 + clamp(p + shift, vec2(-0.49), vec2(0.49))) / vec2(3.0, 2.0);
		water = texture(TEXTURE, uv);
		// Carry the hit through the water without drawing a ring across the eyes.
		float front = mix(0.39, 0.27, impact);
		float ripple = 1.0 - smoothstep(0.0, 0.09, abs(radius - front));
		water.rgb += vec3(0.06, 0.18, 0.23) * ripple * impact;
	}
	float hot = smoothstep(0.68, 0.99, min(water.r, water.g));
	water.rgb *= 1.0 + 0.26 * impact + max(0.0, hdr_peak - 1.0) * hot * 0.5;
	if (cold > 0.0) {
		vec2 offset = TEXTURE_PIXEL_SIZE * thickness;
		water.rgb = RIME(uv, water);
	}
	COLOR = water;
}
