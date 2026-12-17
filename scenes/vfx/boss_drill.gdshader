shader_type canvas_item;
// Slides light along the screw thread so the drill reads as turning.
uniform vec4 region;
uniform float turn = 0.0;
uniform float flash = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = (UV - region.xy) / region.zw;
	vec4 tex = texture(TEXTURE, UV);
	float lean = (uv.y - 0.5) * 1.1;
	float band = sin((uv.x * 7.0 + lean) * 6.2832 + turn);
	vec3 c = tex.rgb * (1.0 + band * 0.55) + vec3(0.16, 0.14, 0.12) * smoothstep(0.75, 1.0, band) * tex.a;
	COLOR = vec4(mix(c, vec3(1.0, 0.97, 0.92), clamp(flash, 0.0, 1.0)), tex.a) * tint;
}
