extends Node2D

var stage_id := 1
var parts: Array = []
var core_open := false
var phase := 1
var dead := false
var wind := 0.0
var gap := 0.0
var attack := {}
var lunge := 0.0
var home := Vector2.ZERO
var bob := 0.0
var flash := 0.0
var intro := 0.0
var display_name := ""
var class_name_zh := ""
var core_name := ""
var rig: Node2D
var last_x := 0.0
var vel_x := 0.0
var engaged := false
var dying := false
var look := Vector2.LEFT
var step_at := 0
var skin_fit := 1.0
var skin_center := Vector2.ZERO
var just_broke := false
var net_at := Vector2.INF
var break_at := Vector2.ZERO
var smokers := {}
var spark_tex: Texture2D
var smoke_tex: Texture2D
func setup(id: int, where: Vector2, mul: float) -> void:
	stage_id = id
	var info: Dictionary = StageCatalog.stage(id)
	display_name = str(info.boss)
	class_name_zh = str(info.boss_class)
	core_name = str(info.core)
	home = where
	global_position = where
	parts = _parts(id, mul, info.parts)
	z_index = 3
	intro = 1.1
	_dress_aaa()

func _parts(id: int, mul: float, names: Array) -> Array:
	var spec: Array = []
	match id:
		1:
			spec = [
				["gun", Rect2(-118, -132, 52, 40), "burst", 30],
				["pod", Rect2(62, -148, 58, 44), "missile", 30],
				["gun2", Rect2(-28, -46, 64, 30), "stream", 24],
				["core", Rect2(-22, -96, 44, 44), "nova", 100],
			]
		2:
			spec = [
				["clawL", Rect2(-150, -70, 48, 36), "slam", 28],
				["clawR", Rect2(96, -70, 48, 36), "slam", 28],
				["cannon", Rect2(-20, -150, 50, 36), "rain", 32],
				["core", Rect2(70, -36, 40, 40), "flame", 96],
			]
		3:
			spec = [
				["ram", Rect2(-160, -78, 46, 40), "charge", 34],
				["side", Rect2(-40, -40, 90, 28), "burst", 26],
				["aa", Rect2(-10, -132, 40, 32), "rain", 26],
				["core", Rect2(-24, -92, 48, 42), "stream", 110],
			]
		4:
			spec = [
				["ringL", Rect2(-130, -150, 42, 42), "laser", 26],
				["ringR", Rect2(78, -150, 42, 42), "laser", 26],
				["loader", Rect2(-24, -40, 56, 32), "rain", 28],
				["shield", Rect2(-36, -118, 72, 28), "burst", 36],
				["core", Rect2(-26, -78, 52, 40), "nova", 120],
			]
		5:
			spec = [
				["arm1", Rect2(-120, -40, 36, 28), "burst", 18],
				["arm2", Rect2(-120, -100, 36, 28), "burst", 18],
				["arm3", Rect2(80, -40, 36, 28), "burst", 18],
				["arm4", Rect2(80, -100, 36, 28), "flame", 18],
				["nozzle", Rect2(10, -150, 70, 28), "flame", 22],
				["core", Rect2(-24, -78, 48, 40), "nova", 100],
			]
		6:
			spec = [
				["drill", Rect2(-150, -70, 50, 36), "charge", 32],
				["torpL", Rect2(-40, -36, 40, 26), "missile", 24],
				["torpR", Rect2(36, -36, 40, 26), "missile", 24],
				["fin", Rect2(-16, -130, 70, 24), "stream", 22],
				["core", Rect2(-20, -86, 40, 36), "laser", 100],
			]
		7:
			spec = [
				["armL", Rect2(-140, -110, 40, 70), "pull", 30],
				["armR", Rect2(96, -110, 40, 70), "pull", 30],
				["coil", Rect2(-30, -90, 60, 36), "laser", 28],
				["core", Rect2(-18, -150, 36, 36), "nova", 110],
			]
		8:
			spec = [
				["jaw", Rect2(-40, -36, 80, 32), "burst", 30],
				["treadL", Rect2(-90, -20, 36, 24), "stream", 22],
				["treadR", Rect2(54, -20, 36, 24), "stream", 22],
				["laser", Rect2(-16, -120, 32, 28), "laser", 26],
				["core", Rect2(-22, -78, 44, 36), "emerge", 120],
			]
		9:
			spec = [
				["shL", Rect2(-90, -150, 40, 36), "burst", 28],
				["shR", Rect2(52, -150, 40, 36), "burst", 28],
				["blade", Rect2(-120, -80, 240, 22), "laser", 34],
				["chest", Rect2(-36, -110, 72, 40), "burst", 30],
				["core", Rect2(-20, -70, 40, 36), "nova", 130],
			]
		_:
			spec = [
				["shell", Rect2(-90, -160, 180, 70), "rain", 46],
				["armL", Rect2(-150, -90, 48, 64), "flame", 34],
				["armR", Rect2(102, -90, 48, 64), "flame", 34],
				["wing", Rect2(-130, -130, 260, 28), "nova", 36],
				["core", Rect2(-28, -78, 56, 56), "laser", 160],
			]
	var out: Array = []
	var ni := 0
	for row in spec:
		var core := str(row[0]) == "core"
		var label := core_name if core else (str(names[ni]) if ni < names.size() else str(row[0]))
		if not core:
			ni += 1
		var hp := float(row[3]) * mul
		out.append({
			"id": str(row[0]),
			"name": label,
			"rect": row[1],
			"kind": str(row[2]),
			"hp": hp,
			"max": hp,
			"dead": false,
			"core": core,
		})
	return out

func _process(delta: float) -> void:
	queue_redraw()
	if rig == null or dying:
		return
	var broken := {}
	for p in parts:
		if p.dead:
			broken[str(p.id)] = true
	var winding := str(attack.get("part", "")) if wind > 0.0 else ""
	rig.pose(delta, (global_position.x - last_x) / skin_fit, look, winding, 1.0 if wind > 0.0 else 0.0, phase == 2, broken)
	last_x = global_position.x
	rig.set_flash(clampf(flash * 4.2, 0.0, 0.78))
	for p in parts:
		if p.has("spot"):
			# Hit boxes ride on the piece that carries the weapon.
			var size: Vector2 = (p.rect as Rect2).size
			p.rect = Rect2(rig.position + rig.follow(str(p.id), p.spot) * skin_fit - size * 0.5, size)
	for p in parts:
		var sm: CPUParticles2D = _smoker(p)
		var hurt := bool(p.dead) or float(p.hp) < float(p.max) * 0.55
		sm.emitting = hurt
		sm.position = (p.rect as Rect2).get_center()
		if p.dead:
			sm.texture = smoke_tex
			sm.position = rig.position + rig.stump(str(p.id)) * skin_fit
			sm.color = Color(0.5, 0.46, 0.43, 0.42)
			sm.scale_amount_min = 0.1
			sm.scale_amount_max = 0.22
		else:
			sm.texture = spark_tex
			sm.color = Color(1, 0.62, 0.2, 0.95)
			sm.scale_amount_min = 0.08
			sm.scale_amount_max = 0.18

## Hand the machine over to boss_death.gd.
func die_out() -> void:
	dying = true
	wind = 0.0
	for id in smokers:
		smokers[id].emitting = false

func living_weapons() -> Array:
	var out: Array = []
	for p in parts:
		if p.dead or p.core:
			continue
		out.append(p)
	return out

func host_tick(stage, delta: float, players: Array) -> void:
	if dead:
		return
	bob += delta
	flash = maxf(0.0, flash - delta)
	if intro > 0.0:
		intro -= delta
		return
	_travel(stage, delta, players)
	if wind > 0.0:
		if GameManager.demo_telegraph:
			wind = maxf(wind, 0.46)
		else:
			wind -= delta
			if wind <= 0.0:
				_release(stage, players)
		return
	if not engaged:
		return
	gap -= delta
	if gap <= 0.0:
		_begin(stage, players)

## Walking speed in px/s. The rail cannon is bolted down and only swings its barrel.
const PACE := {1: 62.0, 2: 84.0, 3: 110.0, 4: 0.0, 5: 72.0, 6: 90.0, 7: 64.0, 8: 76.0, 9: 70.0, 10: 80.0}
## Height above the floor and drift for the ones that hang, swim or hover.
const FLOAT := {5: [26.0, 20.0, 0.9], 6: [26.0, 22.0, 1.1], 10: [20.0, 18.0, 1.2]}
const ENGAGE := 500.0
const STANDOFF := 235.0

func _travel(stage, delta: float, players: Array) -> void:
	var tgt = _nearest(players)
	var lo := home.x - (110.0 if stage_id == 5 else 300.0)
	var hi := home.x + (90.0 if stage_id == 5 else 30.0)
	var want := 0.0
	if tgt != null:
		look = (tgt.global_position + Vector2(0, -20)) - (global_position + Vector2(0, -90))
		if absf(tgt.global_position.x - global_position.x) < ENGAGE or stage_id == 5:
			engaged = true
		if engaged:
			# Press in close, then back off again: never parked in one spot.
			var goal := clampf(tgt.global_position.x + STANDOFF + sin(bob * 0.75) * 175.0, lo, hi)
			goal = minf(goal, hi - 45.0 - sin(bob * 1.1) * 45.0)
			var gone := goal - global_position.x
			if absf(gone) > 6.0:
				want = signf(gone) * float(PACE.get(stage_id, 40.0)) * (1.35 if phase == 2 else 1.0) * clampf(absf(gone) / 40.0, 0.3, 1.0)
	if wind > 0.0:
		want = 0.0
	if lunge > 0.0:
		lunge -= delta
		vel_x = -360.0
	else:
		vel_x = move_toward(vel_x, want, (900.0 if absf(vel_x) > 120.0 else 170.0) * delta)
	global_position.x = clampf(global_position.x + vel_x * delta, lo, hi)
	var lift := 0.0
	if FLOAT.has(stage_id):
		var f: Array = FLOAT[stage_id]
		lift = float(f[0]) - sin(bob * float(f[2])) * float(f[1])
	global_position.y = home.y - lift
	# Heavy walkers thump when a foot comes down.
	if rig != null and (stage_id == 1 or stage_id == 7 or stage_id == 9) and absf(vel_x) > 12.0:
		var now := int(rig.walk * 2.0)
		if now != step_at:
			step_at = now
			stage.shake = maxf(float(stage.shake), 0.3)
			stage.puff(global_position + Vector2(-78, -2))
			stage.puff(global_position + Vector2(86, -2))

func _begin(stage, players: Array) -> void:
	var weapons := living_weapons()
	var use = null
	if weapons.is_empty():
		for p in parts:
			if p.core and not p.dead:
				use = p
	else:
		use = weapons[randi() % weapons.size()]
	if use == null:
		gap = 0.8
		return
	var scale := float(GameManager.diff().telegraph)
	wind = (0.62 if phase == 1 else 0.38) * scale
	gap = (1.45 if phase == 1 else 0.82) * scale
	if bool(GameManager.diff().extra) and phase == 2:
		gap *= 0.82
	var origin: Vector2 = _origin(use)
	var aim := Vector2.LEFT
	var tgt = _nearest(players)
	if tgt != null:
		aim = (tgt.global_position + Vector2(0, -18) - origin).normalized()
	attack = {"kind": use.kind, "origin": origin, "aim": aim, "part": use.id, "rain_x": global_position.x - 270.0}
	if GameManager.demo_telegraph:
		attack.kind = "laser"
	AudioManager.play_sfx("sfx_boss_alarm", 0.9 if phase == 1 else 1.15)

func _release(stage, players: Array) -> void:
	if attack.is_empty():
		return
	var kind := str(attack.kind)
	var origin: Vector2 = attack.origin
	var aim: Vector2 = attack.aim
	AudioManager.play_sfx("sfx_boss", 0.9)
	if rig:
		rig.fired(str(attack.part))
	stage.muzzle_fx(origin, aim, Color(1, 0.62, 0.28))
	match kind:
		"burst":
			for i in (6 if phase == 2 else 4):
				var a := aim.angle() + (-0.45 + i * (0.9 / 5.0))
				stage.spawn_shot(origin, Vector2.from_angle(a) * (210.0 if phase == 1 else 260.0), 1.0, false, false, false, 0.0, Color(1, 0.42, 0.28))
		"missile":
			for i in (3 if phase == 2 else 2):
				var a2 := aim.angle() + (-0.35 + i * 0.35)
				stage.spawn_shot(origin, Vector2.from_angle(a2) * 170.0, 1.1, false, false, true, 28.0, Color(1, 0.62, 0.3))
		"stream":
			for i in 5:
				stage.spawn_shot(origin, aim.rotated(-0.08 + i * 0.04) * 320.0, 0.8, false, false, false, 0.0, Color(1, 0.85, 0.45))
		"slam":
			var spot := origin + Vector2(-40, 40)
			stage.warn_zone(spot, 54.0, 0.35)
			stage.spawn_shot(spot + Vector2(0, -80), Vector2(0, 280), 1.3, false, false, false, 34.0, Color(1, 0.4, 0.2))
		"laser":
			for i in 8:
				stage.spawn_shot(origin, aim * (360.0 + i * 8.0), 1.2, false, true, false, 0.0, Color(0.45, 0.85, 1))
		"rain":
			var base := float(attack.rain_x)
			for i in (7 if phase == 2 else 5):
				var x := base + i * 52.0
				stage.spawn_shot(Vector2(x, home.y - 220), Vector2(0, 240), 1.1, false, false, false, 26.0, Color(1, 0.55, 0.2))
		"charge":
			lunge = 0.45
			stage.spawn_shot(origin, Vector2(-360, -20), 1.4, false, false, false, 20.0, Color(1, 0.7, 0.4))
		"pull":
			for p in players:
				if p.out:
					continue
				var dir: Vector2 = global_position - p.global_position
				if dir.length() < 280.0 and dir.length() > 4.0:
					p.velocity += dir.normalized() * 90.0
			stage.spawn_shot(origin, aim * 220.0, 1.0, false, false, false, 0.0, Color(0.5, 0.8, 1))
		"flame":
			for i in 5:
				stage.spawn_shot(origin, aim.rotated(-0.5 + i * 0.25) * 200.0, 1.0, false, false, false, 18.0, Color(1, 0.35, 0.1))
		"nova":
			var n := 12 if phase == 2 else 8
			for i in n:
				var a3 := TAU * float(i) / float(n)
				stage.spawn_shot(global_position + Vector2(0, -70), Vector2.from_angle(a3) * (160.0 if phase == 1 else 210.0), 1.0, false, false, false, 0.0, Color(1, 0.3, 0.2))
		"emerge":
			for i in 6:
				var a4 := -0.4 + i * 0.16
				stage.spawn_shot(origin, Vector2.from_angle(a4) * 240.0, 1.1, false, false, false, 0.0, Color(0.8, 0.75, 0.6))
		_:
			stage.spawn_shot(origin, aim * 240.0, 1.0, false, false, false, 0.0, Color(1, 0.4, 0.3))
	if phase == 2 and bool(GameManager.diff().extra) and kind != "nova":
		stage.spawn_shot(global_position + Vector2(0, -80), aim * 200.0, 1.0, false, false, true, 22.0, Color(0.4, 0.75, 1))
	attack = {}

func hurt_point(local_pos: Vector2, dmg: float, splash: float) -> bool:
	just_broke = false
	if dead or intro > 0.0:
		return false
	var hit := false
	for p in parts:
		if p.dead:
			continue
		if p.core and not core_open:
			continue
		var rect: Rect2 = p.rect
		var reach := rect.grow(splash)
		if reach.has_point(local_pos):
			p.hp = float(p.hp) - dmg
			flash = 0.045
			hit = true
			if float(p.hp) <= 0.0:
				p.dead = true
				p.hp = 0.0
				just_broke = true
				break_at = global_position + rect.get_center()
				AudioManager.play_sfx("sfx_explosion_big", 0.9)
			if splash <= 0.0:
				break
	_refresh()
	return hit

func _refresh() -> void:
	var weapons_left := false
	var core = null
	for p in parts:
		if p.core:
			core = p
		elif not p.dead:
			weapons_left = true
	if not weapons_left:
		core_open = true
	if core != null and core_open and phase == 1 and float(core.hp) <= float(core.max) * 0.5:
		phase = 2
		AudioManager.play_sfx("sfx_warn")
	if core != null and core.dead:
		dead = true

func _origin(p) -> Vector2:
	var rect: Rect2 = p.rect
	return global_position + rect.position + rect.size * 0.5

func _nearest(players: Array):
	var best = null
	var best_d := 1.0e12
	for p in players:
		if p == null or p.out or p.state_name == "dead":
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best

## Everything a guest's phone needs to show the same fight.
func pack_net() -> Array:
	return [global_position, phase, core_open, pack_hp(), intro, wind, attack if wind > 0.0 else {}]

func take_net(a: Array) -> void:
	net_at = a[0]
	phase = int(a[1])
	core_open = bool(a[2])
	intro = float(a[4])
	if wind > 0.0 and float(a[5]) <= 0.0 and rig and not attack.is_empty():
		rig.fired(str(attack.part))
		AudioManager.play_sfx("sfx_boss", 0.9)
	elif wind <= 0.0 and float(a[5]) > 0.0:
		AudioManager.play_sfx("sfx_boss_alarm", 0.9 if phase == 1 else 1.15)
	wind = float(a[5])
	attack = a[6]
	apply_hp(a[3])

func guest_tick(delta: float, players: Array) -> void:
	bob += delta
	flash = maxf(0.0, flash - delta)
	wind = maxf(0.01, wind - delta) if wind > 0.0 else 0.0
	if net_at != Vector2.INF:
		global_position = global_position.lerp(net_at, clampf(delta * 10.0, 0.0, 1.0))
	var tgt = _nearest(players)
	if tgt != null:
		look = (tgt.global_position + Vector2(0, -20)) - (global_position + Vector2(0, -90))

func pack_hp() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts:
		out.append(float(p.hp))
	return out

func apply_hp(values: PackedFloat32Array) -> void:
	for i in mini(values.size(), parts.size()):
		var was := bool(parts[i].dead)
		if values[i] < float(parts[i].hp) - 0.01:
			flash = 0.045
		parts[i].hp = values[i]
		parts[i].dead = values[i] <= 0.0
		if parts[i].dead and not was:
			just_broke = true
			break_at = global_position + (parts[i].rect as Rect2).get_center()
			AudioManager.play_sfx("sfx_explosion_big", 0.9)
	_refresh()

func scar() -> void:
	var weapons: Array = []
	for p in parts:
		if not p.core:
			weapons.append(p)
	var killed := false
	for p in weapons:
		if str(p.id) == "gun2":
			p.hp = 0.0
			p.dead = true
			killed = true
	if not killed and weapons.size() >= 2:
		weapons[1].hp = 0.0
		weapons[1].dead = true
	if not weapons.is_empty():
		weapons[0].hp = float(weapons[0].max) * 0.34
	_refresh()
	flash = 0.18

func part_center(id: String) -> Vector2:
	for p in parts:
		if str(p.id) == id:
			return (p.rect as Rect2).get_center()
	return Vector2(0, -80)

func _dress_aaa() -> void:
	var spec: Dictionary = _skin_spec()
	if spec.is_empty():
		return
	var tex: Vector2 = preload("res://scenes/bosses/boss_rig_data.gd").SIZE[stage_id]
	var foot_y := float(spec.foot)
	var content_h := maxf(32.0, foot_y - float(spec.top))
	skin_fit = minf(200.0 / content_h, 360.0 / tex.x)
	skin_center = tex * 0.5
	rig = preload("res://scenes/bosses/boss_rig.gd").new()
	rig.setup(stage_id)
	rig.scale = Vector2(skin_fit, skin_fit)
	rig.position = Vector2(-skin_center.x, -foot_y) * skin_fit
	rig.show_behind_parent = true
	add_child(rig)
	last_x = global_position.x
	spark_tex = load("res://assets/aaa/spark.png")
	smoke_tex = load("res://assets/aaa/smoke.png")
	var boxes: Dictionary = spec.boxes
	for p in parts:
		if boxes.has(str(p.id)):
			var box: Array = boxes[str(p.id)]
			p.rect = _aaa_rect(box[0], box[1], box[2], box[3])
			rig.spots[str(p.id)] = Vector4((float(box[0]) + float(box[2])) * 0.5, (float(box[1]) + float(box[3])) * 0.5, clampf((float(box[2]) - float(box[0])) * 0.3, 26.0, 72.0), clampf((float(box[3]) - float(box[1])) * 0.3, 22.0, 52.0))
			p.spot = Vector2(float(box[0]) + float(box[2]), float(box[1]) + float(box[3])) * 0.5

func _aaa_rect(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	var a := Vector2(x0, y0) * skin_fit + rig.position
	var b := Vector2(x1, y1) * skin_fit + rig.position
	return Rect2(a, b - a)

func _skin_spec() -> Dictionary:
	match stage_id:
		1:
			return {
				"foot": 618.0, "top": 6.0,
				"boxes": {
					"gun": [188, 8, 520, 168],
					"pod": [648, 4, 888, 158],
					"gun2": [42, 340, 210, 418],
					"core": [158, 228, 262, 328],
				},
			}
		2:
			return {
				"foot": 655.0, "top": 8.0,
				"boxes": {
					"clawL": [8, 300, 250, 620],
					"clawR": [240, 420, 480, 655],
					"cannon": [400, 145, 700, 300],
					"core": [680, 8, 900, 190],
				},
			}
		3:
			return {
				"foot": 448.0, "top": 4.0,
				"boxes": {
					"ram": [0, 280, 240, 370],
					"side": [290, 200, 450, 290],
					"aa": [490, 10, 730, 155],
					"core": [470, 155, 690, 290],
				},
			}
		4:
			return {
				"foot": 555.0, "top": 8.0,
				"boxes": {
					"ringL": [0, 20, 180, 190],
					"ringR": [240, 70, 450, 230],
					"loader": [640, 30, 1000, 280],
					"shield": [180, 50, 500, 230],
					"core": [430, 390, 680, 540],
				},
			}
		5:
			return {
				"foot": 640.0, "top": 4.0,
				"boxes": {
					"arm1": [0, 70, 300, 260],
					"arm2": [740, 30, 1055, 250],
					"arm3": [0, 340, 320, 630],
					"arm4": [700, 300, 1055, 640],
					"nozzle": [520, 0, 980, 160],
					"core": [380, 250, 590, 450],
				},
			}
		6:
			return {
				"foot": 310.0, "top": 8.0,
				"boxes": {
					"drill": [0, 80, 230, 240],
					"torpL": [270, 90, 450, 210],
					"torpR": [690, 90, 880, 220],
					"fin": [420, 0, 780, 80],
					"core": [540, 110, 770, 240],
				},
			}
		7:
			return {
				"foot": 760.0, "top": 10.0,
				"boxes": {
					"armL": [0, 250, 360, 530],
					"armR": [700, 280, 1050, 640],
					"coil": [400, 140, 700, 400],
					"core": [620, 30, 900, 200],
				},
			}
		8:
			return {
				"foot": 415.0, "top": 6.0,
				"boxes": {
					"jaw": [0, 70, 240, 290],
					"treadL": [160, 270, 460, 420],
					"treadR": [600, 270, 1040, 420],
					"laser": [370, 0, 640, 130],
					"core": [390, 210, 640, 340],
				},
			}
		9:
			return {
				"foot": 800.0, "top": 10.0,
				"boxes": {
					"shL": [500, 20, 690, 130],
					"shR": [793, 0, 987, 110],
					"blade": [0, 470, 420, 780],
					"chest": [540, 190, 760, 340],
					"core": [555, 205, 680, 330],
				},
			}
		10:
			return {
				"foot": 530.0, "top": 8.0,
				"boxes": {
					"shell": [280, 50, 920, 510],
					"armL": [0, 160, 300, 340],
					"armR": [0, 330, 320, 540],
					"wing": [140, 0, 1000, 150],
					"core": [420, 150, 700, 430],
				},
			}
	return {}

func _smoker(p) -> CPUParticles2D:
	var id := str(p.id)
	if smokers.has(id):
		return smokers[id]
	var c := CPUParticles2D.new()
	c.amount = 8
	c.lifetime = 1.15
	c.explosiveness = 0.05
	c.direction = Vector2(0, -1)
	c.spread = 36
	c.gravity = Vector2(0, -10)
	c.initial_velocity_min = 8
	c.initial_velocity_max = 22
	c.scale_amount_min = 0.12
	c.scale_amount_max = 0.32
	c.texture = load("res://assets/aaa/spark.png")
	c.emitting = false
	c.z_index = 1
	add_child(c)
	smokers[id] = c
	return c

func _draw() -> void:
	if dying:
		return
	if rig:
		_draw_spider()
		return
	var body := Color(0.22, 0.24, 0.27)
	var trim := Color(0.72, 0.58, 0.32)
	var hot := Color(1.0, 0.28, 0.12)
	if stage_id == 10:
		body = Color(0.16, 0.17, 0.2)
		hot = Color(1.0, 0.32, 0.08)
	draw_rect(Rect2(-16, -18, 32, 18), Color(0.05, 0.05, 0.06, 0.45))
	_silhouette(body, trim, hot)
	for p in parts:
		var rect: Rect2 = p.rect
		if p.dead:
			draw_rect(rect, Color(0.08, 0.07, 0.07, 0.45))
		elif p.core and core_open:
			var pulse := 0.65 + sin(bob * 6.0) * 0.35
			draw_circle(rect.get_center(), rect.size.x * 0.28, hot.lerp(Color(1, 0.85, 0.4), pulse))
		elif p.core:
			draw_rect(rect, Color(0.12, 0.1, 0.1, 0.35))
		draw_rect(rect, trim if not p.dead else Color(0.25, 0.2, 0.18), false, 2.0)
		if not p.dead:
			var w := rect.size.x * clampf(float(p.hp) / maxf(1.0, float(p.max)), 0.0, 1.0)
			draw_rect(Rect2(rect.position + Vector2(2, rect.size.y - 6), Vector2(maxf(0.0, w - 4), 3)), Color(0.95, 0.55, 0.25))
	if phase == 2:
		draw_circle(Vector2(-30, -60), 8, Color(0.2, 0.2, 0.2, 0.35))
		draw_circle(Vector2(20, -90), 12, Color(0.15, 0.15, 0.15, 0.3))
	if wind > 0.0:
		draw_circle(Vector2(0, -74), 10 + wind * 8.0, Color(1, 0.35, 0.15, 0.35))

func _draw_spider() -> void:
	for p in parts:
		var rect: Rect2 = p.rect
		var c := rect.get_center()
		if p.dead:
			# The damage itself is on the part (wreck.gdshader); here only the live wiring spits.
			var at: Vector2 = rig.position + rig.stump(str(p.id)) * skin_fit
			var beat := fposmod(bob * 1.7 + float(str(p.id).length()) * 0.37, 1.0)
			if beat < 0.35:
				var lit := 1.0 - beat / 0.35
				for i in 3:
					var d := Vector2.from_angle(sin(floorf(bob * 1.7) * 7.0 + i * 2.1) * PI) * (6.0 + beat * 46.0)
					draw_line(at + d * 0.55, at + d, Color(1, 0.8, 0.42, lit), 1.2)
				draw_circle(at, 2.2, Color(1, 0.93, 0.7, lit))
		elif not p.core and float(p.hp) < float(p.max) * 0.55:
			var f2 := 0.35 + sin(bob * 13.0) * 0.45
			draw_circle(c, 2.4, Color(1, 0.55, 0.12, f2))
			draw_line(c, c + Vector2(sin(bob * 15.0) * 8.0, -9.0), Color(1, 0.7, 0.2, f2), 1.3)
		elif p.core and core_open:
			var pulse := 0.5 + sin(bob * 7.0) * 0.4
			draw_circle(c, 14.0 + pulse * 10.0, Color(1, 0.42, 0.1, 0.38))
			draw_circle(c, 6.5, Color(1, 0.9, 0.55, 0.95))
		elif p.core:
			draw_circle(c, 7.0, Color(0.55, 0.16, 0.05, 0.28))
		if wind > 0.0 and str(attack.get("part", "")) == str(p.id):
			var gather := clampf(wind, 0.15, 0.7)
			draw_arc(c, 6.0 + gather * 18.0, 0, TAU, 24, Color(1, 0.28, 0.1, 0.75), 2.0)
			draw_arc(c, 3.0 + gather * 8.0, 0, TAU, 16, Color(1, 0.8, 0.35, 0.9), 1.2)
			draw_circle(c, 2.6, Color(1, 0.96, 0.82, 0.95))

func _silhouette(body: Color, trim: Color, hot: Color) -> void:
	match stage_id:
		1:
			draw_rect(Rect2(-78, -128, 156, 78), body)
			draw_rect(Rect2(-90, -118, 36, 28), trim)
			draw_rect(Rect2(54, -136, 48, 32), Color(0.32, 0.18, 0.14))
			for i in 3:
				var x := -48.0 + i * 48.0
				draw_line(Vector2(x, -48), Vector2(x - 26, -4), trim, 7.0)
				draw_line(Vector2(x, -48), Vector2(x + 22, -2), trim, 7.0)
				draw_circle(Vector2(x - 26, -2), 7, Color(0.1, 0.1, 0.12))
				draw_circle(Vector2(x + 22, -2), 7, Color(0.1, 0.1, 0.12))
			draw_circle(Vector2(0, -86), 18, Color(0.45, 0.12, 0.08))
			draw_circle(Vector2(0, -86), 8, hot)
		2:
			draw_rect(Rect2(-80, -50, 150, 40), body)
			draw_line(Vector2(60, -40), Vector2(110, -10), trim, 8.0)
			draw_rect(Rect2(-140, -80, 40, 20), trim)
			draw_rect(Rect2(100, -80, 40, 20), trim)
		3:
			draw_rect(Rect2(-150, -100, 280, 70), body)
			draw_rect(Rect2(-170, -80, 30, 30), trim)
			draw_rect(Rect2(90, -120, 20, 20), hot.darkened(0.3))
		4:
			draw_rect(Rect2(-40, -170, 80, 150), body)
			draw_rect(Rect2(-150, -20, 300, 18), trim)
			draw_circle(Vector2(-110, -130), 18, body)
			draw_circle(Vector2(100, -130), 18, body)
		5:
			draw_rect(Rect2(-36, -150, 72, 140), body)
			draw_line(Vector2(-30, -40), Vector2(-120, -20), trim, 5.0)
			draw_line(Vector2(30, -40), Vector2(120, -20), trim, 5.0)
			draw_line(Vector2(-30, -100), Vector2(-120, -90), trim, 5.0)
			draw_line(Vector2(30, -100), Vector2(120, -90), trim, 5.0)
		6:
			draw_rect(Rect2(-130, -90, 240, 60), body)
			draw_circle(Vector2(-140, -60), 22, trim)
		7:
			draw_rect(Rect2(-50, -160, 100, 140), body)
			draw_line(Vector2(-40, -80), Vector2(-130, -40), Color(0.4, 0.75, 1), 6.0)
			draw_line(Vector2(40, -80), Vector2(130, -40), Color(0.4, 0.75, 1), 6.0)
		8:
			draw_rect(Rect2(-100, -70, 200, 50), body)
			draw_circle(Vector2(-70, -40), 16, trim)
			draw_circle(Vector2(70, -40), 16, trim)
		9:
			draw_rect(Rect2(-46, -160, 92, 140), body)
			draw_rect(Rect2(-80, -150, 30, 24), trim)
			draw_rect(Rect2(50, -150, 30, 24), trim)
			draw_line(Vector2(-40, -70), Vector2(-120, -40), Color(0.4, 0.8, 1), 4.0)
			draw_line(Vector2(40, -70), Vector2(120, -40), Color(0.4, 0.8, 1), 4.0)
		_:
			draw_circle(Vector2(0, -90), 78, body)
			draw_arc(Vector2(0, -90), 84, 0, TAU, 24, trim, 3.0)
			if core_open:
				draw_circle(Vector2(0, -90), 26, Color(0.25, 0.7, 1.0))
				draw_circle(Vector2(0, -90), 10, Color(1, 0.85, 0.6))
			else:
				draw_circle(Vector2(0, -90), 18, hot)
