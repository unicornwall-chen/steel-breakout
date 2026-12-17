shader_type canvas_item;
// A wave runs down the body; the treads at the bottom stay on the ground.
#include "res://scenes/vfx/wreck.gdshaderinc"
uniform vec4 region;
uniform float time_at = 0.0;
uniform float amount = 1.0;
uniform float flash = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = (UV - region.xy) / region.zw;
	float hold = 1.0 - smoothstep(0.45, 0.92, uv.y);
	uv.y += sin(time_at * 3.0 - uv.x * 6.5) * 0.024 * amount * hold * (0.35 + uv.x);
	vec4 tex = vec4(0.0);
	if (uv.y > 0.0 && uv.y < 1.0) {
		vec2 at = region.xy + uv * region.zw;
		tex = wreck(texture(TEXTURE, at), at / TEXTURE_PIXEL_SIZE);
	}
	COLOR = vec4(mix(tex.rgb, vec3(1.0, 0.97, 0.92), clamp(flash, 0.0, 1.0)), tex.a) * tint;
}
