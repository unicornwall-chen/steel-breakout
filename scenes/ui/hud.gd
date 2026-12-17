extends Control

const ITEMS := preload("res://scenes/ui/item_icons.gd")

var stage = null
const PORTRAITS: Array[Texture2D] = [
	preload("res://assets/aaa/hero_portrait.png"),
	preload("res://assets/aaa/portrait_rex.png"),
	preload("res://assets/aaa/portrait_elena.png"),
	preload("res://assets/aaa/portrait_leo.png"),
]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func refresh(s) -> void:
	stage = s
	queue_redraw()

func _process(_delta: float) -> void:
	# Keep the panels clear of the notch; the red hurt frame still runs edge to edge.
	offset_left = InputConfig.safe.x
	offset_right = -InputConfig.safe.z
	offset_top = InputConfig.safe.y
	queue_redraw()

func _draw() -> void:
	var s := size
	var font := get_theme_default_font()
	if font == null:
		return
	var local = _local()
	_player_panel(font, local)
	_status(font, s)
	if stage and stage.boss and stage.boss_started and not stage.boss.dead:
		_boss_bar(stage.boss, font, s)
	if stage and stage.escape_t >= 0.0:
		_center(font, s, "撤離　%d" % int(ceil(stage.escape_t)), 40, Color(1, 0.55, 0.32), 150)
	_team(font)
	draw_set_transform(-position, 0.0, Vector2.ONE)
	_vignette(get_viewport_rect().size)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const TEAM: Array[Color] = [Color(0.5, 0.78, 1), Color(1, 0.45, 0.38), Color(0.5, 0.95, 0.6), Color(1, 0.8, 0.4)]

## Name tags over teammates, an arrow at the edge when they are off-screen, and the rescue countdown.
func _team(font: Font) -> void:
	if stage == null or not NetworkManager.in_room:
		return
	var view := get_viewport_rect().size
	if stage.waiting:
		_center(font, size, "等待隊友準備…", 44, Color(1, 0.85, 0.5), view.y * 0.46)
	if stage.toast_t > 0.0:
		_center(font, size, stage.toast, 54, Color(1, 0.85, 0.5, clampf(stage.toast_t, 0.0, 1.0)), 270)
	var zoom: Vector2 = stage.cam.zoom
	for p in stage.players:
		if not is_instance_valid(p):
			continue
		var tint: Color = TEAM[clampi(int(p.char_id), 0, 3)]
		var at: Vector2 = (p.global_position + Vector2(0, -56) - stage.cam.get_screen_center_position()) * zoom + view * 0.5 - position
		if p.is_local():
			if p.armor_tier == 2 and not p.out:
				_center(font, size, "倒下了！等隊友來救　%d" % int(ceil(12.0 - p.down_t)), 44, Color(1, 0.5, 0.4), view.y * 0.4)
				_rescue(at, p)
			elif p.out:
				_center(font, size, "觀戰中" if p.respawn_timer <= 0.0 else "準備重返戰場…", 38, Color(1, 0.8, 0.6), view.y * 0.4)
			continue
		if p.out:
			continue
		var text := str(StageCatalog.character(p.char_id).code)
		if p.armor_tier == 2:
			text = "救我！ %d" % int(ceil(12.0 - p.down_t))
			tint = Color(1, 0.45, 0.35)
		elif NetworkManager.is_away(int(p.peer_id)) or (int(p.peer_id) != 1 and not NetworkManager.is_host() and NetworkManager.is_away(1)):
			text += "（離開畫面）"
		var off := at.x < 30.0 or at.x > size.x - 30.0
		if off:
			var right := at.x > size.x * 0.5
			at = Vector2(size.x - 60.0 if right else 60.0, clampf(at.y, 340.0, view.y - 330.0))
			var d := 1.0 if right else -1.0
			draw_colored_polygon(PackedVector2Array([at + Vector2(34 * d, 0), at + Vector2(4 * d, -22), at + Vector2(4 * d, 22)]), tint)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
			_text(font, Vector2(at.x - w - 12.0 if right else at.x + 12.0, at.y + 10.0), text, 38, tint)
		else:
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
			_text(font, Vector2(at.x - w * 0.5, at.y), text, 38, tint)
			_rescue(at + Vector2(0, 14), p)

func _rescue(at: Vector2, p) -> void:
	if p.armor_tier == 2 and float(p.revive_p) > 0.02:
		_bar(Rect2(at.x - 60, at.y, 120, 14), clampf(float(p.revive_p) / stage.REVIVE_TIME, 0.0, 1.0), Color(0.45, 1, 0.6))

func _vignette(s: Vector2) -> void:
	if stage == null:
		return
	var a := float(stage.get("hurt_flash"))
	if a <= 0.02:
		return
	var band := 86.0
	var col := Color(0.85, 0.05, 0.04, a * 0.55)
	draw_rect(Rect2(0, 0, s.x, band), col)
	draw_rect(Rect2(0, s.y - band, s.x, band), col)
	draw_rect(Rect2(0, 0, band, s.y), col)
	draw_rect(Rect2(s.x - band, 0, band, s.y), col)

func _local():
	if stage == null:
		return null
	for p in stage.players:
		if is_instance_valid(p) and p.is_local():
			return p
	return null

func _player_panel(font: Font, local) -> void:
	var plate := PackedVector2Array([
		Vector2(22, 20), Vector2(548, 20), Vector2(524, 292), Vector2(22, 292),
	])
	draw_colored_polygon(plate, Color(0.05, 0.055, 0.065, 0.84))
	draw_polyline(plate + PackedVector2Array([plate[0]]), Color(0.8, 0.64, 0.34, 0.95), 2.0)
	draw_line(Vector2(40, 168), Vector2(500, 168), Color(0.8, 0.64, 0.34, 0.35), 1.0)
	var who: Dictionary = StageCatalog.character(0 if local == null else int(local.char_id))
	var frame := Rect2(40, 38, 118, 118)
	draw_rect(frame.grow(4), Color(0.1, 0.09, 0.07))
	var pid := clampi(int(who.id), 0, PORTRAITS.size() - 1)
	if PORTRAITS[pid]:
		draw_texture_rect(PORTRAITS[pid], frame, false)
	else:
		var tint: Color = StageCatalog.COLOR_OF[pid]
		draw_rect(frame, tint.darkened(0.45))
	draw_rect(frame, Color(0.9, 0.75, 0.42), false, 2.0)
	_text(font, Vector2(176, 62), str(who.name).to_upper(), 26, Color(0.97, 0.93, 0.84))
	_text(font, Vector2(176, 94), "%s　%s" % [who.armor, who.code], 18, Color(0.78, 0.68, 0.46))
	_armor(font, local)
	_text(font, Vector2(176, 154), "生命  %d" % GameManager.lives, 20, Color(0.95, 0.93, 0.88))
	_weapons(font, local)

func _armor(font: Font, local) -> void:
	var tier := 0 if local == null else int(local.armor_tier)
	var label := "裝甲完整"
	var warn := false
	if tier == 1:
		label = "破甲"
		warn = true
	elif tier == 2:
		label = "待救援"
		warn = true
	elif tier >= 3:
		label = "陣亡"
		warn = true
	var pulse := 0.55 + sin(Time.get_ticks_msec() / 120.0) * 0.45
	_text(font, Vector2(176, 124), label, 16, Color(1, 0.38, 0.3) if warn else Color(0.55, 0.95, 0.82))
	var x := 292.0
	var y := 110.0
	_bar(Rect2(x, y, 196, 14), 1.0 if tier == 0 else 0.0, Color(0.35, 0.95, 0.78) if tier == 0 else Color(0.18, 0.18, 0.2))
	var inner := Color(0.2, 0.7, 0.55)
	if warn:
		inner = Color(0.95, 0.22, 0.16).lerp(Color(0.45, 0.05, 0.04), 1.0 - pulse)
	elif tier >= 3:
		inner = Color(0.18, 0.18, 0.2)
	_bar(Rect2(x, y + 20, 196, 14), 1.0 if tier <= 1 else 0.0, inner)

func _bar(rect: Rect2, ratio: float, fill: Color) -> void:
	draw_rect(rect, Color(0.02, 0.02, 0.03, 0.9))
	if ratio > 0.0:
		draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2((rect.size.x - 2) * ratio, rect.size.y - 2)), fill)
		draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2((rect.size.x - 2) * ratio, 3)), Color(1, 1, 1, 0.28))
	draw_rect(rect, Color(0.75, 0.62, 0.36, 0.8), false, 1.0)

func _weapons(font: Font, local) -> void:
	if local == null or local.weapon == null:
		return
	var wpn = local.weapon
	for i in 2:
		var id: int = int(wpn.slots[i])
		var code := "—"
		var name := "空槽" if i == 1 else "未裝備"
		if id >= 0 and id < wpn.LIST.size():
			code = str(wpn.LIST[id].code)
			name = str(wpn.LIST[id].display_name)
		var active := i == int(wpn.index)
		var box := Rect2(40, 184 + i * 46, 456, 40)
		draw_rect(box, Color(0.16, 0.12, 0.06, 0.92) if active else Color(0.07, 0.075, 0.09, 0.88))
		draw_rect(box, Color(0.95, 0.78, 0.4) if active else Color(0.4, 0.36, 0.28), false, 1.5 if active else 1.0)
		if id >= 0:
			ITEMS.icon(self, code, box.position + Vector2(29, 20), 15.0, ITEMS.tint(code) if active else Color(0.6, 0.58, 0.54))
		else:
			_text(font, box.position + Vector2(14, 28), code, 22, Color(0.7, 0.66, 0.58))
		_text(font, box.position + Vector2(58, 28), name, 20, Color(0.97, 0.94, 0.88))

func _status(font: Font, s: Vector2) -> void:
	var box := Rect2(s.x - 430, 20, 406, 132)
	draw_rect(box, Color(0.05, 0.055, 0.065, 0.8))
	draw_rect(box, Color(0.8, 0.64, 0.34, 0.9), false, 1.5)
	var stage_no := 1
	var stage_name := "灰燼外哨"
	if stage:
		stage_no = int(stage.stage_id)
		stage_name = str(stage.info.name)
	_text(font, box.position + Vector2(18, 36), "STAGE %02d | %s" % [stage_no, stage_name], 22, Color(0.97, 0.9, 0.72))
	_text(font, box.position + Vector2(18, 70), "難度　%s" % str(GameManager.diff().name), 18, Color(0.82, 0.78, 0.7))
	_text(font, box.position + Vector2(18, 108), "分數  %d" % GameManager.score, 26, Color(0.98, 0.95, 0.88))
	var combo := "無損  %d" % GameManager.combo if GameManager.combo > 0 else "無損  —"
	_text(font, box.position + Vector2(230, 108), combo, 20, Color(1, 0.82, 0.4))

func _boss_bar(boss, font: Font, s: Vector2) -> void:
	var box := Rect2(560, 20, s.x - 430 - 580, 118)
	draw_rect(box, Color(0.04, 0.035, 0.04, 0.88))
	draw_rect(box, Color(0.85, 0.28, 0.16, 0.95), false, 2.0)
	var title := "IRON SPIDER | %s「%s」" % [boss.class_name_zh, boss.display_name]
	if int(boss.stage_id) != 1:
		title = "%s「%s」" % [boss.class_name_zh, boss.display_name]
	if int(boss.phase) == 2:
		title += "　第二階段"
	_text(font, box.position + Vector2(16, 32), title, 22, Color(1, 0.72, 0.48))
	var total := 0.0
	var max_hp := 0.0
	for p in boss.parts:
		total += float(p.hp)
		max_hp += float(p.max)
	var ratio := clampf(total / maxf(1.0, max_hp), 0.0, 1.0)
	var bar := Rect2(box.position + Vector2(16, 46), Vector2(box.size.x - 32, 18))
	draw_rect(bar, Color(0.08, 0.04, 0.04))
	var fill := Color(0.95, 0.28, 0.14) if int(boss.phase) == 1 else Color(1, 0.45, 0.12)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), fill)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, 4)), Color(1, 0.85, 0.6, 0.45))
	var x := box.position.x + 16
	var slot := (box.size.x - 32) / maxf(1.0, float(boss.parts.size()))
	for p in boss.parts:
		var pr := clampf(float(p.hp) / maxf(1.0, float(p.max)), 0.0, 1.0)
		var c := Color(0.95, 0.45, 0.22)
		if p.core and not boss.core_open:
			c = Color(0.35, 0.32, 0.3)
		elif p.dead:
			c = Color(0.25, 0.22, 0.2)
		elif p.core:
			c = Color(1, 0.72, 0.28)
		var tick := Rect2(x, box.position.y + 72, slot - 8, 12)
		draw_rect(tick, Color(0.1, 0.08, 0.08))
		draw_rect(Rect2(tick.position, Vector2(tick.size.x * pr, tick.size.y)), c)
		var label_c := Color(0.72, 0.28, 0.2) if p.dead else Color(0.9, 0.86, 0.78)
		_text(font, Vector2(x, box.position.y + 106), str(p.name), 15, label_c)
		x += slot

func _center(font: Font, s: Vector2, text: String, size: int, color: Color, y: float) -> void:
	_text(font, Vector2(0, y), text, size, color, s.x)

func _text(font: Font, at: Vector2, text: String, size: int, color: Color, width: float = -1) -> void:
	var align := HORIZONTAL_ALIGNMENT_LEFT if width < 0.0 else HORIZONTAL_ALIGNMENT_CENTER
	draw_string(font, at + Vector2(1, 1), text, align, width, size, Color(0, 0, 0, 0.75))
	draw_string(font, at, text, align, width, size, color)
