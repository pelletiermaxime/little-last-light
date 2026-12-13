shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

// The painted lantern sits at the same point on home and defeat. At dawn,
// the live sunlit clearing shows through the entire left side instead.
uniform vec2 viewport_size;
uniform float menu_center;
uniform float menu_width;
uniform vec2 painting_origin;
uniform float painting_size;
uniform bool narrow;
uniform bool extinguished;
uniform bool dawn;
varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec2 p = UV * viewport_size;
	vec2 uv = (p - painting_origin) / painting_size;
	vec3 ink = vec3(0.018, 0.049, 0.102);
	float edge = menu_center - menu_width * 0.5;
	float veil = smoothstep(edge - 235.0, edge + 12.0, p.x);
	vec3 color = ink;
	float alpha = 1.0;
	if (dawn) {
		// HDR is blended in linear space. Block bright shafts behind the numbers.
		float density = hdr_peak > 0.0 ? 0.987 : 0.94;
		alpha = narrow ? density : veil * density;
		color = mix(ink, vec3(0.112, 0.086, 0.094), 0.75 - UV.y * 0.7);
	} else {
		vec3 paint = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
		if (hdr_peak > 0.0) {
			paint = palette_color(paint);
		}
		if (extinguished) {
			// Keep the moon and cold reflections. Leave one ember on the wick.
			float light = dot(paint, vec3(0.24, 0.63, 0.13));
			float warmth = smoothstep(0.04, 0.3, paint.r - paint.b);
			vec3 moon = light * vec3(0.55, 0.74, 1.04);
			paint = mix(paint, moon, 0.62 + warmth * 0.38);
			paint *= 1.0 - warmth * 0.46;
			float glass = length((uv - vec2(0.5, 0.63)) * vec2(1.2, 1.0));
			paint *= 0.12 + 0.88 * smoothstep(0.028, 0.09, glass);
			float wick = length(uv - vec2(0.5, 0.675));
			paint += vec3(1.0, 0.33, 0.09) * (0.85 * exp(-wick * 180.0) + 0.34 * exp(-wick * 32.0));
		}
		float fade = smoothstep(0.38, 0.51, abs(uv.x - 0.5));
		fade = max(fade, smoothstep(0.46, 0.52, abs(uv.y - 0.5)));
		color = mix(paint, ink, max(fade, narrow ? 0.8 : veil));
		// A hint of the right-hand canopy behind the commands.
		vec2 border = vec2(1.0 - (viewport_size.x - p.x) / painting_size, UV.y);
		vec3 branch = texture(TEXTURE, clamp(border, vec2(0.0), vec2(1.0))).rgb;
		if (hdr_peak > 0.0) {
			branch = palette_color(branch);
		}
		color += branch * vec3(0.17, 0.26, 0.34) * smoothstep(0.75, 1.0, border.x);
	}
	COLOR = vec4(output_color(color), alpha * opacity);
}
