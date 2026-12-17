// Torn metal for shot-up boss parts: snapped limbs and blown-open plating.
// Everything is measured in the painting's pixels so the damage stays put on the part.
uniform vec2 w_from = vec2(0.0);
uniform vec2 w_base = vec2(0.0);
uniform float w_grow = 1.25;
// Joint x, joint y, direction, distance from the joint where it snapped. Negative distance: not snapped.
uniform vec4 w_cut = vec4(0.0, 0.0, 0.0, -1.0);
// 1 keeps the stump, -1 keeps the piece that fell off.
uniform float w_side = 1.0;
uniform vec4 w_hole[4];
uniform int w_holes = 0;
uniform float w_heat = 0.0;

float w_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 97.0);
}

float w_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(w_hash(i), w_hash(i + vec2(1.0, 0.0)), f.x), mix(w_hash(i + vec2(0.0, 1.0)), w_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 wreck(vec4 tex, vec2 texel) {
	if (w_cut.w < 0.0 && w_holes == 0) {
		return tex;
	}
	vec2 p = (texel - w_from) * w_grow + w_base;
	float rim = 1000.0;
	float inside = 0.0;
	if (w_cut.w >= 0.0) {
		vec2 d = vec2(cos(w_cut.z), sin(w_cut.z));
		vec2 q = p - w_cut.xy;
		float across = dot(q, vec2(-d.y, d.x));
		float edge = w_cut.w + (w_noise(vec2(across * 0.045, 3.0)) - 0.5) * 44.0 + (w_noise(p * 0.11) - 0.5) * 13.0;
		float s = (edge - dot(q, d)) * w_side;
		tex.a *= clamp(s + 0.5, 0.0, 1.0);
		rim = max(s, 0.0);
	}
	for (int i = 0; i < w_holes; i++) {
		vec4 h = w_hole[i];
		float s = (length((p - h.xy) / h.zw) - 1.0 - (w_noise(p * 0.04) - 0.5) * 0.8 - (w_noise(p * 0.12) - 0.5) * 0.16) * min(h.z, h.w);
		inside = max(inside, clamp(0.5 - s, 0.0, 1.0));
		rim = min(rim, abs(s));
	}
	vec3 c = tex.rgb;
	// Burnt paint: brown and rusty, never flat black.
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	float burn = smoothstep(70.0, 0.0, rim + (w_noise(p * 0.06) - 0.5) * 50.0);
	c = mix(c, vec3(grey) * vec3(1.02, 0.74, 0.56) + vec3(0.035, 0.02, 0.012), burn * 0.75);
	// Scraped to bare metal here and there.
	float scrape = smoothstep(0.70, 0.82, w_noise(vec2(p.x * 0.035 + p.y * 0.02, p.y * 0.16 - p.x * 0.05)));
	c += vec3(0.24, 0.22, 0.2) * scrape * (0.35 + burn * 0.5);
	// Inside a hole: the machine's frame and cables in shadow, lit from below by what still smoulders.
	float deep = smoothstep(0.0, 16.0, rim);
	vec2 g = vec2(p.x * 0.9 + p.y * 0.35, p.y * 0.95 - p.x * 0.3);
	float strut = smoothstep(0.62, 0.78, abs(fract(g.x / 27.0) - 0.5) * 2.0) + smoothstep(0.74, 0.86, abs(fract(g.y / 21.0) - 0.5) * 2.0);
	float round_off = 0.65 + 0.35 * sin(g.x * 0.9) ;
	float ember = w_noise(p * 0.06 + vec2(TIME * 0.25, TIME * 0.45)) * w_noise(p * 0.15 - vec2(0.0, TIME * 0.3));
	vec3 guts = mix(vec3(0.15, 0.085, 0.06), vec3(0.40, 0.35, 0.31) * round_off, min(strut, 1.0) * 0.85);
	guts += vec3(1.0, 0.34, 0.05) * ember * 1.5 * (1.0 - min(strut, 1.0) * 0.7) * (0.5 + w_heat * 0.6);
	// The plating has thickness: its cut edge catches light.
	guts = mix(vec3(0.52, 0.42, 0.34), guts, 0.25 + 0.75 * deep);
	c = mix(c, guts, inside);
	// Bent lip of bright metal, then the glowing tear itself.
	c += vec3(0.42, 0.36, 0.3) * smoothstep(5.0, 9.0, rim) * smoothstep(15.0, 9.0, rim) * (1.0 - inside);
	float live = w_heat * (0.75 + 0.25 * w_noise(vec2(TIME * 5.0, p.x * 0.05)));
	c = mix(c, vec3(1.0, 0.45, 0.1), clamp(exp(-rim / 5.0) * live * 1.1, 0.0, 1.0));
	c = mix(c, vec3(1.0, 0.88, 0.55), clamp(exp(-rim / 1.8) * live, 0.0, 1.0));
	return vec4(c, tex.a);
}
