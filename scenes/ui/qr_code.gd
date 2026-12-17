extends RefCounted
## Small QR encoder: version 4, error level L, up to 78 bytes. Enough for a room link.

const SIZE := 33

static func texture(text: String) -> ImageTexture:
	var m := matrix(text)
	if m.is_empty():
		return null
	var img := Image.create(SIZE + 8, SIZE + 8, false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	for y in SIZE:
		for x in SIZE:
			if m[y][x] == 1:
				img.set_pixel(x + 4, y + 4, Color.BLACK)
	return ImageTexture.create_from_image(img)

static func matrix(text: String) -> Array:
	var raw := text.to_utf8_buffer()
	if raw.size() > 78:
		return []
	var bits: Array = []
	_push(bits, 4, 4)
	_push(bits, raw.size(), 8)
	for b in raw:
		_push(bits, b, 8)
	for i in mini(4, 640 - bits.size()):
		bits.append(0)
	while bits.size() % 8 != 0:
		bits.append(0)
	var data: Array = []
	for i in range(0, bits.size(), 8):
		var v := 0
		for j in 8:
			v = v * 2 + int(bits[i + j])
		data.append(v)
	var pad := 0xEC
	while data.size() < 80:
		data.append(pad)
		pad = 0x11 if pad == 0xEC else 0xEC
	data.append_array(_check(data, 20))
	var m: Array = []
	for y in SIZE:
		var row: Array = []
		row.resize(SIZE)
		row.fill(-1)
		m.append(row)
	for at in [Vector2i(0, 0), Vector2i(SIZE - 7, 0), Vector2i(0, SIZE - 7)]:
		for dy in range(-1, 8):
			for dx in range(-1, 8):
				var p: Vector2i = at + Vector2i(dx, dy)
				if p.x < 0 or p.y < 0 or p.x >= SIZE or p.y >= SIZE:
					continue
				var ring := maxi(absi(dx - 3), absi(dy - 3))
				m[p.y][p.x] = 1 if ring == 3 or ring <= 1 else 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			m[26 + dy][26 + dx] = 0 if maxi(absi(dx), absi(dy)) == 1 else 1
	for i in range(8, SIZE - 8):
		m[6][i] = 1 - i % 2
		m[i][6] = 1 - i % 2
	m[SIZE - 8][8] = 1
	# Format: level L, mask 0.
	var fmt := 0b111011111000100
	for i in 15:
		var bit := (fmt >> i) & 1
		if i < 6:
			m[i][8] = bit
		elif i < 8:
			m[i + 1][8] = bit
		else:
			m[SIZE - 15 + i][8] = bit
		if i < 8:
			m[8][SIZE - 1 - i] = bit
		elif i == 8:
			m[8][7] = bit
		else:
			m[8][14 - i] = bit
	var n := 0
	var x := SIZE - 1
	var up := true
	while x > 0:
		if x == 6:
			x -= 1
		for k in SIZE:
			var y := SIZE - 1 - k if up else k
			for dx in 2:
				var cx := x - dx
				if m[y][cx] != -1:
					continue
				var bit := 0
				if n < data.size() * 8:
					bit = (int(data[n >> 3]) >> (7 - n % 8)) & 1
				n += 1
				m[y][cx] = bit ^ (1 if (y + cx) % 2 == 0 else 0)
		up = not up
		x -= 2
	return m

static func _push(bits: Array, v: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		bits.append((v >> i) & 1)

static func _mul(a: int, b: int) -> int:
	var r := 0
	while b > 0:
		if b & 1:
			r ^= a
		a <<= 1
		if a & 256:
			a ^= 0x11D
		b >>= 1
	return r

static func _check(data: Array, n: int) -> Array:
	var gen: Array = [1]
	var root := 1
	for i in n:
		var next: Array = []
		next.resize(gen.size() + 1)
		next.fill(0)
		for j in gen.size():
			next[j] ^= int(gen[j])
			next[j + 1] ^= _mul(gen[j], root)
		gen = next
		root = _mul(root, 2)
	var rem: Array = data.duplicate()
	for i in n:
		rem.append(0)
	for i in data.size():
		var lead := int(rem[i])
		if lead == 0:
			continue
		for j in gen.size():
			rem[i + j] ^= _mul(gen[j], lead)
	return rem.slice(data.size())
