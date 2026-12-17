extends Node2D

## Stage-1 steel deck. Collision stays on the tile layers; this only draws.
var stage: Node = null
var tex: Texture2D

var accent := Color(1, 0.9, 0.62, 0.55)

func _ready() -> void:
	var id := 1
	if stage != null:
		id = int(stage.stage_id)
	var path := "res://assets/aaa/terrain_metal.png"
	if id == 2 or id == 5 or id == 10:
		path = "res://assets/aaa/terrain_lava.png"
		accent = Color(1, 0.55, 0.22, 0.65)
	elif id == 4 or id == 6 or id == 9:
		path = "res://assets/aaa/terrain_water.png"
		accent = Color(0.72, 0.9, 1, 0.6)
	elif id == 3 or id == 7 or id == 8:
		path = "res://assets/aaa/terrain_electric.png"
		accent = Color(0.7, 1, 0.72, 0.65)
	tex = load(path)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if stage == null or tex == null:
		return
	var rows: PackedStringArray = stage.rows
	var tile := 32.0
	for y in rows.size():
		var line := rows[y]
		var x := 0
		while x < line.length():
			if _top_solid(x, y):
				var w := 0
				var depth := 0
				while x + w < line.length() and _top_solid(x + w, y):
					w += 1
				depth = _depth(x, y)
				_plate(x * tile, y * tile, w * tile, depth * tile, false)
				x += w
			else:
				x += 1
	var oneway: TileMapLayer = stage.oneway
	for y in rows.size():
		var line := rows[y]
		var x := 0
		while x < line.length():
			var cell := Vector2i(x, y)
			if oneway.get_cell_source_id(cell) != -1:
				var w := 0
				while x + w < line.length() and oneway.get_cell_source_id(Vector2i(x + w, y)) != -1:
					w += 1
				_plate(x * tile, y * tile, w * tile, 14.0, true)
				x += w
			else:
				x += 1

func _top_solid(x: int, y: int) -> bool:
	var terrain: TileMapLayer = stage.terrain
	if terrain.get_cell_source_id(Vector2i(x, y)) == -1:
		return false
	if y == 0:
		return true
	return terrain.get_cell_source_id(Vector2i(x, y - 1)) == -1

func _depth(x: int, y: int) -> int:
	var terrain: TileMapLayer = stage.terrain
	var d := 0
	while y + d < stage.rows.size() and terrain.get_cell_source_id(Vector2i(x, y + d)) != -1 and d < 4:
		d += 1
	return maxi(d, 1)

func _plate(x: float, y: float, w: float, h: float, thin: bool) -> void:
	draw_rect(Rect2(x + 3.0, y + h, w, 8.0 if thin else 12.0), Color(0, 0, 0, 0.42))
	var span := 112.0 if thin else 168.0
	var face_h := h if thin else minf(h, 42.0)
	var src_h := 78.0 if thin else 220.0
	var cursor := x
	while cursor < x + w - 0.5:
		var seg := minf(span, x + w - cursor)
		var uv_w := 512.0 * (seg / span)
		draw_texture_rect_region(tex, Rect2(cursor, y, seg, face_h), Rect2(0, 0, uv_w, src_h))
		if not thin and h > face_h + 2.0:
			draw_texture_rect_region(tex, Rect2(cursor, y + face_h - 2.0, seg, h - face_h + 2.0), Rect2(0, 250, uv_w, 250))
		cursor += seg
	draw_line(Vector2(x, y + 1.2), Vector2(x + w, y + 1.2), accent, 1.6)
	draw_line(Vector2(x, y + h), Vector2(x + w, y + h), Color(0, 0, 0, 0.65), 2.0)
