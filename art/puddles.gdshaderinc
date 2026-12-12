uniform float wet;

// Both the reflections and splash rings use this stationary shoreline.
float shoreline(vec2 p, float grain) {
	float soil = texture(canopy, p * vec2(0.72, 1.36) + vec2(0.13, 0.67)).r;
	float rim = smoothstep(0.68, 1.02, length(p * 2.0 - 1.0));
	return 0.83 * soil + 0.17 * grain - (0.83 - 0.20 * wet) - 0.32 * rim;
}
