extends Control

const ICONS := preload("res://scenes/ui/touch_icons.gd")
const STICK := 34.0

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

## Everything sits in the strip of floor along the bottom edge, clear of the action.
## Each entry is a circle: centre x, centre y, radius.
func _layout() -> Dictionary:
	var s := get_viewport_rect().size
	var u := s.y / 360.0
	var y := s.y - maxf(safe.w, 10.0) - 28.0 * u
	var x := s.x - maxf(safe.z, 18.0)
	var out := {}
	var row := [["shoot", 27.0], ["jump", 27.0], ["dash", 22.0], ["switch", 19.0], ["lock", 19.0]]
	if GameManager.chars.size() > 1:
		row.append(["revive", 19.0])
	for item in row:
		var r: float = float(item[1]) * u
		out[item[0]] = Vector3(x - r, y, r)
		x -= r * 2.0 + 9.0 * u
	out["pause"] = Vector3(s.x * 0.5, s.y - maxf(safe.w, 10.0) - 17.0 * u, 15.0 * u)
	return out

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
		else:
			_slide(event.position, event.index)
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
		held[pointer] = [hit]
		_set_button(hit, true)
	elif not down:
		for name in held.get(pointer, []):
			_set_button(name, false)
		held.erase(pointer)

## Rolling the thumb from fire onto jump or dash presses that too, without letting go of fire.
func _slide(pos: Vector2, pointer: int) -> void:
	if not held.has(pointer) or held[pointer].has("pause"):
		return
	var hit := _hit_button(pos)
	for name in held[pointer].duplicate():
		if name != hit and name != "shoot":
			_set_button(name, false)
			held[pointer].erase(name)
	if hit != "" and hit != "pause" and not held[pointer].has(hit):
		held[pointer].append(hit)
		_set_button(hit, true)

func _stick_zone() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(safe.x, s.y * 0.28, s.x * 0.46, s.y * 0.7)

func _hit_button(pos: Vector2) -> String:
	var lay: Dictionary = _layout()
	for k in lay.keys():
		var c: Vector3 = lay[k]
		if pos.distance_to(Vector2(c.x, c.y)) <= c.z * 1.16:
			return str(k)
	return ""

func _move_stick(pos: Vector2) -> void:
	var d := pos - stick_origin
	var reach := STICK * get_viewport_rect().size.y / 360.0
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
	var u := s.y / 360.0
	var rest := Vector2(maxf(safe.x, 18.0) + 42.0 * u, s.y - maxf(safe.w, 10.0) - 36.0 * u)
	var origin := stick_origin if stick_pointer != -999 else rest
	ICONS.stick(self, origin, STICK * u, InputConfig.stick)
	var down := {"shoot": InputConfig.touch_shoot, "jump": InputConfig.touch_jump, "dash": InputConfig.touch_dash, "lock": InputConfig.touch_lock, "revive": InputConfig.touch_revive}
	for names in held.values():
		for n in names:
			down[n] = true
	var lay: Dictionary = _layout()
	for k in lay.keys():
		var c: Vector3 = lay[k]
		ICONS.button(self, str(k), Vector2(c.x, c.y), c.z, bool(down.get(k, false)))

func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
