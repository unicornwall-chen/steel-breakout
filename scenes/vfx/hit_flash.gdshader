shader_type canvas_item;

uniform float flash = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 metal = mix(tex.rgb, vec3(1.0, 0.97, 0.92), clamp(flash, 0.0, 1.0));
	COLOR = vec4(metal, tex.a);
}
