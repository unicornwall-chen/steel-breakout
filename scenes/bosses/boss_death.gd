extends Node2D
## The end of a boss: rolling explosions, one huge blast that tears it apart, then the burning wreck.
## Emits finished when the stage may move on.

signal finished

const BOOM := preload("res://scenes/vfx/boom.gd")
const BUILD := 3.4
const REST := 4.2

var stage
var boss: Node2D
var rig: Node2D
var t := 0.0
var next := 0.0
var blown := false
var told := false
var floor_y := 0.0
var mid := Vector2.ZERO
var half := Vector2(130, 80)
var booms: Array = []
var bits: Array = []
var smokes: Array = []
var fires: Array = []
var rings: Array = []
var white := 0.0
var light: Node2D
var rig_home := Vector2.ZERO
var wreck: Node2D
var drop := 0.0
var smoke_t := 0.0

func begin(st, b: Node2D) -> void:
	stage = st
	boss = b
	rig = b.rig
	floor_y = b.home.y
	mid = b.global_position + Vector2(0, -80)
	z_index = 9
	z_as_relative = false
	rig_home = rig.position
	light = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = m
	add_child(light)
	light.draw.connect(_draw_light)
	AudioManager.fade_music(2.2)
	stage.shake = 1.0
	_boom(mid + Vector2(-30, 0), 120.0, true)

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _process(delta: float) -> void:
	t += delta
	if not blown:
		_build(delta)
		if t >= BUILD:
			_blast()
	else:
		_settle(delta)
	for e in booms:
		e.t += delta / float(e.dur)
	booms = booms.filter(func(e): return e.t < 1.0)
	for r in rings:
		r.t += delta / float(r.dur)
	rings = rings.filter(func(r): return r.t < 1.0)
	for s in smokes:
		s.t += delta / float(s.dur)
		s.pos += s.vel * delta
		s.vel *= 1.0 - delta * 0.7
	smokes = smokes.filter(func(s): return s.t < 1.0)
	white = maxf(0.0, white - delta * 1.5)
	queue_redraw()
	light.queue_redraw()

## Explosions walk over the hull, faster and bigger, while the machine shudders and sinks.
func _build(delta: float) -> void:
	var u := clampf(t / BUILD, 0.0, 1.0)
	next -= delta
	if next <= 0.0:
		next = lerpf(0.34, 0.085, u) * randf_range(0.75, 1.25)
		var at := mid + Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y))
		_boom(at, randf_range(50.0, 85.0) * lerpf(1.0, 1.5, u), randf() < 0.45)
		if randf() < 0.5:
			_smoke(at, Vector2(randf_range(-12, 12), randf_range(-50, -25)), randf_range(22, 34), 2.2)
		stage.shake = maxf(float(stage.shake), lerpf(0.35, 0.95, u))
	var shiver := lerpf(0.8, 4.5, u * u)
	rig.position = rig_home + Vector2(randf_range(-shiver, shiver), randf_range(-shiver, shiver) + u * 9.0)
	rig.rotation = sin(t * 9.0) * 0.006 * (1.0 + u * 2.0) + u * 0.035
	# A slow overheating pulse. Kept under three a second: fast strobing can trigger seizures.
	rig.set_flash(maxf(0.0, sin(t * 15.0)) * 0.55 * u)

func _blast() -> void:
	blown = true
	white = 1.0
	rig.set_flash(0.0)
	stage.shake = 2.6
	AudioManager.play_take("sfx_boom_final", 1.0, 1.0)
	Engine.time_scale = 0.35
	get_tree().create_timer(0.55, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	_boom(mid, 430.0, false, 1.7)
	for i in 11:
		var d := Vector2.from_angle(float(i) / 11.0 * TAU + randf() * 0.4)
		_boom(mid + d * randf_range(50, 130), randf_range(110, 210), false, randf_range(0.9, 1.5))
	for i in 3:
		rings.append({"pos": mid, "t": -0.12 * i, "dur": 0.85, "r": 330.0 - i * 60.0})
	for i in 16:
		_smoke(mid + Vector2(randf_range(-120, 120), randf_range(-50, 60)), Vector2(randf_range(-55, 55), randf_range(-75, -15)), randf_range(38, 66), randf_range(2.6, 4.4))
	# Tear the limbs off; what is left of the hull stays as a wreck.
	var hull: Sprite2D = rig.node.body
	for s in rig.get_children():
		if not s is Sprite2D or s == hull:
			continue
		var away: Vector2 = (s.global_position - mid).normalized()
		bits.append({"n": s, "vel": Vector2(away.x * randf_range(90, 250) + randf_range(-40, 40), randf_range(-330, -150)), "spin": randf_range(-5, 5), "down": false, "smoke": randf() * 0.2})
		# Cut loose from the hull, which keeps sinking.
		s.reparent(self)
		s.show_behind_parent = true
		if not s.has_meta("torn"):
			s.material = null
		s.self_modulate = Color(0.46, 0.4, 0.37)
	if not hull.has_meta("torn"):
		hull.material = null
	wreck = hull
	drop = clampf(floor_y + 12.0 - (hull.global_position.y + _lowest(hull)), 0.0, 170.0)
	hull.self_modulate = Color(0.55, 0.47, 0.44)
	for i in 26:
		# Glowing scrap.
		bits.append({"n": null, "pos": mid + Vector2(randf_range(-60, 60), randf_range(-40, 40)), "vel": Vector2(randf_range(-360, 360), randf_range(-430, -90)), "spin": randf_range(-12, 12), "rot": randf() * TAU, "size": randf_range(2.0, 6.5), "down": false, "heat": randf_range(0.7, 1.0), "smoke": 9.0})
	for i in 10:
		fires.append({"x": lerpf(-half.x, half.x, (i + randf()) / 10.0), "y": randf_range(-78, -10), "s": randf_range(48, 92), "p": randf()})

func _settle(delta: float) -> void:
	var after := t - BUILD
	var fall := clampf(after / 0.7, 0.0, 1.0)
	rig.position = rig_home + Vector2(0, 9.0 + drop * fall * fall)
	rig.rotation = lerpf(0.035, 0.085, fall)
	for b in bits:
		if b.down:
			continue
		b.vel.y += 620.0 * delta
		var at: Vector2 = (b.n.global_position if b.n else b.pos) + b.vel * delta
		# Rest on the lowest corner, not the joint, so nothing sinks into the deck.
		var low := _lowest(b.n) if b.n else 2.0
		if at.y + low > floor_y + 5.0 and b.vel.y > 0.0:
			at.y = floor_y + 5.0 - low
			if b.vel.y > 150.0 and b.n:
				AudioManager.play_take("sfx_clank", randf_range(0.5, 0.75), 0.8)
				stage.puff(at)
				stage.shake = maxf(float(stage.shake), 0.25)
			b.vel = Vector2(b.vel.x * 0.5, -b.vel.y * 0.32)
			b.spin *= 0.45
			if absf(b.vel.y) < 34.0:
				b.down = true
		if b.n:
			b.n.global_position = at
			b.n.rotation += b.spin * delta
			b.smoke -= delta
			if b.smoke <= 0.0 and after < 2.0:
				b.smoke = 0.07
				_smoke(at, Vector2(0, -14), 11.0, 0.9)
		else:
			b.pos = at
			b.rot += b.spin * delta
			b.heat = maxf(0.0, b.heat - delta * 0.28)
	# Cook-offs trail away as the wreck burns.
	next -= delta
	if next <= 0.0 and after < 2.7:
		next = randf_range(0.22, 0.5) + after * 0.22
		_boom(Vector2(mid.x + randf_range(-half.x, half.x), floor_y - randf_range(10, 90)), randf_range(48, 95), after > 0.8)
		stage.shake = maxf(float(stage.shake), 0.32)
	smoke_t -= delta
	if smoke_t <= 0.0:
		smoke_t = 0.11
		_smoke(Vector2(mid.x + randf_range(-70, 70), floor_y - randf_range(25, 75)), Vector2(randf_range(-8, 14), randf_range(-70, -42)), randf_range(24, 40), 3.0)
	if after >= REST and not told:
		told = true
		finished.emit()

## How far the sprite reaches below its joint in world pixels.
func _lowest(s: Sprite2D) -> float:
	var box := Rect2(s.offset, s.region_rect.size)
	var xf := s.global_transform
	var low := 0.0
	for c in [box.position, box.end, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)]:
		low = maxf(low, (xf * (c as Vector2)).y - xf.origin.y)
	return low * 0.9

func _boom(at: Vector2, size: float, loud: bool, dur: float = 0.8) -> void:
	booms.append({"pos": at, "size": size, "t": 0.0, "dur": dur * randf_range(0.85, 1.15), "rot": randf() * TAU})
	if loud:
		AudioManager.play_take("sfx_boom_big" if size > 90.0 else "sfx_boom_small", randf_range(0.82, 1.1), 0.75)

func _smoke(at: Vector2, vel: Vector2, r: float, dur: float) -> void:
	if smokes.size() < 90:
		smokes.append({"pos": at, "vel": vel, "r": r, "t": 0.0, "dur": dur, "rot": randf() * TAU})

func _draw() -> void:
	for b in bits:
		if b.n == null:
			draw_set_transform(b.pos, b.rot, Vector2.ONE)
			var s := float(b.size)
			draw_colored_polygon(PackedVector2Array([Vector2(-s, -s * 0.5), Vector2(s * 0.7, -s * 0.7), Vector2(s, s * 0.4), Vector2(-s * 0.6, s * 0.6)]), Color(0.1, 0.085, 0.08).lerp(Color(1, 0.5, 0.15), b.heat))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if blown:
		for f in fires:
			var u := fposmod(t * 0.95 + float(f.p), 1.0)
			BOOM.ball(self, Vector2(mid.x + f.x, floor_y + f.y - u * 24.0), f.s * (0.7 + u * 0.5), 0.2 + u * 0.55, float(f.p) * TAU, 0.95 * sin(u * PI))
	for s in smokes:
		var a := sin(minf(1.0, float(s.t) * 1.15) * PI) * 0.62
		BOOM.puff(self, s.pos, s.r * (0.8 + s.t * 1.3), s.rot + s.t * 0.7, Color(0.16, 0.145, 0.135, a))
	for e in booms:
		if e.t >= 0.0:
			BOOM.ball(self, e.pos, e.size * 1.5, e.t, e.rot)

func _draw_light() -> void:
	for e in booms:
		if e.t >= 0.0 and e.t < 0.5:
			BOOM.glow(light, e.pos, e.size * 1.25, Color(1, 0.5, 0.16, 0.6 * (1.0 - e.t * 2.0)))
	for r in rings:
		if r.t > 0.0:
			var rr: float = float(r.r) * (1.0 - pow(1.0 - r.t, 2.6))
			light.draw_arc(r.pos, rr, 0, TAU, 72, Color(1, 0.8, 0.5, 0.75 * (1.0 - r.t)), 7.0 * (1.0 - r.t) + 1.0, true)
	if blown:
		for f in fires:
			BOOM.glow(light, Vector2(mid.x + f.x, floor_y + f.y), 46.0 + sin(t * 13.0 + f.p * 9.0) * 8.0, Color(1, 0.42, 0.1, 0.3))
	if white > 0.0:
		light.draw_rect(Rect2(mid - Vector2(900, 700), Vector2(1800, 1400)), Color(1, 0.96, 0.88, white * white))
