extends Node2D
## The half of a boss limb that was shot off: tumbles, hits the deck and lies there smoking.

const STAY := 7.0

var skin: Sprite2D
var mat: ShaderMaterial
var vel := Vector2.ZERO
var spin := 0.0
var floor_y := 416.0
var flat := 0.0
var low := 10.0
var down := false
var t := 0.0

func _process(delta: float) -> void:
	t += delta
	mat.set_shader_parameter("w_heat", maxf(0.0, 1.0 - t * 0.22))
	if not down:
		vel.y += 640.0 * delta
		position += vel * delta
		rotation += spin * delta
		if position.y + low > floor_y and vel.y > 0.0:
			position.y = floor_y - low
			if vel.y > 120.0:
				AudioManager.play_take("sfx_clank", randf_range(0.6, 0.85), 0.8)
				if get_parent().has_method("puff"):
					get_parent().puff(Vector2(position.x, floor_y))
			vel = Vector2(vel.x * 0.5, -vel.y * 0.28)
			spin *= 0.4
			down = absf(vel.y) < 30.0
	else:
		# Settle on its long side.
		rotation = lerp_angle(rotation, flat + roundf((rotation - flat) / PI) * PI, clampf(delta * 9.0, 0.0, 1.0))
	if t > STAY:
		modulate.a = 1.0 - (t - STAY)
		if t > STAY + 1.0:
			queue_free()
