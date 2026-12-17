extends RefCounted
## Vector icons for the on-screen controls, shared by the game and the help page.

const GOLD := Color(0.93, 0.78, 0.46)
const WHITE := Color(0.97, 0.95, 0.9)

static func button(ci: CanvasItem, kind: String, at: Vector2, r: float, on: bool) -> void:
	ci.draw_circle(at, r, Color(0.85, 0.5, 0.16, 0.8) if on else Color(0.04, 0.05, 0.07, 0.5), true, -1.0, true)
	ci.draw_arc(at, r, 0, TAU, 48, Color(GOLD, 1.0 if on else 0.75), maxf(1.5, r * 0.05), true)
	icon(ci, kind, at, r * 0.56, WHITE)

static func stick(ci: CanvasItem, at: Vector2, r: float, tilt: Vector2) -> void:
	ci.draw_circle(at, r, Color(0.04, 0.05, 0.07, 0.36), true, -1.0, true)
	ci.draw_arc(at, r, 0, TAU, 48, Color(GOLD, 0.6), maxf(1.5, r * 0.045), true)
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.5)
		_head(ci, at + d * r * 0.86, d, r * 0.15, Color(WHITE, 0.65))
	var knob := at + tilt * r * 0.6
	ci.draw_circle(knob, r * 0.4, Color(0.9, 0.76, 0.46, 0.62), true, -1.0, true)

static func _head(ci: CanvasItem, tip: Vector2, d: Vector2, size: float, c: Color) -> void:
	var n := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([tip, tip - d * size + n * size * 0.8, tip - d * size - n * size * 0.8]), c)

static func icon(ci: CanvasItem, kind: String, at: Vector2, s: float, c: Color) -> void:
	var w := s * 0.2
	match kind:
		"shoot":
			# Crosshair.
			ci.draw_arc(at, s * 0.68, 0, TAU, 40, c, w, true)
			ci.draw_circle(at, s * 0.17, c, true, -1.0, true)
			for i in 4:
				var d := Vector2.from_angle(i * PI * 0.5)
				ci.draw_line(at + d * s * 0.42, at + d * s * 1.05, c, w, true)
		"jump":
			# Arrow leaving the ground.
			ci.draw_line(at + Vector2(0, s * 0.5), at + Vector2(0, -s * 0.35), c, w * 1.5, true)
			_head(ci, at + Vector2(0, -s), Vector2.UP, s * 0.85, c)
			ci.draw_line(at + Vector2(-s * 0.7, s * 0.85), at + Vector2(s * 0.7, s * 0.85), c, w, true)
		"dash":
			# Double chevron with speed lines.
			for i in 2:
				var x := s * (0.02 + i * 0.52)
				ci.draw_polyline(PackedVector2Array([at + Vector2(x - s * 0.2, -s * 0.62), at + Vector2(x + s * 0.38, 0), at + Vector2(x - s * 0.2, s * 0.62)]), c, w * 1.3, true)
			for y in [-0.36, 0.0, 0.36]:
				ci.draw_line(at + Vector2(-s, s * y), at + Vector2(-s * (0.42 if y != 0.0 else 0.2), s * y), Color(c, 0.75), w * 0.8, true)
		"switch":
			# Two arrows trading places.
			for k in [1.0, -1.0]:
				var y: float = -s * 0.36 * k
				ci.draw_line(at + Vector2(-s * 0.85 * k, y), at + Vector2(s * 0.4 * k, y), c, w * 1.1, true)
				_head(ci, at + Vector2(s * 0.98 * k, y), Vector2(k, 0), s * 0.6, c)
		"lock":
			# Padlock: hold position and aim.
			ci.draw_arc(at + Vector2(0, -s * 0.18), s * 0.42, PI, TAU, 24, c, w, true)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.66, -s * 0.16), Vector2(s * 1.32, s * 0.98)), c)
			ci.draw_circle(at + Vector2(0, s * 0.24), s * 0.15, Color(0.08, 0.08, 0.1), true, -1.0, true)
			ci.draw_line(at + Vector2(0, s * 0.28), at + Vector2(0, s * 0.54), Color(0.08, 0.08, 0.1), w * 0.7, true)
		"pause":
			for k in [-1.0, 1.0]:
				ci.draw_rect(Rect2(at + Vector2(s * 0.36 * k - s * 0.17, -s * 0.66), Vector2(s * 0.34, s * 1.32)), c)
		"revive":
			ci.draw_rect(Rect2(at + Vector2(-s * 0.24, -s * 0.8), Vector2(s * 0.48, s * 1.6)), c)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.8, -s * 0.24), Vector2(s * 1.6, s * 0.48)), c)
