extends CanvasLayer

var root: Control
var status_label: Label
var join_buf := ""
var manual_buf := ""
var end_step := 0
var page := "title"

const INK := Color("0c0e12")
const LINE := Color("d4b483")
const PAPER := Color("f2efe6")
const AMBER := Color("e2b15a")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_apply_font()
	GameManager.mode_changed.connect(_on_mode)
	NetworkManager.lobby_changed.connect(func(): _on_mode(GameManager.mode))
	_on_mode(GameManager.mode)

func _apply_font() -> void:
	var path := "res://assets/fonts/GameFont.ttf"
	if not ResourceLoader.exists(path):
		return
	var font: Font = load(path)
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 16
	get_tree().root.theme = theme
	ThemeDB.fallback_font = font

func _process(_delta: float) -> void:
	if status_label:
		status_label.text = NetworkManager.status
	# One place decides both directions, so a single press can't resume and pause again.
	if InputConfig.pressed("pause"):
		if GameManager.mode == "pause":
			GameManager.go("play")
		elif GameManager.mode == "play":
			var st = get_tree().get_first_node_in_group("stage_root")
			if st != null and not st.locked and not st.finished:
				GameManager.go("pause")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
		var pressed := false
		if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
			pressed = event.pressed
		if pressed:
			AudioManager.unlock()

func _on_mode(mode: String) -> void:
	if mode == "ending" and page != "ending":
		end_step = 0
	var prev := page
	page = mode
	if root:
		root.queue_free()
	status_label = null
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE if mode == "play" else Control.MOUSE_FILTER_STOP
	add_child(root)
	if mode == "intro":
		var splash := preload("res://scenes/ui/walldy_splash.gd").new()
		root.add_child(splash)
		splash.finished.connect(func(): GameManager.go("title"))
		return
	if mode == "play":
		return
	if mode == "title" or mode == "character" or mode == "difficulty" or mode == "stages" or mode == "lobby" or mode == "manual" or mode == "settings" or mode == "help" or mode == "credits":
		AudioManager.play_music("mus_title")
		if prev != mode and prev != "intro":
			AudioManager.play_sfx("sfx_ui_move")
	if mode == "title":
		_title_screen()
		if prev == "intro":
			var veil := ColorRect.new()
			veil.color = Color.BLACK
			veil.set_anchors_preset(Control.PRESET_FULL_RECT)
			veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(veil)
			veil.create_tween().tween_property(veil, "color:a", 0.0, 0.5)
		return
	var bg := ColorRect.new()
	bg.color = Color(INK.r, INK.g, INK.b, 0.72 if mode == "pause" else 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := _column()
	root.add_child(box)
	match mode:
		"pause":
			_pause(box)
		"difficulty":
			_difficulty(box)
		"character":
			_character(box)
		"stages":
			_stages(box)
		"lobby":
			_lobby(box)
		"manual":
			_manual(box)
		"settings":
			_settings(box)
		"help":
			_help(box)
		"credits":
			_credits(box)
		"clear":
			_clear(box)
		"over":
			_over(box)
		"ending":
			_ending(box)
		_:
			_title(box)

func _column() -> Control:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(1120, 0)
	col.add_theme_constant_override("separation", 12)
	center.add_child(col)
	return center

func _title_screen() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = load("res://assets/aaa/title_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var frame := preload("res://scenes/ui/title_frame.gd").new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -430
	box.offset_right = 430
	box.offset_top = -416
	box.offset_bottom = -36
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	if GameManager.notice != "":
		_label(box, GameManager.notice, 16, Color(1, 0.7, 0.45))
	_button(box, "單人出擊", func(): GameManager.go("difficulty"))
	if NetworkManager.ENABLED:
		_button(box, "多人連線", func(): GameManager.go("lobby"))
	var grid := _grid(box)
	_button(grid, "關卡選擇", func(): GameManager.go("stages"))
	_button(grid, "操作說明", func(): GameManager.go("help"))
	_button(grid, "設定", func(): GameManager.go("settings"))
	_button(grid, "製作人員", func(): GameManager.go("credits"))

## Two buttons per row, so large buttons still fit on a phone held sideways.
func _grid(parent: Node) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	parent.add_child(grid)
	return grid

func _title(box: Control) -> void:
	_title_screen()

func _difficulty(box: Control) -> void:
	var col := _inner(box)
	_label(col, "選擇難度", 28, AMBER)
	for i in GameManager.DIFF.size():
		var d: Dictionary = GameManager.DIFF[i]
		var n := i
		_button(col, str(d.name), func():
			GameManager.difficulty = n
			GameManager.go("character")
		)
		_label(col, _solo_text(str(d.blurb)), 12, LINE)
	_button(col, "返回", func(): GameManager.go("title"))

## Drop the co-op wording while co-op is hidden.
func _solo_text(text: String) -> String:
	if NetworkManager.ENABLED:
		return text
	return text.replace("可隊友救援。", "").replace("沒有共用續關，只能隊友救援。", "沒有續關。").replace("共用續關", "續關")

func _character(box: Control) -> void:
	box.visible = false
	var wash := TextureRect.new()
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.texture = load("res://assets/aaa/title_bg.jpg")
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wash.modulate = Color(0.55, 0.58, 0.64)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wash)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.04, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.offset_left = maxf(36.0, InputConfig.safe.x + 12.0)
	wrap.offset_top = 28
	wrap.offset_right = -maxf(36.0, InputConfig.safe.z + 12.0)
	wrap.offset_bottom = -24
	wrap.add_theme_constant_override("separation", 12)
	root.add_child(wrap)
	_label(wrap, "選擇幹員", 32, AMBER)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(row)
	var arts := [
		["res://assets/aaa/hero_portrait.png", "res://assets/aaa/hero_marcus.png", "M　重型突擊步槍"],
		["res://assets/aaa/portrait_rex.png", "res://assets/aaa/hero_rex.png", "S　五連發散彈砲"],
		["res://assets/aaa/portrait_elena.png", "res://assets/aaa/hero_elena.png", "L　穿透電漿雷射"],
		["res://assets/aaa/portrait_leo.png", "res://assets/aaa/hero_leo.png", "H　微型飛彈"],
	]
	for c in StageCatalog.CHARACTERS:
		var id := int(c.id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(420, 0)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.05, 0.055, 0.07, 0.88)
		style.border_color = LINE
		style.set_border_width_all(2)
		style.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", style)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		card.add_child(col)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		col.add_child(head)
		var face := TextureRect.new()
		face.texture = load(arts[id][0])
		face.custom_minimum_size = Vector2(132, 132)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		head.add_child(face)
		var names := VBoxContainer.new()
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(names)
		_label(names, str(c.name), 18, PAPER)
		_label(names, "%s　%s" % [c.armor, c.code], 13, AMBER)
		_label(names, arts[id][2], 12, LINE)
		var body := TextureRect.new()
		body.texture = load(arts[id][1])
		body.custom_minimum_size = Vector2(240, 250)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		col.add_child(body)
		_label(col, str(c.quote), 11, PAPER)
		_button(col, "出戰", func():
			GameManager.selected_char = id
			NetworkManager.my_char = id
			if page == "character":
				GameManager.start_solo(1, false)
		)
		row.add_child(card)
	_button(wrap, "返回", func(): GameManager.go("difficulty"))

func _stages(box: Control) -> void:
	var col := _inner(box)
	_label(col, "關卡選擇", 26, AMBER)
	_label(col, "難度：%s" % GameManager.diff().name, 14, LINE)
	var row := HBoxContainer.new()
	col.add_child(row)
	for i in 3:
		var n := i
		_button(row, str(GameManager.DIFF[i].name), func():
			GameManager.difficulty = n
			_on_mode("stages")
		)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1120, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := _grid(scroll)
	for i in 10:
		var id := i + 1
		var st: Dictionary = StageCatalog.stage(id)
		_button(list, "%s\n頭目「%s」" % [st.title, st.boss], func():
			GameManager.selected_char = GameManager.selected_char
			GameManager.start_solo(id, true)
		)
	_button(col, "返回", func(): GameManager.go("title"))

func _lobby(box: Control) -> void:
	var col := _inner(box)
	_label(col, "多人連線", 28, AMBER)
	status_label = _label(col, NetworkManager.status, 13, LINE)
	if not NetworkManager.in_room:
		_button(col, "建立房間", func(): NetworkManager.host_online())
		var join_row := HBoxContainer.new()
		col.add_child(join_row)
		var edit := LineEdit.new()
		edit.placeholder_text = "四位數房號"
		edit.text = join_buf
		edit.custom_minimum_size = Vector2(180, 36)
		edit.max_length = 4
		edit.text_changed.connect(func(t): join_buf = t)
		join_row.add_child(edit)
		_button(join_row, "加入房間", func(): NetworkManager.join_online(join_buf))
		_button(col, "手動配對", func(): GameManager.go("manual"))
		_button(col, "返回", func(): GameManager.go("title"))
		return
	_label(col, "房間　%s" % NetworkManager.code, 28, AMBER)
	_button(col, "複製房號", func(): _copy(NetworkManager.code))
	_label(col, "難度　%s　　關卡　第 %d 關" % [GameManager.DIFF[NetworkManager.diff_pick].name, NetworkManager.stage_pick], 14, PAPER)
	if NetworkManager.is_host():
		var row := HBoxContainer.new()
		col.add_child(row)
		_button(row, "難度", func():
			NetworkManager.set_diff((NetworkManager.diff_pick + 1) % 3)
		)
		_button(row, "上一關", func(): NetworkManager.set_stage(maxi(1, NetworkManager.stage_pick - 1)))
		_button(row, "下一關", func(): NetworkManager.set_stage(mini(10, NetworkManager.stage_pick + 1)))
	for pid in NetworkManager.player_ids():
		var info: Dictionary = NetworkManager.players.get(pid, {})
		var ready := "就緒" if bool(info.get("ready", false)) else "準備中"
		if int(pid) == 1:
			ready = "主機"
		_label(col, "%s　%s　%s" % [info.get("name", "幹員"), ready, "你" if int(pid) == multiplayer.get_unique_id() else ""], 14, PAPER)
	_label(col, "選擇幹員", 16, AMBER)
	var chars := HBoxContainer.new()
	chars.add_theme_constant_override("separation", 10)
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(chars)
	var arts := [
		["res://assets/aaa/hero_portrait.png", "res://assets/aaa/hero_marcus.png"],
		["res://assets/aaa/portrait_rex.png", "res://assets/aaa/hero_rex.png"],
		["res://assets/aaa/portrait_elena.png", "res://assets/aaa/hero_elena.png"],
		["res://assets/aaa/portrait_leo.png", "res://assets/aaa/hero_leo.png"],
	]
	for c in StageCatalog.CHARACTERS:
		var id := int(c.id)
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(170, 0)
		var face := TextureRect.new()
		face.texture = load(arts[id][0])
		face.custom_minimum_size = Vector2(96, 96)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		card.add_child(face)
		var body := TextureRect.new()
		body.texture = load(arts[id][1])
		body.custom_minimum_size = Vector2(150, 180)
		body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(body)
		var picked := id == NetworkManager.my_char
		_button(card, "%s　%s" % [c.code, c.name], func(): NetworkManager.set_char(id))
		if picked:
			card.modulate = Color(1, 0.92, 0.7)
		chars.add_child(card)
	if not NetworkManager.is_host():
		_button(col, "就緒", func():
			var me: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(), {})
			NetworkManager.set_ready(not bool(me.get("ready", false)))
		)
	else:
		_button(col, "開始任務", func(): NetworkManager.request_start())
	_button(col, "離開房間", func():
		NetworkManager.leave_room()
		GameManager.go("title")
	)

func _manual(box: Control) -> void:
	var col := _inner(box)
	_label(col, "手動配對", 26, AMBER)
	_label(col, "若自動房號失敗，交換連線碼即可。不需要帳號。", 13, LINE)
	status_label = _label(col, NetworkManager.status, 13, PAPER)
	if NetworkManager.manual_hint != "":
		_label(col, NetworkManager.manual_hint, 12, LINE)
	var edit := TextEdit.new()
	edit.custom_minimum_size = Vector2(520, 90)
	edit.placeholder_text = "貼上對方的連線碼"
	edit.text = manual_buf
	edit.text_changed.connect(func(): manual_buf = edit.text)
	col.add_child(edit)
	if not NetworkManager.in_room:
		_button(col, "我當主機", func(): NetworkManager.start_manual_host())
	_button(col, "產生連線碼", func():
		if NetworkManager.is_host():
			NetworkManager.manual_make_offer()
		else:
			NetworkManager.manual_take_offer(manual_buf)
	)
	_button(col, "複製連線碼", func(): _copy(NetworkManager.manual_text))
	_button(col, "套用回應碼", func(): NetworkManager.manual_take_answer(manual_buf))
	_button(col, "返回大廳", func(): GameManager.go("lobby"))

func _settings(box: Control) -> void:
	var outer := _inner(box)
	_label(outer, "設定", 28, AMBER)
	var col := _grid(outer)
	_button(col, "音樂　%d%%" % int(SaveData.music * 100.0), func():
		SaveData.music = 0.0 if SaveData.music > 0.95 else SaveData.music + 0.15
		SaveData.save_data()
		AudioManager.apply_volumes()
		_on_mode("settings")
	)
	_button(col, "音效　%d%%" % int(SaveData.sfx * 100.0), func():
		SaveData.sfx = 0.0 if SaveData.sfx > 0.95 else SaveData.sfx + 0.15
		SaveData.save_data()
		AudioManager.apply_volumes()
		_on_mode("settings")
	)
	var q := "流暢" if SaveData.quality == 0 else "精緻"
	_button(col, "畫面　%s" % q, func():
		SaveData.quality = 1 - SaveData.quality
		SaveData.save_data()
		_quality()
		_on_mode("settings")
	)
	var modes: Array[String] = ["自動", "開", "關"]
	var touch: String = modes[clampi(SaveData.touch_mode, 0, 2)]
	_button(col, "觸控　%s" % touch, func():
		SaveData.touch_mode = (SaveData.touch_mode + 1) % 3
		SaveData.save_data()
		_on_mode("settings")
	)
	_button(col, "晃動　%s" % ("開" if SaveData.shake else "關"), func():
		SaveData.shake = not SaveData.shake
		SaveData.save_data()
		_on_mode("settings")
	)
	if OS.has_feature("web"):
		_button(col, "全螢幕　切換", func(): JavaScriptBridge.eval("window.steelFull&&window.steelFull(true)"))
	_label(outer, "流暢模式鎖定較低解析度，適合手機。精緻模式保留較清晰的畫面。", 12, LINE)
	_button(outer, "返回", func(): GameManager.go("title"))

func _help(box: Control) -> void:
	var col := _inner(box)
	_label(col, "操作說明", 26, AMBER)
	var lines := [
		"移動　方向鍵 / WASD / 左搖桿",
		"跳躍　K、空白鍵、手把 A　　按住下方再跳可落下薄平台",
		"射擊　J 按住連射、手把 X / RT",
		"垂直射擊　只按上就朝正上方；跳起後只按下就朝正下方",
		"鎖定瞄準　按住 Shift 或 L1，人停住並八向瞄準",
		"戰術推進　L、手把 B / R1　　1.5 秒冷卻，開場短暫無敵",
		"切換武器　I、Q、手把 Y",
		"救援隊友　靠近後按住 E、F 約 2 秒",
		"暫停　Esc、P、手把 Start、手機下方中央的暫停鍵",
		"手機請橫向。左側搖桿，右下角按鈕如下：",
	]
	for line in lines:
		if not NetworkManager.ENABLED:
			if line.begins_with("救援隊友"):
				continue
		_label(col, line, 13, PAPER)
	col.add_child(preload("res://scenes/ui/touch_legend.gd").new())
	_button(col, "返回", func(): GameManager.go("title"))

func _credits(box: Control) -> void:
	var col := _inner(box)
	_label(col, "製作人員", 26, AMBER)
	for line in [
		"企劃確認　威霖",
		"程式、關卡、美術、音樂　原創",
		"引擎　Godot 4.5　MIT",
		"介面字型　Droid Sans Fallback、DejaVu Sans（子集）",
		"配樂與音效為本作用合成器寫成，未使用商品音樂。",
		"深海的燈還亮著。",
	]:
		_label(col, line, 14, PAPER)
	_button(col, "返回", func(): GameManager.go("title"))

func _pause(box: Control) -> void:
	var col := _inner(box)
	_label(col, "暫停", 28, AMBER)
	_button(col, "繼續", func(): GameManager.go("play"))
	_button(col, "重新開始", func(): GameManager.retry())
	_button(col, "回標題", func():
		GameManager.playing = false
		GameManager.go("title")
	)

func _clear(box: Control) -> void:
	var col := _inner(box)
	var st: Dictionary = StageCatalog.stage(GameManager.stage_index)
	_label(col, "關卡通過", 28, AMBER)
	_label(col, str(st.title), 16, PAPER)
	_label(col, "評價　%s　%s" % [GameManager.pending_rank, GameManager.rank_name(GameManager.pending_rank)], 18, AMBER)
	_label(col, "分數　%d" % GameManager.score, 16, PAPER)
	if GameManager.stage_index < 10:
		_button(col, "下一關", func(): GameManager.next_stage())
	_button(col, "再打一次", func(): GameManager.retry())
	_button(col, "回標題", func(): GameManager.go("title"))

func _over(box: Control) -> void:
	var col := _inner(box)
	_label(col, "任務失敗", 28, Color(1, 0.45, 0.35))
	_label(col, "戰線還在。換一批彈匣再來。", 14, PAPER)
	_button(col, "再試一次", func(): GameManager.retry())
	_button(col, "回標題", func(): GameManager.go("title"))

func _ending(box: Control) -> void:
	var col := _inner(box)
	var steps := [
		["核心坍縮", "鑄皇的主腦熄了。熔爐一路安靜下來。"],
		["鐵幕解除", "城市外的封鎖閘逐層打開。風第一次吹進巷子。"],
		["夕陽荒原", "鋼架的影子拉得很長。評價　%s　%s\n分數　%d" % [GameManager.pending_rank, GameManager.rank_name(GameManager.pending_rank), GameManager.score]],
		["深海", "遠方海平面下，還有一座備用鑄造廠的燈沒有滅。"],
		["製作人員", "企劃確認　威霖\n程式、關卡、美術、音樂　原創\n謝謝你打到這裡。"],
	]
	var step: Array = steps[clampi(end_step, 0, steps.size() - 1)]
	_label(col, str(step[0]), 28, AMBER)
	_label(col, str(step[1]), 15, PAPER)
	if end_step < steps.size() - 1:
		_button(col, "繼續", func():
			end_step += 1
			page = ""
			_on_mode("ending")
		)
	else:
		_button(col, "回到標題", func():
			end_step = 0
			GameManager.go("title")
		)

func _inner(box: Control) -> VBoxContainer:
	var col := box.get_child(0) as VBoxContainer
	return col

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_font_size_override("font_size", maxi(28, int(size * 2.2)))
	lab.add_theme_color_override("font_color", color)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(lab)
	return lab

func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 112)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 40 if text.length() < 12 else 32)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.07, 0.08, 0.1, 0.78 if page == "title" else 1.0)
	normal.border_color = LINE
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(6)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.2, 0.16, 0.1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", AMBER)
	b.pressed.connect(func():
		AudioManager.unlock()
		AudioManager.play_sfx("sfx_ui")
		cb.call()
	)
	parent.add_child(b)
	return b

func _copy(text: String) -> void:
	if text == "":
		NetworkManager.status = "目前沒有可複製的內容。"
		return
	DisplayServer.clipboard_set(text)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("navigator.clipboard&&navigator.clipboard.writeText(%s)" % JSON.stringify(text))
	NetworkManager.status = "已複製。"

func _quality() -> void:
	var win := get_window()
	if SaveData.quality == 0:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	else:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
