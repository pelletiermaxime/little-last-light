shader_type canvas_item;
render_mode unshaded;

global uniform float hdr_peak;
uniform float strength = 0.75;

void fragment() {
	// Lift only the hot core of the wick or a firefly. Keep the halo dim.
	float hot = smoothstep(0.69, 0.98, min(COLOR.r, COLOR.g));
	COLOR.rgb *= 1.0 + max(0.0, hdr_peak - 1.0) * hot * strength;
}
