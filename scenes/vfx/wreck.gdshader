shader_type canvas_item;
#include "res://scenes/vfx/wreck.gdshaderinc"
uniform float flash = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 tex = wreck(texture(TEXTURE, UV), UV / TEXTURE_PIXEL_SIZE);
	COLOR = vec4(mix(tex.rgb, vec3(1.0, 0.97, 0.92), clamp(flash, 0.0, 1.0)), tex.a) * tint;
}
