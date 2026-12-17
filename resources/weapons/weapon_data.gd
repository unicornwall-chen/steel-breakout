extends Resource
class_name WeaponData

@export var wid: int = 0
@export var code: String = "M"
@export var display_name: String = "重型突擊步槍"
@export var rate: float = 8.0
@export var damage: float = 1.0
@export var pellets: int = 1
@export var spread: float = 0.0
@export var speed: float = 900.0
@export var pierce: bool = false
@export var homing: bool = false
@export var splash: float = 0.0
@export var tint: Color = Color(1, 0.92, 0.55, 1)

static func bake(raw: Resource) -> WeaponData:
	var w := WeaponData.new()
	w.wid = int(raw.get("wid"))
	w.code = str(raw.get("code"))
	w.display_name = str(raw.get("display_name"))
	w.rate = float(raw.get("rate"))
	w.damage = float(raw.get("damage"))
	w.pellets = int(raw.get("pellets"))
	w.spread = float(raw.get("spread"))
	w.speed = float(raw.get("speed"))
	w.pierce = bool(raw.get("pierce"))
	w.homing = bool(raw.get("homing"))
	w.splash = float(raw.get("splash"))
	w.tint = raw.get("tint")
	return w
