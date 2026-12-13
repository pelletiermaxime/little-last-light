uniform float water_time;
uniform vec2 arena;
uniform vec3 wick;
uniform vec2 lightning;
uniform vec4 burst;
uniform int light_count;
uniform vec2 lights[12];

// Water collects in low patches between the roots. The mask is stationary.
// Only the reflections move, so the banks stay anchored as the wind turns.
vec3 rainwater(vec2 p, vec3 ground, float light, float grain, vec3 moon) {
	float edge = shoreline(p, grain);
	float mask = smoothstep(-0.015, 0.018, edge);
	vec2 from_flash = p - vec2(lightning.x, -0.18);
	float path = from_flash.x / from_flash.y;
	float branches = texture(canopy, vec2(path * 0.71, 0.58)).r;
	float flash = lightning.y * (0.23 + 0.77 * branches) * (1.0 - 0.56 * p.y);
	ground += vec3(0.43, 0.65, 1.0) * flash * (0.33 + 1.55 * light);
	ground += vec3(0.37, 0.72, 0.87) * wet * smoothstep(0.26, 0.46, light) * grain * 0.24;
	ground += vec3(0.35, 0.63, 0.78) * wet * grain * 0.23 * (1.0 - smoothstep(0.0, 0.014, abs(edge)));
	if (mask > 0.0) {
		vec2 ripple = vec2(water_time * 0.062, water_time * -0.14);
		float wave = texture(canopy, p * vec2(5.0, 27.0) + ripple).r;
		float glimmer = smoothstep(0.52, 0.9, wave);
		vec2 point = p * arena + vec2((wave - 0.5) * 28.0, (grain - 0.5) * 8.0);
		vec3 surface = ground * 0.53 + vec3(0.04, 0.12, 0.19) * (0.63 + wave * 0.68);
		surface += vec3(0.54, 0.78, 1.0) * (0.16 * glimmer + flash * (0.65 + wave));
		surface += moon * (0.08 + 0.46 * glimmer) * (0.52 + ground.g);
		vec2 trail = (point - wick.xy - vec2(0.0, 33.0)) / vec2(28.0, 54.0);
		float flame = wick.z * (0.20 + wave + glimmer) * smoothstep(-1.45, -0.25, trail.y) / (1.0 + dot(trail, trail));
		surface += vec3(1.0, 0.58, 0.13) * flame * (1.32 + 0.07 * sin(water_time * 11.0));
		for (int i = 0; i < light_count; i++) {
			vec2 d = (point - lights[i]) / vec2(13.0, 24.0);
			surface += vec3(0.39, 0.23, 0.09) * wave * max(0.0, 1.0 - dot(d, d) * 0.23);
		}
		surface += vec3(1.0, 0.40, 0.08) * burst.w * (0.45 + wave) *
			(1.0 - smoothstep(0.0, max(burst.z * 1.4, 1.0), length(point - burst.xy)));
		// Sunrise catches the same wet patches that reflected the storm.
		surface += vec3(1.0, 0.61, 0.18) * dawn * (0.19 + glimmer * 1.5) * (0.32 + ground.r);
		ground = mix(ground, surface, mask * wet);
	}
	return ground;
}
