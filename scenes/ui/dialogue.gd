extends Control

signal finished

const TEXT := 52
const LINE := 68.0

var lines: Array = []
var index := 0
var active := false
var hold := 0.0
var blocking := true
var age := 0.0
var shown := ""
var said := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group("dialogue")

## auto: seconds before a line moves on by itself (0 waits for a tap).
## block: false shows the line near the top and leaves the controls alone.
func play(script_lines: Array, auto: float = 0.0, block: bool = true) -> void:
	lines = script_lines
	hold = auto
	blocking = block
	mouse_filter = Control.MOUSE_FILTER_STOP if block else Control.MOUSE_FILTER_IGNORE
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
	shown = "%s　%s　%s" % [who.armor, who.code, who.name]
	said = str(row[1])
	age = 0.0
	queue_redraw()

func _input(event: InputEvent) -> void:
	if active and blocking and event is InputEventScreenTouch and event.pressed:
		InputConfig.pulse_confirm = true

func _process(delta: float) -> void:
	if not active:
		return
	age += delta
	var tapped: bool = blocking and (InputConfig.pressed("confirm") or InputConfig.pressed("jump") or InputConfig.pressed("shoot"))
	if tapped or (hold > 0.0 and age > hold):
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
	var pad := maxf(36.0, maxf(InputConfig.safe.x, InputConfig.safe.z) + 12.0)
	var font := get_theme_default_font()
	var wide := s.x - pad * 2.0 - 64.0
	var rows := _wrap(font, said, wide)
	var tall := 106.0 + rows.size() * LINE
	var box := Rect2(pad, s.y - tall - maxf(16.0, InputConfig.safe.w), s.x - pad * 2.0, tall)
	if not blocking:
		box.position.y = 310.0
	draw_rect(box, Color(0.05, 0.05, 0.07, 0.92 if blocking else 0.7))
	draw_rect(box, Color(0.83, 0.7, 0.45), false, 3.0)
	var x := box.position.x + 32.0
	var y := box.position.y + 54.0
	draw_string(font, Vector2(x, y), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.93, 0.78, 0.46))
	if blocking:
		draw_string(font, Vector2(x, y), "點一下繼續　%d / %d" % [index + 1, lines.size()], HORIZONTAL_ALIGNMENT_RIGHT, wide, 32, Color(0.83, 0.7, 0.45, 0.85))
	y += LINE + 4.0
	for line in rows:
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT, Color(0.98, 0.96, 0.9))
		y += LINE

## Chinese has no spaces to break at, so fill each row and keep closing marks off the start of a line.
func _wrap(font: Font, text: String, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var row := ""
	for ch in text:
		if row != "" and not ch in "，。！？、；：」』）" and font.get_string_size(row + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT).x > wide - TEXT:
			out.append(row)
			row = ""
		row += ch
	out.append(row)
	return out
