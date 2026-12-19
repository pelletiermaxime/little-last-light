shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"
uniform sampler2D canopy : repeat_enable, filter_linear;
#include "res://art/puddles.gdshaderinc"

uniform float seconds;
varying flat vec4 effect;

void vertex() {
	// Vertex tint selects reflection, boiling puddle or free steam.
	effect = COLOR;
}

float water(vec2 p) {
	float grain = texture(canopy, p * vec2(2.8, 8.5)).r;
	return wet * smoothstep(-0.015, 0.018, shoreline(p, grain));
}

void fragment() {
	float alpha = effect.a;
	vec3 tint;
	if (effect.r > 0.5) {
		vec2 ripple = vec2(seconds * 0.062, seconds * -0.14);
		float wave = texture(canopy, SCREEN_UV * vec2(5.0, 27.0) + ripple).r;
		float d = abs(UV.y - 0.5 + (wave - 0.5) * 0.53);
		float core = 1.0 - smoothstep(0.0, 0.1, d);
		tint = mix(vec3(1.0, 0.33, 0.04), vec3(1.5, 0.94, 0.35), core);
		alpha *= water(SCREEN_UV) * (0.28 + wave) * (1.0 - smoothstep(0.02, 0.31, d));
		alpha *= smoothstep(0.0, 0.1, min(UV.x, 1.0 - UV.x));
	} else {
		// Sample at the foot of the plume so it can drift over the shore.
		vec2 base = SCREEN_UV + (vec2(0.5, 0.94) - UV) * SCREEN_PIXEL_SIZE / fwidth(UV);
		if (effect.g > 0.5) {
			alpha *= water(base) * 1.55;
		}
		float rise = 1.0 - UV.y;
		vec2 flow = base * 3.4 + UV * vec2(0.46, 0.32) + seconds * vec2(-0.04, 0.34);
		float curl = texture(canopy, flow).r;
		float mist = texture(canopy, flow * 1.84 - vec2(0.0, seconds * 0.15)).r;
		float axis = UV.x - 0.5 + rise * (0.14 + 0.65 * (curl - 0.5));
		float width = 0.055 + 0.37 * rise;
		float fold = 1.0 - smoothstep(0.0, width, abs(axis));
		alpha *= smoothstep(0.0, 0.14, rise) * (1.0 - smoothstep(0.15, 0.98, rise));
		alpha *= fold * (0.14 + 0.82 * smoothstep(0.28, 0.8, mist * 0.58 + curl * 0.42));
		tint = mix(vec3(1.0, 0.84, 0.65), vec3(0.74, 0.9, 1.0), smoothstep(0.02, 0.36, rise));
	}
	COLOR = vec4(output_color(tint), alpha);
}
