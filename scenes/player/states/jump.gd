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
	p.apply_motion(p.move_x, delta, 1.0)
	p.anim = "jump"
	if p.velocity.y > 0.0:
		return "fall"
	if p.is_on_floor():
		return "idle"
	return ""
