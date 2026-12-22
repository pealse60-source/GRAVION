extends Node
## Autoload Audio: adaptive music & generated SFX (no external dependencies).

var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cache: Dictionary = {}
var current_state: String = ""
var _fade_tween: Tween

const MUSIC_MAP := {
	"menu": "music_menu", "explore": "music_explore", "puzzle": "music_puzzle",
	"danger": "music_danger", "boss": "music_boss", "secret": "music_secret",
	"final": "music_final",
}
const SFX_FILES := ["sfx_move", "sfx_gravity", "sfx_hit", "sfx_win", "sfx_lose", "sfx_button", "sfx_collect", "sfx_door", "sfx_robot", "sfx_pickup", "sfx_alert"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_music_b)
	for i in range(8):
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
			return master * float(GameState.settings.get("music_volume", 0.65))
		"robot":
			return master * float(GameState.settings.get("sfx_volume", 0.8)) * float(GameState.settings.get("robot_volume", 0.8))
		_:
			return master * float(GameState.settings.get("sfx_volume", 0.8))

func _db(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(linear)

func apply_settings() -> void:
	if _music != null:
		var kind := "music"
		_music.volume_db = _db(_vol(kind))
		_music_b.volume_db = _db(_vol(kind))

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
	_music.stream = stream
	_music.volume_db = _db(_vol("music"))
	_music.play()
	apply_settings()

func play_sfx(sfx_name: String, pitch := 1.0) -> void:
	if bool(GameState.settings.get("mute", false)):
		return
	var stream := _load_stream("res://assets/audio/%s.wav" % sfx_name)
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = _db(_vol("robot" if sfx_name.begins_with("sfx_robot") or sfx_name == "sfx_move" else "sfx"))
			p.pitch_scale = pitch
			p.play()
			return

func stop_music() -> void:
	current_state = ""
	_music.stop()
