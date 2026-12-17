extends PlayerState

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force != "":
		return force
	p.refresh_aim()
	if p.crouched:
		p.set_crouched(false)
	if p.want_dash():
		p.begin_dash()
		return "dash"
	if p.consume_jump():
		p.begin_jump()
		return "jump"
	p.apply_motion(p.move_x, delta, 1.0)
	p.anim = "fall"
	if p.is_on_floor():
		return "crouch" if p.crouch_want else "idle"
	return ""
