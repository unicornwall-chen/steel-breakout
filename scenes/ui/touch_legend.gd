extends Control
## Help-page row explaining the on-screen icons.

const ICONS := preload("res://scenes/ui/touch_icons.gd")
const ROW := [["shoot", "射擊"], ["jump", "跳躍"], ["dash", "推進"], ["switch", "切換武器"], ["lock", "鎖定瞄準"], ["pause", "暫停"]]

func _ready() -> void:
	custom_minimum_size = Vector2(0, 124)

func _draw() -> void:
	var font := get_theme_default_font()
	var step := size.x / float(ROW.size())
	for i in ROW.size():
		var x := step * (float(i) + 0.5)
		ICONS.button(self, ROW[i][0], Vector2(x, 42), 36.0, false)
		draw_string(font, Vector2(x - step * 0.5, 114), ROW[i][1], HORIZONTAL_ALIGNMENT_CENTER, step, 26, Color(0.95, 0.94, 0.9))
