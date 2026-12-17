extends PlayerState

var left := 0.28

func enter(p, _prev: String) -> void:
	left = 0.28
	p.velocity.x *= 0.2
	if p.stage:
		p.stage.vfx_burst(p.global_position + Vector2(0, -16), Color(0.7, 0.9, 1.0))
	AudioManager.play_sfx("sfx_armor")

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force == "dead" or force == "downed":
		return force
	left -= delta
	p.invuln = maxf(p.invuln, left)
	p.apply_motion(p.move_x * 0.35, delta, 0.45)
	p.anim = "armor_break"
	if left <= 0.0:
		return "fall" if not p.is_on_floor() else "idle"
	return ""
