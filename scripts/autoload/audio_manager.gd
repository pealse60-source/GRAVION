extends Node
## Autoload Audio: adaptive music & generated SFX (no external dependencies).
## Music is generated softer than SFX (see tools/gen_audio.py) and each SFX
## category gets its own gain so feedback never masks the music bed.

var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var current_state: String = ""
var _fade_tween: Tween
var _music_tween: Tween

const MUSIC_MAP := {
	"menu": "music_menu", "explore": "music_explore", "puzzle": "music_puzzle",
	"danger": "music_danger", "boss": "music_boss", "secret": "music_secret",
	"final": "music_final",
}
const SFX_FILES := [
	# Robot
	"sfx_move", "sfx_land", "sfx_gravity", "sfx_hit", "sfx_win", "sfx_lose", "sfx_robot",
	# UI
	"sfx_ui_hover", "sfx_ui_press", "sfx_ui_back", "sfx_button",
	# Objects
	"sfx_crate", "sfx_push", "sfx_lever", "sfx_door", "sfx_barrier", "sfx_bridge",
	"sfx_portal", "sfx_laser", "sfx_magnet", "sfx_energy", "sfx_collect", "sfx_pickup",
	"sfx_fragile", "sfx_flow", "sfx_alert",
	# Bosses
	"sfx_boss_attack", "sfx_boss_phase", "sfx_boss_shield", "sfx_boss_telegraph",
]
const CATEGORY_GAIN := {
	"robot": 0.90,
	"ui": 0.62,
	"object": 0.82,
	"boss": 0.92,
	"sfx": 0.85,
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_music_b)
	_music_b.volume_db = -80.0
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	apply_settings()
	set_music("menu")

func _load_stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			s = res
	_cache[path] = s
	return s

func _vol(kind: String) -> float:
	if bool(GameState.settings.get("mute", false)):
		return 0.0
	var master := float(GameState.settings.get("master_volume", 0.85))
	match kind:
		"music":
			return master * float(GameState.settings.get("music_volume", 0.65)) * 0.78
		"robot":
			return master * float(GameState.settings.get("sfx_volume", 0.8)) * float(GameState.settings.get("robot_volume", 0.8)) * float(CATEGORY_GAIN["robot"])
		"ui":
			return master * float(GameState.settings.get("sfx_volume", 0.8)) * float(CATEGORY_GAIN["ui"])
		"boss":
			return master * float(GameState.settings.get("sfx_volume", 0.8)) * float(CATEGORY_GAIN["boss"])
		"object":
			return master * float(GameState.settings.get("sfx_volume", 0.8)) * float(CATEGORY_GAIN["object"])
		_:
			return master * float(GameState.settings.get("sfx_volume", 0.8)) * float(CATEGORY_GAIN["sfx"])

func _category_of(sfx_name: String) -> String:
	if sfx_name == "sfx_move" or sfx_name == "sfx_land" or sfx_name == "sfx_gravity" or sfx_name == "sfx_robot":
		return "robot"
	if sfx_name.begins_with("sfx_ui") or sfx_name == "sfx_button":
		return "ui"
	if sfx_name.begins_with("sfx_boss"):
		return "boss"
	if sfx_name in ["sfx_crate", "sfx_push", "sfx_lever", "sfx_door", "sfx_barrier", "sfx_bridge",
			"sfx_portal", "sfx_laser", "sfx_magnet", "sfx_energy", "sfx_fragile", "sfx_flow"]:
		return "object"
	return "sfx"

func _db(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(linear)

func apply_settings() -> void:
	if _music != null and not (_music_tween != null and _music_tween.is_valid()):
		_music.volume_db = _db(_vol("music"))
	if _music_b != null and not (_fade_tween != null and _fade_tween.is_valid()):
		_music_b.volume_db = _db(_vol("music"))

func set_music(state: String) -> void:
	if state == current_state:
		apply_settings()
		return
	current_state = state
	var file: String = MUSIC_MAP.get(state, "music_explore")
	var stream := _load_stream("res://assets/audio/%s.wav" % file)
	if stream == null:
		_music.stop()
		return
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	# Short crossfade: old track fades out on _music_b while the new one fades in.
	if _music.playing and _music.stream != stream:
		_music_b.stream = _music.stream
		_music_b.volume_db = _db(_vol("music"))
		_music_b.play()
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_music_b, "volume_db", -60.0, 0.6)
		_fade_tween.tween_callback(func() -> void: _music_b.stop())
	_music.stream = stream
	_music.volume_db = -50.0
	_music.play()
	var target_db := _db(_vol("music"))
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", target_db, 0.45)

func play_sfx(sfx_name: String, pitch := 1.0) -> void:
	if bool(GameState.settings.get("mute", false)):
		return
	var stream := _load_stream("res://assets/audio/%s.wav" % sfx_name)
	if stream == null:
		return
	var gain_kind := _category_of(sfx_name)
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = _db(_vol(gain_kind))
			p.pitch_scale = clampf(pitch, 0.6, 1.8)
			p.play()
			return

func stop_music() -> void:
	current_state = ""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_music.stop()
	if _music_b != null:
		_music_b.stop()
