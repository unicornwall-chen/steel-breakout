extends Node

var stage: Node = null
var shown := -1

func _ready() -> void:
	_touch_default()
	_quality()
	get_tree().root.size_changed.connect(_quality)
	GameManager.mode_changed.connect(_on_mode)
	_on_mode(GameManager.mode)

func _touch_default() -> void:
	if FileAccess.file_exists(SaveData.PATH):
		return
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		SaveData.quality = 0
		SaveData.touch_mode = 0

func _quality() -> void:
	var win := get_window()
	if SaveData.quality == 0:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	else:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS

func _on_mode(mode: String) -> void:
	if mode == "play":
		if stage == null or shown != GameManager.launch_id:
			_load_stage()
			shown = GameManager.launch_id
		return
	if mode == "pause":
		return
	_clear_stage()
	shown = -1

func _load_stage() -> void:
	_clear_stage()
	var id := clampi(GameManager.stage_index, 1, 10)
	var path := "res://scenes/stages/stage_%02d.tscn" % id
	if not ResourceLoader.exists(path):
		path = "res://scenes/stages/stage_root.tscn"
	stage = load(path).instantiate()
	stage.name = "StageRoot"
	add_child(stage)

func _clear_stage() -> void:
	if stage and is_instance_valid(stage):
		# Out of the tree at once, so late messages never reach the old stage.
		remove_child(stage)
		stage.queue_free()
	stage = null
