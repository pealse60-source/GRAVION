extends Node
## Autoload GameState: saves, progress, settings, localization, content caches.

signal progress_changed
signal settings_changed
signal language_changed

const SAVE_VERSION := 1
const SAVE_PATH := "user://gravion_save.json"
const BAK_PATH := "user://gravion_save.json.bak"

var settings: Dictionary = {}
var progress: Dictionary = {}
var worlds: Dictionary = {}
var world_data: Array = []
var collectibles_data: Dictionary = {}
var story_data: Dictionary = {}
var _collectibles_by_id: Dictionary = {}
var _story_by_id: Dictionary = {}
var _level_cache: Dictionary = {}

const DEFAULT_SETTINGS := {
	"master_volume": 0.85, "music_volume": 0.65, "sfx_volume": 0.8, "robot_volume": 0.8,
	"mute": false, "hud_scale": 1.05, "button_size": 1.15, "button_opacity": 0.85,
	"button_offset_x": 0.0, "button_offset_y": 0.0, "hide_optional": false,
	# Mobile-friendly defaults: medium quality, 60 fps cap, no vsync lock.
	"quality": 1, "particles": true, "glow": true, "fps_limit": 60, "vsync": false,
	"debug_monitor": false,
	"swipe_sensitivity": 1.0, "swipe_min_length": 42.0, "swipe_area": 0.8,
	"arrows_size": 1.2, "arrows_position": 2, "language": "ru", "vibration": true,
}

func _ready() -> void:
	_load_content()
	settings = DEFAULT_SETTINGS.duplicate(true)
	progress = _default_progress()
	load_game()
	_apply_fps_limit()
	_apply_vsync()
	_apply_quality()
	Audio.apply_settings()

func _default_progress() -> Dictionary:
	return {
		"unlocked_main": 1,
		"completed": {},
		"collectibles": {},
		"records_found": [],
		"records_viewed": [],
		"secrets_completed": [],
		"secrets_unlocked": [],
		"trials_completed": [],
		"trials_unlocked": [],
		"bosses_defeated": [],
		"current_level": 1,
		"new_game": true,
	}

func _load_content() -> void:
	worlds = load_json("res://resources/worlds.json")
	collectibles_data = load_json("res://resources/collectibles.json")
	story_data = load_json("res://resources/story.json")
	world_data = worlds.get("worlds", [])
	for c in collectibles_data.get("collectibles", []):
		_collectibles_by_id[c.get("id", "")] = c
	for r in story_data.get("records", []):
		_story_by_id[r.get("id", "")] = r

func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Missing JSON: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_warning("Invalid JSON: " + path)
	return {}

func txt(ru: String, en: String) -> String:
	return ru if str(settings.get("language", "ru")) == "ru" else en

func get_item(def_id: String) -> Dictionary:
	return _collectibles_by_id.get(def_id, {})

func get_record(id: String) -> Dictionary:
	return _story_by_id.get(id, {})

func item_name(item: Dictionary) -> String:
	return str(item.get("name_ru" if str(settings.get("language", "ru")) == "ru" else "name_en", ""))

func item_desc(item: Dictionary) -> String:
	return str(item.get("desc_ru" if str(settings.get("language", "ru")) == "ru" else "desc_en", ""))

func record_text(rec: Dictionary) -> String:
	return str(rec.get("text_ru" if str(settings.get("language", "ru")) == "ru" else "text_en", ""))

func has_record(id: String) -> bool:
	return id in progress.get("records_found", [])

func add_record(id: String) -> bool:
	if id == "" or has_record(id):
		return false
	progress["records_found"].append(id)
	save_game()
	progress_changed.emit()
	return true

func mark_record_viewed(id: String) -> void:
	if id != "" and not (id in progress.get("records_viewed", [])):
		progress["records_viewed"].append(id)
		save_game()

func collect_item(uid: String, def_id: String) -> bool:
	if uid == "" or progress["collectibles"].has(uid):
		return false
	progress["collectibles"][uid] = def_id
	save_game()
	progress_changed.emit()
	return true

func collected_defs() -> Dictionary:
	var out := {}
	for def_id in progress.get("collectibles", {}).values():
		out[def_id] = true
	return out

func is_level_unlocked(id) -> bool:
	if typeof(id) == TYPE_INT:
		return int(id) >= 1 and int(id) <= int(progress.get("unlocked_main", 1))
	var sid := str(id)
	if sid.begins_with("secret_"):
		return sid in progress.get("secrets_unlocked", [])
	if sid.begins_with("trial_"):
		return sid in progress.get("trials_unlocked", [])
	return false

func is_level_completed(id) -> bool:
	return progress.get("completed", {}).has(str(id))

func level_progress(id) -> Dictionary:
	return progress.get("completed", {}).get(str(id), {})

func complete_level(id, stats: Dictionary = {}) -> void:
	var key := str(id)
	var prev: Dictionary = progress["completed"].get(key, {"collectibles": []})
	var cols: Array = []
	for uid in prev.get("collectibles", []):
		if not (uid in cols):
			cols.append(uid)
	for uid in stats.get("collectibles", []):
		if not (uid in cols):
			cols.append(uid)
	var best_time := float(stats.get("time", 0.0))
	if prev.has("best_time") and float(prev["best_time"]) > 0.0:
		if best_time <= 0.0 or float(prev["best_time"]) < best_time:
			best_time = float(prev["best_time"])
	var cur_deaths := int(stats.get("deaths", 0))
	var prev_deaths := int(prev.get("deaths", cur_deaths))
	prev["completed"] = true
	prev["collectibles"] = cols
	prev["best_time"] = best_time
	prev["deaths"] = mini(cur_deaths, prev_deaths)
	progress["completed"][key] = prev
	progress["new_game"] = false
	if typeof(id) == TYPE_INT:
		var n := int(id)
		if n + 1 <= 150 and n + 1 > int(progress["unlocked_main"]):
			progress["unlocked_main"] = n + 1
		progress["current_level"] = min(n + 1, 150)
	elif key.begins_with("secret_"):
		if not (key in progress["secrets_completed"]):
			progress["secrets_completed"].append(key)
	elif key.begins_with("trial_"):
		if not (key in progress["trials_completed"]):
			progress["trials_completed"].append(key)
	# unlock secrets / trials from level data
	_apply_unlocks_for(key)
	save_game()
	progress_changed.emit()

func _apply_unlocks_for(key: String) -> void:
	for w in range(1, 6):
		var path := "res://levels/world_%02d.json" % w
		if not _level_cache.has(path):
			_level_cache[path] = load_json(path)
		for lvl in _level_cache[path].get("levels", []):
			if str(lvl.get("id", "")) == key:
				var su := str(lvl.get("secret_unlock", ""))
				if su != "" and not (su in progress["secrets_unlocked"]):
					progress["secrets_unlocked"].append(su)
	if key.begins_with("boss_") or (key.is_valid_int() and int(key) in [20, 40, 60, 80, 100, 120, 150]):
		if not (key in progress["bosses_defeated"]):
			progress["bosses_defeated"].append(key)
		if key == "20" or key == "40" or key == "60":
			_update_trial_unlocks()
	elif key.is_valid_int() and int(key) >= 20:
		_update_trial_unlocks()
	if key.begins_with("trial_") or key.begins_with("secret_"):
		_update_trial_unlocks()

func _update_trial_unlocks() -> void:
	var trials: Array = load_json("res://levels/trials.json").get("trials", [])
	for t in trials:
		var tid := str(t.get("id", ""))
		var req := str(t.get("unlocked_by", ""))
		var req_num := req.replace("boss_", "")
		var ok := is_level_completed(req_num) or is_level_completed(req)
		if ok and not (tid in progress["trials_unlocked"]):
			progress["trials_unlocked"].append(tid)

func unlock_secret_for(level_id: int) -> String:
	var path := "res://levels/world_%02d.json" % (int((level_id - 1) / 30.0) + 1)
	if not _level_cache.has(path):
		_level_cache[path] = load_json(path)
	for lvl in _level_cache[path].get("levels", []):
		if int(lvl.get("id", -1)) == level_id:
			return str(lvl.get("secret_unlock", ""))
	return ""

func new_game() -> void:
	progress = _default_progress()
	save_game()
	progress_changed.emit()

func reset_progress() -> void:
	progress = _default_progress()
	save_game()
	progress_changed.emit()

func reset_settings() -> void:
	settings = DEFAULT_SETTINGS.duplicate(true)
	_apply_quality()
	_apply_fps_limit()
	_apply_vsync()
	Audio.apply_settings()
	save_game()
	settings_changed.emit()
	language_changed.emit()

func set_setting(key: String, value) -> void:
	settings[key] = value
	if key == "quality" or key == "particles" or key == "glow":
		_apply_quality()
	if key == "quality" or key == "fps_limit":
		_apply_fps_limit()
	if key == "quality" or key == "vsync":
		_apply_vsync()
	Audio.apply_settings()
	save_game()
	settings_changed.emit()
	if key == "language":
		language_changed.emit()

func effective_fps_limit() -> int:
	# Low quality is hard-capped at 30 fps; Medium/High honour the user limit
	# (default 60). 0 means uncapped on Medium/High only.
	var lim := int(settings.get("fps_limit", 60))
	if quality_level() <= 0:
		if lim <= 0 or lim > 30:
			return 30
		return lim
	return lim if lim > 0 else 0

func _apply_fps_limit() -> void:
	Engine.max_fps = effective_fps_limit()

func _apply_vsync() -> void:
	# Android/Mali benefits from an explicit 60 fps cap instead of forcing vsync.
	# Low quality keeps vsync off so the 30 fps cap is not fighting an extra sync.
	var vsync_on := bool(settings.get("vsync", false)) and quality_level() >= 1
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED)

func _apply_quality() -> void:
	# Quality drives real runtime switches: particles/glow/parallax/ambient and
	# antialias are gated by quality_level() in fx_* helpers; MSAA/screen-space AA
	# stay disabled on GLES3. Low also caps FPS at 30 and turns vsync off.
	var vp := get_viewport()
	if vp != null:
		vp.msaa_2d = Viewport.MSAA_DISABLED
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_apply_fps_limit()
	_apply_vsync()

func quality_level() -> int:
	return clampi(int(settings.get("quality", 1)), 0, 2)

func fx_ambient_enabled() -> bool:
	# Low quality freezes ambient pulses/animations (still reacts to state changes).
	return quality_level() >= 1

func fx_particles_enabled() -> bool:
	return quality_level() >= 1 and bool(settings.get("particles", true))

func fx_glow_enabled() -> bool:
	return quality_level() >= 1 and bool(settings.get("glow", true))

func fx_parallax_enabled() -> bool:
	return quality_level() >= 2

func fx_antialias_enabled() -> bool:
	# Large procedural shapes only; mass line/polyline AA is always disabled.
	return quality_level() >= 2

func fx_extra_enabled() -> bool:
	# Extra ambient/visual layers (menu clouds/birds/motes, backdrop stars/beam)
	# are High-quality only; Medium keeps gameplay effects, Low keeps static art.
	return quality_level() >= 2

func should_redraw_fx(node: CanvasItem, delta: float, interval := 0.1) -> bool:
	# Throttle ambient canvas animations to ~10 Hz instead of redrawing every frame.
	if node == null or not is_instance_valid(node) or not fx_ambient_enabled():
		return false
	var acc := float(node.get_meta("fx_redraw_acc", 0.0)) + delta
	if acc >= interval:
		node.set_meta("fx_redraw_acc", fposmod(acc, interval))
		return true
	node.set_meta("fx_redraw_acc", acc)
	return false

func get_level(id) -> Dictionary:
	if typeof(id) == TYPE_INT:
		var w := int((int(id) - 1) / 30.0) + 1
		var path := "res://levels/world_%02d.json" % w
		if not _level_cache.has(path):
			_level_cache[path] = load_json(path)
		for lvl in _level_cache[path].get("levels", []):
			if int(lvl.get("id", -1)) == int(id):
				return lvl
		return {}
	var sid := str(id)
	if sid.begins_with("secret_"):
		if not _level_cache.has("secrets"):
			_level_cache["secrets"] = load_json("res://levels/secrets.json")
		for lvl in _level_cache["secrets"].get("secrets", []):
			if str(lvl.get("id", "")) == sid:
				return lvl
	elif sid.begins_with("trial_"):
		if not _level_cache.has("trials"):
			_level_cache["trials"] = load_json("res://levels/trials.json")
		for lvl in _level_cache["trials"].get("trials", []):
			if str(lvl.get("id", "")) == sid:
				return lvl
	return {}

func world_for_level(id) -> int:
	if typeof(id) == TYPE_INT:
		return (int((int(id) - 1) / 30.0) % 5) + 1
	var sid := str(id)
	var tail := sid.substr(maxi(0, sid.length() - 2), 2)
	var w := int(tail) if tail.is_valid_int() else 1
	return ((w - 1) % 5) + 1

func _save_payload() -> Dictionary:
	return {"version": SAVE_VERSION, "settings": settings, "progress": progress}

func _checksum(data_json: String) -> String:
	return data_json.sha256_text()

func save_game() -> void:
	if progress.is_empty():
		return
	var data := _save_payload()
	var data_json := JSON.stringify(data)
	var wrapper := {"version": SAVE_VERSION, "checksum": _checksum(data_json), "payload": data_json}
	var text := JSON.stringify(wrapper, "\t")
	# backup previous valid file
	if FileAccess.file_exists(SAVE_PATH):
		var old := FileAccess.get_file_as_string(SAVE_PATH)
		if old.length() > 2:
			var bf := FileAccess.open(BAK_PATH, FileAccess.WRITE)
			if bf != null:
				bf.store_string(old)
				bf.close()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Cannot write save file")
		return
	f.store_string(text)
	f.close()

func load_game() -> void:
	var loaded := _try_load(SAVE_PATH)
	if loaded.is_empty():
		loaded = _try_load(BAK_PATH)
	if loaded.is_empty():
		return
	var st = loaded.get("settings", {})
	if st is Dictionary:
		for k in DEFAULT_SETTINGS.keys():
			if st.has(k):
				settings[k] = st[k]
	settings["quality"] = clampi(int(settings.get("quality", 1)), 0, 2)
	if typeof(settings.get("fps_limit")) != TYPE_INT and typeof(settings.get("fps_limit")) != TYPE_FLOAT:
		settings["fps_limit"] = 60
	var pr = loaded.get("progress", {})
	if pr is Dictionary:
		var base := _default_progress()
		for k in base.keys():
			if pr.has(k):
				base[k] = pr[k]
		progress = base
		_sanitize_progress()
	_apply_quality()

func _try_load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	var wrapper: Dictionary = parsed
	if int(wrapper.get("version", 0)) != SAVE_VERSION:
		return {}
	var payload := str(wrapper.get("payload", ""))
	if payload == "":
		return {}
	var expected := str(wrapper.get("checksum", ""))
	if expected == "" or _checksum(payload) != expected:
		push_warning("Save checksum mismatch: " + path)
		return {}
	var parsed_data = JSON.parse_string(payload)
	if not (parsed_data is Dictionary):
		return {}
	return parsed_data

func _sanitize_progress() -> void:
	if typeof(progress.get("completed")) != TYPE_DICTIONARY:
		progress["completed"] = {}
	if typeof(progress.get("collectibles")) != TYPE_DICTIONARY:
		progress["collectibles"] = {}
	for key in ["records_found", "records_viewed", "secrets_completed", "secrets_unlocked", "trials_completed", "trials_unlocked", "bosses_defeated"]:
		if typeof(progress.get(key)) != TYPE_ARRAY:
			progress[key] = []
	progress["unlocked_main"] = clampi(int(progress.get("unlocked_main", 1)), 1, 150)
	progress["current_level"] = clampi(int(progress.get("current_level", 1)), 1, 150)

func continue_level() -> int:
	return clampi(int(progress.get("current_level", 1)), 1, 150)

func mark_level_started(id: int) -> void:
	var cur := int(progress.get("current_level", 1))
	if cur != id and id >= 1 and id <= 150:
		progress["current_level"] = id
		save_game()

func vibrate(ms := 25) -> void:
	if bool(settings.get("vibration", true)) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
