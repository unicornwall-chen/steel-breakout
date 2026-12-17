extends Node

var states := {}
var current: Node
var player

func setup(p) -> void:
	player = p
	var paths := {
		"idle": "res://scenes/player/states/idle.gd",
		"run": "res://scenes/player/states/run.gd",
		"crouch": "res://scenes/player/states/crouch.gd",
		"jump": "res://scenes/player/states/jump.gd",
		"fall": "res://scenes/player/states/fall.gd",
		"dash": "res://scenes/player/states/dash.gd",
		"armor_break": "res://scenes/player/states/armor_break.gd",
		"downed": "res://scenes/player/states/downed.gd",
		"dead": "res://scenes/player/states/dead.gd",
	}
	for n in paths.keys():
		var s = load(paths[n]).new()
		s.name = n
		add_child(s)
		states[n] = s
	change("idle")

func change(n: String) -> void:
	if not states.has(n):
		n = "idle"
	if current != null and current.name == n:
		return
	var prev := String(current.name) if current != null else ""
	if current != null:
		current.exit(player, n)
	current = states[n]
	player.state_name = n
	current.enter(player, prev)

func _physics_process(delta: float) -> void:
	if player == null or not player.is_local():
		return
	if current == null:
		return
	if player.held_still():
		player.hold(delta)
		return
	var nxt: String = current.tick(player, delta)
	if nxt != "":
		change(nxt)
