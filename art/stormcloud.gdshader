shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

uniform sampler2D mist : repeat_enable, filter_linear;
uniform float age;
uniform float flash;
varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

// A scalloped storm front backlit by its suspended core.
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 1.0);
	vec2 wind = vec2(age * 0.07, age * 0.028);
	float n = texture(mist, p * 0.55 + wind).r;
	float detail = texture(mist, p * 1.5 - wind).r;
	p.y += 0.14 * (n - 0.5) + 0.055 * (detail - 0.5);
	float d = length((p - vec2(0.0, 0.06)) * vec2(0.42, 1.0)) - 0.27;
	d = min(d, length(p - vec2(-0.15, -0.082)) - 0.285);
	d = min(d, length(p - vec2(0.22, -0.055)) - 0.245);
	d = min(d, length(p - vec2(-0.44, 0.006)) - 0.20);
	d = min(d, length(p - vec2(0.49, 0.002)) - 0.18);
	d = min(d, length(p - vec2(-0.65, 0.097)) - 0.145);
	d = min(d, length(p - vec2(0.65, 0.10)) - 0.14);
	float silver = smoothstep(-0.09, 0.0, d) * (1.0 - smoothstep(-0.18, 0.15, p.y));
	float rim = exp(-abs(d) * 44.0);
	float fold = smoothstep(0.29, 0.81, n + 0.19 * detail - p.y * 0.46);
	float charge = exp(-length((p - vec2(0.0, 0.18)) * vec2(1.0, 1.8)) * 4.0);
	vec3 body = mix(vec3(0.055, 0.085, 0.19), vec3(0.26, 0.38, 0.62), fold);
	body += vec3(0.33, 0.56, 0.8) * (silver * 0.7 + rim * 0.45);
	body += vec3(0.28, 0.64, 1.0) * (charge * (0.9 + 1.8 * flash) + flash * 0.34 * fold);
	float a = (0.70 + 0.1 * flash) * (1.0 - smoothstep(-0.015, 0.018, d));
	COLOR = vec4(output_color(body), a * opacity);
}
