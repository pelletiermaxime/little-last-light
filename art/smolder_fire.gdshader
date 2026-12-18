shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

uniform sampler2D smoke : repeat_enable, filter_linear;
uniform float seconds;
varying vec2 world;
varying float fade;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	fade = COLOR.a;
}

void fragment() {
	// Adjacent segments share the same rising eddies, including at crossings.
	vec2 p = (UV - vec2(0.5, 0.625)) * vec2(3.6, 4.8);
	vec2 flow = world * vec2(0.0038, 0.0023) + vec2(-0.02, 0.19) * seconds;
	float wind = texture(smoke, flow).r - 0.5;
	float flame = texture(smoke, flow * 1.82 + vec2(0.072, 0.04) * wind).r;
	float ash = texture(smoke, world * 0.008).r;
	float lift = max(-p.y, 0.0);
	float d = length(p);
	float plume = length(vec2(p.x + wind * lift * 0.82, p.y + lift * 0.37));
	float heat = 0.70 + wind * 0.6 + (flame - 0.5) * 1.16 - plume * 0.6;
	float coal = 0.42 + (ash - 0.5) * 1.6 - d * 0.55;
	float intensity = max(coal, heat);
	vec3 fire = mix(vec3(0.17, 0.026, 0.048), vec3(1.0, 0.255, 0.014), smoothstep(0.0, 0.34, intensity));
	fire = mix(fire, vec3(1.0, 0.86, 0.31), smoothstep(0.31, 0.78, intensity));
	float base = 1.0 - smoothstep(0.72, 1.06, d + 0.19 * (ash - 0.5));
	float body = max(base, smoothstep(0.07, 0.20, heat));
	float halo = (1.0 - smoothstep(0.35, 1.77, plume)) * 0.21;
	vec3 paint = mix(vec3(1.0, 0.16, 0.01), fire, body);
	COLOR = vec4(output_color(paint) * (1.0 + max(hdr_peak - 1.0, 0.0) * smoothstep(0.42, 1.0, intensity) * 0.35),
			fade * (body * 0.73 + halo));
}
