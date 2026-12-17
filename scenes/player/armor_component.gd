extends Node

var tier := 0

func on_hit(can_down: bool) -> String:
	if tier <= 0:
		tier = 1
		return "break"
	if can_down:
		tier = 2
		return "down"
	tier = 3
	return "dead"

func restore() -> void:
	tier = 0

func break_only() -> void:
	tier = 1
