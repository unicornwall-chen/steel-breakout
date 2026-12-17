extends Node

signal status_changed(text: String)
signal lobby_changed
signal net_notice(text: String)

## Co-op is hidden until boss, stage-clear and disconnect syncing work. Set true to bring the menus back.
const ENABLED := false

const BROKERS := [
	"wss://broker.hivemq.com:8884/mqtt",
	"wss://broker.emqx.io:8084/mqtt",
]
const ICE := {
	"iceServers": [
		{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]},
	],
}

var code := ""
var status := "單機"
var in_room := false
var online_host := false
var manual := false
var players := {}
var stage_pick := 1
var diff_pick := 1
var my_char := 0
var manual_text := ""
var manual_hint := ""

var _mqtt: MqttClient
var _rtc
var _pcs := {}
var _gid_of := {}
var _ice_queue := {}
var _nonce := ""
var _my_gid := ""
var _broker_i := 0
var _connecting := false
var _join_wait := 0.0
var _host_beat := 0.0
var _saw_host := false
var _offer_got := false
var _next_pid := 2
var _gather := {}
var _manual_pid := 2
var _closing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_lost)
	ensure_offline()

func _process(delta: float) -> void:
	if _mqtt != null:
		_mqtt.poll(delta)
	_poll_pcs()
	if online_host and in_room and not manual:
		_host_beat += delta
		if _host_beat > 2.0:
			_host_beat = 0.0
			_pub({"t": "host", "code": code, "nonce": _nonce, "open": not GameManager.playing, "diff": diff_pick, "stage": stage_pick})
	if not online_host and _connecting and not _offer_got and not manual:
		_join_wait += delta
		if _saw_host and _join_wait > 1.0:
			_join_wait = 0.0
			_pub({"t": "join", "code": code, "gid": _my_gid, "nonce": _nonce})
		if _join_wait > 8.0 and not _saw_host:
			_join_wait = 0.0
			_set_status("找不到這個房間。請確認四位數房號，或等主機建立完成。")

func is_host() -> bool:
	if multiplayer.multiplayer_peer == null:
		return true
	return multiplayer.is_server()

func player_ids() -> Array:
	var ids: Array = players.keys()
	ids.sort()
	return ids

func webrtc_ok() -> bool:
	return ClassDB.class_exists("WebRTCMultiplayerPeer") and ClassDB.class_exists("WebRTCPeerConnection")

func ensure_offline() -> void:
	_shutdown_net(false)
	var off := OfflineMultiplayerPeer.new()
	multiplayer.multiplayer_peer = off
	players = {1: {"char": my_char, "ready": true, "name": _char_name(my_char)}}
	in_room = false
	online_host = false
	manual = false
	code = ""
	_set_status("單機")

func host_online() -> void:
	if not webrtc_ok():
		_set_status("此環境沒有 WebRTC。請用瀏覽器開啟網頁版再連線。單人出擊不受影響。")
		net_notice.emit(status)
		return
	ensure_offline()
	online_host = true
	manual = false
	in_room = true
	code = str(randi() % 9000 + 1000)
	_nonce = _rand(6)
	_my_gid = "h" + _nonce
	_next_pid = 2
	players = {1: {"char": my_char, "ready": true, "name": _char_name(my_char)}}
	_make_server()
	_connecting = true
	_broker_i = 0
	_set_status("正在連線信令中繼…")
	_open_broker()

func join_online(room: String) -> void:
	var digits := ""
	for ch in room:
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits.length() != 4:
		_set_status("房號須為 4 位數字。")
		return
	if not webrtc_ok():
		_set_status("此環境沒有 WebRTC。請用瀏覽器開啟網頁版再加入房間。")
		net_notice.emit(status)
		return
	ensure_offline()
	online_host = false
	manual = false
	in_room = true
	code = digits
	_nonce = ""
	_my_gid = "g" + _rand(8)
	_saw_host = false
	_offer_got = false
	_join_wait = 0.0
	_connecting = true
	_broker_i = 0
	players = {}
	_set_status("正在連線信令中繼…")
	_open_broker()

func start_manual_host() -> void:
	if not webrtc_ok():
		_set_status("此環境沒有 WebRTC，無法手動配對。")
		return
	ensure_offline()
	online_host = true
	manual = true
	in_room = true
	code = "手動"
	_next_pid = 2
	_manual_pid = 2
	players = {1: {"char": my_char, "ready": true, "name": _char_name(my_char)}}
	_make_server()
	_set_status("手動配對：按下「產生連線碼」，把內容交給另一位玩家。")
	manual_hint = "連線碼給加入的人。對方產生回應碼後，貼回上方並按下套用。"
	lobby_changed.emit()

func manual_make_offer() -> void:
	if not online_host or not manual:
		return
	if _next_pid > 4:
		_set_status("房間已滿（最多 4 人）。")
		return
	var pid := _next_pid
	_manual_pid = pid
	_open_peer(pid, "manual%d" % pid, true)
	_gather[pid] = {"wait": true, "t": 0.0, "ice": [], "sdp": "", "type": "offer"}
	_set_status("正在收集連線資訊…")

func manual_take_offer(blob: String) -> void:
	var msg = _parse_blob(blob)
	if msg.is_empty() or str(msg.get("type", "")) != "offer":
		_set_status("這不是有效的連線碼。請貼上主機產生的整段內容。")
		return
	if not webrtc_ok():
		_set_status("此環境沒有 WebRTC。")
		return
	ensure_offline()
	online_host = false
	manual = true
	in_room = true
	code = "手動"
	var pid := int(msg.get("pid", 2))
	_make_client(pid)
	_open_peer(1, "host", false)
	var pc = _pcs[1]
	pc.set_remote_description("offer", str(msg.get("sdp", "")))
	for c in msg.get("ice", []):
		pc.add_ice_candidate(str(c.get("m", "")), int(c.get("i", 0)), str(c.get("c", "")))
	_gather[1] = {"wait": true, "t": 0.0, "ice": [], "sdp": "", "type": "answer"}
	_set_status("正在產生回應碼…")

func manual_take_answer(blob: String) -> void:
	var msg = _parse_blob(blob)
	if msg.is_empty() or str(msg.get("type", "")) != "answer":
		_set_status("這不是有效的回應碼。")
		return
	var pid := int(msg.get("pid", _manual_pid))
	if not _pcs.has(pid):
		_set_status("請先產生連線碼。")
		return
	var pc = _pcs[pid]
	pc.set_remote_description("answer", str(msg.get("sdp", "")))
	for c in msg.get("ice", []):
		pc.add_ice_candidate(str(c.get("m", "")), int(c.get("i", 0)), str(c.get("c", "")))
	_next_pid = maxi(_next_pid, pid + 1)
	_set_status("已套用回應，正在建立點對點連線…")

func set_char(c: int) -> void:
	my_char = clampi(c, 0, 3)
	if is_host():
		if players.has(1):
			players[1]["char"] = my_char
			players[1]["name"] = _char_name(my_char)
		_broadcast_lobby()
	else:
		rpc_id(1, "rpc_set_char", my_char)

func set_ready(v: bool) -> void:
	if is_host():
		return
	rpc_id(1, "rpc_set_ready", v)

func set_stage(s: int) -> void:
	if not is_host():
		return
	stage_pick = clampi(s, 1, 10)
	_broadcast_lobby()

func set_diff(d: int) -> void:
	if not is_host():
		return
	diff_pick = clampi(d, 0, 2)
	_broadcast_lobby()

func request_start() -> void:
	if not is_host():
		_set_status("只有主機可以開始任務。")
		return
	for id in players.keys():
		if int(id) == 1:
			continue
		if not bool(players[id].get("ready", false)):
			_set_status("還有隊友尚未準備。")
			return
	var chars := {}
	for id in players.keys():
		chars[int(id)] = int(players[id].get("char", 0))
	rpc("rpc_start", stage_pick, diff_pick, chars)

func leave_room() -> void:
	var note := "已離開房間。"
	_shutdown_net(true)
	ensure_offline()
	_set_status(note)
	lobby_changed.emit()

func _make_server() -> void:
	_rtc = ClassDB.instantiate("WebRTCMultiplayerPeer")
	_rtc.create_server()
	multiplayer.multiplayer_peer = _rtc

func _make_client(pid: int) -> void:
	_rtc = ClassDB.instantiate("WebRTCMultiplayerPeer")
	_rtc.create_client(pid)
	multiplayer.multiplayer_peer = _rtc

func _open_broker() -> void:
	if _broker_i >= BROKERS.size():
		_connecting = false
		_set_status("信令中繼無法連線。請改用手動配對，不需要帳號。")
		net_notice.emit("公開信令中繼目前連不上。可改用手動配對交換連線碼。本遊戲不需要註冊，也沒有 API 金鑰。")
		return
	_mqtt = MqttClient.new()
	_mqtt.connected.connect(_on_mqtt)
	_mqtt.failed.connect(_on_mqtt_fail)
	_mqtt.message.connect(_on_mqtt_msg)
	_mqtt.connect_broker(BROKERS[_broker_i], "sb" + _rand(10))

func _on_mqtt() -> void:
	_mqtt.subscribe("sb/v1/%s" % code)
	_set_status("信令中繼已連線。房號 %s" % code)
	if online_host:
		_pub({"t": "host", "code": code, "nonce": _nonce, "open": true, "diff": diff_pick, "stage": stage_pick})
	else:
		_pub({"t": "join", "code": code, "gid": _my_gid})

func _on_mqtt_fail(reason: String) -> void:
	_broker_i += 1
	_set_status(reason + "，正在改試另一個中繼…")
	_open_broker()

func _on_mqtt_msg(text: String) -> void:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return
	if str(data.get("code", code)) != code and str(data.get("code", "")) != "":
		return
	var t := str(data.get("t", ""))
	if t == "host" and not online_host:
		if _nonce == "":
			_nonce = str(data.get("nonce", ""))
		if str(data.get("nonce", "")) != _nonce:
			return
		_saw_host = true
		if not bool(data.get("open", true)):
			_set_status("這個房間已經開始，無法中途加入。")
	elif t == "join" and online_host:
		_accept_join(data)
	elif t == "offer" and not online_host:
		_accept_offer(data)
	elif t == "answer" and online_host:
		_accept_answer(data)
	elif t == "ice":
		_accept_ice(data)
	elif t == "full" and not online_host:
		_set_status("房間已滿（最多 4 人）。")

func _accept_join(data: Dictionary) -> void:
	if GameManager.playing:
		_pub({"t": "full", "code": code, "to": str(data.get("gid", ""))})
		return
	var gid := str(data.get("gid", ""))
	if gid == "":
		return
	for pid in _gid_of.keys():
		if str(_gid_of[pid]) == gid:
			return
	if _next_pid > 4:
		_pub({"t": "full", "code": code, "to": gid})
		_set_status("房間已滿（最多 4 人）。")
		return
	var pid := _next_pid
	_next_pid += 1
	_gid_of[pid] = gid
	_open_peer(pid, gid, true)
	_set_status("玩家加入中，正在建立點對點連線…（%d/4）" % (players.size() + 1))

func _accept_offer(data: Dictionary) -> void:
	if str(data.get("to", "")) != _my_gid:
		return
	if _offer_got:
		return
	_offer_got = true
	var pid := int(data.get("pid", 2))
	_nonce = str(data.get("nonce", _nonce))
	_make_client(pid)
	_open_peer(1, "host", false)
	var pc = _pcs[1]
	pc.set_remote_description("offer", str(data.get("sdp", "")))
	if _ice_queue.has(1):
		for c in _ice_queue[1]:
			pc.add_ice_candidate(c.m, c.i, c.c)
		_ice_queue.erase(1)
	_set_status("已收到連線資訊，正在回應…")

func _accept_answer(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	if not _pcs.has(pid):
		return
	if str(data.get("to", "")) != _my_gid and str(data.get("to", "")) != "host":
		return
	_pcs[pid].set_remote_description("answer", str(data.get("sdp", "")))

func _accept_ice(data: Dictionary) -> void:
	var to_me := false
	if online_host and int(data.get("to", 0)) == 1:
		to_me = true
	if not online_host and str(data.get("to", "")) == _my_gid:
		to_me = true
	if not to_me:
		return
	var pid := int(data.get("pid", 1 if not online_host else 0))
	if not online_host:
		pid = 1
	var media := str(data.get("m", ""))
	var index := int(data.get("i", 0))
	var cand := str(data.get("c", ""))
	if _pcs.has(pid):
		_pcs[pid].add_ice_candidate(media, index, cand)
	else:
		if not _ice_queue.has(pid):
			_ice_queue[pid] = []
		_ice_queue[pid].append({"m": media, "i": index, "c": cand})

func _open_peer(pid: int, gid: String, offering: bool) -> void:
	var pc = ClassDB.instantiate("WebRTCPeerConnection")
	pc.initialize(ICE)
	var captured_pid := pid
	var captured_gid := gid
	pc.session_description_created.connect(func(typ, sdp):
		_on_sdp(captured_pid, captured_gid, typ, sdp)
	)
	pc.ice_candidate_created.connect(func(media, index, name):
		_on_ice(captured_pid, captured_gid, media, index, name)
	)
	_rtc.add_peer(pc, pid if offering else 1)
	_pcs[pid if offering else 1] = pc
	if offering:
		pc.create_offer()
	if _ice_queue.has(pid):
		for c in _ice_queue[pid]:
			pc.add_ice_candidate(c.m, c.i, c.c)
		_ice_queue.erase(pid)

func _on_sdp(pid: int, gid: String, typ: String, sdp: String) -> void:
	if not _pcs.has(pid) and not (not online_host and _pcs.has(1)):
		return
	var key := pid if _pcs.has(pid) else 1
	_pcs[key].set_local_description(typ, sdp)
	if manual:
		if _gather.has(key):
			_gather[key]["sdp"] = sdp
			_gather[key]["type"] = typ
		return
	var msg := {"t": typ, "code": code, "pid": pid if online_host else int(multiplayer.get_unique_id()), "sdp": sdp, "nonce": _nonce}
	if online_host:
		msg["to"] = gid
		msg["from"] = _my_gid
	else:
		msg["to"] = "host"
		msg["from"] = _my_gid
		msg["pid"] = multiplayer.get_unique_id()
	_pub(msg)

func _on_ice(pid: int, gid: String, media: String, index: int, cand: String) -> void:
	var key := pid if _pcs.has(pid) else 1
	if manual and _gather.has(key):
		_gather[key]["ice"].append({"m": media, "i": index, "c": cand})
		return
	if manual:
		return
	var msg := {
		"t": "ice", "code": code, "m": media, "i": index, "c": cand, "nonce": _nonce,
		"pid": pid if online_host else multiplayer.get_unique_id(),
	}
	if online_host:
		msg["to"] = gid
	else:
		msg["to"] = "host"
		msg["from"] = _my_gid
	_pub(msg)

func _poll_pcs() -> void:
	for key in _pcs.keys():
		var pc = _pcs[key]
		if pc != null and pc.has_method("poll"):
			pc.poll()
		if _gather.has(key) and bool(_gather[key].get("wait", false)):
			_gather[key]["t"] = float(_gather[key]["t"]) + get_process_delta_time()
			var done := false
			if pc != null and pc.has_method("get_gathering_state") and int(pc.get_gathering_state()) == 2:
				done = true
			if float(_gather[key]["t"]) > 3.2:
				done = true
			if done and str(_gather[key].get("sdp", "")) != "":
				_gather[key]["wait"] = false
				var blob := {
					"type": _gather[key]["type"],
					"sdp": _gather[key]["sdp"],
					"ice": _gather[key]["ice"],
					"pid": _manual_pid if online_host else multiplayer.get_unique_id(),
					"game": "steel-breakout",
				}
				manual_text = JSON.stringify(blob)
				if online_host:
					_set_status("連線碼已產生。請複製給隊友。")
				else:
					_set_status("回應碼已產生。請複製給主機。")
				lobby_changed.emit()

func _pub(data: Dictionary) -> void:
	if _mqtt == null or not _mqtt.is_ready():
		return
	data["code"] = code
	_mqtt.publish_text("sb/v1/%s" % code, JSON.stringify(data))

func _on_peer_connected(id: int) -> void:
	if is_host():
		players[id] = {"char": 0, "ready": false, "name": "隊友 %d" % id}
		_broadcast_lobby()
		_set_status("連線成功。目前 %d 人。" % players.size())
	else:
		_set_status("已連上主機。")
		rpc_id(1, "rpc_hello", my_char)

func _on_peer_disconnected(id: int) -> void:
	if _closing:
		return
	players.erase(id)
	if _pcs.has(id) and _rtc != null:
		_rtc.remove_peer(id)
		_pcs.erase(id)
	_broadcast_lobby()
	_set_status("有隊友連線中斷，其餘玩家繼續。")
	net_notice.emit("隊友連線中斷。")
	if GameManager.playing:
		GameManager.drop_peer(id)

func _on_server_lost() -> void:
	if _closing:
		return
	var was := in_room or GameManager.playing
	_shutdown_net(true)
	ensure_offline()
	if was:
		var msg := "主機已離線，本局結束，已回到大廳。"
		_set_status(msg)
		net_notice.emit(msg)
		GameManager.abort_to_lobby(msg)

func _shutdown_net(silent: bool) -> void:
	_closing = true
	if _mqtt != null:
		_mqtt.close()
		_mqtt = null
	for key in _pcs.keys():
		var pc = _pcs[key]
		if pc != null and pc.has_method("close"):
			pc.close()
	_pcs.clear()
	_gid_of.clear()
	_ice_queue.clear()
	_gather.clear()
	_connecting = false
	_offer_got = false
	if _rtc != null and _rtc.has_method("close"):
		_rtc.close()
	_rtc = null
	_closing = false
	if not silent:
		pass

func _broadcast_lobby() -> void:
	if not is_host():
		lobby_changed.emit()
		return
	rpc("rpc_lobby", _lobby_state())
	lobby_changed.emit()

func _lobby_state() -> Dictionary:
	return {
		"code": code,
		"diff": diff_pick,
		"stage": stage_pick,
		"players": players.duplicate(true),
		"manual": manual,
	}

func _set_status(t: String) -> void:
	status = t
	status_changed.emit(t)

func _char_name(c: int) -> String:
	var ch: Dictionary = StageCatalog.character(c)
	return "%s・%s" % [ch.get("code", ""), ch.get("name", "")]

func _rand(n: int) -> String:
	var alphabet := "abcdefghijklmnopqrstuvwxyz0123456789"
	var s := ""
	for i in n:
		s += alphabet[randi() % alphabet.length()]
	return s

func _parse_blob(blob: String) -> Dictionary:
	var data = JSON.parse_string(blob.strip_edges())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data

@rpc("any_peer", "reliable")
func rpc_hello(char_id: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	players[id] = {"char": clampi(char_id, 0, 3), "ready": false, "name": _char_name(char_id)}
	_broadcast_lobby()

@rpc("any_peer", "reliable")
func rpc_set_char(char_id: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id]["char"] = clampi(char_id, 0, 3)
		players[id]["name"] = _char_name(char_id)
		_broadcast_lobby()

@rpc("any_peer", "reliable")
func rpc_set_ready(v: bool) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id]["ready"] = v
		_broadcast_lobby()

@rpc("any_peer", "call_local", "reliable")
func rpc_lobby(state: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	code = str(state.get("code", code))
	diff_pick = int(state.get("diff", diff_pick))
	stage_pick = int(state.get("stage", stage_pick))
	players = state.get("players", {})
	var fixed := {}
	for k in players.keys():
		fixed[int(k)] = players[k]
	players = fixed
	manual = bool(state.get("manual", manual))
	in_room = true
	lobby_changed.emit()

@rpc("any_peer", "call_local", "reliable")
func rpc_start(stage: int, diff: int, chars: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	var fixed := {}
	for k in chars.keys():
		fixed[int(k)] = int(chars[k])
	GameManager.begin_online(stage, diff, fixed)
