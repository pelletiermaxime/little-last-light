shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

uniform float grove;
uniform float wilds;
uniform float clock;

void fragment() {
	vec3 base = COLOR.rgb;
	if (hdr_peak > 0.0) {
		base = palette_color(base);
	}
	float x = UV.x;
	float y = UV.y;
	float ridge = x + 0.035 * sin(9.0 * y + x * 13.0);
	float fog = mix(0.0, grove, smoothstep(0.22, 0.38, ridge));
	fog = mix(fog, wilds, smoothstep(0.55, 0.71, ridge));
	float light = dot(base, vec3(0.3, 0.58, 0.12));
	float mist = sin(20.0 * y + 2.5 * sin(x * 16.0 + clock * 0.14) + clock * 0.13);
	vec3 distant = vec3(0.08, 0.15, 0.23) * (0.8 + 0.24 * mist) + light * vec3(0.44, 0.52, 0.67);
	base = mix(base, distant, fog * 0.74);
	float edge = smoothstep(0.0, 0.22, y) * (1.0 - smoothstep(0.59, 0.95, y));
	COLOR = vec4(output_color(base), edge);
}
