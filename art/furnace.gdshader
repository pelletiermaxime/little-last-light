shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

uniform sampler2D smoke : repeat_enable, filter_linear;
uniform float seconds;
uniform float radius;
uniform float gap;
uniform float opacity = 1.0;
uniform bool lance = false;

void fragment() {
	// The quad rotates with the attack. Its +X axis is the first opening.
	vec2 p = (UV - 0.5) * (radius + 58.0) * 2.0;
	float across = length(p) - radius;
	float along = 0.0;
	float edge = 1.0;
	if (lance) {
		along = UV.x * 17.0;
		across = (UV.y - 0.5) * 280.0;
	} else {
		if (abs(across) > 58.0) { discard; }
		float sector = 2.0943951;
		float a = mod(atan(p.y, p.x) + sector * 0.5, sector) - sector * 0.5;
		edge = smoothstep(-5.0, 5.0, (abs(a) - gap) * radius);
		if (edge < 0.001) { discard; }
		along = a * radius * 0.007;
	}
	vec2 flow = lance ? vec2(along - seconds * 2.6, across * 0.013)
		: vec2(along, across * 0.009 + seconds * 0.98);
	float curl = texture(smoke, flow * vec2(0.54, 1.0)).r - 0.5;
	float turbulence = texture(smoke, flow * 2.3 + curl * 0.41).r - 0.5;
	float heat = curl * 0.72 + turbulence * 0.54;
	float d = abs(across);
	float width = lance ? radius : 12.0;
	float flare = exp(-d / (width * 1.65));
	float tongue = lance ? 0.7 : (across > 0.0 ? 0.22 : 1.25);
	float fire = 1.0 - d / width + heat * (0.45 + tongue * d / width);
	float core = 1.0 - smoothstep(0.06, 0.6, d / width);
	vec3 paint = mix(vec3(0.96, 0.14, 0.015), vec3(1.0, 0.68, 0.06), smoothstep(-0.25, 0.53, fire));
	paint = mix(paint, vec3(1.0, 0.995, 0.78), max(core, smoothstep(0.42, 1.0, fire)));
	float alpha = max(smoothstep(-0.27, 0.16, fire), 0.59 * flare);
	float peak = core * (lance ? 0.52 : 0.24);
	COLOR = vec4(output_color(paint) * (1.0 + max(0.0, hdr_peak - 1.0) * peak),
		opacity * edge * alpha * (1.0 - smoothstep(3.1, 4.3, d / width)));
}
