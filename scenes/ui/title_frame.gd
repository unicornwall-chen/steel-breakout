extends Control

var shade: Texture2D

func _process(_delta: float) -> void:
	queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	shade = load("res://assets/aaa/title_shade.png")

func _draw() -> void:
	var s := size
	if s.x < 10.0:
		return
	if shade:
		draw_texture_rect(shade, Rect2(Vector2.ZERO, s), false)
	var font := get_theme_default_font()
	if font == null:
		return
	var title := "鋼鐵突圍"
	var sub := "STEEL BREAKOUT"
	_metal(font, title, 92, s.x, 168.0)
	_metal(font, sub, 30, s.x, 248.0)
	var rule_w := 420.0
	draw_line(Vector2(s.x * 0.5 - rule_w * 0.5, 278), Vector2(s.x * 0.5 + rule_w * 0.5, 278), Color(0.86, 0.68, 0.34, 0.9), 1.5)
	draw_line(Vector2(s.x * 0.5 - 36, 286), Vector2(s.x * 0.5 + 36, 286), Color(1, 0.86, 0.55, 0.8), 2.0)
	var era := "鐵幕紀元"
	draw_string(font, Vector2(0, 328), era, HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, Color(0.9, 0.86, 0.78, 0.92))

func _metal(font: Font, text: String, size: int, width: float, y: float) -> void:
	var pos := Vector2(0, y)
	for ox in [-3, -1, 1, 3]:
		for oy in [-2, 0, 2]:
			draw_string(font, pos + Vector2(ox, oy), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.05, 0.03, 0.02, 0.55))
	draw_string(font, pos + Vector2(0, 4), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.28, 0.16, 0.05, 0.95))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.98, 0.84, 0.46, 1))
	draw_string(font, pos + Vector2(0, -2), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(1, 0.97, 0.9, 0.55))
