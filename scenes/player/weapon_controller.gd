extends Node

const PATHS: Array[String] = [
	"res://resources/weapons/m.tres",
	"res://resources/weapons/s.tres",
	"res://resources/weapons/l.tres",
	"res://resources/weapons/h.tres",
]
var LIST: Array[WeaponData] = []
var slots: Array[int] = [0, -1]
var index := 0
var cool := 0.0

func _init() -> void:
	for path in PATHS:
		var baked := WeaponData.bake(load(path))
		_ensure_canon(path.get_file(), baked)
		LIST.append(baked)

func _ensure_canon(file: String, w: WeaponData) -> void:
	var expect := {"m.tres": "M", "s.tres": "S", "l.tres": "L", "h.tres": "H"}
	if not expect.has(file) or str(w.code) == expect[file]:
		return
	match file:
		"s.tres":
			w.wid = 1
			w.code = "S"
			w.display_name = "五連發散彈砲"
			w.rate = 2.5
			w.damage = 1.5
			w.pellets = 5
			w.spread = 30.0
			w.speed = 760.0
			w.pierce = false
			w.homing = false
			w.splash = 0.0
			w.tint = Color(1, 0.62, 0.32, 1)
		"l.tres":
			w.wid = 2
			w.code = "L"
			w.display_name = "穿透電漿雷射"
			w.rate = 2.0
			w.damage = 4.0
			w.pellets = 1
			w.spread = 0.0
			w.speed = 1280.0
			w.pierce = true
			w.homing = false
			w.splash = 0.0
			w.tint = Color(0.45, 1, 0.55, 1)
		"h.tres":
			w.wid = 3
			w.code = "H"
			w.display_name = "追蹤微型飛彈"
			w.rate = 3.0
			w.damage = 0.8
			w.pellets = 1
			w.spread = 0.0
			w.speed = 540.0
			w.pierce = false
			w.homing = true
			w.splash = 36.0
			w.tint = Color(1, 0.78, 0.35, 1)
		_:
			w.wid = 0
			w.code = "M"
			w.display_name = "重型突擊步槍"
			w.rate = 8.0
			w.damage = 1.0
			w.pellets = 1
			w.spread = 0.0
			w.speed = 920.0
			w.pierce = false
			w.homing = false
			w.splash = 0.0
			w.tint = Color(1, 0.92, 0.6, 1)

func current() -> WeaponData:
	var id := slots[index]
	if id < 0:
		id = 0
		slots[index] = 0
	return LIST[clampi(id, 0, LIST.size() - 1)]

func tick(delta: float) -> void:
	cool = maxf(0.0, cool - delta)

func can_fire() -> bool:
	return cool <= 0.0

func commit() -> void:
	cool = 1.0 / maxf(0.1, current().rate)

func switch() -> void:
	if slots[1] < 0 and index == 0:
		return
	if slots[0] < 0 and slots[1] < 0:
		slots[0] = 0
		index = 0
		return
	index = 1 - index
	if slots[index] < 0:
		index = 1 - index
	AudioManager.play_sfx("sfx_weapon_switch", 1.05)

func give(code: String) -> String:
	var id := _id(code)
	var replaced := ""
	if slots[1] < 0:
		slots[1] = id
		index = 1
	else:
		replaced = LIST[slots[index]].code
		slots[index] = id
	return replaced

func drop_held() -> String:
	var id := slots[index]
	if id < 0:
		return ""
	var code := LIST[id].code
	slots[index] = -1
	if slots[0] < 0 and slots[1] < 0:
		slots[0] = 0
		index = 0
		if code == "M":
			return ""
	elif slots[index] < 0:
		index = 1 - index
	return code

func restore_default() -> void:
	slots = [0, -1]
	index = 0
	cool = 0.0

func _id(code: String) -> int:
	match code:
		"S":
			return 1
		"L":
			return 2
		"H":
			return 3
		_:
			return 0
