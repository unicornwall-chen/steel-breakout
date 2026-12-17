extends Node

signal mode_changed(mode: String)
signal hud_changed

const DIFF := [
	{"name": "容易", "hp": 0.8, "fire": 0.8, "bullet": 0.82, "lives": 5, "revives": 5, "combo": 10, "telegraph": 1.38, "extra": false,
		"blurb": "敵方較弱、彈速較慢。生命 ×5，續關充裕，頭目前搖較長。可隊友救援。"},
	{"name": "一般", "hp": 1.0, "fire": 1.0, "bullet": 1.0, "lives": 3, "revives": 3, "combo": 15, "telegraph": 1.0, "extra": false,
		"blurb": "標準配置。生命 ×3，共用續關 ×3。可隊友救援。"},
	{"name": "困難", "hp": 1.3, "fire": 1.25, "bullet": 1.12, "lives": 2, "revives": 0, "combo": 20, "telegraph": 0.7, "extra": true,
		"blurb": "敵方強韌、彈幕更密、二階追加攻擊。生命 ×2。沒有共用續關，只能隊友救援。"},
]
const P_ENEMY := {1: 1.0, 2: 1.3, 3: 1.6, 4: 1.9}
const P_BOSS := {1: 1.0, 2: 1.6, 3: 2.2, 4: 2.8}

var mode := "title"
var difficulty := 1
var stage_index := 1
var practice := false
var lives := 3
var revives := 3
var score := 0
var combo := 0
var hits := 0
var deaths := 0
var stage_time := 0.0
var run_time := 0.0
var playing := false
var chars := {1: 0}
var selected_char := 0
var notice := ""
var demo_boss := false
var demo_combat := false
var demo_damage := false
var demo_telegraph := false
var force_touch := false
var escape := false
var pending_rank := "B"
var campaign := false
var launch_id := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_read_launch()

func _process(delta: float) -> void:
	if playing and mode == "play":
		stage_time += delta
		run_time += delta

func diff() -> Dictionary:
	return DIFF[clampi(difficulty, 0, 2)]

func player_count() -> int:
	return maxi(1, NetworkManager.player_ids().size() if playing else chars.size())

func enemy_mul() -> float:
	return float(diff().hp) * float(P_ENEMY.get(maxi(1, chars.size()), 1.0))

func boss_mul() -> float:
	return float(diff().hp) * float(P_BOSS.get(maxi(1, chars.size()), 1.0))

func go(next: String) -> void:
	mode = next
	if next == "play":
		playing = true
		get_tree().paused = false
	elif next == "pause":
		get_tree().paused = true
	else:
		if next != "play":
			get_tree().paused = false
	mode_changed.emit(next)

func start_solo(stage: int, practice_mode: bool) -> void:
	NetworkManager.ensure_offline()
	NetworkManager.my_char = selected_char
	chars = {1: selected_char}
	practice = practice_mode
	campaign = not practice_mode
	stage_index = stage
	var keep_demo := demo_boss
	var keep_combat := demo_combat
	var keep_damage := demo_damage
	var keep_telegraph := demo_telegraph
	_fresh_run()
	demo_boss = keep_demo
	demo_combat = keep_combat
	demo_damage = keep_damage
	demo_telegraph = keep_telegraph
	launch_id += 1
	AudioManager.unlock()
	go("play")

func begin_online(stage: int, diff_id: int, char_map: Dictionary) -> void:
	difficulty = clampi(diff_id, 0, 2)
	chars = char_map
	if chars.is_empty():
		chars = {multiplayer.get_unique_id(): selected_char}
	practice = stage != 1
	campaign = stage == 1
	stage_index = stage
	_fresh_run()
	demo_boss = false
	demo_combat = false
	demo_damage = false
	demo_telegraph = false
	launch_id += 1
	AudioManager.unlock()
	go("play")

func _fresh_run() -> void:
	var d := diff()
	lives = int(d.lives)
	revives = int(d.revives)
	score = 0
	combo = 0
	hits = 0
	deaths = 0
	stage_time = 0.0
	run_time = 0.0
	escape = false
	playing = true
	notice = ""

func next_stage() -> void:
	if stage_index >= 10:
		go("ending")
		return
	stage_index += 1
	stage_time = 0.0
	escape = false
	launch_id += 1
	go("play")

func retry() -> void:
	_fresh_run()
	launch_id += 1
	go("play")

func abort_to_lobby(text: String) -> void:
	playing = false
	get_tree().paused = false
	notice = text
	go("lobby" if NetworkManager.in_room else "title")

func drop_peer(id: int) -> void:
	chars.erase(id)
	hud_changed.emit()

func add_score(v: int) -> void:
	if not NetworkManager.is_host():
		return
	score += v
	_push_hud()

func note_kill() -> void:
	if not NetworkManager.is_host():
		return
	combo += 1
	var bonus := 1.0 + float(combo) * 0.05
	score += int(100.0 * bonus)
	_push_hud()

func note_hit() -> void:
	if not NetworkManager.is_host():
		return
	hits += 1
	combo = 0
	_push_hud()

func note_death() -> void:
	if not NetworkManager.is_host():
		return
	deaths += 1
	combo = 0
	_push_hud()

func spend_life() -> bool:
	if not NetworkManager.is_host():
		return false
	if lives > 1:
		lives -= 1
		_push_hud()
		return true
	lives = 0
	_push_hud()
	return false

func spend_revive() -> bool:
	if revives <= 0:
		return false
	revives -= 1
	lives = int(diff().lives)
	_push_hud()
	return true

func rank() -> String:
	if deaths == 0 and hits <= 2:
		return "S"
	if deaths <= 1 and hits <= 8:
		return "A"
	if deaths <= 3:
		return "B"
	return "C"

func rank_name(r: String) -> String:
	match r:
		"S":
			return "完美突圍"
		"A":
			return "戰線先鋒"
		"B":
			return "突圍成功"
		_:
			return "慘勝"

func on_cleared() -> void:
	pending_rank = rank()
	SaveData.mark_clear(stage_index, score)
	playing = false
	if stage_index >= 10 and not practice:
		go("ending")
	else:
		go("clear")

func on_game_over() -> void:
	pending_rank = rank()
	playing = false
	go("over")

func _push_hud() -> void:
	rpc("rpc_hud", score, combo, lives, revives, hits, deaths)

@rpc("any_peer", "call_local", "unreliable")
func rpc_hud(sc: int, cb: int, lv: int, rv: int, ht: int, dt: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	score = sc
	combo = cb
	lives = lv
	revives = rv
	hits = ht
	deaths = dt
	hud_changed.emit()

func _read_launch() -> void:
	var q := ""
	if OS.has_feature("web"):
		var got = JavaScriptBridge.eval("window.location.search")
		q = str(got) if got != null else ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo") or arg.find("=") >= 0:
			q += "&" + arg.trim_prefix("--").trim_prefix("?")
	if q.find("touch=1") >= 0:
		force_touch = true
	if q.find("damaged=1") >= 0:
		demo_damage = true
	if q.find("telegraph=1") >= 0:
		demo_telegraph = true
	var select_jump := q.find("select=1") >= 0
	var boss_jump := q.find("boss=1") >= 0 or q.find("demo=boss") >= 0 or q.find("telegraph=1") >= 0
	var play_jump := q.find("demo=play") >= 0 or q.find("stage=") >= 0 or q.find("combat=1") >= 0
	var lobby_jump := NetworkManager.ENABLED and q.find("demo=lobby") >= 0 and not boss_jump and not play_jump
	if not select_jump and not boss_jump and not play_jump and not lobby_jump:
		mode = "intro"
	if q.find("combat=1") >= 0:
		demo_combat = true
	if select_jump:
		call_deferred("go", "character")
		return
	if lobby_jump:
		call_deferred("_demo_lobby")
	elif boss_jump:
		demo_boss = true
		_auto_stage(q)
	elif play_jump:
		demo_boss = false
		_auto_stage(q)

func _auto_stage(q: String) -> void:
	var n := 1
	var at := q.find("stage=")
	if at >= 0:
		var num := ""
		for i in range(at + 6, q.length()):
			var ch := q[i]
			if ch < "0" or ch > "9":
				break
			num += ch
		if num != "":
			n = int(num)
	difficulty = 1
	selected_char = _query_hero(q)
	practice = true
	campaign = false
	stage_index = clampi(n, 1, 10)
	call_deferred("_kick_demo")

func _query_hero(q: String) -> int:
	var at := q.find("hero=")
	if at < 0:
		return 0
	var ch := q.substr(at + 5, 1)
	if ch < "0" or ch > "3":
		return 0
	return int(ch)

func _demo_lobby() -> void:
	go("lobby")
	NetworkManager.host_online()

func _kick_demo() -> void:
	start_solo(stage_index, true)
	if demo_boss:
		demo_boss = true
