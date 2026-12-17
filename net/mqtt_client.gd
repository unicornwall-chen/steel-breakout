extends RefCounted
class_name MqttClient

signal connected
signal failed(reason: String)
signal message(payload: String)

var _ws: WebSocketPeer
var _buf := PackedByteArray()
var _state := 0
var _cid := ""
var _ping := 0.0
const ST_IDLE := 0
const ST_WS := 1
const ST_WAIT := 2
const ST_READY := 3

func is_ready() -> bool:
	return _state == ST_READY

func connect_broker(url: String, client_id: String) -> void:
	close()
	_cid = client_id
	_ws = WebSocketPeer.new()
	if "supported_protocols" in _ws:
		_ws.supported_protocols = PackedStringArray(["mqtt"])
	var err: int = _ws.connect_to_url(url)
	if err != OK:
		failed.emit("無法連線信令中繼")
		_state = ST_IDLE
		return
	_state = ST_WS

func close() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	_buf = PackedByteArray()
	_state = ST_IDLE

func poll(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var st: int = _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if _state == ST_WS:
			_send(_connect_packet(_cid))
			_state = ST_WAIT
		while _ws.get_available_packet_count() > 0:
			_buf.append_array(_ws.get_packet())
		while _drain():
			pass
		if _state == ST_READY:
			_ping += delta
			if _ping > 10.0:
				_ping = 0.0
				var ping := PackedByteArray()
				ping.append(0xC0)
				ping.append(0x00)
				_send(ping)
	elif st == WebSocketPeer.STATE_CLOSED and _state != ST_IDLE:
		var why := "信令中繼連線中斷"
		failed.emit(why)
		_state = ST_IDLE

func publish_text(topic: String, text: String) -> void:
	if _state != ST_READY:
		return
	var body := PackedByteArray()
	body.append_array(_utf(topic))
	body.append_array(text.to_utf8_buffer())
	var pkt := PackedByteArray()
	pkt.append(0x30)
	pkt.append_array(_rem(body.size()))
	pkt.append_array(body)
	_send(pkt)

func subscribe(topic: String) -> void:
	if _state != ST_READY:
		return
	var body := PackedByteArray()
	body.append(0)
	body.append(1)
	body.append_array(_utf(topic))
	body.append(0)
	var pkt := PackedByteArray()
	pkt.append(0x82)
	pkt.append_array(_rem(body.size()))
	pkt.append_array(body)
	_send(pkt)

func _send(pkt: PackedByteArray) -> void:
	if _ws == null:
		return
	_ws.send(pkt, WebSocketPeer.WRITE_MODE_BINARY)

func _connect_packet(cid: String) -> PackedByteArray:
	var body := PackedByteArray()
	body.append_array(_utf("MQTT"))
	body.append(4)
	body.append(0x02)
	body.append(0)
	body.append(30)
	body.append_array(_utf(cid))
	var pkt := PackedByteArray()
	pkt.append(0x10)
	pkt.append_array(_rem(body.size()))
	pkt.append_array(body)
	return pkt

func _utf(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	var o := PackedByteArray()
	o.append((b.size() >> 8) & 255)
	o.append(b.size() & 255)
	o.append_array(b)
	return o

func _rem(n: int) -> PackedByteArray:
	var o := PackedByteArray()
	while true:
		var d := n % 128
		n = int(n / 128.0)
		if n > 0:
			d |= 0x80
		o.append(d)
		if n <= 0:
			break
	return o

func _drain() -> bool:
	if _buf.size() < 2:
		return false
	var multiplier := 1
	var value := 0
	var i := 1
	var ok := false
	while i < _buf.size() and i < 5:
		var b := int(_buf[i])
		value += (b & 127) * multiplier
		multiplier *= 128
		i += 1
		if (b & 128) == 0:
			ok = true
			break
	if not ok or _buf.size() < i + value:
		return false
	var header := int(_buf[0])
	var body := _buf.slice(i, i + value)
	_buf = _buf.slice(i + value)
	_dispatch(header, body)
	return true

func _dispatch(header: int, body: PackedByteArray) -> void:
	var op := header & 0xF0
	if op == 0x20:
		var code := int(body[1]) if body.size() > 1 else 1
		if code == 0:
			_state = ST_READY
			connected.emit()
		else:
			failed.emit("信令中繼拒絕連線（%d）" % code)
			close()
	elif op == 0x30:
		var parsed: Array = _read_utf(body, 0)
		if parsed.is_empty():
			return
		var idx := int(parsed[1])
		var text := body.slice(idx).get_string_from_utf8()
		message.emit(text)

func _read_utf(body: PackedByteArray, at: int) -> Array:
	if at + 2 > body.size():
		return []
	var n := (int(body[at]) << 8) | int(body[at + 1])
	if at + 2 + n > body.size():
		return []
	return [body.slice(at + 2, at + 2 + n).get_string_from_utf8(), at + 2 + n]
