shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"
uniform sampler2D canopy : repeat_enable, filter_linear;
#include "res://art/puddles.gdshaderinc"

uniform vec2 arena;
uniform vec3 wick;
uniform float seconds;
uniform float gust;
varying flat vec4 drop;

vec3 seed3(float n) {
	vec3 s = fract(n * vec3(0.1031, 0.11369, 0.13787));
	s += dot(s, s.yzx + 19.19);
	return fract((s.xxy + s.yzz) * s.zyx);
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	vec3 seed = seed3(id);
	float depth = seed.z;
	float cycle = seed.x + seconds * (0.74 + 0.62 * depth);
	vec3 hit = seed3(id + 71.3 * floor(cycle) + 31.57);
	float age = fract(cycle) - 0.64;
	vec2 point = hit.xy * arena * vec2(1.0, 1.22);
	vec2 local = UV * 2.0 - 1.0;
	if (age < 0.0) {
		vec2 dir = vec2(gust * (0.82 + 0.33 * seed.y), 1.0);
		point += dir * age * arena.y * 1.94;
		VERTEX = point + dir * local.y * (4.4 + 7.4 * depth) + vec2(local.x * (0.65 + depth * 0.57), 0.0);
	} else {
		vec2 span = vec2(17.0, 6.5) * (0.58 + hit.z * 0.75);
		VERTEX = point + local * span;
	}
	float light = 1.0 - smoothstep(12.0, 68.0 + 112.0 * wick.z, length(point - wick.xy));
	drop = vec4(age / 0.36, depth, light * wick.z, hit.z);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float alpha;
	if (drop.x < 0.0) {
		alpha = (1.0 - abs(q.x)) * smoothstep(-1.0, 0.75, q.y) * (0.17 + drop.y * 0.40);
	} else {
		// A tiny crown at impact, then a low ring that loses energy as it spreads.
		float t = drop.x;
		float r = length(q);
		float rim = 1.0 - smoothstep(0.01, 0.13, abs(r - 0.88 * sqrt(t)));
		float bead = 1.0 - smoothstep(0.03, 0.19, length(vec2(abs(q.x) - t, q.y + 4.0 * t * (0.42 - t))));
		float grain = texture(canopy, SCREEN_UV * vec2(2.8, 8.5)).r;
		float pool = smoothstep(-0.025, 0.015, shoreline(SCREEN_UV, grain));
		float floor_mask = 1.0 - smoothstep(0.84, 1.07, length(SCREEN_UV * 2.0 - 1.0));
		alpha = rim * (1.0 - t) * (0.18 + drop.w * 0.34) * pool + bead * max(0.0, 0.48 - t) * floor_mask;
	}
	vec3 color = mix(vec3(0.60, 0.76, 0.88), vec3(1.0, 0.83, 0.43), smoothstep(0.06, 0.55, drop.z));
	alpha *= 1.0 + 0.84 * drop.z;
	// Match the low-contrast sRGB strokes on a linear canvas.
	if (hdr_peak > 0.0) {
		alpha *= mix(0.31, 1.0, alpha);
	}
	COLOR = vec4(output_color(color) * (1.0 + max(0.0, hdr_peak - 1.0) * drop.z), alpha);
}
