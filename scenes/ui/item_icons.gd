extends RefCounted
## Pickup badges: one shape, one colour and one name per item. The HUD reuses the icons.

const NAMES := {"M": "步槍", "S": "散彈", "L": "雷射", "H": "追蹤飛彈", "armor": "修復裝甲"}

static func tint(code: String) -> Color:
	match code:
		"S":
			return Color(1.0, 0.5, 0.2)
		"L":
			return Color(0.3, 1.0, 0.62)
		"H":
			return Color(1.0, 0.82, 0.25)
		"armor":
			return Color(0.35, 0.82, 1.0)
	return Color(0.92, 0.93, 0.98)

static func pickup(ci: CanvasItem, code: String, at: Vector2, clock: float) -> void:
	var c := tint(code)
	var r := 16.0
	var glow := 0.5 + sin(clock * 4.0) * 0.5
	ci.draw_circle(at, r + 7.0 + glow * 3.0, Color(c, 0.16), true, -1.0, true)
	ci.draw_circle(at, r + 3.0, Color(c, 0.22), true, -1.0, true)
	ci.draw_circle(at, r, Color(0.05, 0.06, 0.08, 0.95), true, -1.0, true)
	ci.draw_arc(at, r, 0, TAU, 40, c, 2.4, true)
	icon(ci, code, at, 10.5, c)
	# Drawn at triple size and scaled down, because the camera zooms in three times.
	var font := ThemeDB.fallback_font
	var text := str(NAMES.get(code, NAMES["M"]))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	ci.draw_set_transform(at + Vector2(0, -r - 8.0), 0.0, Vector2.ONE / 3.0)
	ci.draw_rect(Rect2(-w * 0.5 - 12.0, -31.0, w + 24.0, 42.0), Color(0.03, 0.04, 0.06, 0.85))
	ci.draw_rect(Rect2(-w * 0.5 - 12.0, 8.0, w + 24.0, 4.0), c)
	ci.draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## s is half the icon's width.
static func icon(ci: CanvasItem, code: String, at: Vector2, s: float, c: Color) -> void:
	match code:
		"S":
			# Five pellets fanning out.
			var from := at + Vector2(-s * 0.95, 0)
			for i in 5:
				var d := Vector2.from_angle((i - 2) * 0.33)
				ci.draw_line(from + d * s * 0.45, from + d * s * 1.35, c, s * 0.13, true)
				ci.draw_circle(from + d * s * 1.65, s * 0.2, c, true, -1.0, true)
		"L":
			# One thick beam with a flare at the tip.
			ci.draw_line(at + Vector2(-s, 0), at + Vector2(s * 0.45, 0), Color(c, 0.45), s * 0.75, true)
			ci.draw_line(at + Vector2(-s, 0), at + Vector2(s * 0.5, 0), Color(1, 1, 1, 0.95), s * 0.26, true)
			for i in 8:
				var d2 := Vector2.from_angle(i * PI / 4.0)
				ci.draw_line(at + Vector2(s * 0.5, 0), at + Vector2(s * 0.5, 0) + d2 * s * (0.6 if i % 2 == 0 else 0.4), c, s * 0.13, true)
		"H":
			# Missile climbing to the right.
			var f := Vector2(0.82, -0.57)
			var n := Vector2(0.57, 0.82)
			ci.draw_line(at - f * s * 0.6, at + f * s * 0.45, c, s * 0.55, true)
			ci.draw_colored_polygon(PackedVector2Array([at + f * s * 1.1, at + f * s * 0.4 + n * s * 0.28, at + f * s * 0.4 - n * s * 0.28]), Color(1, 0.35, 0.2))
			for k in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([at - f * s * 0.2 + n * s * 0.25 * k, at - f * s * 0.75 + n * s * 0.7 * k, at - f * s * 0.7 + n * s * 0.2 * k]), c)
			ci.draw_line(at - f * s * 0.7, at - f * s * 1.15, Color(1, 0.55, 0.15), s * 0.3, true)
		"armor":
			# Shield with a repair cross.
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(s * 0.85, -s * 0.65), at + Vector2(s * 0.78, s * 0.2), at + Vector2(0, s), at + Vector2(-s * 0.78, s * 0.2), at + Vector2(-s * 0.85, -s * 0.65)]), c)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.14, -s * 0.5), Vector2(s * 0.28, s * 0.9)), Color(0.04, 0.08, 0.12))
			ci.draw_rect(Rect2(at + Vector2(-s * 0.45, -s * 0.19), Vector2(s * 0.9, s * 0.28)), Color(0.04, 0.08, 0.12))
		_:
			# Three rifle rounds.
			for i in 3:
				var x := (i - 1) * s * 0.62
				ci.draw_rect(Rect2(at + Vector2(x - s * 0.2, -s * 0.15), Vector2(s * 0.4, s * 0.95)), c)
				ci.draw_colored_polygon(PackedVector2Array([at + Vector2(x, -s * 0.9), at + Vector2(x + s * 0.2, -s * 0.22), at + Vector2(x - s * 0.2, -s * 0.22)]), Color(0.95, 0.68, 0.3))
