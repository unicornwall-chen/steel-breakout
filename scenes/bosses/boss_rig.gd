extends Node2D
## Moves the pieces cut by tools/gen_boss.py. Works in the painting's pixel space;
## the owner sets position and scale so the painting lands where the still image used to.

const DATA := preload("res://scenes/bosses/boss_rig_data.gd")
## Which piece carries each weapon part, so its hit box and muzzle travel with it.
const CARRIER := {
	1: {"gun": "gun", "pod": "pod", "gun2": "gun2"},
	2: {"clawL": "clawL", "clawR": "clawR", "cannon": "cannon", "core": "tail3"},
	3: {"ram": "ram", "side": "side", "aa": "aa"},
	4: {"ringL": "barrel", "ringR": "barrel", "shield": "barrel"},
	5: {"arm1": "arm1", "arm2": "arm2", "arm3": "arm3", "arm4": "leg2"},
	6: {"drill": "drill"},
	7: {"armL": "armL", "armR": "armR"},
	8: {"jaw": "jawU", "laser": "laser"},
	9: {"shL": "shL", "shR": "shR", "blade": "blade"},
	10: {"armL": "armL", "armR": "armR", "wing": "wingL"},
}
const STEP := {1: 92.0, 2: 80.0, 7: 110.0, 9: 110.0}
const GAIT := {"a": 0.0, "b": 0.5, "c": 0.62, "d": 0.12, "e": 0.8}
const LIFT := {1: 34.0, 2: 30.0, 7: 46.0, 9: 46.0}

var id := 1
var node := {}
var row := {}
var rest := {}
var wheels: Array[Sprite2D] = []
var mat: ShaderMaterial
var t := 0.0
var walk := 0.0
var roll := 0.0
var stride := 0.0
var strike := {}
var wind_id := ""
var wind_k := 0.0
var aim_a := 0.0
var body_shift := Vector2.ZERO
var body_tilt := 0.0

func setup(boss_id: int) -> void:
	id = boss_id
	var tex: Texture2D = load("res://assets/rig/boss_%02d.png" % id)
	mat = ShaderMaterial.new()
	mat.shader = load("res://scenes/vfx/hit_flash.gdshader")
	for r in DATA.PIECES[id]:
		var n := str(r[0])
		if n == "wheel":
			for at in DATA.WHEELS:
				wheels.append(_sprite(tex, r, at))
			continue
		var s := _sprite(tex, r, r[2])
		node[n] = s
		row[n] = r
		rest[n] = r[2]
	if id == 6:
		node.drill.material = _moving("drill", node.drill, tex)
	if id == 8:
		node.body.material = _moving("worm", node.body, tex)

func _sprite(tex: Texture2D, r: Array, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.region_enabled = true
	s.region_rect = r[1]
	s.centered = false
	s.offset = -(r[3] as Vector2) * DATA.K
	s.scale = Vector2.ONE / DATA.K
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.material = mat
	add_child(s)
	return s

func _moving(kind: String, s: Sprite2D, tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/vfx/boss_%s.gdshader" % kind)
	var size := Vector2(tex.get_size())
	m.set_shader_parameter("region", Vector4(s.region_rect.position.x / size.x, s.region_rect.position.y / size.y, s.region_rect.size.x / size.x, s.region_rect.size.y / size.y))
	return m

## moved is ground travel in painting pixels since last frame; aim points at the player.
func pose(delta: float, moved: float, aim: Vector2, winding: String, wind: float, rage: bool, broken: Dictionary) -> void:
	var pace := 1.35 if rage else 1.0
	t += delta * pace
	stride = lerpf(stride, clampf(absf(moved) / maxf(delta, 0.001) / 90.0, 0.0, 1.0), clampf(delta * 6.0, 0.0, 1.0))
	roll += moved / 45.0
	walk = fposmod(walk - moved / (float(STEP.get(id, 100.0)) * 2.0), 1.0)
	wind_id = winding
	wind_k = lerpf(wind_k, wind, clampf(delta * 14.0, 0.0, 1.0))
	for k in strike.keys():
		strike[k] = maxf(0.0, float(strike[k]) - delta * 2.6)
	# Angle away from straight left, positive when the player is lower.
	var want := clampf(wrapf(PI - aim.angle(), -PI, PI), -0.9, 0.9) if aim.length() > 0.1 else 0.0
	aim_a = lerp_angle(aim_a, want, clampf(delta * 4.0, 0.0, 1.0))
	body_shift = Vector2.ZERO
	body_tilt = 0.0
	match id:
		1:
			_walker(7.0)
			_gun("gun", 0.42, 26.0)
			_gun("pod", 0.3, 18.0)
			_gun("gun2", 0.22, 22.0)
		2:
			_walker(7.0)
			_gun("cannon", 0.42, 24.0)
			_claw("clawL", 0.0)
			_claw("clawR", 1.4)
			var lash := _hit("core")
			var coil := _cock("core")
			_put("tail1", sin(t * 1.5) * 0.07 + coil * 0.14 - lash * 0.2)
			_chain("tail2", sin(t * 1.5 - 0.7) * 0.1 + coil * 0.18 - lash * 0.3)
			_chain("tail3", sin(t * 1.5 - 1.4) * 0.13 + coil * 0.2 - lash * 0.4)
		3:
			body_shift = Vector2(0, sin(t * 21.0) * 1.6 * stride + sin(t * 2.4) * 1.5)
			_rest_body()
			for w in wheels:
				w.rotation = roll
			node.rod.position = (rest.rod as Vector2) + Vector2.from_angle(roll) * 15.0
			_gun("aa", 0.5, 22.0)
			_gun("ram", 0.0, 44.0)
			_gun("side", 0.16, 20.0)
		4:
			body_shift = Vector2(_hit("") * 5.0, sin(t * 1.4) * 1.5)
			_rest_body()
			var kick := maxf(_hit("ringL"), maxf(_hit("ringR"), _hit("shield")))
			var a := clampf(-aim_a * 0.55, -0.34, 0.1) + sin(t * 0.8) * 0.035
			_put("barrel", a, Vector2(0.95, 0.3) * kick * 46.0)
		5:
			body_shift = Vector2(sin(t * 1.1) * 8.0, sin(t * 2.2) * 7.0)
			body_tilt = sin(t * 1.1) * 0.035
			_rest_body()
			for q in [["arm1", "arm1u", 0.0], ["arm3", "arm3u", 1.6], ["arm2", "arm2u", 3.1]]:
				var side := -1.0 if q[0] == "arm2" else 1.0
				var up := (sin(t * 1.9 + float(q[2])) * 0.13 + _cock(q[0]) * 0.42 - _hit(q[0]) * 0.5) * side
				_put(q[1], up)
				_chain(q[0], up * 0.9 + sin(t * 1.9 + float(q[2]) - 0.8) * 0.12 * side)
			_put("leg1", sin(t * 1.9 + 0.6) * 0.1)
			_put("leg2", sin(t * 1.9 + 2.4) * 0.1 + _cock("arm4") * 0.25 - _hit("arm4") * 0.4)
			_put("spike", sin(t * 2.6) * 0.08)
			for q in [["flameA", 0.0], ["flameB", 2.0]]:
				var f := 0.86 + 0.14 * sin(t * 23.0 + float(q[1])) + 0.1 * sin(t * 37.0) + _cock("nozzle") * 0.4
				_put(q[0], sin(t * 17.0 + float(q[1])) * 0.05)
				node[q[0]].scale = Vector2(f, f) / DATA.K
				node[q[0]].visible = not broken.has("nozzle")
		6:
			body_shift = Vector2(0, sin(t * 1.6) * 10.0)
			body_tilt = sin(t * 1.6 + 0.8) * 0.045 + _cock("drill") * 0.05
			_rest_body()
			var dig := _hit("drill") * 26.0 - _cock("drill") * 14.0
			_put("drill", 0.0, Vector2(-dig, 0))
			node.drill.material.set_shader_parameter("turn", t * (9.0 if broken.has("drill") else 26.0) * 0.5)
			_put("prop", 0.0)
			node.prop.scale = Vector2(1.0, cos(t * 19.0)) / DATA.K
		7:
			_walker(10.0)
			body_tilt = sin(walk * TAU) * 0.02 * stride
			_put("armL", sin(t * 1.5) * 0.06 + _cock("armL") * 0.26 - _hit("armL") * 0.3, Vector2(-34.0, 0) * _hit("armL"))
			_put("armR", sin(t * 1.5 + 2.0) * 0.05 + _cock("armR") * 0.22 - _hit("armR") * 0.26, Vector2(-30.0, 0) * _hit("armR"))
		8:
			body_shift = Vector2(sin(t * 2.0) * 3.0, 0)
			_rest_body()
			node.body.material.set_shader_parameter("time_at", t)
			node.body.material.set_shader_parameter("amount", 0.5 + stride * 0.5)
			var bite := 0.12 + absf(sin(t * 2.6)) * 0.1 + _cock("jaw") * 0.24 - _hit("jaw") * 0.3
			var heave := Vector2(0, sin(t * 3.0 - 0.6) * 4.0)
			_put("jawU", maxf(-0.04, bite), heave)
			_put("jawD", -maxf(-0.04, bite), heave)
			_gun("laser", 0.5, 20.0)
			node.laser.position.y += sin(t * 3.0 - 3.6) * 5.0
		9:
			_walker(10.0)
			body_tilt = sin(walk * TAU) * 0.018 * stride
			var slash := _cock("blade") * 0.75 - _hit("blade") * 0.55
			_put("blade", sin(t * 1.4) * 0.05 + slash)
			_put("armR", sin(t * 1.4 + 1.8) * 0.05 + slash * 0.55)
			_gun("shL", 0.25, 22.0)
			_gun("shR", 0.25, 22.0)
			_put("head", clampf(-aim_a, -0.25, 0.2) * 0.6 + sin(t * 1.1) * 0.02)
		10:
			body_tilt = sin(t * 0.9) * 0.03
			_rest_body()
			var flap := sin(t * 3.4) * 0.16 + _cock("wing") * 0.3 - _hit("wing") * 0.35
			_put("wingL", flap)
			_put("wingR", -flap)
			_put("armL", sin(t * 1.6) * 0.08 + _cock("armL") * 0.2, Vector2(1, 0) * (_cock("armL") * 40.0 - _hit("armL") * 80.0))
			_put("armR", sin(t * 1.6 + 2.2) * 0.08 - _cock("armR") * 0.2, Vector2(1, -0.3) * (_cock("armR") * 40.0 - _hit("armR") * 80.0))
	# Wrecked weapons hang dark.
	for part in CARRIER[id].keys():
		var n := str(CARRIER[id][part])
		if broken.has(part) and not (id == 4 or n == "tail3"):
			node[n].self_modulate = Color(0.42, 0.38, 0.36)
			if n == "arm1" or n == "arm2" or n == "arm3":
				node[n + "u"].self_modulate = Color(0.55, 0.5, 0.48)
			if part == "wing":
				node.wingR.self_modulate = Color(0.42, 0.38, 0.36)

func fired(part: String) -> void:
	strike[part] = 1.0

func _hit(part: String) -> float:
	var v := float(strike.get(part, 0.0))
	return v * v

func _cock(part: String) -> float:
	return wind_k if wind_id == part else 0.0

func _body_xf() -> Transform2D:
	var mid := Vector2(530, 330)
	return Transform2D(body_tilt, mid + body_shift) * Transform2D(0.0, -mid)

func _rest_body() -> void:
	var xf := _body_xf()
	node.body.position = xf.origin
	node.body.rotation = body_tilt

func _put(n: String, a: float, shift: Vector2 = Vector2.ZERO) -> void:
	node[n].position = _body_xf() * ((rest[n] as Vector2) + shift)
	node[n].rotation = body_tilt + a

## Hang a piece off the end of its parent.
func _chain(n: String, a: float) -> void:
	var up: Node2D = node[row[n][4]]
	node[n].position = up.position + ((rest[n] as Vector2) - (rest[row[n][4]] as Vector2)).rotated(up.rotation)
	node[n].rotation = up.rotation + a

## Turret: tracks the player and kicks back when it fires.
func _gun(part: String, follow: float, kick: float) -> void:
	var n := str(CARRIER[id][part])
	_put(n, clampf(-aim_a * follow, -0.4, 0.3) + sin(t * 1.3 + float(n.length())) * 0.02, Vector2(_hit(part) * kick, 0))

func _claw(n: String, shift: float) -> void:
	_put(n, sin(t * 1.7 + shift) * 0.07 + _cock(n) * 0.5 - _hit(n) * 0.34, Vector2(-30, 0) * _hit(n))

## Legs: feet stay planted while the body passes over them, then swing forward.
func _walker(bounce: float) -> void:
	var step := float(STEP[id])
	body_shift = Vector2(0, -absf(sin(walk * TAU)) * bounce * stride + sin(t * 1.7) * 2.5)
	_rest_body()
	for k in ["a", "b", "c", "d", "e"]:
		if not node.has(k + "s"):
			continue
		var p := fposmod(walk + float(GAIT[k]), 1.0)
		var x := 0.0
		var y := 0.0
		if p < 0.6:
			x = lerpf(-0.5, 0.5, p / 0.6)
		else:
			var u := (p - 0.6) / 0.4
			x = lerpf(0.5, -0.5, u * u * (3.0 - 2.0 * u))
			y = sin(u * PI)
		var ankle := (rest[k + "f"] as Vector2) + Vector2(x * step * 1.2, -y * float(LIFT[id])) * stride
		var hip := _body_xf() * (rest[k + "s"] as Vector2)
		var arm: Vector2 = row[k + "s"][5]
		var to := ankle - hip
		var s: Sprite2D = node[k + "s"]
		s.position = hip
		s.rotation = to.angle() - arm.angle()
		node[k + "f"].position = ankle
		node[k + "f"].rotation = -y * 0.1 * stride

## Where a spot on the painting has moved to, following the piece that carries that part.
func follow(part: String, at: Vector2) -> Vector2:
	var n := str(CARRIER[id].get(part, "body"))
	if n == "body":
		return _body_xf() * at
	var s: Node2D = node[n]
	return s.position + (at - (rest[n] as Vector2)).rotated(s.rotation)

func set_flash(v: float) -> void:
	mat.set_shader_parameter("flash", v)
	if id == 6:
		node.drill.material.set_shader_parameter("flash", v)
	if id == 8:
		node.body.material.set_shader_parameter("flash", v)
