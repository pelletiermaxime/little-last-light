shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

uniform sampler2D smoke : repeat_enable, filter_linear;
uniform float seconds;
uniform bool detail;

void fragment() {
	vec3 paint = hdr_peak > 0.0 ? palette_color(COLOR.rgb) : COLOR.rgb;
	float coals = smoothstep(0.20, 0.70, paint.r - paint.b);
	float edge = smoothstep(0.48, 1.04, length((UV - 0.5) * vec2(1.9, 2.0)));
	vec3 ground = paint * mix(vec3(0.79, 0.82, 0.91), vec3(0.90), edge);
	if (detail) {
		vec2 drift = vec2(-0.023, 0.055) * seconds;
		float wind = texture(smoke, UV * vec2(2.5, 1.2) + drift).r;
		float veil = texture(smoke, UV * vec2(1.3, 2.0) + drift * 0.66 + wind * 0.24).r;
		float squall = smoothstep(0.46, 0.93, veil + 0.25 * wind) * edge;
		ground += vec3(0.13, 0.054, 0.042) * squall;
		float pulse = 0.5 + 0.5 * sin(4.6 * seconds + 19.0 * wind + UV.x * 47.0);
		ground += coals * vec3(0.25, 0.15, 0.035) * (pulse + wind - 0.52);
	}
	COLOR = vec4(output_color(ground) * (1.0 + coals * 0.26 * max(hdr_peak - 1.0, 0.0)), 1.0);
}
