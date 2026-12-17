extends Node

var stick := Vector2.ZERO
## Room to leave for notches and rounded corners, in viewport units: left, top, right, bottom.
var safe := Vector4.ZERO
var safe_t := 0.0
var touch_shoot := false
var touch_jump := false
var touch_dash := false
var touch_lock := false
var touch_revive := false
var pulse_jump := false
var pulse_dash := false
var pulse_switch := false
var pulse_pause := false
var pulse_confirm := false

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	process_physics_priority = 100
	_bind()

func _process(delta: float) -> void:
	end_frame()
	safe_t -= delta
	if safe_t <= 0.0:
		safe_t = 0.6
		_read_safe()

func _read_safe() -> void:
	if not OS.has_feature("web"):
		return
	# CSS pixels in, so compare with the page's own width, not the canvas's device pixels.
	var raw = JavaScriptBridge.eval("JSON.stringify((window.steelSafe?window.steelSafe():[0,0,0,0]).concat([innerWidth,innerHeight]))")
	var data = JSON.parse_string(str(raw)) if raw != null else null
	if typeof(data) != TYPE_ARRAY or data.size() < 6 or float(data[4]) < 2.0 or float(data[5]) < 2.0:
		return
	var view := get_viewport().get_visible_rect().size
	var k := Vector2(view.x / float(data[4]), view.y / float(data[5]))
	safe = Vector4(float(data[0]) * k.x, float(data[1]) * k.y, float(data[2]) * k.x, float(data[3]) * k.y)

## Touch pulses live until one physics step has read them. Clearing them per drawn frame
## lost taps above 60 fps and fired them twice below it.
func _physics_process(_delta: float) -> void:
	pulse_jump = false
	pulse_dash = false
	pulse_switch = false

func _bind() -> void:
	_key("move_left", KEY_A)
	_key("move_left", KEY_LEFT)
	_key("move_right", KEY_D)
	_key("move_right", KEY_RIGHT)
	_key("move_up", KEY_W)
	_key("move_up", KEY_UP)
	_key("move_down", KEY_S)
	_key("move_down", KEY_DOWN)
	_key("jump", KEY_K)
	_key("jump", KEY_SPACE)
	_key("shoot", KEY_J)
	_key("lock_aim", KEY_SHIFT)
	_key("dash", KEY_L)
	# No Ctrl here: Ctrl+W closes the browser tab while running and aiming up.
	_key("switch_weapon", KEY_I)
	_key("switch_weapon", KEY_Q)
	_key("revive", KEY_E)
	_key("revive", KEY_F)
	_key("pause", KEY_ESCAPE)
	_key("pause", KEY_P)
	_key("confirm", KEY_ENTER)
	_key("confirm", KEY_KP_ENTER)
	_joy_btn("jump", JOY_BUTTON_A)
	_joy_btn("shoot", JOY_BUTTON_X)
	_joy_axis("shoot", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_joy_btn("lock_aim", JOY_BUTTON_LEFT_SHOULDER)
	_joy_btn("dash", JOY_BUTTON_B)
	_joy_btn("dash", JOY_BUTTON_RIGHT_SHOULDER)
	_joy_btn("switch_weapon", JOY_BUTTON_Y)
	_joy_btn("pause", JOY_BUTTON_START)
	_joy_btn("confirm", JOY_BUTTON_A)
	_joy_btn("revive", JOY_BUTTON_BACK)
	_joy_btn("move_up", JOY_BUTTON_DPAD_UP)
	_joy_btn("move_down", JOY_BUTTON_DPAD_DOWN)
	_joy_btn("move_left", JOY_BUTTON_DPAD_LEFT)
	_joy_btn("move_right", JOY_BUTTON_DPAD_RIGHT)
	if InputMap.has_action("ui_accept"):
		_joy_btn("ui_accept", JOY_BUTTON_A)
	if InputMap.has_action("ui_cancel"):
		_joy_btn("ui_cancel", JOY_BUTTON_B)
		_key("ui_cancel", KEY_ESCAPE)

func _key(action: String, key: Key) -> void:
	_ensure(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)

func _joy_btn(action: String, button: JoyButton) -> void:
	_ensure(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

func _joy_axis(action: String, axis: JoyAxis, value: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)

func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.35)

func move_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if joy.length() > 0.28:
		v = joy
	if stick.length() > 0.22:
		v = stick
	if v.length() > 1.0:
		v = v.normalized()
	return v

func pressed(action: String) -> bool:
	if Input.is_action_just_pressed(action):
		return true
	match action:
		"jump":
			return pulse_jump
		"dash":
			return pulse_dash
		"switch_weapon":
			return pulse_switch
		"pause":
			return pulse_pause
		"confirm":
			return pulse_confirm
	return false

func held(action: String) -> bool:
	if Input.is_action_pressed(action):
		return true
	match action:
		"shoot":
			return touch_shoot
		"jump":
			return touch_jump
		"dash":
			return touch_dash
		"lock_aim":
			return touch_lock
		"revive":
			return touch_revive
	return false

func end_frame() -> void:
	pulse_pause = false
	pulse_confirm = false
