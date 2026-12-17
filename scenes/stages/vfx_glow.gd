extends Node2D
## Light drawn on top of the effects with additive blending: muzzle flame, tracers, blast flashes.

const BOOM := preload("res://scenes/vfx/boom.gd")
const SHOT_LIGHT := {"m": Color(1, 0.62, 0.22, 0.5), "s": Color(1, 0.45, 0.14, 0.5), "l": Color(0.15, 1, 0.6, 0.6), "h": Color(1, 0.5, 0.15, 0.75), "e": Color(1, 0.16, 0.08, 0.6)}
const SHOT_SIZE := {"m": 9.0, "s": 9.0, "l": 17.0, "h": 18.0, "e": 14.0}

var stage

func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if stage == null:
		return
	for v in stage.vents:
		if v.on:
			var at := Vector2((float(v.x) + 0.5) * 32.0, (float(v.y) + 1.0) * 32.0)
			BOOM.glow(self, at + Vector2(0, -46), 74.0, Color(1, 0.42, 0.1, 0.5))
			BOOM.glow(self, at + Vector2(0, -16), 34.0, Color(1, 0.8, 0.45, 0.6))
	for s in stage.shots:
		var style := str(s.get("style", "m"))
		BOOM.glow(self, s.pos, float(SHOT_SIZE.get(style, 10.0)), SHOT_LIGHT.get(style, SHOT_LIGHT.m))
	for v in stage.vfx:
		if float(v.get("delay", 0.0)) > 0.0:
			continue
		var k := clampf(float(v.life) / maxf(0.001, float(v.max)), 0.0, 1.0)
		var at: Vector2 = v.pos
		var size := float(v.get("size", 10.0))
		match str(v.get("kind", "")):
			"muzzle":
				var style := str(v.style)
				BOOM.flame(self, style, at, v.aim, size * (0.75 + 0.25 * k), int(v.cell), 0.35 + 0.65 * k)
				BOOM.glow(self, at + (v.aim as Vector2) * size * 0.3, size * 1.25, Color(v.color, 0.42 * k))
				BOOM.glow(self, at + (v.aim as Vector2) * size * 0.1, size * 0.4, Color(1, 1, 1, 0.85 * k))
			"flash":
				BOOM.glow(self, at, size * (2.2 + (1.0 - k) * 1.6), Color(v.color, 0.9 * k))
			"fire":
				BOOM.glow(self, at, size * 3.4, Color(1, 0.45, 0.12, 0.5 * maxf(0.0, k - 0.45) / 0.55))
