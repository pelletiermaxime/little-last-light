#include "res://art/output_color.gdshaderinc"

uniform float cold = 0.0;
uniform float thickness = 6.0;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

// Keep the built-in canvas sampler in fragment scope on all renderers.
#define RIME(uv, paint) frost_color(paint, \
	texture(TEXTURE, uv - vec2(0.0, offset.y)).a, \
	min(texture(TEXTURE, uv + vec2(offset.x, 0.0)).a, texture(TEXTURE, uv - vec2(offset.x, 0.0)).a))

vec3 frost_color(vec4 paint, float above, float side) {
	float edge = max(1.0 - above, (1.0 - side) * 0.82);
	float grain = sin(local.x * 1.13 + local.y * 0.43) * cos(local.y * 0.81 - local.x * 0.22);
	// Let hot embers and eyes show through. Only the deposits get a new color.
	float fire = smoothstep(0.20, 0.47, paint.r - paint.b);
	float frost = clamp(1.15 * edge + max(0.0, grain) * 0.23, 0.0, 1.0);
	vec3 ice = mix(vec3(0.18, 0.62, 0.87), vec3(0.92, 1.0, 1.0), edge * (0.84 + 0.16 * grain));
	float amount = cold * frost * (1.0 - 0.96 * fire) * smoothstep(0.5, 0.95, paint.a);
	return mix(paint.rgb, output_color(ice), amount);
}
