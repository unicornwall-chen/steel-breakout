shader_type canvas_item;
// Title backdrop brought to life: the core pulses red, two searchlights sweep,
// smoke drifts and the fires flicker. The mask holds smoke (blue), core light (green) and fire (red).

uniform sampler2D fx_mask : filter_linear;
uniform float t_off = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; }
	return v;
}

// A searchlight cone from the lamp at `o` (pixels), swinging around `ang`.
float beam(vec2 px, vec2 o, float ang, float spread, float len) {
	vec2 d = px - o;
	float dist = length(d);
	if (dist < 2.0) return 1.0;
	float a = abs(atan(d.y, d.x) - ang);
	float soft = smoothstep(spread, spread * 0.25, a);
	return soft * smoothstep(len, len * 0.25, dist) * smoothstep(0.0, 30.0, dist);
}

void fragment() {
	float t = TIME + t_off;
	vec2 uv = UV;
	vec2 px = uv * vec2(1920.0, 1080.0);
	vec4 m = texture(fx_mask, uv);

	// Smoke and clouds drift: shift the picture by slow, rising noise.
	vec2 sw = vec2(fbm(px * 0.004 + vec2(t * 0.05, -t * 0.12)) - 0.5, fbm(px * 0.004 + vec2(4.0 - t * 0.04, 2.0 - t * 0.1)) - 0.5);
	uv += sw * vec2(26.0, 18.0) / vec2(1920.0, 1080.0) * m.b;
	// Fire wobbles upward.
	float lick = noise(vec2(px.x * 0.06, px.y * 0.05 + t * 3.2)) - 0.5;
	uv += vec2(lick * 3.0, -abs(lick) * 5.0) / vec2(1920.0, 1080.0) * m.r;

	vec3 c = texture(TEXTURE, uv).rgb;

	// Thin moving smoke over the sky, a little darker and thicker near the chimneys.
	float haze = fbm(px * vec2(0.003, 0.005) + vec2(t * 0.06, t * 0.09));
	c = mix(c, vec3(0.13, 0.13, 0.14), smoothstep(0.45, 0.85, haze) * 0.35 * m.b);

	// Fire flicker.
	float fl = 0.72 + 0.55 * noise(vec2(px.x * 0.015 + t * 4.0, px.y * 0.01 - t * 2.0)) + 0.2 * sin(t * 13.0 + px.x * 0.05);
	c *= 1.0 + (fl - 0.9) * m.r * 1.1;
	c += vec3(1.0, 0.42, 0.1) * m.r * max(fl - 1.0, 0.0) * 0.35;

	// Core: a heartbeat of red light.
	float beat = pow(0.5 + 0.5 * sin(t * 2.4), 3.0) + 0.6 * pow(max(sin(t * 2.4 - 0.9), 0.0), 8.0);
	c *= 1.0 + m.g * (beat * 0.9 - 0.25);
	vec2 cd = (px - vec2(1182.0, 468.0)) / vec2(300.0, 360.0);
	float halo = exp(-dot(cd, cd) * 2.4);
	c += vec3(1.0, 0.18, 0.05) * halo * (0.04 + 0.16 * beat);
	// Its light on the wet floor.
	float floor_y = smoothstep(820.0, 1000.0, px.y) * exp(-pow((px.x - 1185.0) / 240.0, 2.0));
	c += vec3(0.9, 0.15, 0.04) * floor_y * beat * 0.18;

	// Searchlights sweep side to side, out of step.
	float dust = 0.65 + 0.35 * fbm(px * 0.012 + vec2(t * 0.3, -t * 0.2));
	float a1 = radians(128.0) + sin(t * 0.45) * 0.42;
	float a2 = radians(44.0) + sin(t * 0.38 + 1.7) * 0.42;
	float b = beam(px, vec2(938.0, 454.0), a1, 0.06, 620.0) + beam(px, vec2(1526.0, 420.0), a2, 0.06, 620.0);
	c += vec3(0.75, 0.82, 0.92) * b * dust * 0.55;
	c += vec3(1.0, 0.98, 0.9) * (exp(-length(px - vec2(938.0, 454.0)) / 7.0) + exp(-length(px - vec2(1526.0, 420.0)) / 7.0)) * 0.9;

	// Embers rising.
	vec2 g = vec2(px.x / 26.0, (px.y + t * 70.0) / 26.0);
	vec2 cell = floor(g);
	float r = hash(cell);
	vec2 spot = vec2(hash(cell + 3.1), hash(cell + 7.7));
	spot.x += sin(t * 2.0 + r * 30.0) * 0.25;
	float e = smoothstep(0.09, 0.0, length(fract(g) - spot)) * step(0.93, r) * smoothstep(520.0, 900.0, px.y);
	c += vec3(1.0, 0.55, 0.2) * e * (0.5 + 0.5 * sin(t * 6.0 + r * 40.0));

	COLOR = vec4(c, 1.0) * tint;
}
