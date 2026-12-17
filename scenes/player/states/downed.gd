extends PlayerState

func enter(p, _prev: String) -> void:
	p.velocity = Vector2.ZERO
	AudioManager.play_sfx("sfx_die", 1.2)

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force == "dead" or force == "idle" or force == "armor_break":
		return force
	p.velocity.x = move_toward(p.velocity.x, 0.0, 800.0 * delta)
	p.velocity.y += p.GRAVITY * delta
	p.move_and_slide()
	p.anim = "downed"
	return ""
