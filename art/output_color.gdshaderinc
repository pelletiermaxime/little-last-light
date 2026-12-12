// The original palette was authored on an sRGB canvas. Grade it there,
// then encode it for the linear 2D viewport when requesting HDR.
global uniform float hdr_peak;

vec3 palette_color(vec3 linear) {
	return mix(12.92 * linear, 1.055 * pow(max(linear, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), linear));
}

vec3 output_color(vec3 paint) {
	if (hdr_peak == 0.0) {
		return paint;
	}
	vec3 base = clamp(paint, vec3(0.0), vec3(1.0));
	return mix(base / 12.92, pow((base + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), base));
}
