shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

// Full arena coordinates stay in game pixels, including on scaled windows.
uniform vec2 origin;
uniform vec2 arena;
uniform float progress;
uniform bool dawn;

void fragment() {
	vec2 p = UV * arena - origin;
	float reach = length(max(origin, arena - origin));
	float r = length(p) / max(reach, 1.0);
	float t = progress;
	if (dawn) {
		// A wave with a thin sunlit edge and a softer second crest.
		float front = 1.14 * (1.0 - pow(1.0 - t, 2.1));
		float d = front - r;
		float rim = 1.0 - smoothstep(0.0, 0.006, abs(d));
		float echo = 1.0 - smoothstep(0.0, 0.003, abs(d - 0.038));
		float glow = 1.0 - smoothstep(0.0, 0.15, abs(d));
		float lit = smoothstep(-0.03, 0.2, d);
		float a = atan(p.y, p.x + 0.0001);
		float shafts = pow(0.5 + 0.5 * sin(13.0 * a + sin(9.0 * a) + t), 5.0);
		float horizon = 1.0 - smoothstep(0.0, 0.65, abs(UV.y - 0.44));
		vec3 sky = mix(vec3(0.90, 0.34, 0.19), vec3(1.0, 0.82, 0.47), horizon);
		float haze = lit * (0.23 + horizon * 0.27 + shafts * 0.13);
		float edge = rim * 0.9 + echo * 0.38 + glow * 0.42;
		vec3 sunrise = output_color(mix(sky, vec3(1.0, 0.97, 0.72), clamp(edge, 0.0, 1.0)));
		COLOR = vec4(sunrise * (1.0 + max(hdr_peak - 1.0, 0.0) * rim * 0.35),
			clamp(haze + edge, 0.0, 1.0) * (1.0 - smoothstep(0.67, 1.0, t)));
	} else {
		// Darkness reaches the wick as the lantern sputters out.
		float front = 1.08 * pow(1.0 - t, 3.0);
		float cover = smoothstep(front - 0.025, front + 0.22, r + 0.26 * t * t);
		float warmth = (1.0 - smoothstep(0.0, 0.12, r)) * (1.0 - t);
		COLOR = vec4(output_color(mix(vec3(0.012, 0.011, 0.041), vec3(0.49, 0.16, 0.06), warmth)), cover * 0.94);
	}
}
