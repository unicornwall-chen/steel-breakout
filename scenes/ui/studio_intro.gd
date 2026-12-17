extends Control

const DESIGN := Vector2(1920, 1080)
const GOLD := Color("ffd45a")
const CORE := Color("fff6cc")
const STUDIO_INK := Color(1.0, 0.96, 0.90)

var sky: Texture2D
var stars: Array[Vector3] = []
var paths: Array = []
var studio_paths: Array = []
var eye: PackedVector2Array = PackedVector2Array()
var nostril: PackedVector2Array = PackedVector2Array()
var t := 0.0
var done := false
var spark := Vector2.ZERO
var spark_on := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sky()
	_stars()
	_art()

func _sky() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color("0b1633"), Color("070d1f")])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.4)
	tex.fill_to = Vector2(0.92, 1.05)
	tex.width = 512
	tex.height = 512
	sky = tex

func _stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	var guard := 0
	while stars.size() < 96 and guard < 400:
		guard += 1
		var x := rng.randf_range(16.0, 1904.0)
		var y := rng.randf_range(12.0, 1068.0)
		var on_mark := x > 500.0 and x < 1420.0 and y > 24.0 and y < 980.0
		var on_entry := y > 470.0 and y < 650.0 and x < 780.0
		if on_mark or on_entry:
			continue
		stars.append(Vector3(x, y, rng.randf_range(0.16, 0.72)))

func _art() -> void:
	var raw := PackedVector2Array([
		Vector2(120, 548), Vector2(240, 528), Vector2(390, 498), Vector2(530, 468), Vector2(650, 442),
		Vector2(700, 418), Vector2(655, 400), Vector2(615, 372), Vector2(600, 340), Vector2(635, 318), Vector2(695, 312), Vector2(745, 332),
		Vector2(720, 305), Vector2(670, 282), Vector2(648, 248), Vector2(678, 220), Vector2(740, 214), Vector2(792, 236),
		Vector2(770, 214), Vector2(738, 186), Vector2(748, 158), Vector2(798, 150), Vector2(842, 172),
		Vector2(830, 156), Vector2(846, 112), Vector2(872, 78), Vector2(902, 120), Vector2(918, 162),
		Vector2(948, 156), Vector2(1005, 96), Vector2(1058, 46), Vector2(1096, 12),
		Vector2(1066, 50), Vector2(1016, 102), Vector2(962, 160), Vector2(928, 198),
		Vector2(958, 214), Vector2(1025, 232), Vector2(1095, 250), Vector2(1160, 266), Vector2(1212, 282),
		Vector2(1240, 300), Vector2(1232, 318), Vector2(1196, 326), Vector2(1152, 320), Vector2(1104, 330),
		Vector2(1048, 346), Vector2(990, 342), Vector2(938, 322), Vector2(898, 348), Vector2(872, 398),
		Vector2(858, 458), Vector2(848, 518), Vector2(832, 582),
	])
	var uni := _chaikin(raw, 3)
	_add(uni, 0.0, 2.0)
	eye = _ellipse(Vector2(1012, 206), 11.0, 6.2, 0.2, TAU - 0.2)
	nostril = PackedVector2Array([Vector2(1216, 304), Vector2(1228, 314), Vector2(1214, 320)])
	var letters := _walldy(112.0, 960.0, 688.0, 42.0)
	var total := 0.0
	for stroke in letters:
		total += _span(stroke)
	var cursor := 2.16
	var span := 0.92
	for stroke in letters:
		var w := _span(stroke)
		var dur := span * (w / maxf(total, 1.0))
		_add(stroke, cursor, cursor + dur)
		cursor += dur
	var word: PackedVector2Array = letters[0]
	spark = uni[uni.size() - 1]
	paths.append({"bridge": true, "a": 2.0, "b": 2.16, "from": uni[uni.size() - 1], "to": word[0]})
	studio_paths = _studio()

func _walldy(h: float, cx: float, top: float, gap: float) -> Array:
	var forms: Array = []
	forms.append({"w": 1.02, "s": [PackedVector2Array([
		Vector2(0, 0), Vector2(0.22, 1), Vector2(0.50, 0.34), Vector2(0.78, 1), Vector2(1.0, 0),
	])]})
	forms.append({"w": 0.80, "s": [
		PackedVector2Array([Vector2(0.06, 1), Vector2(0.50, 0), Vector2(0.94, 1)]),
		PackedVector2Array([Vector2(0.26, 0.58), Vector2(0.74, 0.58)]),
	]})
	forms.append({"w": 0.64, "s": [PackedVector2Array([Vector2(0.10, 0), Vector2(0.10, 1), Vector2(0.96, 1)])]})
	forms.append({"w": 0.64, "s": [PackedVector2Array([Vector2(0.10, 0), Vector2(0.10, 1), Vector2(0.96, 1)])]})
	var arc := PackedVector2Array()
	for i in 24:
		var ang := -PI * 0.5 + PI * float(i) / 23.0
		arc.append(Vector2(0.16 + cos(ang) * 0.58, 0.5 + sin(ang) * 0.50))
	forms.append({"w": 0.78, "s": [
		PackedVector2Array([Vector2(0.14, 0), Vector2(0.14, 1)]),
		arc,
	]})
	forms.append({"w": 0.74, "s": [
		PackedVector2Array([Vector2(0, 0), Vector2(0.50, 0.46), Vector2(0.50, 1)]),
		PackedVector2Array([Vector2(0.50, 0.46), Vector2(1, 0)]),
	]})
	var widths: Array = []
	var sum_w := 0.0
	for form in forms:
		var w := float(form["w"]) * h
		widths.append(w)
		sum_w += w
	sum_w += gap * float(forms.size() - 1)
	var x := cx - sum_w * 0.5
	var out: Array = []
	for i in forms.size():
		var form: Dictionary = forms[i]
		var strokes: Array = form["s"]
		for stroke in strokes:
			var placed := PackedVector2Array()
			var src: PackedVector2Array = stroke
			for p in src:
				placed.append(Vector2(x + p.x * h, top + p.y * h))
			out.append(placed)
		x += float(widths[i]) + gap
	return out

func _studio() -> Array:
	var h := 32.0
	var gap := 13.0
	var forms: Array = []
	var spts := PackedVector2Array([
		Vector2(0.80, 0.16), Vector2(0.58, 0.04), Vector2(0.32, 0.06), Vector2(0.14, 0.20),
		Vector2(0.16, 0.36), Vector2(0.36, 0.46), Vector2(0.58, 0.52), Vector2(0.78, 0.62),
		Vector2(0.82, 0.78), Vector2(0.64, 0.94), Vector2(0.38, 0.98), Vector2(0.16, 0.88), Vector2(0.10, 0.74),
	])
	forms.append({"w": 0.86, "s": [_chaikin(spts, 2)]})
	forms.append({"w": 0.72, "s": [
		PackedVector2Array([Vector2(0.02, 0.06), Vector2(0.98, 0.06)]),
		PackedVector2Array([Vector2(0.50, 0.06), Vector2(0.50, 1.0)]),
	]})
	var u := PackedVector2Array()
	u.append(Vector2(0.08, 0.02))
	for i in 18:
		var ang := PI * (1.0 - float(i) / 17.0)
		u.append(Vector2(0.50 + cos(ang) * 0.42, 0.56 + sin(ang) * 0.42))
	u.append(Vector2(0.92, 0.02))
	forms.append({"w": 0.90, "s": [u]})
	var arc := PackedVector2Array()
	for i in 22:
		var bang := -PI * 0.5 + PI * float(i) / 21.0
		arc.append(Vector2(0.20 + cos(bang) * 0.50, 0.5 + sin(bang) * 0.50))
	forms.append({"w": 0.74, "s": [
		PackedVector2Array([Vector2(0.16, 0), Vector2(0.16, 1)]),
		arc,
	]})
	forms.append({"w": 0.42, "s": [
		PackedVector2Array([Vector2(0.15, 0), Vector2(0.85, 0)]),
		PackedVector2Array([Vector2(0.50, 0), Vector2(0.50, 1)]),
		PackedVector2Array([Vector2(0.15, 1), Vector2(0.85, 1)]),
	]})
	var o := PackedVector2Array()
	for i in 30:
		var oang := -PI * 0.5 + TAU * float(i) / 29.0
		o.append(Vector2(0.50 + cos(oang) * 0.40, 0.50 + sin(oang) * 0.48))
	forms.append({"w": 0.86, "s": [o]})
	var widths: Array = []
	var text_w := 0.0
	for form in forms:
		var w := float(form["w"]) * h
		widths.append(w)
		text_w += w
	text_w += gap * float(forms.size() - 1)
	var dash := h * 0.85
	var space := h * 0.72
	var total := text_w + (dash + space) * 2.0
	var x := 960.0 - total * 0.5
	var top := 848.0
	var mid := top + h * 0.52
	var out: Array = []
	out.append(PackedVector2Array([Vector2(x, mid), Vector2(x + dash, mid)]))
	x += dash + space
	for i in forms.size():
		var form: Dictionary = forms[i]
		var strokes: Array = form["s"]
		for stroke in strokes:
			var placed := PackedVector2Array()
			var src: PackedVector2Array = stroke
			for p in src:
				placed.append(Vector2(x + p.x * h, top + p.y * h))
			out.append(placed)
		x += float(widths[i]) + gap
	x += space
	out.append(PackedVector2Array([Vector2(x, mid), Vector2(x + dash, mid)]))
	return out

func _add(pts: PackedVector2Array, a: float, b: float) -> void:
	var lens := PackedFloat32Array()
	var total := 0.0
	for i in maxi(0, pts.size() - 1):
		var d := pts[i].distance_to(pts[i + 1])
		lens.append(d)
		total += d
	paths.append({"pts": pts, "lens": lens, "total": total, "a": a, "b": b})

func _span(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in maxi(0, pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total

func _chaikin(pts: PackedVector2Array, iters: int) -> PackedVector2Array:
	var p := pts
	for _n in iters:
		var n := PackedVector2Array()
		n.append(p[0])
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			n.append(a * 0.75 + b * 0.25)
			n.append(a * 0.25 + b * 0.75)
		n.append(p[p.size() - 1])
		p = n
	return p

func _ellipse(c: Vector2, rx: float, ry: float, ang0: float, ang1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 18:
		var u := float(i) / 17.0
		var ang := ang0 + (ang1 - ang0) * u
		out.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
	return out

func _process(delta: float) -> void:
	if done:
		return
	t += delta
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__steelIntro=%f" % t)
	if t >= 4.2:
		_finish()
		return
	queue_redraw()

func _input(event: InputEvent) -> void:
	if done:
		return
	var skip := false
	if event is InputEventMouseButton and event.pressed:
		skip = true
	elif event is InputEventScreenTouch and event.pressed:
		skip = true
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = (event as InputEventKey).keycode
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE or key == KEY_ESCAPE:
			skip = true
	if not skip:
		return
	AudioManager.unlock()
	_finish()
	get_viewport().set_input_as_handled()

func _finish() -> void:
	if done:
		return
	done = true
	GameManager.go.call_deferred("title")

func _draw() -> void:
	if size.x < 20.0 or done:
		return
	var sc := size / DESIGN
	var veil := 0.0
	if t >= 3.7:
		veil = _ease((t - 3.7) / 0.5)
	var ink := 1.0 - veil
	if sky:
		draw_texture_rect(sky, Rect2(Vector2.ZERO, size), false)
	for star in stars:
		var at := Vector2(star.x * sc.x, star.y * sc.y)
		var bright := star.z * ink
		var rad := 1.15 if star.z < 0.55 else 1.8
		draw_circle(at, rad * 2.4, Color(0.85, 0.9, 1.0, bright * 0.18))
		draw_circle(at, rad, Color(1, 1, 1, bright))
	spark_on = false
	for item in paths:
		var rec: Dictionary = item
		if rec.has("bridge"):
			_bridge(rec, sc, ink)
			continue
		var shown := _slice(rec)
		if shown.size() >= 2:
			_glow(_map(shown, sc), ink, 1.0 if float(rec["a"]) < 1.0 else 0.78)
			if shown.size() >= 8 and t < 3.2 and ink > 0.2:
				_dust(_map(shown, sc), ink)
	var face := 0.0
	if t >= 1.62:
		face = _ease((t - 1.62) / 0.28) * ink
	if face > 0.02:
		_glow(_map(eye, sc), face * 0.85, 0.42)
		_glow(_map(nostril, sc), face * 0.7, 0.36)
	var word := 0.0
	if t >= 3.1:
		word = _ease(minf(1.0, (t - 3.1) / 0.28)) * ink
	if word > 0.02:
		for stroke in studio_paths:
			var line: PackedVector2Array = stroke
			_glow(_map(line, sc), word * 0.92, 0.46, STUDIO_INK, Color(1, 0.99, 0.96))
	if spark_on and ink > 0.05:
		var a := ink
		if t > 3.05:
			a *= 1.0 - _ease((t - 3.05) / 0.22)
		if a > 0.03:
			var at := Vector2(spark.x * sc.x, spark.y * sc.y)
			draw_circle(at, 16.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.20 * a))
			draw_circle(at, 6.5, Color(1, 0.93, 0.72, 0.75 * a))
			draw_circle(at, 2.4, Color(1, 1, 0.98, a))
	if veil > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, veil))

func _bridge(rec: Dictionary, sc: Vector2, ink: float) -> void:
	if t < float(rec["a"]) or t > float(rec["b"]) + 0.02:
		return
	var u := _ease(clampf((t - float(rec["a"])) / maxf(0.001, float(rec["b"]) - float(rec["a"])), 0.0, 1.0))
	var frm: Vector2 = rec["from"]
	var to: Vector2 = rec["to"]
	spark = frm.lerp(to, u)
	spark_on = ink > 0.2

func _slice(rec: Dictionary) -> PackedVector2Array:
	var pts: PackedVector2Array = rec["pts"]
	var a := float(rec["a"])
	var b := float(rec["b"])
	if t <= a or pts.size() < 2:
		return PackedVector2Array()
	var u := 1.0 if t >= b else (t - a) / maxf(0.001, b - a)
	if a < 0.5:
		u = _ease(u)
	var lens: PackedFloat32Array = rec["lens"]
	var total := float(rec["total"])
	var target := u * total
	var out := PackedVector2Array()
	out.append(pts[0])
	var acc := 0.0
	for i in lens.size():
		var seg := lens[i]
		if acc + seg >= target:
			var k := 0.0 if seg <= 0.001 else (target - acc) / seg
			var tip := pts[i].lerp(pts[i + 1], k)
			out.append(tip)
			if t < b:
				spark = tip
				spark_on = true
			return out
		acc += seg
		out.append(pts[i + 1])
	return out

func _dust(pts: PackedVector2Array, alpha: float) -> void:
	var n := pts.size()
	var start := maxi(0, n - 22)
	for i in range(start, n):
		var k := float(i - start) / 22.0
		var p := pts[i]
		var jig := Vector2(sin(float(i) * 1.7) * 2.6, cos(float(i) * 1.31) * 1.8)
		draw_circle(p + jig, 0.8 + k * 1.3, Color(1, 0.86, 0.48, alpha * k * 0.45))

func _glow(pts: PackedVector2Array, alpha: float, scale: float, outer: Color = GOLD, inner: Color = CORE) -> void:
	if pts.size() < 2 or alpha <= 0.01:
		return
	draw_polyline(pts, Color(outer.r, outer.g, outer.b, 0.10 * alpha), 20.0 * scale, true)
	draw_polyline(pts, Color(outer.r, outer.g, outer.b, 0.22 * alpha), 9.0 * scale, true)
	draw_polyline(pts, Color(outer.r, outer.g, outer.b, 0.62 * alpha), 3.4 * scale, true)
	draw_polyline(pts, Color(inner.r, inner.g, inner.b, 0.96 * alpha), 1.35 * scale, true)

func _map(pts: PackedVector2Array, sc: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = Vector2(pts[i].x * sc.x, pts[i].y * sc.y)
	return out

func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)
