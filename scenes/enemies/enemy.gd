extends Node2D

const ROW := {"trooper": 0, "sniper": 1, "turret": 2, "drone": 3, "elite": 4}
## Trigger ranges in px. The view is 640 wide, so only the sniper (laser sight) fires from off-screen.
const RANGE := {"trooper": 360.0, "sniper": 460.0, "turret": 380.0, "drone": 360.0, "elite": 380.0}
const BASE_HP := {"trooper": 4.0, "sniper": 3.0, "turret": 10.0, "drone": 2.0, "elite": 16.0}

var kind := "trooper"
var hp := 4.0
var max_hp := 4.0
var facing := -1
var clock := 0.0
var fire := 0.6
var dead := false
var elite := false
var home := Vector2.ZERO
var fly := 0.0
var frame := 0.0
var sprite: Sprite2D
var active := false
var aaa := false
var kick := 0.0
var flash_t := 0.0
var flash_mat: ShaderMaterial
var smoke: CPUParticles2D
var stage_ref: Node = null
var laser: Line2D
var rig: Node2D
var aim_dir := Vector2.LEFT
var last_x := 0.0
var pace := 0.0
var gone := 0.0
var chest := Vector2(230, 240)
var muzzle_px := Vector2(8, 118)
var net_at := Vector2.INF
var feet_y := 508.0
const AAA_BUNKER: Texture2D = preload("res://assets/aaa/enemy_bunker.png")
const AAA_SNIPER: Texture2D = preload("res://assets/aaa/enemy_sniper.png")
const AAA_DRONE: Texture2D = preload("res://assets/aaa/enemy_drone.png")

func setup(k: String, where: Vector2, mul: float) -> void:
	kind = k
	elite = k == "elite"
	home = where
	global_position = where
	max_hp = float(BASE_HP.get(k, 4.0)) * mul
	hp = max_hp
	sprite = Sprite2D.new()
	aaa = _use_aaa()
	if aaa and kind == "turret":
		_paint_bunker()
	elif aaa and kind == "sniper":
		_paint_sniper()
	elif aaa and kind == "drone":
		_paint_drone()
	elif aaa:
		_paint_trooper()
	else:
		sprite.texture = load("res://assets/sprites/enemies.png")
		sprite.region_enabled = true
		sprite.hframes = 1
		sprite.region_rect = Rect2(0, int(ROW.get(k, 0)) * 64, 64, 64)
		sprite.offset = Vector2(0, -28)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	if aaa:
		smoke = CPUParticles2D.new()
		smoke.texture = load("res://assets/aaa/smoke.png")
		smoke.amount = 8 if not PoolManager.smooth() else 4
		smoke.lifetime = 1.3
		smoke.position = Vector2(0, -24)
		smoke.emitting = false
		smoke.direction = Vector2(0, -1)
		smoke.spread = 28
		smoke.gravity = Vector2(0, -6)
		smoke.initial_velocity_min = 6
		smoke.initial_velocity_max = 16
		smoke.scale_amount_min = 0.08
		smoke.scale_amount_max = 0.18
		smoke.color = Color(0.15, 0.14, 0.13, 0.7)
		add_child(smoke)
	if aaa and kind == "sniper":
		laser = Line2D.new()
		laser.width = 1.4
		laser.default_color = Color(1, 0.15, 0.12, 0.55)
		laser.z_index = 3
		add_child(laser)
	z_index = 2

func _use_aaa() -> bool:
	return kind == "trooper" or kind == "sniper" or kind == "elite" or kind == "turret" or kind == "drone"

func _paint_trooper() -> void:
	sprite.visible = false
	rig = preload("res://scenes/vfx/hero_rig.gd").new()
	add_child(rig)
	rig.setup("trooper", 1.14 if kind == "elite" else 1.02)
	rig.phase = randf()
	rig.pose("idle", 0.0, 0.0, 0.0, Vector2(facing, 0), facing, 0.0, 0.0)
	last_x = global_position.x

func _paint_sniper() -> void:
	var scale := 52.0 / 500.0
	chest = Vector2(240, 220)
	muzzle_px = Vector2(6, 116)
	feet_y = 505.0
	sprite.texture = AAA_SNIPER
	sprite.centered = true
	sprite.offset = Vector2(450, 512) * 0.5 - chest
	sprite.scale = Vector2(scale, scale)
	_flash_on(sprite)

func _paint_drone() -> void:
	var scale := 78.0 / 320.0
	chest = Vector2(160, 52)
	muzzle_px = Vector2(8, 78)
	feet_y = 52.0
	sprite.texture = AAA_DRONE
	sprite.centered = true
	sprite.offset = Vector2(320, 105) * 0.5 - chest
	sprite.scale = Vector2(scale, scale)
	_flash_on(sprite)

func _paint_bunker() -> void:
	var scale := 54.0 / 344.0
	chest = Vector2(256, 200)
	muzzle_px = Vector2(103, 44)
	feet_y = 347.0
	sprite.texture = AAA_BUNKER
	sprite.centered = true
	sprite.offset = Vector2(512, 351) * 0.5 - chest
	sprite.scale = Vector2(scale, scale)
	_flash_on(sprite)

func _flash_on(node: CanvasItem) -> void:
	flash_mat = ShaderMaterial.new()
	flash_mat.shader = load("res://scenes/vfx/hit_flash.gdshader")
	node.material = flash_mat

func host_tick(stage, delta: float, players: Array) -> void:
	if dead:
		return
	clock += delta
	frame += delta
	stage_ref = stage
	var target = _nearest(players)
	if target == null:
		return
	var dist := global_position.distance_to(target.global_position)
	active = dist < 760.0
	if not active:
		return
	facing = -1 if target.global_position.x < global_position.x else 1
	aim_dir = _aim(target)
	var rate := float(GameManager.diff().fire)
	fire -= delta
	match kind:
		"trooper":
			if dist > 150.0:
				_walk(stage, 42.0 * delta)
			global_position.y = home.y
			if fire <= 0.0 and dist < RANGE.trooper:
				fire = 1.15 / rate
				kick = 1.0
				_shot(stage, target, 240.0, 1.0)
		"sniper":
			if fire <= 0.0 and dist < RANGE.sniper:
				fire = 2.1 / rate
				kick = 1.0
				_shot(stage, target, 460.0, 1.4)
		"turret":
			if fire <= 0.0 and dist < RANGE.turret:
				fire = 1.45 / rate
				kick = 1.0
				var aim := _aim(target)
				AudioManager.play_take("sfx_gun_enemy", 0.8, 1.3, 0.05)
				stage.muzzle_fx(_muzzle(), aim, Color(1, 0.62, 0.3))
				for i in 3:
					var ang := aim.angle() + (-0.28 + i * 0.28)
					stage.spawn_shot(_muzzle(), Vector2.from_angle(ang) * 210.0, 1.0, false, false, false, 0.0, Color(1, 0.35, 0.3))
		"drone":
			fly += delta
			global_position.x += facing * 70.0 * delta
			global_position.y = home.y + sin(fly * 2.2) * 18.0
			if fire <= 0.0 and dist < RANGE.drone:
				fire = 1.3 / rate
				_shot(stage, target, 200.0, 1.0)
		"elite":
			if dist > 120.0:
				_walk(stage, 36.0 * delta)
			global_position.y = home.y
			if fire <= 0.0 and dist < RANGE.elite:
				fire = 0.85 / rate
				kick = 1.0
				var aim2 := _aim(target)
				AudioManager.play_take("sfx_gun_enemy", 0.8, 1.3, 0.05)
				stage.muzzle_fx(_muzzle(), aim2, Color(1, 0.72, 0.35))
				for i in 5:
					var ang2 := aim2.angle() + (-0.4 + i * 0.2)
					stage.spawn_shot(_muzzle(), Vector2.from_angle(ang2) * 250.0, 1.2, false, false, false, 0.0, Color(1, 0.72, 0.35))
	if kind != "drone":
		global_position.y = home.y

## On a guest's phone the host decides; this only follows along and faces the nearest player.
func guest_tick(stage, delta: float, players: Array) -> void:
	clock += delta
	frame += delta
	stage_ref = stage
	if net_at != Vector2.INF:
		global_position = net_at if global_position.distance_to(net_at) > 120.0 else global_position.lerp(net_at, clampf(delta * 10.0, 0.0, 1.0))
	var target = _nearest(players)
	active = target != null and global_position.distance_to(target.global_position) < 760.0
	if active:
		facing = -1 if target.global_position.x < global_position.x else 1
		aim_dir = _aim(target)

## Step towards the target, but not off a ledge or into a wall.
func _walk(stage, step: float) -> void:
	var next := global_position + Vector2(facing * step, 0)
	var front := next + Vector2(facing * 10.0, 0)
	if stage.has_ground(front) and not stage.is_solid(front + Vector2(0, -16)):
		global_position = next

func _nearest(players: Array):
	var best = null
	# Squared distance: the old 99999 cap meant nobody further than 316 px was ever seen.
	var best_d := 1.0e12
	for p in players:
		if p == null or p.out or p.armor_tier >= 3:
			continue
		if p.state_name == "dead":
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best

func _aim(target) -> Vector2:
	var v: Vector2 = target.global_position + Vector2(0, -16) - (global_position + Vector2(0, -18))
	if v.length() < 1.0:
		return Vector2(facing, 0)
	return v.normalized()

func _shot(stage, target, speed: float, dmg: float) -> void:
	var dir := _aim(target)
	var spread := randf_range(-0.08, 0.08)
	if kind == "sniper":
		spread = 0.0
	dir = dir.rotated(spread)
	var origin := _muzzle()
	AudioManager.play_take("sfx_gun_enemy", 0.7 if kind == "sniper" else 1.0, 1.5 if kind == "sniper" else 1.0, 0.05)
	stage.muzzle_fx(origin, dir, Color(1, 0.55, 0.25))
	stage.spawn_shot(origin, dir * speed * float(GameManager.diff().bullet), dmg, false, false, false, 0.0, Color(1, 0.45, 0.32))

func hurt(amount: float) -> bool:
	if dead:
		return false
	hp -= amount
	flash_t = 0.09
	if hp <= 0.0:
		dead = true
		hp = 0.0
		return true
	return false

func _muzzle() -> Vector2:
	if rig:
		return global_position + rig.muzzle()
	if not aaa or sprite == null:
		return global_position + Vector2(0, -18)
	var local := (muzzle_px - chest) * sprite.scale
	if sprite.flip_h:
		local.x *= -1.0
	return global_position + sprite.position + local

func _process(delta: float) -> void:
	if sprite == null:
		return
	if aaa:
		_aaa_tick(delta)
		return
	var col := int(frame * (8.0 if kind == "trooper" or kind == "elite" else 6.0)) % 6
	if kind == "turret" or kind == "drone":
		col = int(frame * 6.0) % 4
	sprite.region_rect = Rect2(col * 64, int(ROW.get(kind, 0)) * 64, 64, 64)
	sprite.flip_h = facing > 0
	modulate = Color(1, 0.55, 0.5) if dead else Color.WHITE
	if dead:
		position.y += 30.0 * delta
		modulate.a = move_toward(modulate.a, 0.0, delta * 2.0)
		if modulate.a <= 0.02:
			queue_free()

func _aaa_tick(delta: float) -> void:
	kick = maxf(0.0, kick - delta * 5.0)
	flash_t = maxf(0.0, flash_t - delta)
	if rig:
		_rig_tick(delta)
		return
	var bob := 0.0
	if kind == "drone" and not dead:
		bob = sin(clock * 2.4) * 6.0
		sprite.rotation = sin(clock * 2.4) * 0.04
	elif kind != "turret" and not dead:
		bob = -abs(sin(clock * 8.0)) * 2.6
		sprite.rotation = sin(clock * 8.0) * 0.05
	else:
		sprite.rotation = 0.0
	var drop := 0.0 if kind == "drone" else (feet_y - chest.y) * absf(sprite.scale.y)
	sprite.position = Vector2(-float(facing) * kick * (5.0 if kind == "turret" else 3.0), -drop + bob)
	if laser:
		laser.clear_points()
		if not dead and active:
			var from := _muzzle() - global_position
			var aim := Vector2(facing, 0)
			if stage_ref:
				var target = _nearest(stage_ref.players)
				if target:
					aim = _aim(target)
			laser.add_point(from)
			laser.add_point(from + aim * float(RANGE.sniper))
			laser.default_color = Color(1, 0.18, 0.12, 0.45 + sin(clock * 18.0) * 0.15)
	sprite.flip_h = facing > 0
	if flash_mat:
		flash_mat.set_shader_parameter("flash", clampf(flash_t * 12.0, 0.0, 1.0))
	if smoke:
		smoke.emitting = hp < max_hp * 0.5 or dead
		smoke.position = Vector2(0, -28 if kind == "turret" else -22)
	if dead:
		modulate = Color(0.35, 0.3, 0.28, modulate.a)
		modulate.a = move_toward(modulate.a, 0.0, delta * 1.4)
		position.y += 18.0 * delta
		if modulate.a <= 0.02:
			queue_free()
	else:
		modulate = Color.WHITE

func _rig_tick(delta: float) -> void:
	pace = lerpf(pace, (global_position.x - last_x) / maxf(delta, 0.001), clampf(delta * 9.0, 0.0, 1.0))
	last_x = global_position.x
	var kind_now := "dead" if dead else "run"
	var look := aim_dir if active and signf(aim_dir.x) == float(facing) else Vector2(facing, 0)
	rig.pose(kind_now, delta, pace, 0.0, look, facing, kick, 0.0)
	rig.set_flash(clampf(flash_t * 12.0, 0.0, 1.0))
	if smoke:
		smoke.emitting = hp < max_hp * 0.5 or dead
		smoke.position = Vector2(0, -10 if dead else -26)
	if dead:
		# Fall first, then fade.
		gone += delta
		modulate = Color(0.45, 0.4, 0.38, clampf(1.6 - gone * 1.3, 0.0, 1.0))
		if modulate.a <= 0.02:
			queue_free()
	else:
		modulate = Color.WHITE
