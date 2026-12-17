extends PlayerState

func enter(p, _prev: String) -> void:
	p.set_crouched(true)

func exit(p, _nxt: String) -> void:
	p.set_crouched(false)

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force != "":
		return force
	p.refresh_aim()
	if p.want_dash():
		p.begin_dash()
		return "dash"
	if p.want_drop():
		p.begin_drop()
		return "fall"
	if p.can_stand() and p.consume_jump():
		p.begin_jump()
		return "jump"
	if not p.is_on_floor() or (not p.crouch_want and p.can_stand()):
		return "idle" if p.is_on_floor() else "fall"
	p.apply_motion(p.move_x * 0.45, delta, 1.0)
	p.anim = "crouch"
	return ""
