extends Node

var streams := {}
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var using_a := true
var current := ""
var unlocked := false
var music_bus := 0
var sfx_bus := 0

## Logical name -> [external ogg, synthesized fallback]. Missing files are skipped.
const MOUNT := {
	"mus_title": ["bgm_title", "mus_title"],
	"mus_march": ["bgm_assault", "mus_march"],
	"mus_storm": ["bgm_assault", "mus_storm"],
	"mus_slag": ["bgm_foundry", "mus_slag"],
	"mus_cool": ["bgm_foundry", "mus_cool"],
	"mus_throne": ["bgm_emperor", "mus_slag"],
	"mus_boss": ["bgm_boss", "mus_boss"],
	"mus_boss2": ["bgm_boss", "mus_boss2"],
	"mus_final": ["bgm_emperor", "mus_final"],
	"mus_final2": ["bgm_emperor", "mus_final2"],
	"mus_escape": ["bgm_emperor", "mus_escape"],
	"mus_ending": ["bgm_title", "mus_ending"],
	"sfx_shoot_m": ["sfx_weapon_m", "sfx_shoot_m"],
	"sfx_shoot_s": ["sfx_weapon_s", "sfx_shoot_s"],
	"sfx_shoot_l": ["sfx_weapon_l", "sfx_shoot_l"],
	"sfx_shoot_h": ["sfx_weapon_h", "sfx_shoot_h"],
	"sfx_weapon_m": ["sfx_weapon_m", "sfx_shoot_m"],
	"sfx_weapon_s": ["sfx_weapon_s", "sfx_shoot_s"],
	"sfx_weapon_l": ["sfx_weapon_l", "sfx_shoot_l"],
	"sfx_weapon_h": ["sfx_weapon_h", "sfx_shoot_h"],
	"sfx_dash": ["sfx_dash", "sfx_dash"],
	"sfx_hit": ["sfx_hit_metal", "sfx_hit"],
	"sfx_hit_metal": ["sfx_hit_metal", "sfx_hit"],
	"sfx_armor": ["sfx_armor_break", "sfx_armor"],
	"sfx_armor_break": ["sfx_armor_break", "sfx_armor"],
	"sfx_die": ["sfx_player_death", "sfx_die"],
	"sfx_player_death": ["sfx_player_death", "sfx_die"],
	"sfx_splash": ["sfx_explosion_small", "sfx_splash"],
	"sfx_explosion_small": ["sfx_explosion_small", "sfx_splash"],
	"sfx_explode": ["sfx_explosion_big", "sfx_explode"],
	"sfx_explosion_big": ["sfx_explosion_big", "sfx_explode"],
	"sfx_explosion_boss": ["sfx_explosion_boss", "sfx_explode"],
	"sfx_telegraph": ["sfx_boss_alarm", "sfx_telegraph"],
	"sfx_warn": ["sfx_boss_alarm", "sfx_warn"],
	"sfx_boss_alarm": ["sfx_boss_alarm", "sfx_telegraph"],
	"sfx_pickup": ["sfx_pickup", "sfx_pickup"],
	"sfx_weapon_switch": ["sfx_weapon_switch", "sfx_ui"],
	"sfx_ui": ["sfx_ui_confirm", "sfx_ui"],
	"sfx_ui_confirm": ["sfx_ui_confirm", "sfx_ui"],
	"sfx_ui_move": ["sfx_ui_move", "sfx_back"],
	"sfx_back": ["sfx_ui_move", "sfx_back"],
}
const EXTRA := ["mus_clear", "mus_over", "sfx_jump", "sfx_land", "sfx_revive", "sfx_boss"]
var files := {}
## Several recordings of the same event, so nothing repeats exactly. name -> [takes, volume dB]
const TAKES := {
	"sfx_gun_m": [6, -7.5], "sfx_gun_s": [4, -4.0], "sfx_gun_l": [4, -6.0], "sfx_gun_h": [4, -5.0], "sfx_gun_enemy": [4, -13.0],
	"sfx_clank": [5, -11.0], "sfx_ricochet": [4, -17.0], "sfx_casing": [4, -20.0],
	"sfx_vent": [3, -12.0],
	"sfx_boom_small": [4, -7.0], "sfx_boom_big": [4, -4.5], "sfx_boom_final": [1, 0.0],
}
var last_take := {}
var last_at := {}
var current_stream: AudioStream = null
## Music sits under the SFX. Files already peak near -1.5 dBFS, so the bed
## and the one-shots are trimmed here instead of re-encoding the masters.
const MUSIC_DB := -0.5
const SFX_DB := {
	"sfx_shoot_m": -8.0,
	"sfx_weapon_m": -8.0,
	"sfx_shoot_s": -5.0,
	"sfx_weapon_s": -5.0,
	"sfx_shoot_l": -3.0,
	"sfx_weapon_l": -3.0,
	"sfx_shoot_h": -5.0,
	"sfx_weapon_h": -5.0,
	"sfx_dash": -2.0,
	"sfx_hit": -7.0,
	"sfx_hit_metal": -7.0,
	"sfx_armor": -4.0,
	"sfx_armor_break": -4.0,
	"sfx_die": -4.0,
	"sfx_player_death": -4.0,
	"sfx_splash": -6.0,
	"sfx_explosion_small": -6.0,
	"sfx_explode": -5.0,
	"sfx_explosion_big": -5.0,
	"sfx_explosion_boss": -6.0,
	"sfx_telegraph": -2.0,
	"sfx_warn": -3.0,
	"sfx_boss_alarm": -2.0,
	"sfx_pickup": -1.0,
	"sfx_weapon_switch": -4.0,
	"sfx_ui": -8.0,
	"sfx_ui_confirm": -8.0,
	"sfx_ui_move": -4.0,
	"sfx_back": -4.0,
	"sfx_jump": -6.0,
	"sfx_land": -8.0,
	"sfx_revive": -4.0,
	"sfx_boss": -4.0,
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_buses()
	_load_files()
	music_a = _player(music_bus)
	music_b = _player(music_bus)
	for i in 26:
		sfx_players.append(_player(sfx_bus))
	apply_volumes()

func _buses() -> void:
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	music_bus = AudioServer.get_bus_index("Music")
	sfx_bus = AudioServer.get_bus_index("SFX")
	_limiter()

func _player(bus: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = AudioServer.get_bus_name(bus)
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(music_bus, _db(SaveData.music))
	AudioServer.set_bus_volume_db(sfx_bus, _db(SaveData.sfx))

func _db(v: float) -> float:
	if v <= 0.001:
		return -60.0
	return linear_to_db(v)

func _limiter() -> void:
	var master := 0
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectLimiter:
			return
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -0.5
	lim.threshold_db = -5.0
	lim.soft_clip_db = 2.0
	lim.soft_clip_ratio = 10.0
	AudioServer.add_bus_effect(master, lim)

func unlock() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			(function () {
				try {
					var ctx = window.__steelAudio;
					if (ctx && ctx.state !== 'running') ctx.resume();
				} catch (e) {}
			})();
		""", true)
	if unlocked:
		return
	unlocked = true
	play_sfx("sfx_ui_confirm", 1.0)

func _load_files() -> void:
	var wanted := {}
	for key in MOUNT:
		for n in MOUNT[key]:
			wanted[str(n)] = true
	for n in EXTRA:
		wanted[n] = true
	for n in TAKES:
		for i in int(TAKES[n][0]):
			wanted["%s_%d" % [n, i + 1]] = true
	for n in wanted:
		var path := "res://assets/audio/%s.ogg" % n
		if not ResourceLoader.exists(path):
			continue
		var s = load(path)
		if s == null:
			continue
		if str(n).begins_with("bgm_") or str(n).begins_with("mus_"):
			if n != "mus_clear" and n != "mus_over":
				s.set("loop", true)
				s.set("loop_offset", 0.0)
		files[n] = s

func _resolve(name: String):
	if MOUNT.has(name):
		for n in MOUNT[name]:
			if files.has(n):
				return files[n]
	if files.has(name):
		return files[name]
	if streams.has(name):
		return streams[name]
	return null

func _external_ready(name: String) -> bool:
	if not MOUNT.has(name):
		return false
	return files.has(MOUNT[name][0])

func play_music(name: String) -> void:
	var stream = _resolve(name)
	if stream == null:
		return
	var pitch := 1.08 if (name == "mus_boss2" or name == "mus_final2") and _external_ready(name) else 1.0
	var active := music_a if using_a else music_b
	if name == current and stream == current_stream and (music_a.playing or music_b.playing):
		active.pitch_scale = pitch
		return
	if stream == current_stream and (music_a.playing or music_b.playing):
		current = name
		var twp := create_tween()
		twp.tween_property(active, "pitch_scale", pitch, 0.35)
		return
	current = name
	current_stream = stream
	var incoming := music_b if using_a else music_a
	var outgoing := music_a if using_a else music_b
	using_a = not using_a
	incoming.stream = stream
	incoming.pitch_scale = pitch
	incoming.volume_db = MUSIC_DB - 22.0
	incoming.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db", MUSIC_DB, 0.65)
	tw.tween_property(outgoing, "volume_db", MUSIC_DB - 26.0, 0.65)
	tw.chain().tween_callback(func():
		if outgoing.volume_db < MUSIC_DB - 12.0:
			outgoing.stop()
	)

## Lower the music to silence, for the moment a boss goes up.
func fade_music(time: float) -> void:
	current = ""
	current_stream = null
	for p in [music_a, music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -50.0, time).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				if current_stream == null:
					p.stop()
			)

## Play one of the takes, never the same one twice running. gap drops calls that come too fast.
func play_take(name: String, pitch: float = 1.0, loud: float = 1.0, gap: float = 0.0) -> void:
	if not TAKES.has(name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last_at.get(name, -9.0)) < gap:
		return
	last_at[name] = now
	var n := int(TAKES[name][0])
	var i := randi() % n
	if n > 1 and i == int(last_take.get(name, -1)):
		i = (i + 1) % n
	last_take[name] = i
	var stream = files.get("%s_%d" % [name, i + 1])
	if stream != null:
		_emit(stream, pitch * randf_range(0.97, 1.03), float(TAKES[name][1]) + linear_to_db(maxf(loud, 0.05)) + randf_range(-1.0, 0.6))

func play_sfx(name: String, pitch: float = 1.0) -> void:
	# Everything that goes bang or clangs has been re-recorded in several takes.
	match name:
		"sfx_hit_metal":
			play_take("sfx_clank", pitch, 1.0, 0.045)
			return
		"sfx_explosion_small", "sfx_splash":
			play_take("sfx_boom_small", pitch)
			return
		"sfx_explosion_big", "sfx_explosion_boss":
			play_take("sfx_boom_big", pitch)
			return
	var stream = _resolve(name)
	if stream == null:
		return
	_emit(stream, pitch, float(SFX_DB.get(name, -6.0)))

func _emit(stream: AudioStream, pitch: float, db: float) -> void:
	if sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = sfx_players[0]
	var best := -1.0
	for q in sfx_players:
		if not q.playing:
			p = q
			break
		if q.get_playback_position() > best:
			best = q.get_playback_position()
			p = q
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()

func weapon_sfx(code: String) -> void:
	match code:
		"S":
			play_take("sfx_gun_s")
		"L":
			play_take("sfx_gun_l")
		"H":
			play_take("sfx_gun_h")
		_:
			play_take("sfx_gun_m")
