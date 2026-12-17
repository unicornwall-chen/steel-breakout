extends Node2D

var stage

func _draw() -> void:
	if stage == null:
		return
	_draw_hazards()
	_draw_telegraph()
	for w in stage.warns:
		var a := clampf(float(w.t), 0.0, 1.0)
		draw_arc(w.pos, float(w.r), 0, TAU, 24, Color(1, 0.4, 0.15, a), 2.0)
	for s in stage.shots:
		_paint_shot(s)
	var order := {"smoke": 0, "puff": 1, "shell": 2, "shard": 3, "spark": 3, "fire": 4, "ring": 5, "shock": 5, "star": 6, "flash": 7}
	var paint: Array = []
	for vfx_i in stage.vfx:
		paint.append(vfx_i)
	paint.sort_custom(func(a, b):
		return int(order.get(str(a.get("kind", "")), 4)) < int(order.get(str(b.get("kind", "")), 4))
	)
	for vfx_i in paint:
		_paint_fx(vfx_i)

func _paint_shot(s) -> void:
	var p: Vector2 = s.pos
	var vel := Vector2(s.vel)
	var dir := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
	var style := str(s.get("style", "m"))
	var born: Vector2 = s.get("from", p)
	match style:
		"l":
			var travel := p - born
			var length := minf(travel.length(), 120.0)
			var tail := p - dir * length
			_jagged(tail, p, Color(0.2, 0.85, 0.65, 0.35), 5.5)
			_jagged(tail, p, Color(0.45, 1, 0.82, 0.85), 2.4)
			draw_line(tail, p, Color(0.95, 1, 0.98, 0.95), 1.15)
			draw_circle(p, 2.4, Color(1, 1, 1, 0.95))
		"h":
			var nose := p + dir * 7.0
			var tail2 := p - dir * 5.0
			var side := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([nose, tail2 + side * 2.2, tail2 - side * 2.2]), Color(0.72, 0.68, 0.62))
			draw_colored_polygon(PackedVector2Array([nose, nose - dir * 3.2 + side * 1.3, nose - dir * 3.2 - side * 1.3]), Color(0.92, 0.9, 0.84))
			draw_line(tail2, tail2 - dir * 11.0, Color(1, 0.38, 0.08, 0.85), 3.2)
			draw_line(tail2, tail2 - dir * 6.0, Color(1, 0.92, 0.55, 0.95), 1.3)
		"s":
			draw_line(p - dir * 9.0, p, Color(1, 0.28, 0.05, 0.55), 4.2)
			draw_line(p - dir * 8.0, p, Color(1, 0.62, 0.18, 0.95), 2.2)
			draw_circle(p, 2.3, Color(1, 0.95, 0.7))
		"e":
			var pulse := 0.75 + sin(float(stage.clock) * 22.0 + float(s.id)) * 0.25
			draw_circle(p, 5.2 * pulse, Color(1, 0.12, 0.05, 0.32))
			draw_circle(p, 3.1 * pulse, Color(1, 0.28, 0.08, 0.55))
			draw_line(p - dir * 12.0, p, Color(0.9, 0.08, 0.04, 0.95), 2.6)
			draw_circle(p, 2.0, Color(1, 0.78, 0.4))
		_:
			draw_line(p - dir * 28.0, p - dir * 5.0, Color(1, 0.48, 0.12, 0.42), 4.2)
			draw_line(p - dir * 24.0, p, Color(1, 0.78, 0.32, 0.9), 1.9)
			draw_line(p - dir * 14.0, p, Color(1, 0.98, 0.92, 0.98), 1.0)
			draw_circle(p, 1.7, Color(1, 1, 0.96))

func _jagged(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var span := b - a
	var n := 5
	var prev := a
	var side := Vector2(-span.normalized().y, span.normalized().x) if span.length() > 0.1 else Vector2.UP
	for i in n:
		var t := float(i + 1) / float(n)
		var wob := sin(float(stage.clock) * 46.0 + float(i) * 2.4 + a.x) * (3.1 if i < n - 1 else 0.0)
		var q := a + span * t + side * wob
		draw_line(prev, q, color, width)
		prev = q

## Hazards whose tiles are hidden behind the painted steel deck.
func _draw_hazards() -> void:
	var t := 32.0
	var clock := float(stage.clock)
	var seen: Rect2 = Rect2(stage.cam.global_position - stage._view() * 0.5, stage._view()).grow(40.0)
	for c in stage.conveyors:
		var x := float(c.x) * t
		if not seen.has_point(Vector2(x, float(c.y) * t)):
			continue
		var dir := signf(float(stage.conveyors[c]))
		var y := float(c.y) * t + 7.0
		for i in 2:
			var mid := x + fposmod(float(i) * 16.0 + clock * 70.0 * dir, t)
			var tip := Vector2(mid + 4.0 * dir, y)
			draw_line(tip, tip + Vector2(-6.0 * dir, -5), Color(1, 0.8, 0.25, 0.9), 2.0)
			draw_line(tip, tip + Vector2(-6.0 * dir, 5), Color(1, 0.8, 0.25, 0.9), 2.0)
	if not stage.electric.is_empty():
		var hot: bool = stage.elec_hot
		var until := 1.1 - fposmod(clock, 1.1)
		for c in stage.electric:
			var r := Rect2(float(c.x) * t + 1.0, float(c.y) * t, t - 2.0, 9.0)
			if not seen.has_point(r.position):
				continue
			if (int(c.x) + int(stage.polarity)) % 2 != 0:
				draw_rect(r, Color(0.1, 0.13, 0.16, 0.75))
				continue
			if hot:
				draw_rect(r, Color(0.35, 0.8, 1, 0.95))
				var last := r.position
				for i in 4:
					var q := r.position + Vector2(float(i + 1) * t / 4.0, -6.0 - 8.0 * absf(sin(clock * 37.0 + float(i * 5 + c.x))))
					draw_line(last, q, Color(0.75, 0.95, 1, 0.9), 1.6)
					last = q
			else:
				var soon := until < 0.4 and int(clock * 16.0) % 2 == 0
				draw_rect(r, Color(0.5, 0.85, 1, 0.8) if soon else Color(0.12, 0.3, 0.45, 0.85))
				draw_rect(r, Color(0.35, 0.8, 1, 0.8), false, 1.0)
	for s in stage.switches:
		var at := Vector2(s)
		var tilt := -8.0 if int(stage.polarity) == 0 else 8.0
		draw_rect(Rect2(at + Vector2(-8, -7), Vector2(16, 7)), Color(0.2, 0.24, 0.28))
		draw_line(at + Vector2(0, -6), at + Vector2(tilt, -22), Color(0.8, 0.85, 0.9), 2.5)
		draw_circle(at + Vector2(tilt, -23), 4.0, Color(0.35, 0.8, 1))
	for v in stage.vents:
		var base := Vector2((float(v.x) + 0.5) * t, (float(v.y) + 1.0) * t)
		var heat := 1.0 if v.on else clampf(1.0 - float(v.t) / 0.6, 0.0, 1.0)
		draw_rect(Rect2(base + Vector2(-14, -2), Vector2(28, 7)), Color(0.22, 0.12, 0.1).lerp(Color(1, 0.25, 0.06), heat))
	for p in stage.players:
		if is_instance_valid(p) and float(p.soak) > 0.05 and not p.out:
			var left := 1.0 - clampf(float(p.soak) / stage.SOAK_MAX, 0.0, 1.0)
			var bar := Rect2(p.global_position + Vector2(-16, -76), Vector2(32, 5))
			draw_rect(bar, Color(0, 0, 0, 0.7))
			draw_rect(Rect2(bar.position, Vector2(32.0 * left, 5)), Color(0.4, 0.85, 1) if left > 0.35 else Color(1, 0.35, 0.25))

func _draw_telegraph() -> void:
	var boss = stage.boss
	if boss == null or boss.wind <= 0.0 or boss.attack.is_empty():
		return
	var origin: Vector2 = boss.attack.origin
	var aim: Vector2 = boss.attack.aim
	if aim.length() < 0.1:
		aim = Vector2.LEFT
	var kind := str(boss.attack.kind)
	var clock := float(stage.clock)
	var pulse := 0.45 + sin(clock * 16.0) * 0.4
	var gather := clampf(float(boss.wind) / 0.7, 0.25, 1.0)
	var breathe := 0.78 + sin(clock * 7.0) * 0.22
	draw_arc(origin, (10.0 + gather * 22.0) * breathe, 0, TAU, 28, Color(1, 0.22, 0.1, pulse), 2.6)
	draw_arc(origin, (5.0 + gather * 10.0) * breathe, 0, TAU, 16, Color(1, 0.78, 0.3, pulse), 1.5)
	for i in 8:
		var ang := clock * 2.4 + float(i) * TAU / 8.0
		var q := origin + Vector2.from_angle(ang) * (6.0 + gather * 26.0) * breathe
		draw_circle(q, 1.8, Color(1, 0.55, 0.18, pulse))
		draw_line(q, origin, Color(1, 0.35, 0.1, pulse * 0.45), 1.0)
	if kind == "rain":
		var home := Vector2(boss.get("home"))
		var base := float(boss.attack.get("rain_x", home.x - 160.0))
		for i in 5:
			var x := base + float(i) * 52.0
			draw_line(Vector2(x, home.y - 6), Vector2(x, home.y - 90), Color(1, 0.12, 0.08, pulse * 0.85), 1.8)
			draw_arc(Vector2(x, home.y - 2), 12.0, 0, TAU, 16, Color(1, 0.2, 0.08, pulse), 1.6)
	else:
		var reach := 220.0 if kind == "laser" or kind == "stream" or kind == "charge" else 160.0
		draw_line(origin, origin + aim * reach, Color(1, 0.08, 0.06, 0.34 + pulse * 0.3), 4.0)
		draw_line(origin, origin + aim * reach, Color(1, 0.86, 0.4, pulse), 1.3)
		var spot := origin + aim * reach
		var home2 := Vector2(boss.get("home"))
		draw_arc(Vector2(spot.x, home2.y - 2), 16.0, 0, TAU, 20, Color(1, 0.18, 0.08, pulse), 1.8)

func _paint_fx(vfx_i) -> void:
	if float(vfx_i.get("delay", 0.0)) > 0.0:
		return
	var k := clampf(float(vfx_i.life) / maxf(0.001, float(vfx_i.max)), 0.0, 1.0)
	var kind := str(vfx_i.get("kind", "fire"))
	var col: Color = vfx_i.color
	var sz := float(vfx_i.get("size", 12.0))
	var at: Vector2 = vfx_i.pos
	match kind:
		"flash":
			draw_circle(at, sz * (0.35 + (1.0 - k) * 1.4), Color(1, 1, 1, k))
			draw_circle(at, sz * (1.2 + (1.0 - k) * 1.8), Color(col.r, col.g, col.b, k * 0.4))
		"fire":
			var rad := sz * (0.42 + (1.0 - k) * 1.05)
			draw_circle(at, rad * 0.95, Color(0.45, 0.08, 0.02, k * 0.35))
			draw_circle(at + Vector2(-rad * 0.28, rad * 0.12), rad * 0.7, Color(1, 0.28, 0.04, k * 0.82))
			draw_circle(at + Vector2(rad * 0.3, -rad * 0.1), rad * 0.62, Color(1, 0.46, 0.08, k * 0.88))
			draw_circle(at + Vector2(0, -rad * 0.16), rad * 0.48, Color(1, 0.68, 0.18, k * 0.94))
			draw_circle(at, rad * 0.22, Color(1, 0.97, 0.86, k))
		"ring":
			var rad2 := sz * (0.4 + (1.0 - k) * 4.2)
			draw_arc(at, rad2, 0, TAU, 32, Color(1, 0.78, 0.35, k * 0.85), 2.4)
			draw_arc(at, rad2 * 0.82, 0, TAU, 24, Color(1, 0.4, 0.12, k * 0.45), 4.0)
		"smoke":
			draw_circle(at, sz * (0.8 + (1.0 - k) * 0.8), Color(col.r, col.g, col.b, k * 0.5))
		"spark", "shard":
			var vel := Vector2(vfx_i.get("vel", Vector2.RIGHT))
			var d := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
			draw_line(at - d * sz * 1.8, at, Color(col.r, col.g, col.b, k), 1.5)
			draw_circle(at, sz * 0.45, Color(1, 0.95, 0.8, k))
		"puff":
			draw_circle(at, sz * (1.1 + (1.0 - k)), Color(col.r, col.g, col.b, k * 0.35))
		"shell":
			draw_set_transform(at, float(vfx_i.get("spin", 0.0)), Vector2.ONE)
			draw_rect(Rect2(-3.4, -1.15, 6.8, 2.3), Color(col.r, col.g, col.b, k))
			draw_rect(Rect2(1.6, -1.15, 1.5, 2.3), Color(0.72, 0.48, 0.16, k))
			draw_line(Vector2(-2.2, -0.35), Vector2(1.2, -0.35), Color(1, 0.95, 0.7, k), 0.6)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"star":
			var aim: Vector2 = vfx_i.get("aim", Vector2.RIGHT)
			var rays := int(vfx_i.get("rays", 6))
			var seed := int(vfx_i.get("seed", 1))
			var base := aim.angle()
			for i in rays:
				var ang := base + sin(float(seed + i * 13)) * 0.85
				var reach := sz * (0.55 + float(i % 3) * 0.22) * (0.45 + (1.0 - k))
				var hot := i % 2 == 0
				draw_line(at, at + Vector2.from_angle(ang) * reach, Color(1, 0.95, 0.75, k) if hot else Color(col.r, col.g, col.b, k * 0.85), 2.2 if hot else 1.2)
			draw_line(at, at + aim * sz * 1.15 * (0.5 + (1.0 - k)), Color(1, 1, 1, k), 1.5)
		"shock":
			draw_arc(at, sz * (1.0 + (1.0 - k) * 3.2), 0, TAU, 28, Color(col.r, col.g, col.b, k * 0.8), 2.2)
		_:
			draw_circle(at, (1.0 - k) * 16.0 + 3.0, Color(col.r, col.g, col.b, k))
