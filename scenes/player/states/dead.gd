extends PlayerState

func enter(p, _prev: String) -> void:
	p.velocity = Vector2.ZERO
	AudioManager.play_sfx("sfx_die")

func tick(p, delta: float) -> String:
	var force: String = p.common(delta)
	if force == "idle":
		return "idle"
	p.velocity.y += p.GRAVITY * delta
	p.move_and_slide()
	p.anim = "dead"
	return ""
