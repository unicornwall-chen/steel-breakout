extends MarginContainer
## Co-op room: share the link, pick a hero, start.

const QR := preload("res://scenes/ui/qr_code.gd")
const ARTS := ["res://assets/aaa/hero_portrait.png", "res://assets/aaa/portrait_rex.png", "res://assets/aaa/portrait_elena.png", "res://assets/aaa/portrait_leo.png"]
const GOLD := Color("e2b15a")
const PAPER := Color("f2efe6")
const LINE := Color("d4b483")

var shell
static var typing := false
static var digits := ""

func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_constant_override("margin_left", int(maxf(48.0, InputConfig.safe.x + 16.0)))
	add_theme_constant_override("margin_right", int(maxf(48.0, InputConfig.safe.z + 16.0)))
	add_theme_constant_override("margin_top", 30)
	add_theme_constant_override("margin_bottom", int(maxf(30.0, InputConfig.safe.w + 8.0)))
	var net := NetworkManager
	if not net.in_room:
		if typing:
			_keypad()
		else:
			_door()
	elif net.my_id == 0 or not net.players.has(net.my_id):
		_joining()
	else:
		typing = false
		_room()

func _col(parent: Node, gap: int = 20) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

func _row(parent: Node, gap: int = 20) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r

func _text(parent: Node, text: String, size: int, color: Color) -> Label:
	var l: Label = shell._label(parent, text, 10, color)
	l.add_theme_font_size_override("font_size", size)
	return l

func _note(parent: Node) -> void:
	var l := _text(parent, NetworkManager.status, 42, LINE)
	shell.status_label = l

func _door() -> void:
	var c := _col(self, 26)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.custom_minimum_size.x = 1100
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	_text(c, "多人連線", 64, GOLD)
	_text(c, "兩到四支手機一起闖關。不用註冊，連同一個 Wi-Fi 最穩。", 40, PAPER)
	_note(c)
	shell._button(c, "開房間，傳連結給隊友", func(): NetworkManager.host_online())
	shell._button(c, "輸入房號加入", func():
		typing = true
		digits = ""
		shell._on_mode("lobby"))
	shell._button(c, "返回", func(): GameManager.go("title"))

func _keypad() -> void:
	var r := _row(self, 60)
	var left := _col(r, 24)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	_text(left, "輸入房號", 52, GOLD)
	var shown := _text(left, _dots(), 120, PAPER)
	_note(left)
	shell._button(left, "返回", func():
		typing = false
		NetworkManager.status = ""
		shell._on_mode("lobby"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	r.add_child(grid)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "加入"]:
		var b: Button = shell._button(grid, k, func():
			if k == "清除":
				digits = ""
			elif k == "加入":
				NetworkManager.join_online(digits)
			elif digits.length() < 4:
				digits += k
				if digits.length() == 4:
					NetworkManager.join_online(digits)
					return
			if is_instance_valid(shown):
				shown.text = _dots())
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 64 if k.length() == 1 else 44)

func _dots() -> String:
	var s := ""
	for i in 4:
		s += (digits[i] if i < digits.length() else "_") + " "
	return s.strip_edges()

func _joining() -> void:
	var c := _col(self, 30)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.custom_minimum_size.x = 1100
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	_text(c, "房間 %s" % NetworkManager.code, 64, GOLD)
	_note(c)
	shell._button(c, "取消", _leave)

func _leave() -> void:
	typing = false
	NetworkManager.leave_room()
	GameManager.go("title")

func _room() -> void:
	var net := NetworkManager
	var host: bool = net.is_host()
	var r := _row(self, 40)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(480, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 18)
	r.add_child(left)
	_text(left, "房號 %s" % net.code, 64, GOLD)
	var pic := QR.texture(net.room_link())
	if pic:
		var q := TextureRect.new()
		q.texture = pic
		q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		q.custom_minimum_size = Vector2(410, 410)
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		left.add_child(q)
	_text(left, "隊友用相機掃描，或", 36, PAPER)
	var share: Button = shell._button(left, "傳連結給隊友", func(): net.share_link())
	_glow(share)
	shell._button(left, "離開房間", _leave)
	var right := _col(r, 18)
	_note(right)
	var cards := _row(right, 16)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for c in StageCatalog.CHARACTERS:
		_card(cards, c)
	if host:
		var pick := _row(right, 16)
		_small(pick, "◀", func(): net.set_stage(net.stage_pick - 1))
		var name_l := _text(pick, "第 %d 關　%s" % [net.stage_pick, StageCatalog.stage(net.stage_pick).name], 38, PAPER)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_small(pick, "▶", func(): net.set_stage(net.stage_pick + 1))
		var diff: Button = shell._button(pick, "難度：%s" % GameManager.DIFF[net.diff_pick].name, func(): net.set_diff(net.diff_pick + 1))
		diff.size_flags_horizontal = Control.SIZE_FILL
		diff.custom_minimum_size.x = 320
		var go: Button = shell._button(right, "開始任務" if net.players.size() > 1 else "等隊友加入…", func(): net.request_start())
		if net.players.size() > 1:
			_glow(go)
		else:
			go.modulate.a = 0.55
	else:
		_text(right, "第 %d 關　%s　難度：%s" % [net.stage_pick, StageCatalog.stage(net.stage_pick).name, GameManager.DIFF[net.diff_pick].name], 38, PAPER)

func _small(parent: Node, text: String, cb: Callable) -> void:
	var b: Button = shell._button(parent, text, cb)
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size = Vector2(112, 112)

func _glow(b: Button) -> void:
	var s: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
	s.bg_color = Color(0.42, 0.28, 0.08)
	s.border_color = GOLD
	s.set_border_width_all(4)
	b.add_theme_stylebox_override("normal", s)

func _card(parent: Node, c: Dictionary) -> void:
	var net := NetworkManager
	var id := int(c.id)
	var owner_id := 0
	for pid in net.players:
		if int(net.players[pid].char) == id:
			owner_id = int(pid)
	var b: Button = shell._button(parent, "", func(): net.set_char(id))
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if owner_id == net.my_id:
		_glow(b)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 14
	v.offset_bottom = -14
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var face := TextureRect.new()
	face.texture = load(ARTS[id])
	face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(face)
	var tag := "你" if owner_id == net.my_id else ("房主" if owner_id == 1 else ("隊友" if owner_id > 0 else "可選"))
	for row in [[str(c.code), 46, PAPER], [tag, 40, GOLD if owner_id > 0 else Color(0.6, 0.6, 0.6)]]:
		var l := _text(v, row[0], row[1], row[2])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if owner_id > 0 and owner_id != net.my_id:
		face.modulate = Color(0.65, 0.65, 0.65)
