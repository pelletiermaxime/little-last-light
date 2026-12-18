shader_type canvas_item;
render_mode unshaded;

uniform float age;
uniform float beat;
uniform float closing;
uniform float illustration = 0.0;

// Soft light around a narrow filament, in units of the capture radius.
float glow(float d, float width) {
	float x = d / width;
	return 1.0 / (1.0 + x * x);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.3;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float phase = fract(min(beat, 3.0));
	float surge = sin(phase * PI);
	float opening = smoothstep(0.0, 0.23, age);
	float scale = max(0.01, opening * (1.0 - closing));
	vec3 violet = vec3(0.48, 0.19, 1.0);
	vec3 lilac = vec3(0.86, 0.58, 1.0);
	vec3 pearl = vec3(1.0, 0.91, 1.0);

	// Six broken arcs echo the Snuffer's halo. The edge stays fixed while
	// each pulse sweeps inward through the wisps.
	float ring = 1.0 - 0.86 * smoothstep(0.0, 1.0, phase);
	float arc = smoothstep(-0.97, -0.48, cos(6.0 * (a - age * 0.45)));
	float front = glow(r - ring, 0.009 + 0.017 * illustration) * surge * arc;
	float twist = a - age * 2.3 + 3.6 * r;
	float wisps = pow(max(0.0, cos(5.0 * twist + sin(3.0 * twist + r * 8.0))), 6.0);
	float dust = pow(max(0.0, cos(19.0 * twist - r * 10.0)), 16.0)
		* pow(max(0.0, cos(25.0 * r + age * 14.0 + 3.0 * a)), 8.0);
	float veil = (1.0 - smoothstep(0.25, 1.0, r)) * scale;
	vec3 light = violet * (0.14 + wisps * 0.32 + glow(r - ring, 0.08) * surge * 0.46) * veil;
	light += lilac * (dust * veil + front * (0.80 + illustration) + glow(r - 1.0, 0.006) * arc * 0.46) * (1.0 - closing);

	// Tilt the disk and bend its far side up over the black center. The near
	// side crosses the silhouette, thinning into a bright thread at the edges.
	vec2 q = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * p / scale;
	float hole = 0.143 + 0.016 * surge;
	float horizon = length(q) - hole;
	float inside = 1.0 - smoothstep(-0.009, 0.004, horizon);
	float bend = sqrt(max(0.0, 0.041 - q.x * q.x));
	float disk = min(abs(q.y + bend * 0.92), abs(q.y - bend * 0.22));
	float falloff = 1.0 - smoothstep(0.08, 0.61, abs(q.x));
	float flow = 0.76 + 0.24 * cos(48.0 * q.x - 14.0 * age + 91.0 * disk);
	light += violet * glow(horizon, 0.069) * 0.87;
	light += lilac * glow(horizon, 0.019);
	light *= 1.0 - inside;
	light += pearl * glow(horizon, 0.007);
	light += (violet * glow(disk, 0.044) + lilac * glow(disk, 0.017)
		+ pearl * glow(disk, 0.007)) * falloff * flow;
	float alpha = max(max(light.r, light.b), max(inside, veil * 0.78));
	// Fade beyond the ring before the sprite's straight edges at r = 1.15.
	float halo = 1.0 - smoothstep(1.0, 1.14, r);
	COLOR = vec4(light / max(0.001, min(1.0, alpha)), min(1.0, alpha) * (1.0 - closing) * halo);
}
