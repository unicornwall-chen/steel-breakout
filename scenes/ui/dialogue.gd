extends Control

signal finished

var lines: Array = []
var index := 0
var active := false
var shown := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group("dialogue")

func play(script_lines: Array) -> void:
	lines = script_lines
	index = 0
	active = not lines.is_empty()
	visible = active
	if active:
		_show_line()
	else:
		finished.emit()

func _show_line() -> void:
	var row = lines[index]
	var cid := int(row[0])
	var who: Dictionary = StageCatalog.character(cid)
	shown = "%s　%s　%s\n%s" % [who.armor, who.code, who.name, str(row[1])]
	queue_redraw()

func _input(event: InputEvent) -> void:
	if active and event is InputEventScreenTouch and event.pressed:
		InputConfig.pulse_confirm = true

func _process(_delta: float) -> void:
	if not active:
		return
	if InputConfig.pressed("confirm") or InputConfig.pressed("jump") or InputConfig.pressed("shoot"):
		index += 1
		AudioManager.play_sfx("sfx_ui", 1.2)
		if index >= lines.size():
			active = false
			visible = false
			finished.emit()
		else:
			_show_line()

func _draw() -> void:
	if not active:
		return
	var s := get_viewport_rect().size
	var pad := maxf(48.0, maxf(InputConfig.safe.x, InputConfig.safe.z) + 16.0)
	var box := Rect2(pad, s.y - 230 - InputConfig.safe.w, s.x - pad * 2.0, 180)
	draw_rect(box, Color(0.05, 0.05, 0.07, 0.9))
	draw_rect(box, Color(0.83, 0.7, 0.45), false, 2.0)
	var font := get_theme_default_font()
	var y := box.position.y + 52
	for line in shown.split("\n"):
		draw_string(font, Vector2(box.position.x + 28, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.96, 0.94, 0.88))
		y += 46
	draw_string(font, Vector2(box.end.x - 220, box.end.y - 24), "確認繼續", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.83, 0.7, 0.45))
