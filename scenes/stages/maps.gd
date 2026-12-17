extends RefCounted
class_name StageMaps

const H := 16
const TAIL_THRONE := 72

static func build(id: int) -> PackedStringArray:
	match id:
		1:
			return _h(220, _beats_outpost())
		2:
			return _h(220, _beats_slag())
		3:
			return _h(230, _beats_train())
		4:
			return _h(210, _beats_sky())
		5:
			return _vertical()
		6:
			return _h(210, _beats_canal())
		7:
			return _h(210, _beats_storm())
		8:
			return _h(220, _beats_mine())
		9:
			return _h(200, _beats_ring())
		10:
			return _throne()
		_:
			return _h(180, _beats_outpost())

## Columns that sit behind the boss arena (stage 10's escape corridor).
static func tail(id: int) -> int:
	return TAIL_THRONE if id == 10 else 0

static func _blank(w: int, h: int) -> Array:
	var rows: Array = []
	for y in h:
		rows.append(".".repeat(w))
	return rows

static func _fill(rows: Array, x: int, y: int, w: int, h: int, ch: String) -> void:
	for yy in range(y, y + h):
		if yy < 0 or yy >= rows.size():
			continue
		var line: String = rows[yy]
		var a := clampi(x, 0, line.length())
		var b := clampi(x + w, 0, line.length())
		if b <= a:
			continue
		rows[yy] = line.substr(0, a) + ch.repeat(b - a) + line.substr(b)

static func _put(rows: Array, x: int, y: int, ch: String) -> void:
	if y < 0 or y >= rows.size():
		return
	var line: String = rows[y]
	if x < 0 or x >= line.length():
		return
	rows[y] = line.substr(0, x) + ch + line.substr(x + 1)

static func _ground(rows: Array, x: int, w: int) -> void:
	_fill(rows, x, 13, w, 3, "#")

static func _pack(rows: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for row in rows:
		out.append(row)
	return out

static func _h(content_w: int, beats: Array, arena_w: int = 36) -> PackedStringArray:
	var w := content_w + arena_w
	var rows := _blank(w, H)
	_ground(rows, 0, w)
	for b in beats:
		_beat(rows, b)
	_arena(rows, content_w)
	return _pack(rows)

static func _beat(rows: Array, b: Dictionary) -> void:
	var t := str(b.get("t", ""))
	var x := int(b.get("x", 0))
	var y := int(b.get("y", 12))
	var w := int(b.get("w", 4))
	match t:
		"spawn":
			_put(rows, x, y, str(b.get("c", "R")))
		"plat":
			_fill(rows, x, y, w, 1, "=")
		"pit":
			_fill(rows, x, 13, w, 3, ".")
		"stairs":
			var steps := int(b.get("n", 4))
			for i in steps:
				_fill(rows, x + i * 3, 12 - i, 3, 1, "=")
		"bridge":
			_fill(rows, x, 13, w, 1, "B")
			for g in b.get("gaps", []):
				_fill(rows, x + int(g[0]), 13, int(g[1]), 3, ".")
		"conv":
			_fill(rows, x, 13, w, 1, str(b.get("c", "V")))
		"bar":
			_fill(rows, x, 11, w, 1, "U")
		"vent":
			_put(rows, x, 12, "L")
		"art":
			_put(rows, x, 12, "A")
		"gate":
			_fill(rows, x, 9, 2, 4, "G")
			_fill(rows, x - 1, 6, 4, 3, "#")
		"elec":
			_fill(rows, x, 13, w, 1, "+")
		"switch":
			_put(rows, x, 12, "Z")
		"rock":
			_put(rows, x, 4, "F")
		"timed":
			_fill(rows, x, 10, 2, 3, "M")
		"move":
			_fill(rows, x, y, w, 1, "O")
		"wall":
			_fill(rows, x, int(b.get("y0", 2)), 2, int(b.get("h", 11)), "#")

static func _arena(rows: Array, ax: int) -> void:
	var w := (rows[0] as String).length()
	_ground(rows, ax, w - ax)
	for y in range(2, 13):
		_fill(rows, ax + 2, y, w - ax - 4, 1, ".")
	_fill(rows, ax, 0, w - ax, 2, "#")
	_fill(rows, w - 2, 0, 2, 13, "#")
	_fill(rows, ax, 2, 2, 8, "#")
	_put(rows, ax + 3, 12, "3")
	_put(rows, ax + 1, 12, "X")

static func _vertical() -> PackedStringArray:
	var w := 22
	var h := 86
	var rows := _blank(w, h)
	for y in h:
		_put(rows, 0, y, "#")
		_put(rows, w - 1, y, "#")
	_fill(rows, 1, 78, w - 2, 8, "#")
	_put(rows, 4, 77, "1")
	_put(rows, 8, 77, "R")
	_put(rows, 14, 77, "T")
	for i in 11:
		var y := 70 - i * 6
		if i % 2 == 0:
			_fill(rows, 2, y, 7, 1, "=" if i % 3 else "f")
			_put(rows, 4, y - 1, "R" if i % 2 == 0 else "S")
		else:
			_fill(rows, 12, y, 8, 1, "=")
			_put(rows, 15, y - 1, "D" if i % 3 == 0 else "R")
		if i % 4 == 3:
			_put(rows, 10, y - 1, "T")
	_put(rows, 6, 45, "2")
	_put(rows, 16, 28, "E")
	_put(rows, 5, 22, "C")
	# top arena
	for y in range(0, 16):
		_fill(rows, 1, y, w - 2, 1, ".")
		_put(rows, 0, y, "#")
		_put(rows, w - 1, y, "#")
	_fill(rows, 1, 0, w - 2, 2, "#")
	_fill(rows, 1, 14, w - 2, 2, "#")
	# Way in: a one-way floor over the last platform, and a step up from the lift.
	_fill(rows, 9, 14, 11, 1, "=")
	_fill(rows, 9, 15, 11, 1, ".")
	_fill(rows, 6, 18, 6, 1, "=")
	_put(rows, 4, 13, "3")
	_put(rows, 6, 13, "X")
	_put(rows, 3, 12, "K")
	return _pack(rows)

static func _beats_outpost() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "spawn", "x": 14, "y": 12, "c": "R"},
		{"t": "spawn", "x": 22, "y": 12, "c": "R"},
		{"t": "plat", "x": 18, "y": 10, "w": 8},
		{"t": "spawn", "x": 21, "y": 9, "c": "S"},
		{"t": "spawn", "x": 32, "y": 12, "c": "T"},
		{"t": "spawn", "x": 40, "y": 12, "c": "C"},
		{"t": "stairs", "x": 48, "n": 4},
		{"t": "plat", "x": 64, "y": 8, "w": 8},
		{"t": "spawn", "x": 67, "y": 7, "c": "S"},
		{"t": "spawn", "x": 76, "y": 12, "c": "T"},
		{"t": "pit", "x": 86, "w": 4},
		{"t": "plat", "x": 84, "y": 11, "w": 3},
		{"t": "plat", "x": 92, "y": 11, "w": 4},
		{"t": "spawn", "x": 98, "y": 12, "c": "R"},
		{"t": "spawn", "x": 108, "y": 12, "c": "D"},
		{"t": "spawn", "x": 116, "y": 12, "c": "T"},
		{"t": "bridge", "x": 126, "w": 42, "gaps": [[12, 3], [26, 3]]},
		{"t": "spawn", "x": 130, "y": 12, "c": "R"},
		{"t": "spawn", "x": 156, "y": 12, "c": "R"},
		{"t": "plat", "x": 172, "y": 10, "w": 8},
		{"t": "spawn", "x": 175, "y": 9, "c": "S"},
		{"t": "spawn", "x": 186, "y": 12, "c": "E"},
		{"t": "spawn", "x": 196, "y": 12, "c": "2"},
		{"t": "spawn", "x": 204, "y": 12, "c": "K"},
		{"t": "spawn", "x": 210, "y": 12, "c": "T"},
	]

static func _beats_slag() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "conv", "x": 10, "w": 18, "c": "V"},
		{"t": "spawn", "x": 16, "y": 12, "c": "R"},
		{"t": "vent", "x": 28},
		{"t": "spawn", "x": 34, "y": 12, "c": "T"},
		{"t": "plat", "x": 40, "y": 10, "w": 7},
		{"t": "spawn", "x": 43, "y": 9, "c": "S"},
		{"t": "conv", "x": 52, "w": 16, "c": "v"},
		{"t": "vent", "x": 60},
		{"t": "pit", "x": 74, "w": 4},
		{"t": "plat", "x": 72, "y": 11, "w": 3},
		{"t": "plat", "x": 80, "y": 10, "w": 5},
		{"t": "spawn", "x": 88, "y": 12, "c": "R"},
		{"t": "spawn", "x": 96, "y": 12, "c": "D"},
		{"t": "conv", "x": 104, "w": 20, "c": "V"},
		{"t": "vent", "x": 112},
		{"t": "vent", "x": 120},
		{"t": "spawn", "x": 128, "y": 12, "c": "T"},
		{"t": "spawn", "x": 136, "y": 12, "c": "2"},
		{"t": "plat", "x": 142, "y": 10, "w": 8},
		{"t": "spawn", "x": 146, "y": 9, "c": "E"},
		{"t": "spawn", "x": 156, "y": 12, "c": "C"},
		{"t": "stairs", "x": 164, "n": 3},
		{"t": "spawn", "x": 178, "y": 12, "c": "R"},
		{"t": "spawn", "x": 188, "y": 12, "c": "T"},
		{"t": "spawn", "x": 200, "y": 12, "c": "K"},
		{"t": "conv", "x": 196, "w": 14, "c": "v"},
	]

static func _beats_train() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "bar", "x": 16, "w": 6},
		{"t": "spawn", "x": 26, "y": 12, "c": "R"},
		{"t": "pit", "x": 36, "w": 3},
		{"t": "spawn", "x": 44, "y": 12, "c": "T"},
		{"t": "bar", "x": 52, "w": 8},
		{"t": "spawn", "x": 64, "y": 12, "c": "S"},
		{"t": "plat", "x": 70, "y": 10, "w": 6},
		{"t": "pit", "x": 82, "w": 4},
		{"t": "bar", "x": 90, "w": 7},
		{"t": "spawn", "x": 100, "y": 12, "c": "R"},
		{"t": "spawn", "x": 108, "y": 12, "c": "D"},
		{"t": "pit", "x": 116, "w": 3},
		{"t": "spawn", "x": 124, "y": 12, "c": "2"},
		{"t": "bar", "x": 132, "w": 10},
		{"t": "spawn", "x": 146, "y": 12, "c": "T"},
		{"t": "plat", "x": 154, "y": 10, "w": 7},
		{"t": "spawn", "x": 156, "y": 9, "c": "S"},
		{"t": "pit", "x": 168, "w": 4},
		{"t": "spawn", "x": 176, "y": 12, "c": "E"},
		{"t": "bar", "x": 184, "w": 6},
		{"t": "spawn", "x": 194, "y": 12, "c": "C"},
		{"t": "spawn", "x": 206, "y": 12, "c": "T"},
		{"t": "spawn", "x": 216, "y": 12, "c": "K"},
	]

static func _beats_sky() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "art", "x": 16},
		{"t": "art", "x": 24},
		{"t": "spawn", "x": 20, "y": 12, "c": "R"},
		{"t": "plat", "x": 30, "y": 10, "w": 8},
		{"t": "spawn", "x": 34, "y": 9, "c": "S"},
		{"t": "art", "x": 46},
		{"t": "spawn", "x": 50, "y": 12, "c": "T"},
		{"t": "pit", "x": 60, "w": 4},
		{"t": "plat", "x": 58, "y": 11, "w": 3},
		{"t": "plat", "x": 66, "y": 10, "w": 5},
		{"t": "art", "x": 74},
		{"t": "art", "x": 82},
		{"t": "spawn", "x": 88, "y": 12, "c": "D"},
		{"t": "spawn", "x": 96, "y": 12, "c": "2"},
		{"t": "stairs", "x": 104, "n": 4},
		{"t": "plat", "x": 120, "y": 8, "w": 8},
		{"t": "spawn", "x": 124, "y": 7, "c": "S"},
		{"t": "art", "x": 134},
		{"t": "spawn", "x": 142, "y": 12, "c": "T"},
		{"t": "spawn", "x": 152, "y": 12, "c": "E"},
		{"t": "art", "x": 162},
		{"t": "spawn", "x": 170, "y": 12, "c": "C"},
		{"t": "plat", "x": 178, "y": 10, "w": 7},
		{"t": "spawn", "x": 190, "y": 12, "c": "R"},
		{"t": "spawn", "x": 198, "y": 12, "c": "K"},
	]

static func _beats_canal() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "plat", "x": 14, "y": 9, "w": 6},
		{"t": "spawn", "x": 18, "y": 12, "c": "R"},
		{"t": "spawn", "x": 28, "y": 12, "c": "T"},
		{"t": "gate", "x": 40},
		{"t": "plat", "x": 48, "y": 9, "w": 6},
		{"t": "spawn", "x": 56, "y": 12, "c": "D"},
		{"t": "pit", "x": 66, "w": 5},
		{"t": "plat", "x": 64, "y": 10, "w": 4},
		{"t": "plat", "x": 74, "y": 8, "w": 6},
		{"t": "spawn", "x": 76, "y": 7, "c": "S"},
		{"t": "spawn", "x": 86, "y": 12, "c": "2"},
		{"t": "gate", "x": 98},
		{"t": "spawn", "x": 108, "y": 12, "c": "R"},
		{"t": "plat", "x": 116, "y": 9, "w": 8},
		{"t": "spawn", "x": 120, "y": 8, "c": "E"},
		{"t": "spawn", "x": 132, "y": 12, "c": "T"},
		{"t": "pit", "x": 142, "w": 4},
		{"t": "plat", "x": 140, "y": 10, "w": 4},
		{"t": "plat", "x": 150, "y": 8, "w": 6},
		{"t": "spawn", "x": 160, "y": 12, "c": "C"},
		{"t": "gate", "x": 172},
		{"t": "spawn", "x": 182, "y": 12, "c": "K"},
		{"t": "spawn", "x": 192, "y": 12, "c": "R"},
		{"t": "plat", "x": 198, "y": 10, "w": 6},
	]

static func _beats_storm() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "elec", "x": 12, "w": 10},
		{"t": "plat", "x": 14, "y": 10, "w": 6},
		{"t": "spawn", "x": 26, "y": 12, "c": "R"},
		{"t": "switch", "x": 32},
		{"t": "elec", "x": 36, "w": 12},
		{"t": "spawn", "x": 42, "y": 12, "c": "T"},
		{"t": "plat", "x": 52, "y": 10, "w": 7},
		{"t": "spawn", "x": 55, "y": 9, "c": "S"},
		{"t": "elec", "x": 64, "w": 14},
		{"t": "spawn", "x": 70, "y": 12, "c": "D"},
		{"t": "pit", "x": 82, "w": 4},
		{"t": "plat", "x": 80, "y": 11, "w": 3},
		{"t": "plat", "x": 88, "y": 10, "w": 5},
		{"t": "spawn", "x": 98, "y": 12, "c": "2"},
		{"t": "switch", "x": 104},
		{"t": "elec", "x": 108, "w": 16},
		{"t": "spawn", "x": 116, "y": 12, "c": "T"},
		{"t": "stairs", "x": 128, "n": 3},
		{"t": "spawn", "x": 142, "y": 12, "c": "E"},
		{"t": "elec", "x": 150, "w": 12},
		{"t": "spawn", "x": 164, "y": 12, "c": "C"},
		{"t": "plat", "x": 172, "y": 10, "w": 8},
		{"t": "spawn", "x": 176, "y": 9, "c": "S"},
		{"t": "spawn", "x": 188, "y": 12, "c": "K"},
		{"t": "spawn", "x": 198, "y": 12, "c": "R"},
	]

static func _beats_mine() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "rock", "x": 16},
		{"t": "rock", "x": 24},
		{"t": "spawn", "x": 20, "y": 12, "c": "R"},
		{"t": "plat", "x": 30, "y": 10, "w": 8},
		{"t": "spawn", "x": 34, "y": 9, "c": "S"},
		{"t": "timed", "x": 46},
		{"t": "plat", "x": 44, "y": 8, "w": 10},
		{"t": "spawn", "x": 58, "y": 12, "c": "T"},
		{"t": "rock", "x": 66},
		{"t": "rock", "x": 74},
		{"t": "pit", "x": 82, "w": 4},
		{"t": "plat", "x": 80, "y": 11, "w": 3},
		{"t": "plat", "x": 88, "y": 10, "w": 4},
		{"t": "spawn", "x": 96, "y": 12, "c": "2"},
		{"t": "rock", "x": 104},
		{"t": "spawn", "x": 110, "y": 12, "c": "D"},
		{"t": "timed", "x": 122},
		{"t": "plat", "x": 118, "y": 8, "w": 12},
		{"t": "spawn", "x": 132, "y": 12, "c": "E"},
		{"t": "rock", "x": 142},
		{"t": "rock", "x": 150},
		{"t": "spawn", "x": 158, "y": 12, "c": "T"},
		{"t": "spawn", "x": 168, "y": 12, "c": "C"},
		{"t": "stairs", "x": 176, "n": 3},
		{"t": "spawn", "x": 190, "y": 12, "c": "R"},
		{"t": "spawn", "x": 200, "y": 12, "c": "K"},
		{"t": "rock", "x": 208},
	]

static func _beats_ring() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "pit", "x": 16, "w": 8},
		{"t": "move", "x": 16, "y": 11, "w": 3},
		{"t": "move", "x": 22, "y": 9, "w": 3},
		{"t": "spawn", "x": 30, "y": 12, "c": "R"},
		{"t": "spawn", "x": 38, "y": 12, "c": "T"},
		{"t": "plat", "x": 46, "y": 10, "w": 6},
		{"t": "spawn", "x": 48, "y": 9, "c": "S"},
		{"t": "pit", "x": 60, "w": 10},
		{"t": "move", "x": 60, "y": 11, "w": 3},
		{"t": "move", "x": 66, "y": 8, "w": 4},
		{"t": "spawn", "x": 76, "y": 12, "c": "2"},
		{"t": "spawn", "x": 84, "y": 12, "c": "D"},
		{"t": "pit", "x": 94, "w": 9},
		{"t": "move", "x": 94, "y": 10, "w": 3},
		{"t": "move", "x": 100, "y": 8, "w": 3},
		{"t": "spawn", "x": 110, "y": 12, "c": "T"},
		{"t": "stairs", "x": 118, "n": 3},
		{"t": "spawn", "x": 132, "y": 12, "c": "E"},
		{"t": "plat", "x": 140, "y": 10, "w": 7},
		{"t": "spawn", "x": 144, "y": 9, "c": "S"},
		{"t": "spawn", "x": 154, "y": 12, "c": "C"},
		{"t": "pit", "x": 164, "w": 8},
		{"t": "move", "x": 164, "y": 11, "w": 3},
		{"t": "move", "x": 170, "y": 9, "w": 3},
		{"t": "spawn", "x": 180, "y": 12, "c": "K"},
		{"t": "spawn", "x": 190, "y": 12, "c": "R"},
	]

static func _throne() -> PackedStringArray:
	var rows_p := _h(190, _beats_throne(), 36)
	var extra := TAIL_THRONE
	var out := PackedStringArray()
	for y in rows_p.size():
		var add := ".".repeat(extra)
		if y >= 13:
			add = "#".repeat(extra)
		if y == 11:
			add = ""
			for x in extra:
				add += "U" if x > 8 and x < 18 else "."
		if y == 12:
			add = ".".repeat(extra)
			# exit and a few rock columns encoded later by replacing
		out.append(String(rows_p[y]) + add)
	# mutable tail edits
	var mutable: Array = []
	for row in out:
		mutable.append(row)
	var base := (mutable[0] as String).length() - extra
	_put(mutable, base + 8, 12, "R")
	_put(mutable, base + 16, 4, "F")
	_put(mutable, base + 28, 4, "F")
	_put(mutable, base + 40, 4, "F")
	_fill(mutable, base + 20, 13, 10, 1, "B")
	_put(mutable, base + 34, 12, "C")
	_put(mutable, base + extra - 4, 12, "Q")
	_fill(mutable, base, 2, 2, 11, "#")
	return _pack(mutable)

static func _beats_throne() -> Array:
	return [
		{"t": "spawn", "x": 4, "y": 12, "c": "1"},
		{"t": "spawn", "x": 14, "y": 12, "c": "R"},
		{"t": "spawn", "x": 24, "y": 12, "c": "T"},
		{"t": "plat", "x": 32, "y": 10, "w": 7},
		{"t": "spawn", "x": 35, "y": 9, "c": "S"},
		{"t": "gate", "x": 48},
		{"t": "spawn", "x": 58, "y": 12, "c": "D"},
		{"t": "gate", "x": 70},
		{"t": "plat", "x": 78, "y": 10, "w": 8},
		{"t": "spawn", "x": 82, "y": 9, "c": "E"},
		{"t": "spawn", "x": 94, "y": 12, "c": "2"},
		{"t": "gate", "x": 106},
		{"t": "spawn", "x": 116, "y": 12, "c": "T"},
		{"t": "stairs", "x": 124, "n": 3},
		{"t": "spawn", "x": 140, "y": 12, "c": "R"},
		{"t": "spawn", "x": 150, "y": 12, "c": "C"},
		{"t": "spawn", "x": 160, "y": 12, "c": "K"},
		{"t": "plat", "x": 168, "y": 10, "w": 6},
		{"t": "spawn", "x": 178, "y": 12, "c": "T"},
		# escape corridor sits after the arena; markers are placed by stage on boss clear
	]
