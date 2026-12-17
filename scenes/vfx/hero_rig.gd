extends Node2D
## Jointed figure built from the cut-up hero art (see tools/gen_rig.py).
## The owner calls pose() every frame. Feet are placed first and the knees solved from them,
## so planted feet travel with the ground instead of sliding.

const DATA := preload("res://scenes/vfx/rig_data.gd")
const ART := {
	"marcus": preload("res://assets/rig/rig_marcus.png"),
	"rex": preload("res://assets/rig/rig_rex.png"),
	"elena": preload("res://assets/rig/rig_elena.png"),
	"leo": preload("res://assets/rig/rig_leo.png"),
	"trooper": preload("res://assets/rig/rig_trooper.png"),
}
const FAR_SHADE := Color(0.5, 0.5, 0.56)
## Hip height when standing, in source pixels.
const STAND := 231.0
## One swing of the foot: time, x, height, heel lift in degrees.
const SWING_RUN := [[0.0, -112.0, 0.0, 34.0], [0.2, -150.0, 74.0, 78.0], [0.45, -62.0, 128.0, 62.0], [0.7, 58.0, 92.0, 8.0], [0.88, 126.0, 34.0, -16.0], [1.0, 104.0, 0.0, -6.0]]
const SWING_WALK := [[0.0, -84.0, 0.0, 26.0], [0.25, -66.0, 28.0, 34.0], [0.55, 10.0, 30.0, 8.0], [0.85, 82.0, 14.0, -14.0], [1.0, 84.0, 0.0, -10.0]]

var unit := 0.124
var spec: Dictionary
var part := {}
var flash_mat: ShaderMaterial
var phase := 0.0
var hip := Vector2(0, -STAND)
var lean := 0.0
var aim_a := 0.0
var feet := [Vector3(-40, 0, 0), Vector3(44, 0, 0)]
var tip := 0.0
var face := 1
var ready_once := false
var t := 0.0
var leg := 1.0

func setup(who: String, size: float = 1.0) -> void:
	spec = DATA.PARTS[who]
	unit = 0.124 * size
	# Poses are written for the heroes; stretch them to fit longer legs.
	leg = ((spec.thigh[2] as Vector2).length() + (spec.shin[2] as Vector2).length()) / 203.4
	flash_mat = ShaderMaterial.new()
	flash_mat.shader = load("res://scenes/vfx/hit_flash.gdshader")
	for n in ["thigh1", "shin1", "foot1", "knee1", "hips", "thigh0", "shin0", "foot0", "knee0", "torso", "head", "arms"]:
		var row: Array = spec[n.rstrip("01")]
		var s := Sprite2D.new()
		s.texture = ART[who]
		s.region_enabled = true
		s.region_rect = row[0]
		s.centered = false
		s.offset = -row[1] * DATA.K
		s.scale = Vector2.ONE / DATA.K
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.material = flash_mat
		if n.ends_with("1"):
			s.self_modulate = FAR_SHADE
		add_child(s)
		part[n] = s
	scale = Vector2(unit, unit)

## kind: idle run crouch jump fall dash armor_break downed dead.
## vx is ground speed in px/s, vy vertical speed, aim the world aim direction.
func pose(kind: String, delta: float, vx: float, vy: float, aim: Vector2, facing: int, recoil: float, squash: float, dash_dir: Vector2 = Vector2.RIGHT) -> void:
	t += delta
	if facing != 0 and facing != face:
		face = facing
	var fwd := vx * face / unit
	var speed := absf(fwd)
	var look := Vector2(aim.x * face, aim.y)
	var want_aim := atan2(look.y, maxf(look.x, 0.0001)) if look.length() > 0.05 else 0.0
	var h := Vector2(0, -STAND)
	var body := 0.03
	var f0 := Vector3(-66, 0, 0)
	var f1 := Vector3(66, 0, 0)
	var ease_k := 16.0
	var moving := speed > 120.0
	match kind:
		"run", "crouch":
			if moving:
				var run := clampf((speed - 500.0) / 900.0, 0.0, 1.0) if kind == "run" else 0.0
				var duty := lerpf(0.58, 0.3, run)
				var reach := lerpf(168.0, 216.0, run)
				# Phase follows distance covered, so a planted foot keeps pace with the floor.
				phase = fposmod(phase + signf(fwd) * speed * delta * duty / (reach * leg), 1.0)
				f0 = _foot(phase, duty, run)
				f1 = _foot(fposmod(phase + 0.5, 1.0), duty, run)
				var beat := cos((phase - duty * 0.5) * TAU * 2.0)
				h = Vector2(8.0 * run, -lerpf(228.0, 218.0, run) + beat * lerpf(5.0, 11.0, run))
				body = lerpf(0.07, 0.24, run) + beat * 0.02
				ease_k = 40.0
				if kind == "crouch":
					f0.x *= 0.8
					f1.x *= 0.8
					h = Vector2(-6, -128.0 + beat * 3.0)
					body = 0.4
			elif kind == "crouch":
				h = Vector2(-14, -104)
				body = 0.34
				f0 = Vector3(-96, 8, 52)
				f1 = Vector3(62, 0, 0)
			else:
				h.y += sin(t * 2.2) * 1.6
		"jump":
			# Push off long, then tuck towards the top of the arc.
			var up := clampf(-vy / 420.0, 0.0, 1.0)
			h = Vector2(0, -236)
			body = lerpf(0.1, 0.2, up)
			f0 = Vector3(lerpf(-58.0, -96.0, up), lerpf(84.0, 12.0, up), lerpf(58.0, 48.0, up))
			f1 = Vector3(lerpf(62.0, 74.0, up), lerpf(92.0, 112.0, up), lerpf(16.0, 24.0, up))
		"fall":
			# Legs reach for the floor as the fall speeds up.
			var down := clampf(vy / 420.0, 0.0, 1.0)
			h = Vector2(0, -236)
			body = lerpf(0.1, 0.02, down)
			f0 = Vector3(lerpf(-58.0, -46.0, down), lerpf(84.0, 10.0, down), lerpf(58.0, 24.0, down))
			f1 = Vector3(lerpf(62.0, 56.0, down), lerpf(92.0, 34.0, down), lerpf(16.0, -6.0, down))
			ease_k = 13.0
		"dash":
			var side := absf(dash_dir.x)
			h = Vector2(16, -196)
			body = lerpf(0.15, 0.62, side)
			f0 = Vector3(-168, 46, 70)
			f1 = Vector3(-74, 96, 58)
			ease_k = 30.0
		"armor_break":
			h = Vector2(-18, -206)
			body = -0.26
			f0 = Vector3(-78, 0, 10)
			f1 = Vector3(52, 10, -18)
			ease_k = 26.0
		"downed":
			h = Vector2(-12, -96)
			body = 0.72
			f0 = Vector3(-104, 10, 58)
			f1 = Vector3(52, 0, 0)
			want_aim = 0.3
			ease_k = 10.0
		"dead":
			h = Vector2(0, -214)
			body = -0.1
			f0 = Vector3(-30, 0, 20)
			f1 = Vector3(66, 12, 8)
			want_aim = 0.6
			ease_k = 8.0
	if kind != "dead" and kind != "downed":
		# Looking up arches the back a little; looking down folds it.
		body += clampf(want_aim, -1.57, 0.8) * (0.12 if kind != "dash" else 0.0)
	h.y += squash * 46.0
	body += squash * 0.12
	h.y = (h.y + 42.0) * leg - 42.0
	f0.x *= leg
	f1.x *= leg
	var k := 1.0 if not ready_once else 1.0 - exp(-ease_k * delta)
	ready_once = true
	hip = hip.lerp(h, k)
	lean = lerpf(lean, body, k)
	feet[0] = (feet[0] as Vector3).lerp(f0, k)
	feet[1] = (feet[1] as Vector3).lerp(f1, k)
	aim_a = lerpf(aim_a, want_aim, 1.0 if delta <= 0.0 else 1.0 - exp(-26.0 * delta))
	tip = lerpf(tip, -1.42 if kind == "dead" else 0.0, 1.0 - exp((-7.0 if kind == "dead" else -30.0) * delta))
	scale = Vector2(unit * face, unit)
	rotation = tip * face
	# Lying down: lift the figure so its back, not its spine, rests on the floor.
	position = Vector2(0, -absf(tip) * 44.0 * unit)
	_apply(recoil)

func _foot(p: float, duty: float, run: float) -> Vector3:
	var back := lerpf(-84.0, -112.0, run)
	var front := lerpf(84.0, 104.0, run)
	if p < duty:
		var u := p / duty
		var heel := maxf(0.0, u - 0.6) / 0.4 * lerpf(26.0, 34.0, run) - maxf(0.0, 0.2 - u) / 0.2 * 8.0
		return Vector3(lerpf(front, back, u), 0.0, heel)
	var v := (p - duty) / (1.0 - duty)
	return _key(SWING_WALK, v).lerp(_key(SWING_RUN, v), run)

func _key(keys: Array, v: float) -> Vector3:
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if v <= float(b[0]):
			var u := (v - float(a[0])) / (float(b[0]) - float(a[0]))
			var pre: Array = keys[maxi(0, i - 1)]
			var post: Array = keys[mini(keys.size() - 1, i + 2)]
			return Vector3(a[1], a[2], a[3]).cubic_interpolate(Vector3(b[1], b[2], b[3]), Vector3(pre[1], pre[2], pre[3]), Vector3(post[1], post[2], post[3]), u)
	var last: Array = keys[keys.size() - 1]
	return Vector3(last[1], last[2], last[3])

func _apply(recoil: float) -> void:
	for i in 2:
		_leg(i, hip + Vector2(-10.0 if i == 0 else 12.0, 0.0))
	part.hips.position = hip
	part.hips.rotation = lean * 0.35
	part.torso.position = hip
	part.torso.rotation = lean
	part.head.position = hip + (spec.neck as Vector2).rotated(lean)
	part.head.rotation = lean * 0.35 + clampf(aim_a, -1.1, 0.8) * 0.5
	var shoulder: Vector2 = hip + (spec.torso[2] as Vector2).rotated(lean)
	# A steep aim would put the gun through the helmet, so push the arms forward.
	var steep := clampf(-aim_a - 0.5, 0.0, 1.1) / 1.1
	shoulder += Vector2(34.0, 10.0) * steep
	# Straight down: hold the gun out in front so it clears the knees.
	var under := clampf(aim_a - 0.9, 0.0, 0.67) / 0.67
	shoulder += Vector2(58.0, 6.0) * under
	part.arms.position = shoulder - Vector2.from_angle(aim_a) * recoil * 22.0
	part.arms.rotation = aim_a - deg_to_rad(float(spec.aim)) - recoil * 0.055

func _leg(i: int, root: Vector2) -> void:
	var f: Vector3 = feet[i]
	var tilt := deg_to_rad(f.z)
	var sole: Vector2 = spec.foot[2]
	# Heel lift pivots on the toes, so the ankle rises and moves forward with it.
	var toe := Vector2(f.x + 46.0, -f.y)
	var ankle := toe + (Vector2(-46.0, -sole.y)).rotated(tilt)
	var a: Vector2 = spec.thigh[2]
	var b: Vector2 = spec.shin[2]
	var la := a.length()
	var lb := b.length()
	var to := ankle - root
	var d := clampf(to.length(), absf(la - lb) + 4.0, la + lb - 0.5)
	var dir := to.angle()
	var bend := acos(clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0))
	var knee := root + Vector2.from_angle(dir - bend) * la
	var foot_at := root + Vector2.from_angle(dir) * d
	var shin_a := (foot_at - knee).angle()
	var thigh_a := dir - bend
	var n := str(i)
	part["thigh" + n].position = root
	part["thigh" + n].rotation = thigh_a - a.angle()
	part["shin" + n].position = knee
	part["shin" + n].rotation = shin_a - b.angle()
	part["knee" + n].position = knee
	part["knee" + n].rotation = lerp_angle(thigh_a - a.angle(), shin_a - b.angle(), 0.45)
	part["foot" + n].position = foot_at
	part["foot" + n].rotation = tilt

## Barrel tip in the parent's space.
func muzzle() -> Vector2:
	var arms: Node2D = part.arms
	return transform * (arms.position + (spec.arms[2] as Vector2).rotated(arms.rotation))

func set_flash(v: float) -> void:
	flash_mat.set_shader_parameter("flash", v)

## A frozen copy for the dash trail.
func ghost(tint: Color) -> Node2D:
	var out := Node2D.new()
	out.transform = global_transform
	for s in get_children():
		var c: Sprite2D = s.duplicate()
		c.material = null
		c.self_modulate = Color.WHITE
		out.add_child(c)
	out.modulate = tint
	return out
