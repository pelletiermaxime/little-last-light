shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

uniform sampler2D canopy : repeat_enable, filter_linear;
uniform float age;
uniform bool reduced;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float t = reduced ? 0.88 : age;
	float swell = texture(canopy, UV * 0.57 + vec2(0.0, t * 0.08)).r;
	vec2 drift = UV * vec2(1.24, 2.56) + vec2(t * 0.11, swell * 0.19);
	float grain = texture(canopy, fract(drift)).r;
	float surface = r + 0.12 * (swell - 0.5) + 0.055 * (grain - 0.5);
	// An outward surge, then slower ripples under the broken foam.
	float crest = 1.0 - smoothstep(0.0, 0.18, abs(surface - 1.07 * (1.0 - exp(-6.4 * t))));
	float ripple = 0.5 + 0.5 * cos(28.0 * surface - 9.0 * t);
	float froth = smoothstep(0.77, 1.05, surface + 0.13 * grain);
	float foam = smoothstep(0.55, 0.87, grain + 0.23 * ripple) * froth;
	foam = max(foam, crest * (0.24 + 0.76 * grain) * (1.0 - smoothstep(0.19, 0.65, t)));
	float impact = exp(-r * r * 4.8 - t * 7.0);
	vec3 water = mix(vec3(0.025, 0.22, 0.42), vec3(0.08, 0.67, 0.82),
		0.28 * ripple + 0.44 * swell + 0.24 * grain);
	water += vec3(0.18, 0.42, 0.42) * smoothstep(0.67, 0.94, grain + ripple * 0.22);
	float white = clamp(foam + impact, 0.0, 1.0);
	vec3 color = mix(water, vec3(0.87, 1.0, 1.0), white);
	float opacity = (0.74 + white * 0.26) * (1.0 - smoothstep(0.98, 1.0, r));
	COLOR = vec4(output_color(color) * (1.0 + max(0.0, hdr_peak - 1.0) * white * 0.38), opacity * COLOR.a);
}
