extends Node
## Co-op over a link. The host opens a room; whoever opens the link joins it directly, phone to phone.
## Web builds talk through export/net.js (PeerJS, WebRTC). Desktop builds use local TCP, for testing.
## The host is always player 1 and decides every hit; messages between guests pass through it.

signal status_changed(text: String)
signal lobby_changed
signal net_notice(text: String)

const MAX := 4
const TCP_PORT := 47124
## Silence, in seconds, before a teammate counts as away, and before they are dropped.
const AWAY := 5.0
const LOST := 40.0
## Calls a guest may make; everything else only counts when it comes from the host.
const GUEST_MAY := ["net_fire", "net_state", "net_crumble", "net_drop_weapon", "net_ready"]

var code := ""
var status := ""
var in_room := false
var my_id := 1
var my_char := 0
var stage_pick := 1
var diff_pick := 1
var busy := false
var run_no := 0
## pid -> {"char": int}
var players := {1: {"char": 0}}
## pid -> seconds since we last heard from them
var quiet := {}

var _role := ""
var _web := false
var _js
var _links := {}
var _out := {}
var _loose := {}
var _beat := 0.0
var _srv: TCPServer
var _tcp := {}
var _buf := {}
var _next_tcp := 2

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200
	_web = OS.has_feature("web")
	if _web:
		_js = JavaScriptBridge.get_interface("SteelNet")

func available() -> bool:
	return not _web or _js != null

func is_host() -> bool:
	return _role != "guest"

func linked() -> bool:
	return _role == "host" or not _links.is_empty()

func player_ids() -> Array:
	var ids: Array = players.keys()
	ids.sort()
	return ids

func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

# ---------------------------------------------------------------- rooms

func ensure_offline() -> void:
	_close()
	my_id = 1
	players = {1: {"char": my_char}}
	in_room = false
	busy = false
	code = ""
	status = ""

func host_online() -> void:
	ensure_offline()
	if not available():
		_set_status("這個瀏覽器不支援連線。")
		return
	_role = "host"
	in_room = true
	_open_room()

func _open_room() -> void:
	code = str(randi() % 9000 + 1000)
	_set_status("正在開房間…")
	if _web:
		_js.host(code)
	else:
		_srv = TCPServer.new()
		_set_status("等待隊友加入…" if _srv.listen(TCP_PORT, "127.0.0.1") == OK else "無法開房間。")
	lobby_changed.emit()

func join_online(room: String) -> void:
	ensure_offline()
	if room.length() != 4 or not room.is_valid_int():
		_set_status("房號是 4 個數字。")
		return
	if not available():
		_set_status("這個瀏覽器不支援連線。")
		return
	_role = "guest"
	in_room = true
	my_id = 0
	players = {}
	code = room
	_set_status("正在連線到房間 %s…" % room)
	if _web:
		_js.join(code)
	else:
		var c := StreamPeerTCP.new()
		c.connect_to_host("127.0.0.1", TCP_PORT)
		_tcp[1] = c
		_buf[1] = PackedByteArray()
	lobby_changed.emit()

func leave_room() -> void:
	_flush()
	ensure_offline()
	lobby_changed.emit()

func room_link() -> String:
	var base := str(_js.base()) if _web and _js else "https://unicornwall-chen.github.io/steel-breakout/"
	return "%s?room=%s" % [base, code]

func share_link() -> void:
	if _web and _js:
		_js.share(room_link(), "一起玩鋼鐵突圍！房號 %s" % code)
	else:
		DisplayServer.clipboard_set(room_link())
		_set_status("已複製連結。")

func set_char(c: int) -> void:
	if not free_char(c):
		return
	my_char = clampi(c, 0, 3)
	if is_host():
		players[1].char = my_char
		_push_lobby()
	else:
		_put(1, ["char", my_char])

func free_char(c: int) -> bool:
	for pid in players:
		if int(pid) != my_id and int(players[pid].char) == c:
			return false
	return true

func set_stage(s: int) -> void:
	if is_host():
		stage_pick = wrapi(s, 1, 11)
		_push_lobby()

func set_diff(d: int) -> void:
	if is_host():
		diff_pick = wrapi(d, 0, 3)
		_push_lobby()

## Host: put everyone in the room into the same stage.
func launch(stage: int, fresh: bool) -> void:
	if not is_host():
		return
	var chars := {}
	for pid in players:
		chars[int(pid)] = int(players[pid].char)
	run_no += 1
	busy = true
	var d := {"run": run_no, "stage": stage, "diff": diff_pick, "chars": chars, "fresh": fresh}
	_all(["launch", d])
	_push_lobby()
	GameManager.begin_online(d)

func request_start() -> void:
	if players.size() < 2:
		_set_status("還沒有隊友加入。先把連結傳給他。")
		return
	launch(stage_pick, true)

## Host decides when a stage ends; pausing works from either side.
func share_mode(mode: String, data: Dictionary = {}) -> void:
	if not in_room:
		return
	if is_host():
		busy = mode == "play" or mode == "pause"
		_all(["mode", mode, data])
		_push_lobby()
	elif mode == "pause" or mode == "play":
		_put(1, ["mode", mode, {}])

# ---------------------------------------------------------------- calls into the running stage

## Run a stage function on every other phone. A guest's goes to the host, which passes it on.
func spread(method: String, args: Array, loose: bool = false) -> void:
	if in_room:
		_all(["call", run_no, method, args], loose)

## Ask the host to run a stage function.
func ask(method: String, args: Array) -> void:
	if is_host():
		_stage_call(method, args)
	else:
		_put(1, ["call", run_no, method, args])

func _stage_call(method: String, args: Array) -> void:
	var st = get_tree().get_first_node_in_group("stage_root")
	if st != null and not st.is_queued_for_deletion() and st.has_method(method):
		st.callv(method, args)

func push_hud() -> void:
	if in_room and is_host():
		_all(["hud", GameManager.hud_pack()])

# ---------------------------------------------------------------- messages

func _handle(from: int, m: Array) -> void:
	if m.is_empty():
		return
	var host := is_host()
	match str(m[0]):
		"hello":
			if host:
				_admit(from, str(m[1]), int(m[2]))
		"no":
			if not host:
				var why := str(m[1])
				ensure_offline()
				_set_status(why)
				lobby_changed.emit()
		"lobby":
			if not host:
				my_id = int(m[1])
				var d: Dictionary = m[2]
				players = d.players
				stage_pick = int(d.stage)
				diff_pick = int(d.diff)
				busy = bool(d.busy)
				run_no = int(d.run) if not GameManager.playing else run_no
				if players.has(my_id):
					my_char = int(players[my_id].char)
				_set_status("隊友正在闖關，這關結束就會一起加入。" if busy and not GameManager.playing else "已連上！等房主按開始。")
				lobby_changed.emit()
		"char":
			if host and players.has(from):
				var c := clampi(int(m[1]), 0, 3)
				for pid in players:
					if int(pid) != from and int(players[pid].char) == c:
						return
				players[from].char = c
				_push_lobby()
		"launch":
			if not host:
				run_no = int(m[1].run)
				GameManager.begin_online(m[1])
		"mode":
			if host:
				if (str(m[1]) == "pause" and GameManager.mode == "play") or (str(m[1]) == "play" and GameManager.mode == "pause"):
					GameManager.go(str(m[1]))
					share_mode(str(m[1]))
			else:
				GameManager.net_mode(str(m[1]), m[2])
		"hud":
			if not host:
				GameManager.take_hud(m[1])
		"call":
			if int(m[1]) != run_no or not GameManager.playing:
				return
			var method := str(m[2])
			var args: Array = m[3]
			if host:
				if not GUEST_MAY.has(method):
					return
				if method != "net_crumble" and method != "net_drop_weapon" and (args.is_empty() or int(args[0]) != from):
					return
				_stage_call(method, args)
				if method == "net_fire" or method == "net_state" or method == "net_crumble":
					for pid in _links:
						if int(pid) != from:
							_put(pid, m, method == "net_state")
			elif method.begins_with("net_"):
				_stage_call(method, args)

func _admit(from: int, ver: String, want: int) -> void:
	var why := ""
	if ver != version():
		why = "兩邊的遊戲版本不同，請都重新整理頁面。"
	elif players.size() >= MAX:
		why = "房間已滿，最多 4 人。"
	if why != "":
		_put(from, ["no", why])
		_flush()
		_links.erase(from)
		if _web:
			_js.drop(from)
		return
	var c := clampi(want, 0, 3)
	var taken := []
	for pid in players:
		taken.append(int(players[pid].char))
	while taken.has(c):
		c = (c + 1) % 4
	players[from] = {"char": c}
	AudioManager.play_sfx("sfx_pickup")
	_set_status("隊友加入了！目前 %d 人。" % players.size())
	_push_lobby()

func _push_lobby() -> void:
	if is_host():
		for pid in _links:
			if players.has(pid):
				_put(pid, ["lobby", pid, {"players": players, "stage": stage_pick, "diff": diff_pick, "busy": busy, "run": run_no}])
	lobby_changed.emit()

func _opened(n: int) -> void:
	_links[n] = true
	quiet[n] = 0.0
	_out[n] = []
	_loose[n] = []
	if not is_host():
		_set_status("連上了，正在進房間…")
		_put(1, ["hello", version(), my_char])

func _lost(n: int) -> void:
	if not _links.has(n):
		return
	_links.erase(n)
	quiet.erase(n)
	_out.erase(n)
	_loose.erase(n)
	if is_host():
		if players.has(n):
			players.erase(n)
			_set_status("有隊友離開了。")
			net_notice.emit("隊友離開了")
			if GameManager.playing:
				_stage_call("net_gone", [n])
				spread("net_gone", [n])
			GameManager.chars.erase(n)
			_push_lobby()
		return
	var room := code
	var was := GameManager.playing
	ensure_offline()
	_set_status("和房主的連線中斷了。可以用房號 %s 再加入一次。" % room)
	if was:
		GameManager.abort_to_lobby("")
	else:
		lobby_changed.emit()

# ---------------------------------------------------------------- transport

func _put(n: int, m: Array, loose: bool = false) -> void:
	var box: Dictionary = _loose if loose else _out
	if box.has(n):
		box[n].append(m)

func _all(m: Array, loose: bool = false) -> void:
	for n in _links:
		_put(n, m, loose)

func _process(delta: float) -> void:
	if _role == "":
		return
	if _web:
		_poll_web()
	else:
		_poll_tcp()
	_beat += delta
	if _beat > 1.0:
		_beat = 0.0
		_all(["hi"])
	for n in _links.keys():
		quiet[n] = float(quiet[n]) + minf(delta, 0.25)
		if float(quiet[n]) > LOST:
			if _web:
				_js.drop(n)
			_lost(n)
	_flush()

func is_away(pid: int) -> bool:
	return float(quiet.get(pid, 0.0)) > AWAY

func _flush() -> void:
	for n in _links.keys():
		for loose in [false, true]:
			var box: Dictionary = _loose if loose else _out
			if not box.has(n) or box[n].is_empty():
				continue
			var queue: Array = box[n]
			box[n] = []
			# Keep each packet under the data channel's size limit.
			var part: Array = []
			var size := 0
			for m in queue:
				var add := var_to_bytes(m).size()
				if size + add > 9000 and not part.is_empty():
					_send(n, part, loose)
					part = []
					size = 0
				part.append(m)
				size += add
			_send(n, part, loose)

func _send(n: int, part: Array, loose: bool) -> void:
	var raw := var_to_bytes(part)
	if _web:
		_js.send(n, Marshalls.raw_to_base64(raw), "1" if loose else "0")
	elif _tcp.has(n):
		var head := PackedByteArray()
		head.resize(4)
		head.encode_u32(0, raw.size())
		_tcp[n].put_data(head + raw)

func _took(n: int, raw: PackedByteArray) -> void:
	if not _links.has(n):
		return
	quiet[n] = 0.0
	var part = bytes_to_var(raw)
	if typeof(part) != TYPE_ARRAY:
		return
	for m in part:
		if typeof(m) == TYPE_ARRAY and _links.has(n):
			_handle(n, m)

func _poll_web() -> void:
	var got = _js.poll()
	if typeof(got) != TYPE_STRING or got == "":
		return
	for line in got.split("\n", false):
		var rest: String = line.substr(2)
		match line.left(2):
			"d:":
				var at := rest.find(":")
				_took(int(rest.left(at)), Marshalls.base64_to_raw(rest.substr(at + 1)))
			"o:":
				_opened(int(rest))
			"c:":
				_lost(int(rest))
			"s:":
				_web_status(rest)
			"m:":
				_set_status({"shared": "連結傳出去了，等隊友加入…", "copied": "連結已複製，貼給隊友就能加入。"}.get(rest, "複製不了，請隊友輸入房號 %s。" % code))
			"x:":
				if rest == "taken" and is_host():
					_open_room()
				else:
					ensure_offline()
					_set_status("這個瀏覽器不支援連線。")
					lobby_changed.emit()
		if _role == "":
			return

func _web_status(s: String) -> void:
	if not _links.is_empty():
		return
	match s:
		"open":
			_set_status("等待隊友加入…" if is_host() else "正在連線到房間 %s…" % code)
		"absent":
			_set_status("找不到房間 %s。請房主打開遊戲畫面，會自動再試。" % code)
		"blocked":
			_set_status("連不太上，繼續再試。兩支手機連同一個 Wi-Fi 最穩。")
		"retry":
			_set_status("網路不穩，正在重新連線…")

func _poll_tcp() -> void:
	if _srv:
		while _srv.is_connection_available():
			var c := _srv.take_connection()
			_tcp[_next_tcp] = c
			_buf[_next_tcp] = PackedByteArray()
			_next_tcp += 1
	for n in _tcp.keys():
		var c: StreamPeerTCP = _tcp[n]
		c.poll()
		var s := c.get_status()
		if s == StreamPeerTCP.STATUS_CONNECTED:
			if not _links.has(n):
				c.set_no_delay(true)
				_opened(n)
			var have := c.get_available_bytes()
			if have > 0:
				_buf[n].append_array(c.get_data(have)[1])
			while _buf.has(n) and _buf[n].size() >= 4:
				var size: int = _buf[n].decode_u32(0)
				if _buf[n].size() < 4 + size:
					break
				var raw: PackedByteArray = _buf[n].slice(4, 4 + size)
				_buf[n] = _buf[n].slice(4 + size)
				_took(n, raw)
		elif s != StreamPeerTCP.STATUS_CONNECTING:
			_tcp.erase(n)
			_buf.erase(n)
			_lost(n)
			return

func _close() -> void:
	if _web and _js:
		_js.close()
	for n in _tcp:
		_tcp[n].disconnect_from_host()
	if _srv:
		_srv.stop()
	_srv = null
	_tcp.clear()
	_buf.clear()
	_next_tcp = 2
	_links.clear()
	_out.clear()
	_loose.clear()
	quiet.clear()
	_role = ""

func _set_status(t: String) -> void:
	status = t
	status_changed.emit(t)
