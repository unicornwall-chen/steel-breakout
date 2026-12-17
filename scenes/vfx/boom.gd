extends RefCounted
## Shared explosion and muzzle art (tools/gen_fx.py).

const BALL := preload("res://assets/rig/fx_fireball.png")
const GLOW := preload("res://assets/rig/fx_glow.png")
const SMOKE := preload("res://assets/aaa/smoke.png")
const MUZZLE := {
	"m": preload("res://assets/rig/fx_muzzle_m.png"),
	"s": preload("res://assets/rig/fx_muzzle_s.png"),
	"h": preload("res://assets/rig/fx_muzzle_s.png"),
	"l": preload("res://assets/rig/fx_muzzle_l.png"),
	"e": preload("res://assets/rig/fx_muzzle_m.png"),
}
const CELL := 160.0
const FRAMES := 30

## u runs 0..1 through the fireball's life; width is in world pixels.
static func ball(ci: CanvasItem, at: Vector2, width: float, u: float, turn: float, alpha: float = 1.0) -> void:
	var f := clampi(int(u * FRAMES), 0, FRAMES - 1)
	ci.draw_set_transform(at, turn, Vector2.ONE * width / CELL)
	ci.draw_texture_rect_region(BALL, Rect2(-CELL * 0.5, -CELL * 0.5, CELL, CELL), Rect2(float(f % 6) * CELL, floorf(f / 6.0) * CELL, CELL, CELL), Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func glow(ci: CanvasItem, at: Vector2, radius: float, c: Color) -> void:
	ci.draw_texture_rect(GLOW, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, c)

static func puff(ci: CanvasItem, at: Vector2, radius: float, turn: float, c: Color) -> void:
	ci.draw_set_transform(at, turn, Vector2.ONE)
	ci.draw_texture_rect(SMOKE, Rect2(-radius, -radius, radius * 2.0, radius * 2.0), false, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func flame(ci: CanvasItem, style: String, at: Vector2, aim: Vector2, length: float, cell: int, alpha: float) -> void:
	var tex: Texture2D = MUZZLE.get(style, MUZZLE.m)
	ci.draw_set_transform(at, aim.angle(), Vector2(1.0, -1.0 if cell >= 4 else 1.0) * length / 192.0)
	ci.draw_texture_rect_region(tex, Rect2(-6, -64, 192, 128), Rect2(float(cell % 4) * 192.0, 0, 192, 128), Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
