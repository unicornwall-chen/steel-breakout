extends Node

const PATH := "user://steel_breakout.cfg"

var music := 0.85
var sfx := 0.9
var quality := 1
var touch_mode := 0
var shake := true
var cleared: Array = []
var best: Dictionary = {}

func _ready() -> void:
	load_data()

func load_data() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	music = float(cf.get_value("opt", "music", music))
	sfx = float(cf.get_value("opt", "sfx", sfx))
	quality = int(cf.get_value("opt", "quality", quality))
	touch_mode = int(cf.get_value("opt", "touch", touch_mode))
	shake = bool(cf.get_value("opt", "shake", shake))
	cleared = cf.get_value("meta", "cleared", [])
	best = cf.get_value("meta", "best", {})

func save_data() -> void:
	var cf := ConfigFile.new()
	cf.set_value("opt", "music", music)
	cf.set_value("opt", "sfx", sfx)
	cf.set_value("opt", "quality", quality)
	cf.set_value("opt", "touch", touch_mode)
	cf.set_value("opt", "shake", shake)
	cf.set_value("meta", "cleared", cleared)
	cf.set_value("meta", "best", best)
	cf.save(PATH)

func mark_clear(stage: int, score: int) -> void:
	var found := false
	for c in cleared:
		if int(c) == stage:
			found = true
			break
	if not found:
		cleared.append(stage)
	var key := str(stage)
	best[key] = maxi(int(best.get(key, 0)), score)
	save_data()

func best_of(stage: int) -> int:
	return int(best.get(str(stage), 0))

func is_cleared(stage: int) -> bool:
	for c in cleared:
		if int(c) == stage:
			return true
	return false
