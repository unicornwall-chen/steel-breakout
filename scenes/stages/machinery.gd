extends Node2D
## Working parts of the floor: conveyor belts with turning rollers, and the slag vents.

const BOOM := preload("res://scenes/vfx/boom.gd")
const T := 32.0
const STEEL := Color(0.21, 0.2, 0.2)
const DARK := Color(0.07, 0.065, 0.065)

var stage
var runs: Array = []

func _ready() -> void:
	z_index = 1
	# Join neighbouring belt tiles into whole conveyors.
	var cells: Array = stage.conveyors.keys()
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in cells:
		var v := float(stage.conveyors[c])
		if not runs.is_empty():
			var r: Dictionary = runs[-1]
			if r.y == c.y and r.x + r.n == c.x and r.v == v:
				r.n += 1
				continue
		runs.append({"x": c.x, "y": c.y, "n": 1, "v": v})

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var view: Vector2 = stage._view()
	var left: float = stage.cam.global_position.x - view.x * 0.5 - 40.0
	var right := left + view.x + 80.0
	for r in runs:
		_belt(r, left, right)
	for v in stage.vents:
		var x := (float(v.x) + 0.5) * T
		if x > left and x < right:
			_vent(v, Vector2(x, (float(v.y) + 1.0) * T))

func _belt(r: Dictionary, left: float, right: float) -> void:
	var x0 := float(r.x) * T
	var x1 := x0 + float(r.n) * T
	if x1 < left or x0 > right:
		return
	var y := float(r.y) * T
	var dir := signf(float(r.v))
	var gone := float(stage.clock) * float(r.v)
	var a := maxf(x0, left - 40.0)
	var b := minf(x1, right + 40.0)
	# Open frame, so the rollers can be seen at work.
	draw_rect(Rect2(x0, y, x1 - x0, 31.0), DARK)
	var r1 := 8.6
	var gap := 22.0
	var k := ceili((a - x0 - 14.0) / gap)
	while x0 + 14.0 + k * gap < b - 4.0:
		if k >= 0:
			_roller(Vector2(x0 + 14.0 + k * gap, y + 15.0), r1, gone / r1 + k * 0.7)
		k += 1
	_rail(a, b, y + 25.0, dir, gone)
	# Belt: carrying side on top, return side below, cleats running opposite ways.
	draw_rect(Rect2(x0, y - 1.0, x1 - x0, 6.0), Color(0.15, 0.14, 0.135))
	draw_rect(Rect2(x0, y + 22.5, x1 - x0, 3.0), Color(0.12, 0.11, 0.11))
	draw_line(Vector2(a, y - 1.0), Vector2(b, y - 1.0), Color(0.5, 0.44, 0.38), 1.0)
	var pitch := 13.0
	var x := a - fposmod(a - x0 - gone, pitch)
	while x < b:
		if x > x0 + 2.0 and x < x1 - 3.0:
			draw_colored_polygon(PackedVector2Array([Vector2(x - 3.4, y + 4.5), Vector2(x - 2.2, y - 3.2), Vector2(x + 2.2, y - 3.2), Vector2(x + 3.4, y + 4.5)]), Color(0.32, 0.29, 0.27))
			draw_line(Vector2(x - 2.2, y - 3.2), Vector2(x + 2.2, y - 3.2), Color(0.86, 0.66, 0.36), 1.1)
		x += pitch
	x = a - fposmod(a - x0 + gone, pitch)
	while x < b:
		if x > x0 + 2.0 and x < x1 - 3.0:
			draw_rect(Rect2(x - 2.0, y + 24.5, 4.0, 2.6), Color(0.26, 0.24, 0.23))
		x += pitch
	for e in [x0 + 11.0, x1 - 11.0]:
		if e > left - 20.0 and e < right + 20.0:
			_drum(Vector2(e, y + 11.5), 13.0, gone / 13.0)

func _roller(at: Vector2, r: float, turn: float) -> void:
	draw_circle(at, r, Color(0.3, 0.28, 0.27), true, -1.0, true)
	draw_circle(at, r * 0.78, Color(0.17, 0.16, 0.16), true, -1.0, true)
	for i in 3:
		var d := Vector2.from_angle(turn + i * TAU / 3.0)
		draw_line(at - d * r * 0.1, at + d * r * 0.86, Color(0.58, 0.53, 0.48), 2.2, true)
	draw_arc(at, r * 0.93, -2.6, -0.7, 12, Color(0.75, 0.66, 0.56, 0.8), 1.1, true)
	draw_circle(at, r * 0.26, Color(0.68, 0.5, 0.26), true, -1.0, true)

func _drum(at: Vector2, r: float, turn: float) -> void:
	draw_circle(at, r, Color(0.13, 0.125, 0.12), true, -1.0, true)
	draw_circle(at, r * 0.84, STEEL.lightened(0.1), true, -1.0, true)
	for i in 5:
		var d := Vector2.from_angle(turn + i * TAU / 5.0)
		draw_circle(at + d * r * 0.52, r * 0.17, DARK, true, -1.0, true)
	draw_arc(at, r * 0.84, 0, TAU, 28, Color(0.66, 0.55, 0.42), 1.4, true)
	draw_circle(at, r * 0.24, Color(0.85, 0.62, 0.3), true, -1.0, true)
	# One bright mark on the rim, so the turning is easy to read.
	var m := Vector2.from_angle(turn)
	draw_line(at + m * r * 0.66, at + m * r * 0.98, Color(1, 0.76, 0.3), 2.4, true)

## Lamps on the frame chase along the way the belt carries you.
func _rail(a: float, b: float, y: float, dir: float, gone: float) -> void:
	draw_rect(Rect2(a, y + 2.0, b - a, 5.0), STEEL)
	var x := ceilf(a / 24.0) * 24.0
	while x < b:
		var lit := fposmod(x * dir * 0.0139 - absf(gone) * 0.02, 1.0)
		var c := Color(1, 0.7, 0.2).lerp(Color(0.36, 0.26, 0.14), clampf(lit * 1.6, 0.0, 1.0))
		draw_colored_polygon(PackedVector2Array([Vector2(x + 4.5 * dir, y + 4.5), Vector2(x - 3.0 * dir, y + 1.6), Vector2(x - 3.0 * dir, y + 7.4)]), c)
		x += 24.0

func _vent(v: Dictionary, at: Vector2) -> void:
	var heat := 1.0 if v.on else clampf(1.0 - float(v.t) / 0.7, 0.0, 1.0)
	var hot := Color(0.2, 0.15, 0.13).lerp(Color(1, 0.36, 0.08), heat)
	# Burner head bolted to the floor.
	draw_colored_polygon(PackedVector2Array([at + Vector2(-25, 3), at + Vector2(-19, -5), at + Vector2(19, -5), at + Vector2(25, 3)]), Color(0.2, 0.185, 0.18))
	draw_line(at + Vector2(-19, -5), at + Vector2(19, -5), Color(0.6, 0.5, 0.4), 1.2)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-15, -5), at + Vector2(-11, -12), at + Vector2(11, -12), at + Vector2(15, -5)]), Color(0.28, 0.25, 0.24))
	for i in 3:
		draw_rect(Rect2(at + Vector2(-9.5 + i * 7.0, -13), Vector2(5, 5)), hot)
	for k in [-21.0, 21.0]:
		draw_circle(at + Vector2(k, -0.5), 1.7, Color(0.6, 0.52, 0.44), true, -1.0, true)
	for i in 5:
		# Hazard stripes along the base plate.
		draw_colored_polygon(PackedVector2Array([at + Vector2(-23 + i * 9.6, 8), at + Vector2(-19 + i * 9.6, 3), at + Vector2(-14.5 + i * 9.6, 3), at + Vector2(-18.5 + i * 9.6, 8)]), Color(1, 0.75, 0.15) if i % 2 == 0 else Color(0.1, 0.1, 0.1))
	if not v.on and heat > 0.0:
		# About to fire: warning sign above the nozzle.
		var s := at + Vector2(0, -44.0 - sin(heat * PI) * 3.0)
		draw_colored_polygon(PackedVector2Array([s + Vector2(0, -13), s + Vector2(14, 11), s + Vector2(-14, 11)]), Color(0.06, 0.05, 0.04, 0.9 * heat))
		draw_colored_polygon(PackedVector2Array([s + Vector2(0, -10), s + Vector2(11.3, 9.3), s + Vector2(-11.3, 9.3)]), Color(1, 0.76, 0.12, heat))
		draw_line(s + Vector2(0, -3.5), s + Vector2(0, 3.2), Color(0.1, 0.06, 0.02, heat), 2.8)
		draw_circle(s + Vector2(0, 6.6), 1.6, Color(0.1, 0.06, 0.02, heat))
