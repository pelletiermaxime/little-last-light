shader_type canvas_item;
render_mode unshaded;
#include "res://art/output_color.gdshaderinc"

// Grade only the painted clearing. No screen copy or tint over danger cues.
uniform sampler2D canopy : repeat_enable, filter_linear;
uniform vec3 tint;
uniform vec3 glint;
uniform vec3 veil;
uniform vec3 sunlight;
uniform float desaturate;
uniform float damp;
uniform float shadow;
uniform float drift;
uniform bool detail;
uniform float dusk;
uniform float dawn;
// Warm break after the Drencher, cold light after the Rainkeeper.
uniform vec2 moonlight;
#include "res://art/puddles.gdshaderinc"
#include "res://art/rainwater.gdshaderinc"
#include "res://art/boss_atmosphere.gdshaderinc"

// The gap between the painted leaves is the source of every shaft.
// Keep the pools of light on the soil more broken up than the light in the air.
vec3 sunrise(vec2 p, vec3 ground, float light, float aspect) {
	vec2 offset = p - vec2(0.337, 0.052);
	float radius = length(offset * vec2(aspect, 1.0));
	float ray = (offset.x + 0.04) / (p.y + 0.048);
	float angle = atan(ray);
	float breeze = sin(drift * 63.0) * 0.012;
	float open = 1.0 - smoothstep(0.18, 0.97, abs(angle - 0.40));
	float falloff = exp(-radius * 1.9);
	float sky = smoothstep(0.0, 0.68, dawn);
	float sun = smoothstep(0.24, 0.96, dawn);
	float beams = 0.45;
	float flecks = 0.0;
	if (detail) {
		float wide = texture(canopy, vec2(angle * 1.4 + breeze, 0.42)).r;
		float fine = texture(canopy, vec2(angle * 5.0 - breeze, 0.64)).r;
		beams = smoothstep(0.20, 0.82, wide * 0.78 + fine * 0.22);
		float gaps = texture(canopy, p * vec2(2.3, 4.5) + vec2(breeze, 0.0)).r;
		flecks = smoothstep(0.54, 0.94, gaps + light * 0.45);
	}
	float shaft = open * (0.12 + 0.88 * beams);
	float leaf = smoothstep(0.13, 0.38, light);
	float gold = (0.20 + shaft) * (leaf * 1.35 + flecks * 0.38);
	vec3 peach = mix(vec3(1.0, 0.24, 0.37), vec3(1.0, 0.56, 0.19), sun);
	ground += sky * peach * (0.26 * falloff + gold * (0.26 + falloff));
	ground += sun * vec3(1.0, 0.66, 0.24) * shaft * falloff * 1.34;
	// Soft amber scatter surrounds a concentrated, nearly white hot spot.
	float corona = exp(-radius * 8.0);
	float core = exp(-radius * radius * 620.0);
	ground += sky * corona * vec3(1.0, 0.43, 0.09) * (0.41 + 0.62 * sun);
	ground += sun * core * vec3(1.0, 0.99, 0.86);
	// Roll the brightest gold into warm ivory before the red channel clips.
	ground.gb += max(ground.r - 0.9, 0.0) * vec2(0.14, 0.07);
	return ground;
}

void fragment() {
	vec3 paint = hdr_peak > 0.0 ? palette_color(COLOR.rgb) : COLOR.rgb;
	vec2 p = SCREEN_UV;
	float light = dot(paint, vec3(0.24, 0.56, 0.20));
	vec3 ground = mix(paint, vec3(light), desaturate) * tint;
	// The canopy closes in at the periphery. Keep the playable center legible.
	vec2 edge = abs(p - 0.5) * 2.0;
	float rim = smoothstep(0.48, 1.32, length(edge));
	ground *= 1.0 - shadow * rim;
	ground += glint * smoothstep(0.13, 0.48, light);

	float grain = 0.0;
	if (detail) {
		// Break up the sheen using the brushwork and horizontal grain of the soil.
		grain = texture(canopy, p * vec2(2.8, 8.5)).r;
		float floor_mask = 1.0 - smoothstep(0.69, 1.02, length(edge));
		float flecks = smoothstep(0.62, 0.93, grain + light * 0.52) * floor_mask;
		ground += vec3(0.26, 0.66, 0.82) * damp * flecks * light;

		// Moving gaps in the canopy cast ragged shafts, strongest near the top.
		float ray = (p.x + 0.12) / (1.0 + 0.92 * p.y);
		float gaps = texture(canopy, vec2(ray * 1.4 + drift * 0.18, 0.47)).r;
		float shafts = smoothstep(0.30, 0.81, gaps);
		float cloud = texture(canopy, p * vec2(0.8, 1.3) + vec2(drift, 0.0)).r;
		ground *= 1.0 + (cloud - 0.5) * shadow * 1.4;
		ground += sunlight * (0.18 + shafts * 0.82) * (1.0 - p.y) * (0.38 + cloud);
		ground += veil * smoothstep(0.30, 0.84, cloud) * (0.15 + rim);
	}
	// Deepen the unlit soil without losing the moonlit edges of the leaves.
	// Work in the painted palette so SDR and HDR share the same shadows.
	float shade = 1.0 - smoothstep(0.09, 0.35, light);
	ground *= 1.0 - 0.58 * dusk * shade;
	float highlight = 0.0;
	vec3 moon = vec3(0.98, 0.91, 0.62) * moonlight.x + vec3(0.43, 0.72, 1.0) * moonlight.y;
	if (moonlight.x + moonlight.y > 0.0) {
		// Light fans out from the gap in the canopy, leaving the edges dark.
		vec2 forest = SCREEN_PIXEL_SIZE.x > SCREEN_PIXEL_SIZE.y ? vec2(p.y, 1.0 - p.x) : p;
		float ray = (forest.x - 0.31) / (forest.y + 0.14);
		float opening = 1.0 - smoothstep(0.08, 0.78, abs(ray - 0.29));
		float beam = 0.48;
		if (detail) {
			float leaves = texture(canopy, vec2(ray * 1.7 + drift * 0.12, 0.42)).r;
			float gaps = texture(canopy, vec2(ray * 5.4 - drift * 0.12, 0.63)).r;
			beam = smoothstep(0.28, 0.81, leaves * 0.76 + gaps * 0.24);
		}
		float shaft = opening * (0.15 + beam) * (1.0 - forest.y);
		ground += moon * (shaft * 0.34 + smoothstep(0.14, 0.41, light) * (0.19 + shaft));
	}
	if (dawn > 0.0) {
		// Follow the painted canopy when the artwork rotates for portrait.
		float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 forest = aspect < 1.0 ? vec2(p.y, 1.0 - p.x) : p;
		ground = sunrise(forest, ground, light, max(aspect, 1.0 / aspect));
	}
	if (detail && wet > 0.0) {
		ground = rainwater(p, ground, light, grain, moon);
	}
	if (detail) {
		vec2 point = p * arena;
		if (drencher.z > 0.0) {
			ground = flood(ground, point, boss_time);
		}
		if (rainkeeper.z > 0.0) {
			ground = tempest(ground, point, boss_time);
		}
		if (snuffer.z > 0.0) {
			ground = eclipse(ground, point, boss_time);
		}
	}
	if (detail && wet > 0.0) {
		highlight = smoothstep(0.86, 1.18, max(ground.r, ground.b)) * smoothstep(0.38, 0.81, ground.g);
	} else if (dawn > 0.0) {
		highlight = smoothstep(0.83, 1.32, ground.r) * smoothstep(0.45, 0.95, ground.g);
	}
	COLOR = vec4(output_color(ground) * (1.0 + max(hdr_peak - 1.0, 0.0) * highlight), 1.0);
}
