shader_type canvas_item;
render_mode unshaded;
#include "res://art/rime.gdshaderinc"

void fragment() {
	// Skip untextured geometry such as the Charger's warning lane.
	if (TEXTURE_PIXEL_SIZE.x < 0.1) {
		vec2 offset = TEXTURE_PIXEL_SIZE * thickness;
		COLOR.rgb = RIME(UV, COLOR);
	}
}
