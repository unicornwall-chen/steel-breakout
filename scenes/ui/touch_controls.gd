extends Control

var stick_pointer := -999
var stick_origin := Vector2.ZERO
var held := {}
var safe := Vector4(18, 18, 18, 18)
var safe_t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_INHERIT
	# This node sleeps while paused and would miss the finger lifting, so let go now.
	GameManager.mode_changed.connect(func(mode: String):
		if mode != "play":
			_clear()
	)

func _want() -> bool:
	if GameManager.mode != "play":
		return false
	if SaveData.touch_mode == 2:
		return false
	if SaveData.touch_mode == 1 or GameManager.force_touch:
		return true
	return DisplayServer.is_touchscreen_available()

func _process(delta: float) -> void:
	visible = _want()
	safe_t -= delta
	if safe_t <= 0.0:
		safe_t = 0.6
		_read_safe()
	if not visible:
		_clear()
	queue_redraw()

func _clear() -> void:
	stick_pointer = -999
	held.clear()
	InputConfig.stick = Vector2.ZERO
	InputConfig.touch_shoot = false
	InputConfig.touch_jump = false
	InputConfig.touch_dash = false
	InputConfig.touch_lock = false
	InputConfig.touch_revive = false

func _read_safe() -> void:
	if not OS.has_feature("web"):
		return
	var raw = JavaScriptBridge.eval(
		"(function(){var s=getComputedStyle(document.documentElement);function n(v){var x=parseFloat(v);return isNaN(x)?0:x;}return JSON.stringify([n(s.getPropertyValue('--safe-left')),n(s.getPropertyValue('--safe-top')),n(s.getPropertyValue('--safe-right')),n(s.getPropertyValue('--safe-bottom'))]);})()"
	)
	if raw == null:
		return
	var data = JSON.parse_string(str(raw))
	if typeof(data) != TYPE_ARRAY or data.size() < 4:
		return
	var win := DisplayServer.window_get_size()
	var view := get_viewport_rect().size
	if win.x < 2 or win.y < 2:
		return
	safe = Vector4(
		float(data[0]) * view.x / float(win.x),
		float(data[1]) * view.y / float(win.y),
		float(data[2]) * view.x / float(win.x),
		float(data[3]) * view.y / float(win.y)
	)

func _layout() -> Dictionary:
	var s := get_viewport_rect().size
	var u := s.y / 360.0
	var right := s.x - maxf(safe.z, 18)
	var cy := s.y * 0.58
	var lay := {
		"shoot": Rect2(right - 96 * u, cy - 34 * u, 86 * u, 86 * u),
		"jump": Rect2(right - 176 * u, cy - 86 * u, 66 * u, 66 * u),
		"dash": Rect2(right - 176 * u, cy + 18 * u, 66 * u, 66 * u),
		"lock": Rect2(right - 96 * u, cy - 108 * u, 64 * u, 46 * u),
		"switch": Rect2(right - 250 * u, cy - 8 * u, 64 * u, 46 * u),
		"pause": Rect2(right - 46 * u, 56 * u, 46 * u, 34 * u),
	}
	if GameManager.chars.size() > 1:
		lay["revive"] = Rect2(right - 250 * u, cy + 48 * u, 64 * u, 46 * u)
	return lay

func _input(event: InputEvent) -> void:
	if not visible:
		return
	for d in get_tree().get_nodes_in_group("dialogue"):
		if d.visible:
			# Still let go of whatever was held when the conversation opened.
			if event is InputEventScreenTouch and not event.pressed:
				_pointer(event.position, false, event.index)
			elif event is InputEventMouseButton and not event.pressed:
				_pointer(event.position, false, -1)
			return
	if event is InputEventScreenTouch:
		_pointer(event.position, event.pressed, event.index)
	elif event is InputEventScreenDrag:
		if event.index == stick_pointer:
			_move_stick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer(event.position, event.pressed, -1)
	elif event is InputEventMouseMotion and stick_pointer == -1 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_move_stick(event.position)

func _pointer(pos: Vector2, down: bool, pointer: int) -> void:
	var zone := _stick_zone()
	if down and stick_pointer == -999 and zone.has_point(pos):
		stick_pointer = pointer
		stick_origin = pos
		_move_stick(pos)
		return
	if not down and pointer == stick_pointer:
		stick_pointer = -999
		InputConfig.stick = Vector2.ZERO
		return
	var hit := _hit_button(pos)
	if down and hit != "":
		held[pointer] = hit
		_set_button(hit, true)
	elif not down:
		var name := str(held.get(pointer, ""))
		held.erase(pointer)
		if name != "":
			_set_button(name, false)

func _stick_zone() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(safe.x, s.y * 0.28, s.x * 0.46, s.y * 0.7)

func _hit_button(pos: Vector2) -> String:
	var lay: Dictionary = _layout()
	for k in lay.keys():
		if (lay[k] as Rect2).grow(6).has_point(pos):
			return str(k)
	return ""

func _move_stick(pos: Vector2) -> void:
	var d := pos - stick_origin
	var reach := 58.0 * get_viewport_rect().size.y / 360.0
	if d.length() > reach:
		d = d.normalized() * reach
	InputConfig.stick = d / reach

func _set_button(name: String, down: bool) -> void:
	match name:
		"shoot":
			InputConfig.touch_shoot = down
		"jump":
			InputConfig.touch_jump = down
			if down:
				InputConfig.pulse_jump = true
		"dash":
			InputConfig.touch_dash = down
			if down:
				InputConfig.pulse_dash = true
		"lock":
			InputConfig.touch_lock = down
		"switch":
			if down:
				InputConfig.pulse_switch = true
		"revive":
			InputConfig.touch_revive = down
		"pause":
			if down:
				InputConfig.pulse_pause = true

func _draw() -> void:
	if not visible:
		return
	var s := get_viewport_rect().size
	if s.y > s.x + 20.0:
		draw_rect(Rect2(0, 0, s.x, s.y), Color(0, 0, 0, 0.45))
		_text(Vector2(s.x * 0.5 - 90, s.y * 0.5), "請將手機轉為橫向", 20, Color(0.95, 0.9, 0.8))
		return
	var zone := _stick_zone()
	var u := get_viewport_rect().size.y / 360.0
	var origin := stick_origin if stick_pointer != -999 else zone.position + Vector2(90 * u, zone.size.y * 0.55)
	draw_arc(origin, 58 * u, 0, TAU, 32, Color(1, 1, 1, 0.18), 2.0)
	var knob := origin + InputConfig.stick * 58.0 * u
	draw_circle(knob, 22 * u, Color(0.85, 0.7, 0.4, 0.35))
	var names := {"shoot": "射擊", "jump": "跳躍", "dash": "推進", "lock": "鎖定", "switch": "切換", "revive": "救援", "pause": "暫停"}
	var lay: Dictionary = _layout()
	for k in lay.keys():
		var r: Rect2 = lay[k]
		var on := false
		match str(k):
			"shoot":
				on = InputConfig.touch_shoot
			"jump":
				on = InputConfig.touch_jump
			"dash":
				on = InputConfig.touch_dash
			"lock":
				on = InputConfig.touch_lock
			"revive":
				on = InputConfig.touch_revive
		draw_rect(r, Color(0.12, 0.1, 0.08, 0.55 if not on else 0.8))
		draw_rect(r, Color(0.83, 0.7, 0.45, 0.9), false, 2.0)
		_text(r.position + Vector2(12, r.size.y * 0.5 + 8), str(names[k]), int(18 * get_viewport_rect().size.y / 360.0), Color(0.96, 0.93, 0.86))

func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
