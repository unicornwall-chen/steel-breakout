extends PlayerState

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force != "":
		return force
	p.refresh_aim()
	p.dash_left -= delta
	p.velocity = p.dash_dir * p.DASH_SPEED
	p.velocity.y += p.GRAVITY * 0.22 * delta
	p.iframes = maxf(p.iframes - delta, 0.0)
	var conv := 0.0
	if p.stage:
		conv = p.stage.conveyor_at(p.global_position)
	p.velocity.x += conv
	p.belt = conv
	p.move_and_slide()
	p.anim = "dash"
	p.spawn_afterimage()
	if p.dash_left <= 0.0:
		return "fall" if not p.is_on_floor() else "idle"
	return ""
