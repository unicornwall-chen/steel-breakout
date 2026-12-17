extends CharacterBody2D

const GRAVITY := 860.0
const JUMP_V := -432.0
const RUN_SPEED := 220.0
const DASH_SPEED := 540.0
const DASH_TIME := 0.18
const DASH_CD := 1.5
const SHEETS: Array[Texture2D] = [
	preload("res://assets/sprites/player_blue.png"),
	preload("res://assets/sprites/player_red.png"),
	preload("res://assets/sprites/player_green.png"),
	preload("res://assets/sprites/player_gold.png"),
]
const GUNS: Array[Texture2D] = [
	preload("res://assets/sprites/wpn_m.png"),
	preload("res://assets/sprites/wpn_s.png"),
	preload("res://assets/sprites/wpn_l.png"),
	preload("res://assets/sprites/wpn_h.png"),
]
const STATE_OF := ["idle", "run", "crouch", "jump", "fall", "dash", "armor_break", "downed", "dead"]

var peer_id := 1
var char_id := 0
var stage: Node = null
var face := 1
var aim := Vector2.RIGHT
var move_x := 0.0
var lock_aim := false
var crouch_want := false
var crouched := false
var state_name := "idle"
var anim := "idle"
var invuln := 0.0
var showcase := false
var iframes := 0.0
var dash_cd := 0.0
var dash_left := 0.0
var dash_dir := Vector2.RIGHT
var air_dash := true
var coyote := 0.0
var jump_buf := 0.0
var drop_t := 0.0
var pending := ""
var armor_tier := 0
var down_t := 0.0
var revive_p := 0.0
var out := false
var respawn_timer := -1.0
var was_air := false
var frame_t := 0.0
var aim_node: Node
var weapon: Node
var armor: Node
var machine: Node
var body: Sprite2D
var gun: Sprite2D
var atlas: AtlasTexture
var collision: CollisionShape2D
var shape: RectangleShape2D
var aaa := false
var recoil := 0.0
var land_squash := 0.0
var flash_t := 0.0
var bob_t := 0.0
var run_step := 0
var belt := 0.0
var soak := 0.0
var flash_mat: ShaderMaterial
var hero_s := 0.11
var hero_chest := Vector2(150, 220)
var hero_feet := Vector2(180, 508)
var hero_muzzle := Vector2(362, 109)
var hero_ghost := Color(0.45, 0.75, 1.0, 0.55)
const HERO_TEX: Array[Texture2D] = [
	preload("res://assets/aaa/hero_marcus.png"),
	preload("res://assets/aaa/hero_rex.png"),
	preload("res://assets/aaa/hero_elena.png"),
	preload("res://assets/aaa/hero_leo.png"),
]
const HERO_CHEST: Array[Vector2] = [
	Vector2(150, 220), Vector2(145, 200), Vector2(145, 215), Vector2(145, 210),
]
const HERO_FEET: Array[Vector2] = [
	Vector2(180, 508), Vector2(150, 508), Vector2(150, 508), Vector2(145, 508),
]
const HERO_MUZZLE: Array[Vector2] = [
	Vector2(362, 109), Vector2(372, 322), Vector2(378, 104), Vector2(369, 107),
]
const HERO_SIZE: Array[Vector2] = [
	Vector2(369, 512), Vector2(375, 512), Vector2(382, 512), Vector2(372, 512),
]
const HERO_GHOST: Array[Color] = [
	Color(0.45, 0.75, 1.0, 0.55),
	Color(1.0, 0.32, 0.26, 0.55),
	Color(0.4, 0.95, 0.55, 0.55),
	Color(1.0, 0.78, 0.32, 0.55),
]
const HERO_START: Array[int] = [0, 1, 2, 3]

@export var net_x := 0.0
@export var net_y := 0.0
@export var net_state := 0
@export var net_aim := 0
@export var net_armor := 0
@export var net_wpn := 0
@export var net_face := 1

func setup(st: Node, pid: int, cid: int, where: Vector2) -> void:
	stage = st
	peer_id = pid
	char_id = cid
	name = "Player%d" % pid
	set_multiplayer_authority(pid)
	global_position = where
	net_x = where.x
	net_y = where.y
	collision_layer = 4
	collision_mask = 1 + 2
	motion_mode = MOTION_MODE_GROUNDED
	floor_snap_length = 8.0
	floor_max_angle = deg_to_rad(50)
	_build()
	machine.setup(self)
	if has_node("MultiplayerSynchronizer"):
		_setup_sync()

func _build() -> void:
	if collision == null:
		collision = CollisionShape2D.new()
		shape = RectangleShape2D.new()
		shape.size = Vector2(16, 34)
		collision.shape = shape
		collision.position = Vector2(0, -17)
		add_child(collision)
	body = Sprite2D.new()
	var hid := clampi(char_id, 0, 3)
	aaa = hid < HERO_TEX.size() and HERO_TEX[hid] != null
	if aaa:
		hero_chest = HERO_CHEST[hid]
		hero_feet = HERO_FEET[hid]
		hero_muzzle = HERO_MUZZLE[hid]
		hero_ghost = HERO_GHOST[hid]
		hero_s = 58.0 / maxf(32.0, hero_feet.y - 4.0)
		body.texture = HERO_TEX[hid]
		body.centered = true
		body.offset = HERO_SIZE[hid] * 0.5 - hero_chest
		body.scale = Vector2(hero_s, hero_s)
		var shader: Shader = load("res://scenes/vfx/hit_flash.gdshader")
		flash_mat = ShaderMaterial.new()
		flash_mat.shader = shader
		body.material = flash_mat
	else:
		atlas = AtlasTexture.new()
		atlas.atlas = SHEETS[clampi(char_id, 0, 3)]
		atlas.region = Rect2(0, 0, 96, 96)
		body.texture = atlas
		body.offset = Vector2(0, -42)
		body.scale = Vector2(0.62, 0.62)
		body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.z_index = 2
	add_child(body)
	gun = Sprite2D.new()
	gun.centered = false
	gun.offset = Vector2(-12, -20)
	gun.scale = Vector2(0.5, 0.5)
	gun.visible = not aaa
	gun.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(gun)
	z_index = 5
	aim_node = $AimController if has_node("AimController") else null
	if aim_node == null:
		aim_node = preload("res://scenes/player/aim_controller.gd").new()
		add_child(aim_node)
	weapon = $WeaponController if has_node("WeaponController") else null
	if weapon == null:
		weapon = preload("res://scenes/player/weapon_controller.gd").new()
		add_child(weapon)
	armor = $ArmorComponent if has_node("ArmorComponent") else null
	if armor == null:
		armor = preload("res://scenes/player/armor_component.gd").new()
		add_child(armor)
	machine = $StateMachine if has_node("StateMachine") else null
	if machine == null:
		machine = preload("res://scenes/player/state_machine.gd").new()
		add_child(machine)
	if aaa and weapon:
		weapon.slots[0] = HERO_START[clampi(char_id, 0, 3)]
		weapon.slots[1] = -1
		weapon.index = 0

func _setup_sync() -> void:
	var sync: MultiplayerSynchronizer = $MultiplayerSynchronizer
	var cfg := SceneReplicationConfig.new()
	for prop in ["net_x", "net_y", "net_state", "net_aim", "net_armor", "net_wpn", "net_face"]:
		var path := NodePath(".:%s" % prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	sync.replication_interval = 0.05
	sync.public_visibility = true
	sync.set_multiplayer_authority(peer_id)

func is_local() -> bool:
	return is_multiplayer_authority()

func _physics_process(delta: float) -> void:
	if is_local():
		_publish()
		_visual(delta)
	else:
		var target := Vector2(net_x, net_y)
		if target != Vector2.ZERO:
			global_position = global_position.lerp(target, clampf(delta * 12.0, 0.0, 1.0))
		armor_tier = net_armor
		face = net_face if net_face != 0 else face
		aim = Vector2.from_angle(float(net_aim) * PI / 4.0)
		if net_state >= 0 and net_state < STATE_OF.size():
			anim = STATE_OF[net_state]
			state_name = anim
		_visual(delta)
	if invuln > 0.0 and not is_local():
		invuln = maxf(0.0, invuln - delta)
	var blink := (invuln > 0.0 or iframes > 0.0) and int(Time.get_ticks_msec() / 90) % 2 == 0
	modulate.a = 0.62 if blink else 1.0

func _publish() -> void:
	net_x = global_position.x
	net_y = global_position.y
	net_state = STATE_OF.find(state_name)
	if net_state < 0:
		net_state = 0
	net_aim = int(round(aim.angle() / (PI / 4.0))) & 7
	net_armor = armor_tier
	net_wpn = weapon.current().wid
	net_face = face

func refresh_aim() -> void:
	aim_node.update(self)

func common(delta: float) -> String:
	weapon.tick(delta)
	if pending != "":
		var nxt := pending
		pending = ""
		if nxt == "downed":
			down_t = 0.0
		return nxt
	dash_cd = maxf(0.0, dash_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	if drop_t > 0.0:
		drop_t -= delta
		if drop_t <= 0.0:
			set_collision_mask_value(2, true)
	if is_on_floor():
		coyote = 0.1
		air_dash = true
		if was_air:
			AudioManager.play_sfx("sfx_land", randf_range(0.95, 1.05))
			land_squash = 1.0
			if stage and aaa:
				stage.puff(global_position + Vector2(-8, -2))
				stage.puff(global_position + Vector2(8, -2))
		was_air = false
	else:
		coyote = maxf(0.0, coyote - delta)
		was_air = true
	if InputConfig.pressed("jump"):
		jump_buf = 0.1
	else:
		jump_buf = maxf(0.0, jump_buf - delta)
	if InputConfig.pressed("switch_weapon") and state_name != "downed" and state_name != "dead":
		weapon.switch()
	if state_name != "downed" and state_name != "dead" and state_name != "armor_break":
		if InputConfig.held("shoot"):
			try_shoot()
	if InputConfig.held("revive") and stage:
		stage.request_revive(self)
	return ""

## Stand still during dialogue: no input, only gravity.
func held_still() -> bool:
	return stage != null and stage.locked and pending == "" and state_name != "downed" and state_name != "dead"

func hold(delta: float) -> void:
	weapon.tick(delta)
	move_x = 0.0
	belt = 0.0
	jump_buf = 0.0
	velocity.x = 0.0
	velocity.y = minf(velocity.y + GRAVITY * delta, 680.0)
	move_and_slide()
	anim = "crouch" if crouched else ("idle" if is_on_floor() else "fall")

func want_dash() -> bool:
	if not InputConfig.pressed("dash"):
		return false
	if dash_cd > 0.0:
		return false
	if not is_on_floor() and not air_dash:
		return false
	return state_name != "downed" and state_name != "dead"

func want_drop() -> bool:
	return InputConfig.pressed("jump") and crouch_want and is_on_floor() and on_one_way()

func consume_jump() -> bool:
	if jump_buf <= 0.0:
		return false
	if not (is_on_floor() or coyote > 0.0):
		return false
	jump_buf = 0.0
	coyote = 0.0
	return true

func begin_jump() -> void:
	velocity.y = JUMP_V
	was_air = true
	AudioManager.play_sfx("sfx_jump", randf_range(0.98, 1.04))
	if stage:
		stage.puff(global_position + Vector2(-6, -1))
		stage.puff(global_position + Vector2(6, -1))

func begin_drop() -> void:
	set_collision_mask_value(2, false)
	drop_t = 0.26
	velocity.y = 90.0

func begin_dash() -> void:
	dash_dir = aim if aim.length() > 0.1 else Vector2(face, 0)
	dash_dir = dash_dir.normalized()
	dash_left = DASH_TIME
	dash_cd = DASH_CD
	iframes = 0.2
	if not is_on_floor():
		air_dash = false
	AudioManager.play_sfx("sfx_dash")
	velocity = dash_dir * DASH_SPEED
	belt = 0.0

func apply_motion(dir_x: float, delta: float, grip: float) -> void:
	# The belt is an offset on top of the player's own speed; take last frame's back out first.
	velocity.x -= belt
	belt = 0.0
	var target := dir_x * RUN_SPEED
	var acc := (2800.0 if is_on_floor() else 2200.0) * grip
	velocity.x = move_toward(velocity.x, target, acc * delta)
	if not is_on_floor():
		velocity.y += GRAVITY * delta
		velocity.y = minf(velocity.y, 680.0)
	if stage:
		belt = stage.conveyor_at(global_position)
		velocity.x += belt
	if iframes > 0.0:
		iframes = maxf(0.0, iframes - delta)
	move_and_slide()

func on_one_way() -> bool:
	if stage == null:
		return false
	return stage.is_one_way(global_position + Vector2(0, 6))

func try_shoot() -> void:
	if not weapon.can_fire():
		return
	if stage and stage.locked:
		return
	weapon.commit()
	recoil = 1.0
	flash_t = maxf(flash_t, 0.04)
	var data: WeaponData = weapon.current()
	var origin := muzzle()
	AudioManager.weapon_sfx(data.code)
	if stage:
		stage.muzzle_fx(origin, aim, data.tint, data.code)
		stage.fire_from(self, origin, aim, data)

func muzzle() -> Vector2:
	if aaa and body:
		var local := (hero_muzzle - hero_chest) * body.scale
		if body.flip_h:
			local.x *= -1.0
		if body.flip_v:
			local.y *= -1.0
		return body.global_position + local.rotated(body.rotation)
	return global_position + Vector2(0, -22) + aim * 26.0

## Room for the standing box? Only solid tiles and bars count, not one-way decks.
func can_stand() -> bool:
	var box := RectangleShape2D.new()
	box.size = Vector2(15, 33)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = box
	q.transform = Transform2D(0.0, global_position + Vector2(0, -17.5))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()

func set_crouched(on: bool) -> void:
	if crouched == on or shape == null:
		return
	if not on and not can_stand():
		return
	crouched = on
	if on:
		shape.size = Vector2(16, 20)
		collision.position = Vector2(0, -10)
	else:
		shape.size = Vector2(16, 34)
		collision.position = Vector2(0, -17)

func spawn_afterimage() -> void:
	if stage == null or Engine.get_physics_frames() % 2 != 0:
		return
	if aaa:
		var ghost := Sprite2D.new()
		ghost.texture = body.texture
		ghost.scale = body.scale
		ghost.offset = body.offset
		ghost.flip_h = body.flip_h
		ghost.flip_v = body.flip_v
		ghost.rotation = body.rotation
		ghost.global_position = body.global_position
		ghost.modulate = hero_ghost
		ghost.z_index = 4
		stage.add_child(ghost)
		var tw := ghost.create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
		tw.tween_callback(ghost.queue_free)
	elif atlas:
		stage.afterimage(global_position, atlas.region, SHEETS[char_id], face)

func apply_event(tier: int, ev: String) -> void:
	armor.tier = tier
	armor_tier = tier
	net_armor = tier
	if ev == "break":
		invuln = 1.0
		flash_t = 0.16
		pending = "armor_break"
		if stage:
			stage.armor_break_fx(global_position + Vector2(0, -16), Color(hero_ghost.r, hero_ghost.g, hero_ghost.b))
	elif ev == "down":
		invuln = 0.4
		pending = "downed"
		down_t = 0.0
	elif ev == "dead":
		pending = "dead"
		out = true
	elif ev == "revive":
		out = false
		invuln = 0.6
		pending = "idle"
		armor.restore()
		armor_tier = 0

func respawn_at(where: Vector2) -> void:
	global_position = where
	velocity = Vector2.ZERO
	belt = 0.0
	soak = 0.0
	set_crouched(false)
	out = false
	armor.restore()
	armor_tier = 0
	invuln = 1.2
	pending = "idle"
	iframes = 0.0
	net_x = where.x
	net_y = where.y

func intangible() -> bool:
	return showcase or invuln > 0.0 or iframes > 0.0 or state_name == "downed" or state_name == "dead" or out

func _visual(delta: float) -> void:
	if aaa:
		_aaa_visual(delta)
		return
	var row := 0
	var count := 1
	var fps := 8.0
	match anim:
		"run":
			row = 1
			count = 6
			fps = 12.0
		"crouch":
			row = 2
			count = 2
			fps = 6.0
		"jump":
			row = 3
			count = 2
			fps = 8.0
		"fall":
			row = 4
			count = 2
			fps = 8.0
		"dash":
			row = 5
			count = 3
			fps = 16.0
		"downed":
			row = 6
			count = 2
			fps = 4.0
		"dead":
			row = 7
			count = 1
			fps = 1.0
		"armor_break":
			row = 0
			count = 4
			fps = 14.0
		_:
			row = 0
			count = 4
			fps = 6.0
	frame_t += delta * fps
	var col := int(frame_t) % count
	atlas.region = Rect2(col * 96, row * 96, 96, 96)
	body.flip_h = face < 0
	var wid: int = int(weapon.current().wid if is_local() else net_wpn)
	gun.texture = GUNS[clampi(wid, 0, 3)]
	gun.rotation = aim.angle()
	gun.flip_v = aim.x < 0.0
	gun.position = Vector2(face * 6.0, -24.0)
	gun.visible = state_name != "downed" and state_name != "dead"

func _aaa_visual(delta: float) -> void:
	bob_t += delta
	recoil = maxf(0.0, recoil - delta * 7.0)
	flash_t = maxf(0.0, flash_t - delta)
	land_squash = maxf(0.0, land_squash - delta * 4.5)
	var sx := 1.0
	var sy := 1.0
	var hop := 0.0
	var lean := clampf(move_x, -1.0, 1.0) * 0.07
	if anim == "run" and state_name != "downed":
		hop = -abs(sin(bob_t * 13.0)) * 3.4
		lean += sin(bob_t * 13.0) * 0.035
		var step := int(bob_t * 13.0)
		if is_on_floor() and step != run_step:
			run_step = step
			if stage:
				stage.puff(global_position + Vector2(float(face) * -4.0, -1.0))
	elif anim == "jump":
		sy = 1.1
		sx = 0.94
	elif anim == "fall":
		sy = 1.14
		sx = 0.92
	elif anim == "crouch":
		sy = 0.74
		sx = 1.08
	elif anim == "dash":
		sx = 1.16
		sy = 0.88
	elif anim == "downed" or anim == "dead":
		sy = 0.92
		sx = 1.05
	if land_squash > 0.0:
		sy *= 1.0 - 0.2 * land_squash
		sx *= 1.0 + 0.14 * land_squash
	body.scale = Vector2(hero_s * sx, hero_s * sy)
	var ang := aim.angle()
	body.flip_h = false
	body.flip_v = false
	body.rotation = ang + lean
	if absf(ang) > PI * 0.5:
		body.flip_v = true
	if anim == "downed" or anim == "dead":
		body.rotation = 1.25 * float(face)
		body.flip_v = false
	var feet_drop := (hero_feet.y - hero_chest.y) * absf(body.scale.y)
	body.position = Vector2(0, -feet_drop + hop) - aim * recoil * 6.0
	gun.visible = false
	if flash_mat:
		flash_mat.set_shader_parameter("flash", clampf(flash_t * 10.0, 0.0, 1.0))
