extends PlayerState

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force != "":
		return force
	p.refresh_aim()
	if p.crouched:
		p.set_crouched(false)
		if p.crouched:
			return "crouch"
	if p.want_dash():
		p.begin_dash()
		return "dash"
	if p.want_drop():
		p.begin_drop()
		return "fall"
	if p.consume_jump():
		p.begin_jump()
		return "jump"
	if p.crouch_want and p.is_on_floor():
		return "crouch"
	if abs(p.move_x) <= 0.18:
		return "idle"
	if not p.is_on_floor():
		return "fall"
	p.apply_motion(p.move_x, delta, 1.0)
	p.anim = "run"
	return ""
