extends Node2D

@export var stage_id := 1

const TILE := 32.0
const EYE_Y := 308.0
const ITEMS := preload("res://scenes/ui/item_icons.gd")
## Seconds a player can stay under water before the armour takes a hit.
const SOAK_MAX := 2.0
const REVIVE_TIME := 1.6

var info: Dictionary = {}
var map_w := 16
var map_h := 16
var rows: PackedStringArray = PackedStringArray()
var players: Array = []
var enemies: Array = []
var shots: Array = []
var items: Array = []
var vfx: Array = []
var warns: Array = []
var checkpoint := Vector2(96, 400)
var checkpoints: Array = []
var boss: Node2D = null
var boss_started := false
var boss_done := false
var dying := false
var cam_lock := false
var locked := false
var clock := 0.0
var snap_t := 0.0
var combo_mark := 0
var escape_t := -1.0
var exit_at := Vector2.ZERO
var have_exit := false
var vertical := false
var scroll_y := 0.0
var start_scroll := 0.0
var water_y := 480.0
var polarity := 0
var elec_hot := false
var gate_open := true
var finished := false
var cam: Camera2D
var terrain: TileMapLayer
var oneway: TileMapLayer
var entities: Node2D
var hazards: Node2D
var dialogue: Node
var hud: Node
var touch: Node
var bridges := {}
var conveyors := {}
var electric := {}
var crumble := {}
var vents: Array = []
var arts: Array = []
var rocks: Array = []
var switches: Array = []
var gates: Array = []
var timed: Array = []
var movers: Array = []
var bridge_jobs: Array = []
var bars: Array = []
var next_item := 1
var next_shot := 1
var shot_gate := {}
var shake := 0.0
var kick := Vector2.ZERO
var hurt_flash := 0.0
var banner := 3.2
var hitstop := 0.0
var fx_seeded := -1
var fx_node: Node2D
var atmos: Node2D
var plates: Array = []
var water_node: Polygon2D
var elev: AnimatableBody2D
var bullet_tex: Texture2D
var tel_tex: Texture2D
var exp_tex: Texture2D
var local_player = null
var switch_lock := {}
## Co-op: everyone loads and reads the briefing first, then the stage starts for all at once.
var waiting := false
var ready_ids := {}
var send_t := 0.0
var toast := ""
var toast_t := 0.0

func _ready() -> void:
	add_to_group("stage_root")
	NetworkManager.net_notice.connect(say)
	if stage_id <= 0:
		stage_id = GameManager.stage_index
	info = StageCatalog.stage(stage_id)
	vertical = str(info.scroll) == "vertical"
	_textures()
	_nodes()
	_tileset()
	_paint()
	_backdrop()
	_stage_props()
	var machines = preload("res://scenes/stages/machinery.gd").new()
	machines.stage = self
	add_child(machines)
	_actors()
	_camera()
	AudioManager.play_music(str(info.music))
	if ResourceLoader.exists("res://assets/aaa/terrain_metal.png"):
		terrain.visible = false
		oneway.visible = false
		var deck = preload("res://scenes/stages/metal_deck.gd").new()
		deck.stage = self
		deck.name = "MetalDeck"
		add_child(deck)
	if GameManager.demo_boss:
		_skip_to_boss()
	elif GameManager.demo_combat:
		_skip_to_fight()
	else:
		_open_brief()

func _textures() -> void:
	bullet_tex = load("res://assets/sprites/bullets.png")
	tel_tex = load("res://assets/sprites/telegraph.png")
	exp_tex = load("res://assets/sprites/explosion.png")

func _nodes() -> void:
	var bg := Node2D.new()
	bg.name = "Background"
	bg.z_index = -10
	add_child(bg)
	terrain = TileMapLayer.new()
	terrain.name = "Terrain"
	add_child(terrain)
	oneway = TileMapLayer.new()
	oneway.name = "OneWayPlatforms"
	add_child(oneway)
	hazards = Node2D.new()
	hazards.name = "Hazards"
	add_child(hazards)
	entities = Node2D.new()
	entities.name = "Entities"
	add_child(entities)
	var shots_n := Node2D.new()
	shots_n.name = "ProjectilePool"
	add_child(shots_n)
	var vfx_n = preload("res://scenes/stages/vfx_layer.gd").new()
	vfx_n.name = "VfxPool"
	vfx_n.stage = self
	vfx_n.z_index = 8
	vfx_n.z_as_relative = false
	add_child(vfx_n)
	fx_node = vfx_n
	var glow_n = preload("res://scenes/stages/vfx_glow.gd").new()
	glow_n.stage = self
	vfx_n.add_child(glow_n)
	cam = Camera2D.new()
	cam.name = "CoopCamera2D"
	cam.enabled = true
	cam.zoom = Vector2(3, 3)
	add_child(cam)
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HudCanvasLayer"
	add_child(hud_layer)
	hud = preload("res://scenes/ui/hud.gd").new()
	hud.name = "Hud"
	hud_layer.add_child(hud)
	var touch_layer := CanvasLayer.new()
	touch_layer.name = "TouchControlsLayer"
	touch_layer.layer = 10
	add_child(touch_layer)
	touch = preload("res://scenes/ui/touch_controls.gd").new()
	touch.name = "Touch"
	touch_layer.add_child(touch)
	var talk_layer := CanvasLayer.new()
	talk_layer.name = "DialogueLayer"
	talk_layer.layer = 20
	add_child(talk_layer)
	dialogue = preload("res://scenes/ui/dialogue.gd").new()
	dialogue.name = "Dialogue"
	talk_layer.add_child(dialogue)

func _tileset() -> void:
	terrain.tile_set = _make_set(false)
	oneway.tile_set = _make_set(true)
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	oneway.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _make_set(thin: bool) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 2 if thin else 1)
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/sprites/tileset.png")
	src.texture_region_size = Vector2i(32, 32)
	ts.add_source(src, 0)
	for i in 16:
		var at := Vector2i(i, 0)
		src.create_tile(at)
		var data := src.get_tile_data(at, 0)
		data.add_collision_polygon(0)
		var pts: PackedVector2Array
		if thin:
			pts = PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, -6), Vector2(-16, -6)])
		else:
			pts = PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)])
		data.set_collision_polygon_points(0, 0, pts)
		if thin:
			data.set_collision_polygon_one_way(0, 0, true)
			data.set_collision_polygon_one_way_margin(0, 0, 8.0)
	return ts

func _paint() -> void:
	rows = StageMaps.build(stage_id)
	map_h = rows.size()
	map_w = rows[0].length() if map_h > 0 else 16
	for y in map_h:
		var line := rows[y]
		for x in line.length():
			var ch := line[x]
			var cell := Vector2i(x, y)
			match ch:
				"#":
					terrain.set_cell(cell, 0, Vector2i(_solid_atlas(x, y, line), 0))
				"B":
					terrain.set_cell(cell, 0, Vector2i(12, 0))
					bridges[cell] = true
				"V":
					terrain.set_cell(cell, 0, Vector2i(6, 0))
					conveyors[cell] = 70.0
				"v":
					terrain.set_cell(cell, 0, Vector2i(7, 0))
					conveyors[cell] = -70.0
				"+":
					terrain.set_cell(cell, 0, Vector2i(11, 0))
					electric[cell] = true
				"G":
					terrain.set_cell(cell, 0, Vector2i(13, 0))
					gates.append(cell)
				"M":
					timed.append({"cell": cell, "shut": false, "t": 0.0, "rest": 0.0})
				"=":
					oneway.set_cell(cell, 0, Vector2i(5, 0))
				"f":
					oneway.set_cell(cell, 0, Vector2i(5, 0))
					crumble[cell] = -1.0
				"U":
					_add_bar(x, y)
				"L":
					vents.append({"x": x, "y": y, "t": randf() * 2.0, "on": false})
				"A":
					arts.append({"x": x, "y": y, "t": 1.5 + randf()})
				"F":
					rocks.append({"x": x, "t": 1.2 + randf() * 2.0, "falling": false, "pos": Vector2((x + 0.5) * TILE, 40)})
				"Z":
					switches.append(Vector2((x + 0.5) * TILE, (y + 1) * TILE))
				"O":
					pass
				"C":
					_add_item("capsule", _cycle_code(x), Vector2((x + 0.5) * TILE, (y + 0.5) * TILE - 8.0))
				"K":
					_add_item("cache", _cycle_code(x + 3), Vector2((x + 0.5) * TILE, (y + 0.5) * TILE))
				"1", "2", "3":
					var pt := Vector2((x + 0.5) * TILE, (y + 1) * TILE - 1.0)
					checkpoints.append({"id": ch, "pos": pt})
					if ch == "1" or checkpoint == Vector2(96, 400):
						checkpoint = pt
				"X":
					pass
				"Q":
					have_exit = true
					exit_at = Vector2((x + 0.5) * TILE, (y + 1) * TILE)
				"R", "S", "T", "D", "E":
					_spawn_enemy(ch, x, y)
	_merge_platforms()
	if checkpoints.is_empty():
		checkpoint = Vector2(80, _floor_y(2))

func _solid_atlas(x: int, y: int, line: String) -> int:
	var above := "."
	if y > 0 and x < rows[y - 1].length():
		above = rows[y - 1][x]
	if above == "." or above == "R" or above == "S" or above == "T" or above == "D" or above == "E" or above == "C" or above == "K":
		return 4
	return 1

func _floor_y(x: int) -> float:
	return 13.0 * TILE

func _add_bar(x: int, y: int) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(TILE, 16)
	shape.shape = rect
	body.position = Vector2(x * TILE + 16, y * TILE + 24)
	body.add_child(shape)
	hazards.add_child(body)
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/tileset.png")
	spr.region_enabled = true
	spr.region_rect = Rect2(15 * 32, 0, 32, 32)
	spr.centered = false
	spr.position = Vector2(x * TILE, y * TILE + 8)
	hazards.add_child(spr)
	bars.append(body)

func _merge_platforms() -> void:
	var seen := {}
	for y in map_h:
		var line := rows[y]
		var x := 0
		while x < line.length():
			if line[x] == "O" and not seen.has(Vector2i(x, y)):
				var w := 0
				while x + w < line.length() and line[x + w] == "O":
					seen[Vector2i(x + w, y)] = true
					w += 1
				_moving(x, y, w)
				x += w
			else:
				x += 1

func _moving(x: int, y: int, w: int) -> void:
	var body := AnimatableBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.sync_to_physics = true
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w * TILE, 10)
	shape.shape = rect
	shape.one_way_collision = true
	shape.position = Vector2(w * TILE * 0.5, 5)
	body.add_child(shape)
	var home := Vector2(x * TILE, y * TILE)
	body.position = home
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/tileset.png")
	spr.region_enabled = true
	spr.region_rect = Rect2(5 * 32, 0, 32, 32)
	spr.centered = false
	spr.scale = Vector2(w, 1)
	body.add_child(spr)
	hazards.add_child(body)
	movers.append({"body": body, "home": home, "amp": 36.0 + w * 4.0, "freq": 0.8 + float(x % 3) * 0.15, "phase": float(y)})

func _spawn_enemy(ch: String, x: int, y: int) -> void:
	var kind := "trooper"
	match ch:
		"S":
			kind = "sniper"
		"T":
			kind = "turret"
		"D":
			kind = "drone"
		"E":
			kind = "elite"
	var e = preload("res://scenes/enemies/enemy.gd").new()
	entities.add_child(e)
	var pos := Vector2((x + 0.5) * TILE, (y + 1) * TILE)
	if kind == "drone":
		pos.y -= 36.0
	e.setup(kind, pos, GameManager.enemy_mul())
	enemies.append(e)

func _cycle_code(x: int) -> String:
	var codes := ["S", "L", "H", "M"]
	return codes[absi(x) % codes.size()]

func _add_item(kind: String, code: String, pos: Vector2) -> void:
	items.append({"id": next_item, "kind": kind, "code": code, "pos": pos, "bob": randf() * TAU, "hold": kind == "wpn"})
	next_item += 1

func _backdrop_aaa(far_path: String) -> void:
	var vert := vertical
	var mid_tint := _stage_tint()
	plates.append(_plate(far_path, 0.18, -30, true, Color.WHITE, vert, 8.0 if vert else 0.0))
	plates.append(_plate("res://assets/aaa/haze.png", 0.30, -22, false, mid_tint, vert, 12.0 if vert else 0.0))
	plates.append(_plate("res://assets/aaa/stage1_bg_mid.png", 0.45, -16, true, mid_tint, vert, 14.0 if vert else 0.0))
	atmos = Node2D.new()
	atmos.name = "Atmosphere"
	atmos.z_index = -10
	var embers := CPUParticles2D.new()
	embers.texture = load("res://assets/aaa/spark.png")
	embers.amount = PoolManager.ember_cap()
	embers.lifetime = 2.4
	embers.preprocess = 1.2
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(340, 90)
	embers.position = Vector2(0, -30)
	embers.direction = Vector2(0.1, -1)
	embers.spread = 28
	embers.gravity = Vector2(0, -6)
	embers.initial_velocity_min = 8
	embers.initial_velocity_max = 22
	embers.scale_amount_min = 0.04
	embers.scale_amount_max = 0.12
	embers.color = _ember_color()
	if stage_id == 8:
		embers.direction = Vector2(0.15, 1)
		embers.gravity = Vector2(0, 16)
	elif stage_id == 4:
		embers.direction = Vector2(0.8, 0.05)
		embers.gravity = Vector2(12, 0)
	embers.emitting = embers.amount > 0
	atmos.add_child(embers)
	add_child(atmos)
	_sync_plates()

func _stage_tint() -> Color:
	match stage_id:
		2, 5:
			return Color(1, 0.72, 0.48, 0.85)
		3:
			return Color(0.72, 0.78, 0.88, 0.8)
		4, 9:
			return Color(0.68, 0.78, 0.92, 0.75)
		6:
			return Color(0.62, 0.82, 0.98, 0.8)
		7:
			return Color(0.7, 0.88, 1, 0.82)
		8:
			return Color(0.78, 0.7, 0.6, 0.78)
		10:
			return Color(1, 0.55, 0.32, 0.88)
	return Color(1, 0.86, 0.7, 0.72)

func _ember_color() -> Color:
	match stage_id:
		3, 7:
			return Color(0.65, 0.9, 1, 0.8)
		4, 9:
			return Color(0.85, 0.9, 1, 0.55)
		6:
			return Color(0.75, 0.9, 1, 0.5)
		8:
			return Color(0.62, 0.54, 0.42, 0.55)
		10, 2, 5:
			return Color(1, 0.5, 0.18, 0.85)
	return Color(1, 0.62, 0.24, 0.8)

func _plate(path: String, scroll: float, z: int, cover: bool, tint: Color, vert: bool, drift: float) -> Dictionary:
	var tex: Texture2D = load(path)
	var a := Sprite2D.new()
	var b := Sprite2D.new()
	for spr in [a, b]:
		spr.texture = tex
		spr.centered = false
		spr.z_index = z
		spr.modulate = tint
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(spr)
	return {"a": a, "b": b, "scroll": scroll, "cover": cover, "tw": tex.get_width(), "th": tex.get_height(), "vert": vert, "drift": drift}

func _sync_plates() -> void:
	if plates.is_empty() or cam == null:
		return
	var view := _view()
	var center := cam.global_position + cam.offset
	var origin := center - view * 0.5
	for L in plates:
		var a: Sprite2D = L.a
		var b: Sprite2D = L.b
		if bool(L.vert):
			var h := view.y
			var shift := fposmod(center.y * float(L.scroll) - clock * float(L.drift), h)
			var sx := view.x / float(L.tw)
			var sy := h / float(L.th) if bool(L.cover) else 78.0 / float(L.th)
			var y := origin.y if bool(L.cover) else origin.y + view.y * 0.35
			a.scale = Vector2(sx, sy)
			b.scale = Vector2(sx, sy)
			a.global_position = Vector2(origin.x, y - shift)
			b.global_position = Vector2(origin.x, y - shift + h)
		else:
			var w := view.x
			var shift := fposmod(center.x * float(L.scroll), w)
			var sx := w / float(L.tw)
			var sy := view.y / float(L.th) if bool(L.cover) else 78.0 / float(L.th)
			var y := origin.y if bool(L.cover) else origin.y + view.y * 0.42
			a.scale = Vector2(sx, sy)
			b.scale = Vector2(sx, sy)
			a.global_position = Vector2(origin.x - shift, y)
			b.global_position = Vector2(origin.x - shift + w, y)

func _backdrop() -> void:
	var far := "res://assets/aaa/stage%d_bg_far.jpg" % stage_id
	if ResourceLoader.exists(far):
		_backdrop_aaa(far)
		return
	var root := $Background
	var n := PoolManager.parallax_layers()
	var names := ["sky", "far", "mid", "near"]
	var scales := [0.12, 0.28, 0.48, 0.7]
	for i in n:
		var p := Parallax2D.new()
		p.scroll_scale = Vector2(scales[i], scales[i] * 0.4)
		p.repeat_size = Vector2(1024, 0)
		if "repeat_times" in p:
			p.repeat_times = 6
		var spr := Sprite2D.new()
		var path := "res://assets/bg/stage%d_%s.webp" % [stage_id, names[i]]
		if ResourceLoader.exists(path):
			spr.texture = load(path)
		spr.centered = false
		spr.position = Vector2(0, -40)
		p.add_child(spr)
		root.add_child(p)

## Gameplay props that belong to a stage whichever backdrop it uses.
func _stage_props() -> void:
	if stage_id == 6:
		water_node = Polygon2D.new()
		water_node.color = Color(0.12, 0.38, 0.52, 0.42)
		water_node.z_index = 4
		hazards.add_child(water_node)
	if vertical:
		elev = AnimatableBody2D.new()
		elev.collision_layer = 2
		elev.collision_mask = 0
		elev.sync_to_physics = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2((map_w - 2) * TILE, 12)
		shape.shape = rect
		shape.one_way_collision = true
		shape.position = Vector2(rect.size.x * 0.5, 6)
		elev.add_child(shape)
		var spr := ColorRect.new()
		spr.color = Color(0.35, 0.32, 0.28)
		spr.size = rect.size
		elev.add_child(spr)
		var lip := ColorRect.new()
		lip.color = Color(1, 0.72, 0.22)
		lip.size = Vector2(rect.size.x, 2)
		elev.add_child(lip)
		hazards.add_child(elev)

func _actors() -> void:
	var ids: Array = GameManager.chars.keys()
	ids.sort()
	if ids.is_empty():
		ids = [1]
		GameManager.chars[1] = GameManager.selected_char
	var i := 0
	for raw in ids:
		var pid := int(raw)
		var cid := int(GameManager.chars[raw])
		var p = preload("res://scenes/player/player.tscn").instantiate()
		entities.add_child(p)
		var where := checkpoint + Vector2(i * 28, 0)
		p.setup(self, pid, cid, where)
		players.append(p)
		if p.is_local():
			local_player = p
		i += 1
	if vertical and not players.is_empty():
		start_scroll = players[0].global_position.y - 20.0
		scroll_y = start_scroll
		if elev:
			elev.global_position = Vector2(TILE, _lift_y())

func _camera() -> void:
	cam.make_current()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = map_w * 32
	if vertical:
		# The shaft can be narrower than a phone screen: let the view centre on it.
		cam.limit_left = -2000
		cam.limit_right = map_w * 32 + 2000
	cam.limit_bottom = map_h * 32
	cam.position_smoothing_enabled = false

## Run a function here and, in co-op, on every other phone.
func cast(method: String, args: Array, loose: bool = false) -> void:
	callv(method, args)
	NetworkManager.spread(method, args, loose)

func say(text: String) -> void:
	toast = text
	toast_t = 3.5

func _open_brief() -> void:
	locked = true
	waiting = NetworkManager.in_room
	var lines: Array = info.brief
	if not lines.is_empty():
		dialogue.play(lines, 9.0 if waiting else 0.0)
		await dialogue.finished
		if not is_inside_tree():
			return
	if waiting:
		NetworkManager.ask("net_ready", [NetworkManager.my_id])
	else:
		locked = false

func net_ready(pid: int) -> void:
	ready_ids[pid] = true
	_check_ready()

func _check_ready() -> void:
	if not waiting or not NetworkManager.is_host():
		return
	for pid in GameManager.chars:
		if not ready_ids.has(int(pid)):
			return
	cast("net_go", [])

func net_go() -> void:
	waiting = false
	locked = false

func net_gone(pid: int) -> void:
	GameManager.chars.erase(pid)
	for p in players.duplicate():
		if int(p.peer_id) == pid:
			players.erase(p)
			p.queue_free()
	_check_ready()

func _skip_to_fight() -> void:
	locked = false
	var spot := Vector2(29.0 * TILE, 13.0 * TILE)
	if stage_id == 6:
		spot = Vector2(56.0 * TILE, 13.0 * TILE)
		var moved_drone := false
		var moved_sniper := false
		for e in enemies:
			if not moved_drone and str(e.kind) == "drone":
				e.global_position = Vector2(46.0 * TILE, 9.2 * TILE)
				e.home = e.global_position
				e.hp = 200.0
				e.max_hp = 200.0
				moved_drone = true
			elif not moved_sniper and str(e.kind) == "sniper":
				e.global_position = spot + Vector2(72, 0)
				e.home = e.global_position
				e.hp = 4.0
				e.max_hp = 4.0
				e.facing = -1
				moved_sniper = true
	if stage_id == 1:
		for e in enemies:
			if str(e.kind) != "turret":
				continue
			if e.global_position.x < spot.x or e.global_position.x > spot.x + 280.0:
				continue
			e.global_position = spot + Vector2(78, 0)
			e.home = e.global_position
			e.hp = 2.0
			e.max_hp = 2.0
			break
	var kept_items: Array = []
	for item in items:
		if Vector2(item.pos).distance_to(spot) > 200.0:
			kept_items.append(item)
	items = kept_items
	for p in players:
		p.global_position = spot
		p.net_at = spot
		p.face = 1
		p.aim = Vector2.RIGHT
		p.showcase = true

func _skip_to_boss() -> void:
	var spot := _boss_anchor() + Vector2(-300, 0)
	if vertical:
		spot = _boss_anchor() + Vector2(-80, 70)
	for p in players:
		p.global_position = spot
		p.net_at = spot
		p.showcase = true
	_start_boss(true)

func _physics_process(delta: float) -> void:
	if finished or GameManager.mode != "play":
		return
	if hitstop > 0.0:
		hitstop = maxf(0.0, hitstop - 1.0 / 60.0)
		if not NetworkManager.in_room:
			delta *= 0.22
	if _frozen():
		_follow_camera(delta)
		if hud:
			hud.refresh(self)
		return
	clock += delta
	_shots(delta)
	if NetworkManager.is_host():
		_host(delta)
	else:
		_guest(delta)
	_send_me(delta)
	_movers()
	_local_hazards(delta)
	if vertical and not boss_started:
		var arena_y := 14.0 * TILE
		scroll_y = maxf(scroll_y - 36.0 * delta, arena_y + 40.0)
		if elev:
			elev.global_position = Vector2(TILE, _lift_y())
	_follow_camera(delta)
	if hud:
		hud.refresh(self)

## Solo play stops the world while a conversation is open.
func _frozen() -> bool:
	return waiting or (locked and not NetworkManager.in_room)

func _host(delta: float) -> void:
	_players_host(delta)
	_revive_all(delta)
	if not dying:
		for e in enemies:
			if is_instance_valid(e) and not e.dead:
				e.host_tick(self, delta, players)
	if boss and boss_started and not boss.dead:
		boss.host_tick(self, delta, players)
	elif boss and boss.dead and not boss_done:
		_on_boss_dead()
	_pickups()
	_hazards_host(delta)
	_combo()
	_escape(delta)
	snap_t += delta
	if snap_t >= 0.1 and NetworkManager.in_room:
		snap_t = 0.0
		_broadcast()
	if boss and boss.phase == 2 and not boss_done and AudioManager.current != str(info.boss_music2):
		AudioManager.play_music(str(info.boss_music2))

## A guest's phone: follow what the host reports and play the effects locally.
func _guest(delta: float) -> void:
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			e.guest_tick(self, delta, players)
	if boss and boss_started and not boss.dead:
		boss.guest_tick(delta, players)
		if boss.phase == 2 and AudioManager.current != str(info.boss_music2):
			AudioManager.play_music(str(info.boss_music2))
	elif boss and boss.dead and not boss_done:
		_on_boss_dead()
	for v in vents:
		v.t = maxf(0.0, float(v.t) - delta)
	for rock in rocks:
		if rock.falling:
			rock.pos.y += 280.0 * delta
	_warn_tick(delta)
	if stage_id == 6 and local_player:
		local_player.soak = clampf(local_player.soak + (delta if local_player.global_position.y > water_y + 6.0 else -delta * 3.0), 0.0, SOAK_MAX)

func _send_me(delta: float) -> void:
	if not NetworkManager.in_room or local_player == null:
		return
	send_t -= delta
	if send_t <= 0.0:
		send_t = 0.05
		NetworkManager.spread("net_state", local_player.pack_state(), true)

func net_state(pid: int, ep: int, at: Vector2, st: int, an: int, ang: float, fc: int, wid: int) -> void:
	for p in players:
		if int(p.peer_id) == pid:
			p.take_state([pid, ep, at, st, an, ang, fc, wid])

## Stand next to a fallen teammate to get them back up.
func _revive_all(delta: float) -> void:
	for p in players:
		if p.armor_tier != 2 or p.out:
			p.revive_p = 0.0
			continue
		var near := false
		for q in players:
			if q != p and not q.out and q.armor_tier < 2 and q.global_position.distance_to(p.global_position) < 48.0:
				near = true
		p.revive_p = maxf(0.0, p.revive_p + (delta if near else -delta * 1.5))
		if p.revive_p >= REVIVE_TIME:
			p.revive_p = 0.0
			p.out = false
			p.armor.restore()
			p.armor_tier = 0
			cast("net_player_event", [int(p.peer_id), 0, "revive"])

func _players_host(delta: float) -> void:
	var alive := 0
	for p in players:
		if not is_instance_valid(p):
			continue
		if p.armor_tier < 2 and not p.out:
			alive += 1
	for p in players:
		if not is_instance_valid(p):
			continue
		if p.global_position.y > map_h * TILE + 48.0:
			_pit(p)
		elif vertical and not boss_started and p.global_position.y > scroll_y + _view().y * 0.5 + 16.0:
			_pit(p)
		if p.armor_tier == 2 and not p.out:
			p.down_t += delta
			if p.down_t > 12.0:
				_kill_downed(p)
		if p.out and p.get("respawn_timer") != null and float(p.respawn_timer) > 0.0:
			p.respawn_timer = float(p.respawn_timer) - delta
			if p.respawn_timer <= 0.0:
				_respawn(p)
		_checkpoint(p)
		_trigger_boss(p)
	if alive == 0 and not players.is_empty() and not finished:
		var any_pending := false
		for p in players:
			if p.out and float(p.get("respawn_timer")) > 0.0:
				any_pending = true
		if not any_pending:
			_wipe()

func _pit(p) -> void:
	if p.out or p.armor_tier >= 3:
		return
	GameManager.note_hit()
	GameManager.note_death()
	_finish_death(p, true)

func _kill_downed(p) -> void:
	GameManager.note_death()
	_finish_death(p, false)

func _finish_death(p, pit: bool) -> void:
	if p.out:
		return
	p.out = true
	p.armor_tier = 3
	p.armor.tier = 3
	p.pending = "dead"
	cast("net_player_event", [int(p.peer_id), 3, "dead"])
	if GameManager.spend_life():
		p.respawn_timer = 1.15
	else:
		p.respawn_timer = -1.0

func _respawn(p) -> void:
	cast("net_respawn", [int(p.peer_id), _respawn_point()])

## Stage 5 keeps scrolling, so the last checkpoint may already be below the view: use the lift.
func _respawn_point() -> Vector2:
	if vertical and not boss_started:
		var lift := _lift_y()
		if lift < checkpoint.y:
			return Vector2(map_w * TILE * 0.5, lift - 2.0)
	return checkpoint

func _lift_y() -> float:
	# A fixed distance, not the screen's: on a squarer screen the top stop would be out of jumping range.
	return scroll_y + 152.0

func _wipe() -> void:
	if GameManager.spend_revive():
		for p in players:
			cast("net_respawn", [int(p.peer_id), _respawn_point()])
	elif not finished:
		finished = true
		GameManager.on_game_over()

func _checkpoint(p) -> void:
	if p.out:
		return
	for c in checkpoints:
		if p.global_position.distance_to(c.pos) < 40.0:
			checkpoint = c.pos

func _trigger_boss(p) -> void:
	if boss_started or p.out:
		return
	for y in map_h:
		var line := rows[y]
		var at := line.find("X")
		if at >= 0:
			var pos := Vector2((at + 0.5) * TILE, (y + 1) * TILE)
			if vertical:
				# Anyone standing on the arena floor starts the fight.
				if p.global_position.y <= pos.y + 2.0 and p.is_on_floor():
					cast("net_boss", [p.global_position, GameManager.boss_mul()])
			elif p.global_position.x > pos.x - 8.0:
				cast("net_boss", [p.global_position, GameManager.boss_mul()])
			return

func net_boss(at: Vector2, mul: float) -> void:
	if boss_started:
		return
	_start_boss(false, mul)
	# Whoever was still far behind joins the fight.
	if NetworkManager.in_room and local_player and not local_player.out:
		var far: bool = local_player.global_position.y > at.y + 60.0 if vertical else local_player.global_position.x < at.x - 340.0
		if far:
			local_player.global_position = at
			local_player.velocity = Vector2.ZERO
			local_player.invuln = 1.5

func _start_boss(skip_line: bool, mul: float = -1.0) -> void:
	if boss_started:
		return
	boss_started = true
	cam_lock = true
	if vertical:
		for c in checkpoints:
			if str(c.id) == "3":
				checkpoint = c.pos
	var where := _boss_anchor()
	boss = preload("res://scenes/bosses/boss.gd").new()
	entities.add_child(boss)
	boss.setup(stage_id, where, mul if mul > 0.0 else GameManager.boss_mul())
	if GameManager.demo_damage:
		boss.scar()
		var burst := where + Vector2(0, -40)
		for part in boss.parts:
			if part.dead:
				burst = where + (part.rect as Rect2).get_center()
				break
		vfx_burst(burst, Color(1, 0.42, 0.16), true)
	AudioManager.play_music(str(info.boss_music))
	AudioManager.play_sfx("sfx_boss")
	if skip_line or GameManager.demo_boss:
		boss.intro = 0.4
	else:
		boss.intro = 8.0
		_boss_line()

func _boss_anchor() -> Vector2:
	if vertical:
		return Vector2(map_w * TILE * 0.55, 14.0 * TILE)
	return Vector2((map_w - StageMaps.tail(stage_id) - 10) * TILE, 13.0 * TILE)

func _boss_line() -> void:
	if NetworkManager.in_room:
		# The fight is live on every phone, so talk without stopping anyone.
		boss.intro = 2.0
		dialogue.play([info.boss_line], 4.0, false)
		return
	locked = true
	dialogue.play([info.boss_line])
	await dialogue.finished
	locked = false
	if boss:
		boss.intro = 0.45

func _on_boss_dead() -> void:
	boss_done = true
	dying = true
	shots = shots.filter(func(s): return bool(s.from_player))
	warns.clear()
	_punch(Vector2(-1, -0.2), 0.9)
	GameManager.add_score(5000)
	if NetworkManager.in_room:
		for p in players:
			if p.armor_tier == 2 and not p.out and NetworkManager.is_host():
				cast("net_player_event", [int(p.peer_id), 0, "revive"])
	boss.die_out()
	var show = preload("res://scenes/bosses/boss_death.gd").new()
	add_child(show)
	show.begin(self, boss)
	await show.finished
	if not is_inside_tree():
		return
	dying = false
	cam_lock = false
	if bool(info.escape):
		escape_t = 50.0
		GameManager.escape = true
		if NetworkManager.is_host():
			_open_seal()
		AudioManager.play_music("mus_escape")
		if NetworkManager.in_room:
			dialogue.play([info.clear_line], 4.5, false)
		else:
			dialogue.play([info.clear_line])
	else:
		AudioManager.play_sfx("mus_clear")
		if NetworkManager.is_host():
			_clear_stage()

func _clear_stage() -> void:
	if finished:
		return
	NetworkManager.spread("net_won", [])
	finished = true
	locked = true
	dialogue.play([info.clear_line], 4.0 if NetworkManager.in_room else 0.0)
	await dialogue.finished
	if not is_inside_tree():
		return
	GameManager.on_cleared()

func net_won() -> void:
	finished = true
	locked = true
	dialogue.play([info.clear_line], 4.0)

func _open_seal() -> void:
	if not have_exit:
		return
	# The arena's right wall (2 tiles) and the corridor's left wall (2 tiles).
	var seam := map_w - StageMaps.tail(stage_id)
	var packed := PackedInt32Array()
	for x in range(seam - 2, seam + 2):
		for y in range(9, 13):
			packed.append(x)
			packed.append(y)
	cast("net_clear", [packed])

func _escape(delta: float) -> void:
	if escape_t < 0.0 or finished:
		return
	escape_t -= delta
	if escape_t <= 0.0:
		escape_t = 0.0
		finished = true
		AudioManager.play_sfx("sfx_explosion_boss")
		GameManager.on_game_over()
		return
	for p in players:
		if have_exit and not p.out and p.global_position.distance_to(exit_at) < 28.0:
			_clear_stage()
			return

func _shots(delta: float) -> void:
	var kept: Array = []
	for s in shots:
		s.life = float(s.life) - delta
		if float(s.life) <= 0.0:
			continue
		if bool(s.homing):
			var tgt: Vector2 = _homing_point(s)
			if tgt != Vector2.ZERO:
				var speed := Vector2(s.vel).length()
				var want: Vector2 = (tgt - Vector2(s.pos)).normalized() * speed
				s.vel = Vector2(s.vel).move_toward(want, 720.0 * delta)
		if str(s.get("style", "")) == "h":
			s.trail = float(s.get("trail", 0.0)) - delta
			if float(s.trail) <= 0.0:
				s.trail = 0.05
				var back := -Vector2(s.vel).normalized()
				_fx({
					"pos": Vector2(s.pos) + back * 4.0,
					"vel": back * randf_range(8, 18) + Vector2(randf_range(-6, 6), randf_range(-4, 2)),
					"life": 0.7, "max": 0.7,
					"color": Color(0.78, 0.76, 0.72, 0.62),
					"kind": "smoke", "size": randf_range(4.5, 7.2),
				})
		s.pos = Vector2(s.pos) + Vector2(s.vel) * delta
		if _shot_hit_world(s):
			_impact(s, false)
			_boom(s)
			continue
		var stop := false
		if bool(s.from_player):
			stop = _shot_hit_enemy(s) or _shot_hit_boss(s)
		else:
			stop = _shot_hit_player(s)
		if stop:
			_boom(s)
			continue
		if Vector2(s.pos).x < -80 or Vector2(s.pos).y < -200 or Vector2(s.pos).x > map_w * TILE + 80 or Vector2(s.pos).y > map_h * TILE + 80:
			continue
		kept.append(s)
	shots = kept
	while shots.size() > 96:
		shots.pop_front()

func _homing_point(s) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1.0e12
	if bool(s.from_player):
		for e in enemies:
			if not is_instance_valid(e) or e.dead:
				continue
			var d := Vector2(s.pos).distance_squared_to(e.global_position)
			if d < best_d and d < 260.0 * 260.0:
				best_d = d
				best = e.global_position + Vector2(0, -16)
		if boss and not boss.dead:
			var d2 := Vector2(s.pos).distance_squared_to(boss.global_position)
			if d2 < best_d:
				best = boss.global_position + Vector2(0, -70)
	else:
		for p in players:
			if p.out or p.intangible():
				continue
			var d3 := Vector2(s.pos).distance_squared_to(p.global_position)
			if d3 < best_d:
				best_d = d3
				best = p.global_position + Vector2(0, -16)
	return best

func _shot_hit_world(s) -> bool:
	var cell := terrain.local_to_map(Vector2(s.pos))
	return terrain.get_cell_source_id(cell) != -1

func _shot_hit_player(s) -> bool:
	for p in players:
		if p.out or p.intangible():
			continue
		if Vector2(s.pos).distance_to(p.global_position + Vector2(0, -16)) < 14.0:
			_hurt_player(p)
			if float(s.splash) > 0.0:
				vfx_burst(s.pos, s.tint)
			return true
	return false

func _hurt_player(p) -> void:
	if not NetworkManager.is_host() or dying or NetworkManager.is_away(int(p.peer_id)):
		return
	if p.invuln > 0.0 or p.iframes > 0.0 or p.state_name == "dash" or p.armor_tier >= 2:
		return
	var others := 0
	for o in players:
		if o == p:
			continue
		if not o.out and o.armor_tier < 2:
			others += 1
	var can_down := players.size() > 1 and others > 0
	var ev := str(p.armor.on_hit(can_down))
	p.armor_tier = p.armor.tier
	if ev == "break":
		p.invuln = 1.0
		_clear_enemy_shots(p.global_position, 150.0)
		GameManager.note_hit()
	elif ev == "down":
		p.down_t = 0.0
		GameManager.note_hit()
	elif ev == "dead":
		GameManager.note_hit()
		GameManager.note_death()
		_finish_death(p, false)
		return
	cast("net_player_event", [int(p.peer_id), int(p.armor_tier), ev])

func _clear_enemy_shots(at: Vector2, radius: float) -> void:
	var kept: Array = []
	for s in shots:
		if (not bool(s.from_player)) and Vector2(s.pos).distance_to(at) < radius:
			continue
		kept.append(s)
	shots = kept

func _shot_hit_enemy(s) -> bool:
	var hit_any := false
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var reach := 20.0
		var aim_h := -18.0
		if e.aaa:
			if str(e.kind) == "turret":
				reach = 34.0
				aim_h = -30.0
			elif str(e.kind) == "drone":
				reach = 26.0
				aim_h = -6.0
			else:
				reach = 28.0
				aim_h = -26.0
		if Vector2(s.pos).distance_to(e.global_position + Vector2(0, aim_h)) > reach:
			continue
		if s.hit.has(e.get_instance_id()):
			continue
		s.hit[e.get_instance_id()] = true
		if not NetworkManager.is_host():
			e.flash_t = 0.09
			_sparks(Vector2(e.global_position) + Vector2(0, aim_h), Vector2(s.vel), Color(1, 0.78, 0.42), 5)
			if not bool(s.pierce):
				return true
			continue
		# splash is a radius in pixels, not bonus damage; _boom() handles the area.
		var killed: bool = e.hurt(float(s.dmg))
		hit_any = true
		var at := Vector2(e.global_position) + Vector2(0, aim_h)
		if str(s.get("style", "")) == "l":
			_plasma(at)
		else:
			_sparks(at, Vector2(s.vel), Color(1, 0.78, 0.42), 5)
		if killed:
			_enemy_down(e, at, Vector2(s.vel))
		if not bool(s.pierce):
			return true
	return hit_any and not bool(s.pierce)

func _enemy_down(e, at: Vector2, push: Vector2) -> void:
	GameManager.note_kill()
	_down_fx(e, at, push)
	if e.elite:
		_add_item("armor", "+", e.global_position)
		cast("net_item", ["armor", "+", e.global_position, next_item - 1])

func _down_fx(e, at: Vector2, push: Vector2) -> void:
	var heavy := str(e.kind) == "turret" or str(e.kind) == "elite"
	vfx_burst(at, Color(1, 0.55, 0.22), heavy)
	if heavy:
		_punch(push, 0.42)
		AudioManager.play_sfx("sfx_explosion_big", randf_range(0.92, 1.05))
	else:
		AudioManager.play_sfx("sfx_explosion_small", randf_range(0.96, 1.08))

func _shot_hit_boss(s) -> bool:
	if boss == null or boss.dead or not boss_started:
		return false
	var local := boss.to_local(Vector2(s.pos))
	if not NetworkManager.is_host():
		var touched: bool = boss.hurt_point(local, 0.0, 0.0)
		if touched:
			_sparks(Vector2(s.pos), Vector2(s.vel), Color(1, 0.82, 0.48), 4)
		return touched
	var hit: bool = boss.hurt_point(local, float(s.dmg), float(s.splash))
	if hit:
		s.boss_hit = true
		AudioManager.play_sfx("sfx_hit_metal", randf_range(0.92, 1.08))
		if str(s.get("style", "")) == "l":
			_plasma(Vector2(s.pos))
		else:
			_sparks(Vector2(s.pos), Vector2(s.vel), Color(1, 0.82, 0.48), 4)
		if boss.just_broke and not boss.dead:
			_chain(boss.break_at, 2)
			_punch(Vector2(s.vel), 0.55)
		return true
	return false

func _boom(s) -> void:
	if float(s.splash) > 0.0:
		vfx_burst(s.pos, s.tint)
		AudioManager.play_sfx("sfx_splash", 1.1)
		if not bool(s.from_player) or not NetworkManager.is_host():
			return
		var half := float(s.dmg) * 0.5
		for e in enemies:
			if not is_instance_valid(e) or e.dead or s.hit.has(e.get_instance_id()):
				continue
			var at: Vector2 = e.global_position + Vector2(0, -22)
			if at.distance_to(Vector2(s.pos)) < float(s.splash) + 14.0 and e.hurt(half):
				_enemy_down(e, at, Vector2(s.vel))
		if boss and not bool(s.get("boss_hit", false)):
			boss.hurt_point(boss.to_local(Vector2(s.pos)), half, float(s.splash))

func _pickups() -> void:
	var gone: Array = []
	# _take() can append a swapped-out weapon to items, so walk a copy.
	for item in items.duplicate():
		if bool(item.get("hold", false)):
			# A dropped weapon stays inert until everyone has stepped away from it.
			if not _anyone_near(item.pos, 44.0):
				item.hold = false
			continue
		for p in players:
			if p.out or p.armor_tier >= 3:
				continue
			if p.global_position.distance_to(item.pos) < 26.0:
				_take(p, item)
				gone.append(item)
				break
	for item in gone:
		items.erase(item)
		cast("net_item_gone", [int(item.id)])

func _anyone_near(at: Vector2, radius: float) -> bool:
	for p in players:
		if is_instance_valid(p) and not p.out and p.global_position.distance_to(at) < radius:
			return true
	return false

func _take(p, item) -> void:
	cast("net_took", [int(p.peer_id)])
	if str(item.kind) == "armor":
		if p.armor_tier <= 0:
			GameManager.add_score(250)
		else:
			cast("net_player_event", [int(p.peer_id), 0, "revive"])
			p.armor.restore()
			p.armor_tier = 0
			p.out = false
			GameManager.add_score(100)
	else:
		cast("net_grant", [int(p.peer_id), str(item.code)])

func net_took(pid: int) -> void:
	if pid == NetworkManager.my_id:
		AudioManager.play_sfx("sfx_pickup")

func _combo() -> void:
	var th := int(GameManager.diff().combo)
	if GameManager.combo <= 0:
		combo_mark = 0
		return
	if GameManager.combo >= combo_mark + th:
		combo_mark = GameManager.combo
		var host_p = players[0] if not players.is_empty() else null
		if host_p:
			var pos: Vector2 = host_p.global_position + Vector2(0, -28)
			var id := next_item
			_add_item("armor", "+", pos)
			cast("net_item", ["armor", "+", pos, id])

func _hazards_host(delta: float) -> void:
	_bridge_host()
	for job in bridge_jobs:
		job.t = float(job.t) - delta
		if job.t <= 0.0 and not job.done:
			job.done = true
			var packed := PackedInt32Array()
			for c in job.cells:
				packed.append(c.x)
				packed.append(c.y)
			cast("net_clear", [packed])
	for v in vents:
		v.t = float(v.t) - delta
		if v.t <= 0.0:
			v.on = not bool(v.on)
			v.t = 0.55 if v.on else 1.35
			if v.on and local_player and absf(local_player.global_position.x - (float(v.x) + 0.5) * TILE) < 430.0:
				AudioManager.play_take("sfx_vent", 1.0, 1.0, 0.1)
		if v.on:
			var col := Vector2((int(v.x) + 0.5) * TILE, (int(v.y) + 0.5) * TILE)
			for p in players:
				if absf(p.global_position.x - col.x) < 18.0 and p.global_position.y < col.y + 8.0 and p.global_position.y > col.y - 90.0:
					_hurt_player(p)
	for a in arts:
		a.t = float(a.t) - delta
		if a.t <= 0.0:
			a.t = 2.8 * float(GameManager.diff().telegraph)
			var pos := Vector2((int(a.x) + 0.5) * TILE, 13.0 * TILE - 4.0)
			cast("net_warn", [pos, 0.7 * float(GameManager.diff().telegraph), 28.0])
	_warn_tick(delta)
	for r in rocks:
		r.t = float(r.t) - delta
		if not r.falling and r.t <= 0.0:
			r.falling = true
			r.pos = Vector2((int(r.x) + 0.5) * TILE, 20)
			cast("net_warn", [Vector2(r.pos.x, 13 * TILE), 0.45, 16.0])
		elif r.falling:
			r.pos.y += 280.0 * delta
			for p in players:
				if p.global_position.distance_to(r.pos) < 16.0:
					_hurt_player(p)
					r.falling = false
					r.t = 2.4
			if r.pos.y > 13 * TILE:
				r.falling = false
				r.t = 2.6
	if stage_id == 6:
		water_y = 430.0 + sin(clock * 0.7) * 78.0
		for p in players:
			if p.out or p.global_position.y <= water_y + 6.0:
				p.soak = maxf(0.0, p.soak - delta * 3.0)
				continue
			p.soak += delta
			if p.soak >= SOAK_MAX:
				p.soak = 0.0
				_hurt_player(p)
	if stage_id == 7:
		for s in switches:
			for p in players:
				var key := str(p.peer_id)
				var near: bool = p.global_position.distance_to(Vector2(s)) < 22.0
				if near and not bool(switch_lock.get(key, false)):
					switch_lock[key] = true
					polarity = 1 - polarity
					AudioManager.play_sfx("sfx_ui", 0.8)
				elif not near:
					switch_lock[key] = false
		if elec_hot:
			for p in players:
				var cell := terrain.local_to_map(p.global_position + Vector2(0, 2))
				if electric.has(cell) and (cell.x + polarity) % 2 == 0:
					_hurt_player(p)
	for door in timed:
		if door.shut:
			door.t = float(door.t) + delta
			if door.t > 8.0:
				door.t = 0.0
				door.rest = 4.0
				cast("net_door", [timed.find(door), false])
			continue
		door.rest = maxf(0.0, float(door.rest) - delta)
		if float(door.rest) > 0.0:
			continue
		for p in players:
			if p.global_position.x > float(door.cell.x) * TILE + 80.0:
				cast("net_door", [timed.find(door), true])
				break

func _warn_tick(delta: float) -> void:
	for w in warns:
		w.t = float(w.t) - delta
		if w.t <= 0.0 and not w.has("boom"):
			w.boom = true
			vfx_burst(w.pos, Color(1, 0.45, 0.2), true)
			for p in players:
				if p.global_position.distance_to(w.pos) < float(w.r) + 10.0:
					_hurt_player(p)
	warns = warns.filter(func(w): return float(w.t) > -0.35)

func net_warn(pos: Vector2, time: float, radius: float) -> void:
	warns.append({"pos": pos, "t": time, "r": radius})

func net_creak() -> void:
	AudioManager.play_sfx("sfx_warn", 1.4)
	shake = maxf(shake, 0.4)

func net_door(i: int, shut: bool) -> void:
	var door: Dictionary = timed[i]
	door.shut = shut
	if shut:
		terrain.set_cell(door.cell, 0, Vector2i(13, 0))
	else:
		terrain.erase_cell(door.cell)

func _bridge_host() -> void:
	for p in players:
		if p.out:
			continue
		var cell := terrain.local_to_map(p.global_position)
		for dy in [0, 1]:
			var c := Vector2i(cell.x, cell.y + dy)
			if bridges.has(c) and not _bridge_busy(c):
				var blob: Array = []
				_gather_bridge(c, blob)
				if blob.size() > 0:
					bridge_jobs.append({"cells": blob, "t": 0.55, "done": false})
					cast("net_creak", [])

func _bridge_busy(c: Vector2i) -> bool:
	for job in bridge_jobs:
		if job.cells.has(c):
			return true
	return false

func _gather_bridge(start: Vector2i, blob: Array) -> void:
	var stack: Array = [start]
	var guard := 0
	while not stack.is_empty() and guard < 80:
		guard += 1
		var c: Vector2i = stack.pop_back()
		if not bridges.has(c) or blob.has(c):
			continue
		blob.append(c)
		stack.append(Vector2i(c.x + 1, c.y))
		stack.append(Vector2i(c.x - 1, c.y))

func _local_hazards(delta: float) -> void:
	var open := int(clock / 2.2) % 2 == 0
	if open != gate_open:
		gate_open = open
		for c in gates:
			if gate_open:
				terrain.erase_cell(c)
			else:
				var blocked := false
				for p in players:
					var d := terrain.local_to_map(p.global_position)
					if absi(d.x - c.x) + absi(d.y - c.y) < 2:
						blocked = true
				if not blocked:
					terrain.set_cell(c, 0, Vector2i(13, 0))
	if local_player and is_instance_valid(local_player):
		var cell := oneway.local_to_map(local_player.global_position + Vector2(0, 4))
		for dy in [0, 1]:
			var c := Vector2i(cell.x, cell.y + dy)
			if crumble.has(c) and float(crumble[c]) < 0.0 and local_player.is_on_floor():
				cast("net_crumble", [c.x, c.y])
	var dying: Array = []
	for c in crumble.keys():
		if float(crumble[c]) >= 0.0:
			crumble[c] = float(crumble[c]) - delta
			if float(crumble[c]) <= 0.0:
				oneway.erase_cell(c)
				dying.append(c)
	for c in dying:
		crumble.erase(c)
	for job in bridge_jobs:
		if float(job.t) > 0.0:
			shake = maxf(shake, 0.15)

func _movers() -> void:
	if stage_id == 7:
		elec_hot = int(clock / 1.1) % 2 == 0
	for m in movers:
		var body: Node2D = m.body
		if not is_instance_valid(body):
			continue
		var home: Vector2 = m.home
		body.global_position = home + Vector2(sin(clock * float(m.freq) + float(m.phase)) * float(m.amp), 0)
	if water_node:
		water_y = 430.0 + sin(clock * 0.7) * 78.0
		var width := map_w * TILE
		water_node.polygon = PackedVector2Array([
			Vector2(0, water_y), Vector2(width, water_y), Vector2(width, water_y + 800), Vector2(0, water_y + 800)
		])

func _follow_camera(delta: float) -> void:
	var view := _view()
	var half := view * 0.5
	var focus := checkpoint
	var lead_x := -99999.0
	# Each phone follows its own character, or a teammate while waiting to come back.
	var watch = local_player
	if watch == null or watch.out:
		for p in players:
			if not p.out:
				watch = p
				break
	var count := 0
	for p in players:
		if not is_instance_valid(p) or p.out or (NetworkManager.in_room and p != watch):
			continue
		focus = p.global_position
		lead_x = maxf(lead_x, p.global_position.x)
		count += 1
	if count == 0 and not players.is_empty():
		focus = players[0].global_position
		lead_x = focus.x
	# Keep the player a third of the way in, so two thirds of the view is what lies ahead.
	var want := Vector2(lead_x + view.x / 6.0, EYE_Y)
	if vertical:
		want = Vector2(map_w * TILE * 0.5, scroll_y)
	if cam_lock and boss:
		var face_off := boss.global_position + Vector2(-40, -120)
		if vertical or locked or count == 0:
			want = face_off
		elif dying:
			# Hold the shot on the wreck, as far as the player allows.
			want = Vector2(clampf(face_off.x + 20.0, lead_x - 290.0, lead_x + 290.0), face_off.y)
		else:
			# Same framing while closing in, but never lose either fighter off the edge.
			want = Vector2(minf(want.x, maxf(face_off.x, lead_x - 150.0)), face_off.y)
	if view.x >= map_w * TILE:
		want.x = map_w * TILE * 0.5
	else:
		want.x = clampf(want.x, half.x, map_w * TILE - half.x)
	want.y = clampf(want.y, half.y, maxf(half.y, map_h * TILE - half.y))
	if vertical:
		cam.global_position = cam.global_position.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
	else:
		# Faster than a dash, so in play the player never drifts; long moves still glide.
		var far := absf(want.x - cam.global_position.x)
		cam.global_position.x = move_toward(cam.global_position.x, want.x, maxf(760.0, far * 5.0 if far > 200.0 else 0.0) * delta)
		cam.global_position.y = lerpf(cam.global_position.y, want.y, clampf(delta * 6.0, 0.0, 1.0))
	var scale := PoolManager.shake_scale()
	kick = kick.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
	if shake > 0.0 and scale > 0.0:
		shake = maxf(0.0, shake - delta * 2.6)
		var noise := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 3.6
		cam.offset = (kick + noise) * scale
	else:
		shake = 0.0
		cam.offset = kick * scale
	if not vertical and count > 0 and not cam_lock:
		var left := cam.global_position.x - half.x + 36.0
		for p in players:
			if not p.is_local() or p.out:
				continue
			if p.global_position.x < left - 70.0:
				p.global_position.x = left - 10.0
				p.velocity.x = maxf(p.velocity.x, 40.0)
			elif p.global_position.x < left:
				p.velocity.x += 280.0 * delta

func _view() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0:
		vp = Vector2(1920, 1080)
	var z := cam.zoom if cam else Vector2(3, 3)
	return vp / z

func _broadcast() -> void:
	var pack := PackedFloat32Array()
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			pack.append_array([e.global_position.x, e.global_position.y, e.hp])
		else:
			pack.append_array([0.0, 0.0, 0.0])
	NetworkManager.spread("net_enemies", [pack], true)
	if boss and boss_started:
		NetworkManager.spread("net_boss_state", [boss.pack_net()], not boss.dead)
	var team: Array = []
	for p in players:
		team.append([int(p.peer_id), p.armor_tier, p.out, p.revive_p, p.down_t])
	var vent: Array = []
	for v in vents:
		vent.append([bool(v.on), float(v.t)])
	var rock: Array = []
	for q in rocks:
		rock.append([bool(q.falling), q.pos])
	NetworkManager.spread("net_world", [clock, escape_t, polarity, scroll_y, team, vent, rock], true)

func _process(delta: float) -> void:
	banner = maxf(0.0, banner - delta)
	if atmos and cam:
		atmos.global_position = cam.global_position + cam.offset
	_sync_plates()
	queue_redraw()
	toast_t = maxf(0.0, toast_t - delta)
	if fx_node:
		fx_node.queue_redraw()
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	if GameManager.demo_telegraph and boss and boss_started and clock > 0.35:
		var bucket := int(clock / 0.9)
		if bucket != int(fx_seeded):
			fx_seeded = bucket
			_chain(boss.global_position + Vector2(-24, -42), 2)
	var live: Array = []
	var booms: Array = []
	for v in vfx:
		if float(v.get("delay", 0.0)) > 0.0:
			v.delay = float(v.delay) - delta
			live.append(v)
			continue
		if str(v.get("kind", "")) == "boom_delay":
			booms.append(v)
			continue
		v.life = float(v.life) - delta
		if float(v.life) <= 0.0:
			continue
		if v.has("vel"):
			var grav := float(v.get("grav", 0.0))
			if grav != 0.0:
				v.vel = Vector2(v.vel) + Vector2(0, grav) * delta
			v.pos = Vector2(v.pos) + Vector2(v.vel) * delta
			if v.has("ground") and float(Vector2(v.pos).y) > float(v.ground) and float(Vector2(v.vel).y) > 0.0:
				v.pos = Vector2(Vector2(v.pos).x, float(v.ground))
				if v.has("tink"):
					v.erase("tink")
					AudioManager.play_take("sfx_casing", 1.0, 1.0, 0.07)
				v.vel = Vector2(Vector2(v.vel).x * 0.55, -Vector2(v.vel).y * 0.36)
				if absf(float(Vector2(v.vel).y)) < 16.0:
					v.vel = Vector2(Vector2(v.vel).x, 0)
			if v.has("spin_v"):
				v.spin = float(v.get("spin", 0.0)) + float(v.spin_v) * delta
		if str(v.get("kind", "")) == "smoke":
			var curl := sin(clock * 8.0 + float(Vector2(v.pos).x) * 0.15) * 16.0
			v.pos = Vector2(v.pos) + Vector2(curl, -18.0) * delta
		live.append(v)
	vfx = live
	for b in booms:
		vfx_burst(Vector2(b.pos), b.color, true)
	if vfx.size() > PoolManager.fx_cap():
		vfx = vfx.slice(vfx.size() - PoolManager.fx_cap())

func _draw() -> void:
	for item in items:
		var bob := sin(clock * 3.0 + float(item.bob)) * 3.0
		ITEMS.pickup(self, "armor" if str(item.kind) == "armor" else str(item.code), item.pos + Vector2(0, bob - 10.0), clock)
	for r in rocks:
		if r.falling:
			draw_rect(Rect2(Vector2(r.pos) - Vector2(10, 10), Vector2(20, 20)), Color(0.35, 0.32, 0.3))

func conveyor_at(world: Vector2) -> float:
	var cell := terrain.local_to_map(world)
	for dy in [0, 1]:
		var c := Vector2i(cell.x, cell.y + dy)
		if conveyors.has(c):
			return float(conveyors[c])
	return 0.0

func has_ground(world: Vector2) -> bool:
	var cell := terrain.local_to_map(world + Vector2(0, 4))
	return terrain.get_cell_source_id(cell) != -1 or oneway.get_cell_source_id(cell) != -1

func is_solid(world: Vector2) -> bool:
	return terrain.get_cell_source_id(terrain.local_to_map(world)) != -1

func is_one_way(world: Vector2) -> bool:
	var cell := oneway.local_to_map(world)
	if oneway.get_cell_source_id(cell) != -1:
		return true
	for m in movers:
		var body: Node2D = m.body
		if is_instance_valid(body) and absf(world.x - body.global_position.x) < 80.0 and absf(world.y - body.global_position.y) < 16.0:
			return true
	return false

func fire_from(player, origin: Vector2, aim: Vector2, data: WeaponData) -> void:
	if player.is_local():
		cast("net_fire", [int(player.peer_id), origin, aim.angle(), data.code])

func spawn_shot(pos: Vector2, vel: Vector2, dmg: float, from_player: bool, pierce: bool, homing: bool, splash: float, tint: Color, owner: int = 0) -> void:
	if NetworkManager.is_host():
		cast("net_shot", [pos, vel, dmg, from_player, pierce, homing, splash, tint, owner])

func warn_zone(pos: Vector2, radius: float, time: float) -> void:
	cast("net_warn", [pos, time, radius])

func muzzle_fx(pos: Vector2, aim: Vector2, tint: Color, code: String = "", floor_y: float = INF) -> void:
	var style := code.to_lower()
	if style == "":
		style = "e"
	var dir := aim.normalized() if aim.length() > 0.1 else Vector2.RIGHT
	var flame := {"pos": pos, "aim": dir, "style": style, "cell": randi() % 8, "kind": "muzzle", "life": 0.05, "max": 0.05, "size": 34.0, "color": Color(1, 0.62, 0.26)}
	var ground := floor_y if floor_y != INF else pos.y + 44.0
	match style:
		"m":
			flame.size = randf_range(30.0, 42.0)
			_casing(pos - dir * 24.0, dir, 1, ground)
			kick -= dir * 0.5
			if randf() < 0.4:
				_wisp(pos, dir, 5.0, 0.5)
		"s":
			flame.size = 62.0
			flame.life = 0.075
			flame.max = 0.075
			_casing(pos - dir * 26.0, dir, 1, ground)
			kick -= dir * 3.6
			shake = maxf(shake, 0.22)
			for i in 4:
				_wisp(pos + dir * randf_range(4, 16), dir, randf_range(7.0, 11.0), 0.8)
			for i in 6:
				_fx({"pos": pos + dir * 8.0, "vel": dir.rotated(randf_range(-0.4, 0.4)) * randf_range(140, 330), "grav": 260.0, "life": 0.2, "max": 0.2, "color": Color(1, 0.75, 0.3), "kind": "spark", "size": 1.6})
		"l":
			flame.size = 50.0
			flame.life = 0.09
			flame.max = 0.09
			flame.color = Color(0.2, 1, 0.65)
			kick -= dir * 1.4
			for i in 3:
				_fx({"pos": pos, "vel": dir.rotated(randf_range(-1.3, 1.3)) * randf_range(50, 130), "life": 0.2, "max": 0.2, "color": Color(0.5, 1, 0.82), "kind": "spark", "size": 1.5})
		"h":
			flame.size = 40.0
			flame.life = 0.1
			flame.max = 0.1
			kick -= dir * 2.4
			shake = maxf(shake, 0.12)
			# Backblast: launch smoke goes out behind the tube as well.
			for i in 3:
				_wisp(pos, dir, randf_range(6.0, 9.0), 0.9)
				_wisp(pos - dir * 46.0, -dir, randf_range(8.0, 12.0), 1.0)
		_:
			flame.size = 30.0
			flame.color = Color(1, 0.4, 0.2)
	_fx(flame)

func _wisp(pos: Vector2, dir: Vector2, size: float, life: float) -> void:
	_fx({"pos": pos, "vel": dir * randf_range(16, 60) + Vector2(randf_range(-8, 8), randf_range(-14, -2)), "life": life, "max": life, "color": Color(0.62, 0.6, 0.57, 0.5), "kind": "smoke", "size": size, "rot": randf() * TAU})

func _casing(pos: Vector2, dir: Vector2, count: int, ground: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	for i in count:
		var toss := -dir * randf_range(18, 40) + side * randf_range(50, 90) + Vector2(0, randf_range(-70, -40))
		_fx({
			"pos": pos + side * 3.0,
			"vel": toss,
			"grav": 520.0,
			"ground": ground - 1.5,
			"tink": true,
			"spin": randf() * TAU,
			"spin_v": randf_range(-14, 14),
			"life": 1.3,
			"max": 1.3,
			"color": Color(0.96, 0.78, 0.32, 1),
			"kind": "shell",
			"size": 1.0,
		})

func vfx_burst(pos: Vector2, color: Color, heavy: bool = false) -> void:
	_fx({"pos": pos, "life": 0.08, "max": 0.08, "color": Color(1, 0.98, 0.94), "kind": "flash", "size": 14.0 if heavy else 8.0})
	_fx({"pos": pos, "life": 0.85 if heavy else 0.55, "max": 0.85 if heavy else 0.55, "rot": randf() * TAU, "color": color, "kind": "fire", "size": 30.0 if heavy else 18.0})
	_fx({"pos": pos, "life": 0.38, "max": 0.38, "color": Color(1, 0.72, 0.28, 0.9), "kind": "ring", "size": 16.0 if heavy else 10.0})
	_fx({"pos": pos, "vel": Vector2(randf_range(-6, 6), -12), "life": 0.85, "max": 0.85, "color": Color(0.08, 0.07, 0.06, 0.72), "kind": "smoke", "size": 16.0 if heavy else 10.0})
	if heavy:
		_fx({"pos": pos + Vector2(8, -6), "vel": Vector2(4, -16), "life": 0.95, "max": 0.95, "color": Color(0.06, 0.05, 0.05, 0.6), "kind": "smoke", "size": 20.0, "delay": 0.08})
	var n := 8 if heavy else 5
	for i in n:
		var dir := Vector2.from_angle(float(i) / float(n) * TAU + randf() * 0.35)
		_fx({
			"pos": pos,
			"vel": dir * randf_range(70, 170) + Vector2(0, randf_range(-30, 10)),
			"grav": 280.0,
			"life": randf_range(0.22, 0.42),
			"max": 0.42,
			"color": color.lightened(0.25),
			"kind": "shard",
			"size": randf_range(1.6, 2.8),
		})
	shake = maxf(shake, 0.48 if heavy else 0.2)

func _impact(s, killed: bool) -> void:
	var pos := Vector2(s.pos)
	var vel := Vector2(s.vel)
	if str(s.get("style", "")) == "l":
		_plasma(pos)
	elif str(s.get("style", "")) == "h" or float(s.splash) > 0.0:
		vfx_burst(pos, Color(1, 0.5, 0.16), true)
	else:
		_sparks(pos, vel, Color(1, 0.7, 0.35), 4)
		_wisp(pos, -vel.normalized(), 4.5, 0.45)
		if randf() < 0.3:
			AudioManager.play_take("sfx_ricochet", 1.0, 1.0, 0.12)
	if killed:
		_punch(vel, 0.3)

func _sparks(pos: Vector2, vel: Vector2, color: Color, count: int) -> void:
	if vfx.size() > PoolManager.fx_cap() - 8:
		count = mini(count, 2)
	_fx({"pos": pos, "life": 0.05, "max": 0.05, "color": Color(1, 1, 1), "kind": "flash", "size": 4.5})
	var base := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
	for i in count:
		var dir := base.rotated(randf_range(-1.2, 1.2))
		_fx({
			"pos": pos,
			"vel": dir * randf_range(60, 150) + Vector2(0, randf_range(-40, 10)),
			"grav": 340.0,
			"life": randf_range(0.16, 0.32),
			"max": 0.32,
			"color": color,
			"kind": "shard",
			"size": randf_range(1.3, 2.2),
		})

func _plasma(pos: Vector2) -> void:
	_fx({"pos": pos, "life": 0.08, "max": 0.08, "color": Color(0.8, 1, 0.95), "kind": "flash", "size": 6.0})
	for i in 4:
		var dir := Vector2.from_angle(randf() * TAU)
		_fx({"pos": pos, "vel": dir * randf_range(40, 90), "life": 0.16, "max": 0.16, "color": Color(0.4, 1, 0.8), "kind": "spark", "size": 1.8})

func _punch(dir: Vector2, power: float) -> void:
	shake = maxf(shake, power)
	hitstop = maxf(hitstop, 0.03)
	if dir.length() > 0.01:
		kick += dir.normalized() * power * 8.0

func _chain(pos: Vector2, times: int) -> void:
	for i in times:
		_fx({"pos": pos + Vector2(randf_range(-18, 18), randf_range(-14, 8)), "life": 0.01, "max": 0.5, "delay": float(i) * 0.09, "color": Color(1, 0.5, 0.16), "kind": "boom_delay", "size": 22.0 + float(i) * 4.0})

func puff(pos: Vector2) -> void:
	_fx({"pos": pos, "vel": Vector2(randf_range(-16, 16), randf_range(-22, -8)), "life": 0.38, "max": 0.38, "color": Color(0.62, 0.58, 0.5, 0.45), "kind": "puff", "size": 4.5})

func shockwave(pos: Vector2, color: Color) -> void:
	vfx_burst(pos, color, true)

func armor_break_fx(pos: Vector2, color: Color) -> void:
	hurt_flash = 1.0
	_punch(Vector2(0, -1), 0.7)
	_fx({"pos": pos, "life": 0.28, "max": 0.28, "color": Color(1, 0.35, 0.2, 0.9), "kind": "ring", "size": 18.0})
	_fx({"pos": pos, "life": 0.1, "max": 0.1, "color": Color(1, 0.95, 0.9), "kind": "flash", "size": 16.0})
	for i in 10:
		var dir := Vector2.from_angle(float(i) / 10.0 * TAU)
		_fx({"pos": pos, "vel": dir * randf_range(80, 160), "grav": 260.0, "life": 0.4, "max": 0.4, "color": color.lightened(0.2), "kind": "shard", "size": 2.2})

func _fx(v: Dictionary) -> void:
	if float(v.get("delay", 0.0)) <= 0.0 and vfx.size() >= PoolManager.fx_cap():
		return
	vfx.append(v)

func afterimage(pos: Vector2, _region: Rect2, _tex: Texture2D, _face: int) -> void:
	vfx.append({"pos": pos + Vector2(0, -30), "life": 0.18, "max": 0.18, "color": Color(0.7, 0.85, 1, 0.8)})

func notify_drop(code: String, pos: Vector2) -> void:
	if code == "":
		return
	if NetworkManager.is_host():
		var id := next_item
		_add_item("wpn", code, pos)
		cast("net_item", ["wpn", code, pos, id])
	else:
		NetworkManager.ask("net_drop_weapon", [code, pos])

func _add_shot(pos: Vector2, vel: Vector2, dmg: float, from_player: bool, pierce: bool, homing: bool, splash: float, tint: Color, owner: int) -> void:
	shots.append({
		"id": next_shot,
		"pos": pos,
		"vel": vel,
		"dmg": dmg,
		"from_player": from_player,
		"pierce": pierce,
		"homing": homing,
		"splash": splash,
		"tint": tint,
		"owner": owner,
		"life": 1.6,
		"hit": {},
		"style": _shot_style(from_player, pierce, homing, tint),
		"from": pos,
		"trail": 0.0,
	})
	next_shot += 1

func _shot_style(from_player: bool, pierce: bool, homing: bool, tint: Color) -> String:
	if not from_player:
		return "e"
	if pierce:
		return "l"
	if homing:
		return "h"
	if tint.g < 0.8:
		return "s"
	return "m"

func _weapon_data(code: String) -> WeaponData:
	var path := "res://resources/weapons/m.tres"
	match code:
		"S":
			path = "res://resources/weapons/s.tres"
		"L":
			path = "res://resources/weapons/l.tres"
		"H":
			path = "res://resources/weapons/h.tres"
	return WeaponData.bake(load(path))

func _spawn_weapon(pid: int, origin: Vector2, angle: float, code: String) -> void:
	var data := _weapon_data(code)
	if NetworkManager.is_host():
		var now := Time.get_ticks_msec()
		var gap := int(1000.0 / maxf(0.2, data.rate)) - 30
		if pid == NetworkManager.my_id:
			if now < int(shot_gate.get(pid, 0)):
				return
			shot_gate[pid] = now + gap
		else:
			# Packets arrive in bunches: allow a short burst, but not a faster gun.
			var due := maxi(int(shot_gate.get(pid, 0)), now - 500)
			if due > now + 60:
				return
			shot_gate[pid] = due + gap
	var aim := Vector2.from_angle(angle)
	var n := maxi(1, data.pellets)
	for i in n:
		var t := 0.0 if n == 1 else (float(i) / float(n - 1) - 0.5)
		var dir := aim.rotated(deg_to_rad(data.spread) * t)
		_add_shot(origin, dir * data.speed, data.damage, true, data.pierce, data.homing, data.splash, data.tint, pid)

func net_fire(pid: int, origin: Vector2, angle: float, code: String) -> void:
	_spawn_weapon(pid, origin, angle, code)
	if pid != NetworkManager.my_id:
		for p in players:
			if int(p.peer_id) == pid:
				p.recoil = 0.8
				muzzle_fx(origin, Vector2.from_angle(angle), Color(1, 0.8, 0.5), code, p.global_position.y)
		if local_player and local_player.global_position.distance_to(origin) < 620.0:
			AudioManager.weapon_sfx(code)

func net_shot(pos: Vector2, vel: Vector2, dmg: float, from_player: bool, pierce: bool, homing: bool, splash: float, tint: Color, owner: int) -> void:
	_add_shot(pos, vel, dmg, from_player, pierce, homing, splash, tint, owner)
	if not NetworkManager.is_host():
		AudioManager.play_take("sfx_gun_enemy", 0.9, 1.1, 0.05)
		muzzle_fx(pos, vel, Color(1, 0.55, 0.25))

func net_player_event(pid: int, tier: int, ev: String) -> void:
	for p in players:
		if int(p.peer_id) != pid:
			continue
		if ev == "dead":
			var code := ""
			if p.is_local():
				code = str(p.weapon.drop_held())
				notify_drop(code, p.global_position)
			p.apply_event(tier, ev)
		else:
			p.apply_event(tier, ev)
			if ev == "break":
				AudioManager.play_sfx("sfx_armor_break")
			elif ev == "down" and not p.is_local():
				say("隊友倒下了！站到他身邊救他")
			if ev == "revive":
				p.revive_p = 0.0
				if NetworkManager.in_room:
					AudioManager.play_sfx("sfx_revive")
				p.out = false
				p.down_t = 0.0

func net_respawn(pid: int, pos: Vector2) -> void:
	for p in players:
		if int(p.peer_id) == pid:
			p.respawn_timer = -1.0
			p.respawn_at(pos)

func net_grant(pid: int, code: String) -> void:
	for p in players:
		if int(p.peer_id) != pid or not p.is_local():
			continue
		var old := str(p.weapon.give(code))
		notify_drop(old, p.global_position + Vector2(0, -12))

func net_item(kind: String, code: String, pos: Vector2, id: int) -> void:
	for item in items:
		if int(item.id) == id:
			return
	items.append({"id": id, "kind": kind, "code": code, "pos": pos, "bob": 0.0})

func net_item_gone(id: int) -> void:
	var kept: Array = []
	for item in items:
		if int(item.id) != id:
			kept.append(item)
	items = kept

func net_drop_weapon(code: String, pos: Vector2) -> void:
	if not NetworkManager.is_host():
		return
	var id := next_item
	_add_item("wpn", code, pos)
	cast("net_item", ["wpn", code, pos, id])

func net_clear(packed: PackedInt32Array) -> void:
	var i := 0
	while i + 1 < packed.size():
		var c := Vector2i(packed[i], packed[i + 1])
		terrain.erase_cell(c)
		bridges.erase(c)
		i += 2

func net_crumble(x: int, y: int) -> void:
	var c := Vector2i(x, y)
	if crumble.has(c) and float(crumble[c]) < 0.0:
		crumble[c] = 0.32

func net_enemies(pack: PackedFloat32Array) -> void:
	for i in mini(enemies.size(), int(pack.size() / 3.0)):
		var e = enemies[i]
		if not is_instance_valid(e) or e.dead:
			continue
		var hp := pack[i * 3 + 2]
		if hp <= 0.0:
			e.hp = 0.0
			e.dead = true
			_down_fx(e, Vector2(e.global_position) + Vector2(0, -20), Vector2.RIGHT)
			continue
		e.net_at = Vector2(pack[i * 3], pack[i * 3 + 1])
		e.hp = hp

func net_boss_state(pack: Array) -> void:
	if boss == null or boss.dead:
		return
	boss.just_broke = false
	boss.take_net(pack)
	if boss.just_broke and not boss.dead:
		_chain(boss.break_at, 2)
		_punch(Vector2.RIGHT, 0.55)

func net_world(c: float, esc: float, pol: int, scroll: float, team: Array, vent: Array, rock: Array) -> void:
	# Ease towards the host's clock: moving platforms run on it and must not jump.
	clock = c if absf(clock - c) > 0.6 else lerpf(clock, c, 0.15)
	scroll_y = scroll if absf(scroll_y - scroll) > 60.0 else lerpf(scroll_y, scroll, 0.2)
	escape_t = esc
	if pol != polarity:
		polarity = pol
		AudioManager.play_sfx("sfx_ui", 0.8)
	for row in team:
		for p in players:
			if int(p.peer_id) == int(row[0]):
				if not p.is_local():
					p.armor_tier = int(row[1])
					p.out = bool(row[2])
				p.revive_p = float(row[3])
				p.down_t = float(row[4])
	for i in mini(vents.size(), vent.size()):
		var v: Dictionary = vents[i]
		if bool(vent[i][0]) and not v.on and local_player and absf(local_player.global_position.x - (float(v.x) + 0.5) * TILE) < 430.0:
			AudioManager.play_take("sfx_vent", 1.0, 1.0, 0.1)
		v.on = bool(vent[i][0])
		v.t = float(vent[i][1])
	for i in mini(rocks.size(), rock.size()):
		rocks[i].falling = bool(rock[i][0])
		rocks[i].pos = rock[i][1]
