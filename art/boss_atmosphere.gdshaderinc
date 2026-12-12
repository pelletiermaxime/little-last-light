// xy: source in arena pixels. z: fade. w: remaining arrival or Snuffer fury.
uniform vec4 drencher;
uniform vec4 rainkeeper;
uniform vec4 snuffer;
uniform float boss_time;

// Two sliding, warped patterns refract the painted ground. A broad wash of
// light travels out from the Drencher on arrival, leaving a wet wake.
vec3 flood(vec3 ground, vec2 point, float t) {
	vec2 v = (point - drencher.xy) / 350.0;
	float r = length(v);
	vec2 uv = point / vec2(630.0, 385.0);
	float swell = texture(canopy, uv * 0.38 + vec2(0.0, t * 0.024)).r;
	float a = texture(canopy, uv + vec2(t * 0.036, swell * 0.24)).r;
	float b = texture(canopy, uv.yx * 0.81 + vec2(-t * 0.041, a * 0.18)).r;
	float caustics = 1.0 - smoothstep(0.0, 0.12, abs(a + b - 1.0));
	float wave = (1.0 - drencher.w) * 3.9;
	float surf = 1.0 - smoothstep(0.0, 0.52, abs(r - wave + (swell - 0.5) * 0.55));
	float depth = exp(-r * 1.65) + 0.70 * surf * smoothstep(0.0, 0.38, drencher.w);
	// The dying edge of a real trail puddle still needs a dark backdrop.
	depth *= smoothstep(0.08, 0.33, r);
	vec3 water = ground * vec3(0.66, 1.05, 1.03);
	water += vec3(0.02, 0.53, 0.40) * depth * (0.25 + swell);
	water += vec3(0.31, 0.96, 0.83) * caustics * caustics * (depth * 0.36 + 0.065) * swell;
	return mix(ground, water, drencher.z);
}

// Let the clouds drift around the Rainkeeper without a bright spinning eye.
vec3 tempest(vec3 ground, vec2 point, float t) {
	vec2 v = (point - rainkeeper.xy) / 375.0;
	float r = length(v);
	float turn = 0.75 / (0.65 + r) - 0.065 * t;
	vec2 uv = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * v;
	float cloud = texture(canopy, uv * vec2(0.50, 0.37) + vec2(0.0, t * 0.018)).r;
	float billow = texture(canopy, uv * 1.12 + cloud * 0.26).r;
	float vapor = cloud * 0.64 + billow * 0.36;
	float silver = smoothstep(0.53, 0.87, vapor);
	vec3 sky = ground * vec3(0.64, 0.74, 0.95) * (0.79 + cloud * 0.35);
	sky += vec3(0.22, 0.43, 0.75) * (0.22 + 0.5 * silver) * exp(-3.65 * r);
	sky += vec3(0.24, 0.37, 0.64) * silver * exp(-r * 1.6) * (0.43 + lightning.y);
	return mix(ground, sky, rainkeeper.z);
}

// Draw the color away from the canopy while protecting the lantern's light.
vec3 eclipse(vec3 ground, vec2 point, float t) {
	vec2 v = point - snuffer.xy;
	float r = length(v);
	float warmth = 1.0 - smoothstep(35.0, 240.0 - snuffer.w * 50.0, length(point - wick.xy));
	vec3 dark = ground * (0.40 + 0.39 * warmth);
	// Keep the forest dim, but confine every radial streak to the shell's wake.
	if (r < 180.0) {
		float pull = 1.0 - smoothstep(44.0, 180.0, r);
		float angle = atan(v.y, v.x + 0.0001) + pull * 0.83;
		vec2 axis = vec2(cos(angle), sin(angle));
		float fog = texture(canopy, axis * 0.38 + vec2(0.0, t * 0.031)).r;
		float threads = texture(canopy, axis * 1.72 + (r * 0.0008 + t * 0.08)).r;
		float strand = smoothstep(0.35, 0.83, fog * 0.72 + threads * 0.28);
		float flare = exp(-abs(r - 62.0 - 18.0 * fog) / 22.0);
		vec3 violet = mix(vec3(0.42, 0.17, 1.0), vec3(0.92, 0.16, 0.53), snuffer.w);
		dark *= 1.0 - pull * 0.52;
		dark += violet * (0.38 * flare + 0.25) * pull * (0.11 + strand) * smoothstep(39.0, 67.0, r);
	}
	dark += vec3(0.15, 0.054, 0.014) * warmth * warmth;
	return mix(ground, dark, snuffer.z);
}
