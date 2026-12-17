extends Node

func update(p) -> void:
	var v := InputConfig.move_vector()
	var lock := InputConfig.held("lock_aim")
	var left := v.x < -0.28
	var right := v.x > 0.28
	var up := v.y < -0.28
	var down := v.y > 0.28
	# Snap to the nearest of eight directions, so a thumb that is only roughly upright still counts as straight up.
	if absf(v.x) < absf(v.y) * 0.414:
		left = false
		right = false
	elif absf(v.y) < absf(v.x) * 0.414:
		up = false
		down = false
	if lock:
		p.lock_aim = true
		var ax := 0.0
		var ay := 0.0
		if left:
			ax = -1.0
		elif right:
			ax = 1.0
		if up:
			ay = -1.0
		elif down:
			ay = 1.0
		if ax == 0.0 and ay == 0.0:
			ax = float(p.face)
		p.aim = _q(Vector2(ax, ay))
		p.move_x = 0.0
		p.crouch_want = false
		if ax != 0.0:
			p.face = int(sign(ax))
		return
	p.lock_aim = false
	p.move_x = clampf(v.x, -1.0, 1.0) if left or right else 0.0
	p.crouch_want = down and p.is_on_floor()
	var ax2 := 0.0
	var ay2 := 0.0
	if left:
		ax2 = -1.0
	elif right:
		ax2 = 1.0
	elif up or (down and not p.is_on_floor()):
		# Up or down on its own: fire straight along the vertical.
		ax2 = 0.0
	else:
		ax2 = float(p.face)
	if up:
		ay2 = -1.0
	elif down and not p.is_on_floor():
		ay2 = 1.0
	if p.crouch_want:
		ay2 = 0.0
	p.aim = _q(Vector2(ax2, ay2))
	if ax2 != 0.0:
		p.face = int(sign(ax2))

func _q(v: Vector2) -> Vector2:
	if v.length() < 0.01:
		return Vector2.RIGHT
	var step := PI / 4.0
	var a: float = round(v.angle() / step) * step
	return Vector2.from_angle(a)
