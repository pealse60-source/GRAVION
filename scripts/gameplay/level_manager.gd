class_name LevelManager
extends Node2D
## Orchestrates a puzzle room: gravity, robot, objects, boss, HUD, story, results.

const ROOM_OFFSET := Vector2(64, 36)
const ROOM_SIZE := Vector2(32 * 36, 18 * 36)

var main: Node = null
var level_id = 1
var level: Dictionary = {}
var palette: Dictionary = {}
var gravity_ctrl: GravityController
var room: Room
var robot: Robot
var camera: Camera2D
var boss = null
var hud: HUD
var hud_layer: CanvasLayer
var state := "loading"
var elapsed := 0.0
var swipes := 0
var deaths := 0
var touch_axis := 0.0
var collected_this_level: Array = []
var trial_limit_swipes := -1
var trial_limit_time := -1.0
var trial_time_left := -1.0
var _overlay: CanvasLayer = null
var _bg_layer: CanvasLayer
var _paused_overlay_open := false
var _shake_time := 0.0
var _shake_strength := 0.0
var _shake_dir := Vector2.ZERO

func setup(p_level_id, p_main: Node) -> void:
	level_id = p_level_id
	main = p_main

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_scene()

func _build_scene() -> void:
	get_tree().paused = false
	level = GameState.get_level(level_id)
	if level.is_empty():
		push_warning("Level not found: " + str(level_id))
		if main != null:
			main.show_menu()
		return
	if typeof(level_id) == TYPE_INT:
		GameState.mark_level_started(int(level_id))
	var world_idx := GameState.world_for_level(level_id)
	var wd: Array = GameState.world_data
	if world_idx >= 1 and world_idx <= wd.size():
		palette = wd[world_idx - 1].get("palette", UITheme.WORLD_DEFAULT)
	else:
		palette = UITheme.WORLD_DEFAULT
	# backdrop
	_bg_layer = CanvasLayer.new()
	_bg_layer.layer = -10
	add_child(_bg_layer)
	var bg := ColorRect.new()
	bg.color = UITheme.col(palette, "bg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_layer.add_child(bg)
	# gravity controller
	gravity_ctrl = GravityController.new()
	gravity_ctrl.name = "GravityController"
	gravity_ctrl.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(gravity_ctrl)
	# room
	room = Room.new()
	room.name = "Room"
	room.position = ROOM_OFFSET
	# LevelManager itself runs ALWAYS to handle overlays/Escape while paused,
	# so world subtrees opt back into pausable mode explicitly.
	room.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(room)
	room.build(level, gravity_ctrl)
	# robot
	robot = Robot.new()
	robot.name = "Robot"
	robot.setup(gravity_ctrl, palette)
	robot.position = room.player_start_local()
	room.add_child(robot)
	room.set_robot(robot)
	robot.hp_changed.connect(_on_robot_hp)
	robot.died.connect(_on_robot_died)
	# gameplay camera: zoomed-in, follows robot, clamped to room bounds
	_setup_camera()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()
	# room signals
	room.exit_reached.connect(_on_exit_reached)
	room.story_found.connect(_on_story_found)
	room.collectible_taken.connect(_on_collectible_taken)
	# boss
	if level.has("boss"):
		boss = Boss.new()
		boss.name = "Boss"
		boss.setup(level, room, robot, gravity_ctrl, palette)
		room.add_child(boss)
		boss.defeated.connect(_on_boss_defeated)
		boss.core_destroyed.connect(_on_boss_core)
		boss.phase_changed.connect(_on_boss_phase)
		room.lock_exit()
	# HUD
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = HUD.new()
	hud_layer.add_child(hud)
	hud.setup(level, palette, gravity_ctrl, robot)
	hud.move_changed.connect(_on_move)
	hud.swipe_gravity.connect(_on_swipe)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.hint_pressed.connect(_on_hint_pressed)
	hud.settings_pressed.connect(_on_settings_pressed)
	if boss != null:
		hud.setup_boss(boss.data, boss.cores_total, boss.phase, boss.max_phases)
	hud.collectibles_found = collected_this_level.size()
	hud.collectibles_total = level.get("collectibles", []).size()
	if not gravity_ctrl.direction_changed.is_connected(_on_gravity_direction_changed):
		gravity_ctrl.direction_changed.connect(_on_gravity_direction_changed)
	# trial restrictions
	var trial = level.get("trial", null)
	if trial is Dictionary:
		if str(trial.get("kind", "")) == "swipe_limit":
			trial_limit_swipes = int(trial.get("value", 10))
		elif str(trial.get("kind", "")) == "time_limit":
			trial_limit_time = float(trial.get("value", 60))
			trial_time_left = trial_limit_time
		_update_trial_hud()
	# music
	_apply_base_music()
	if boss != null:
		_update_boss_hud()
		_show_boss_intro()
	else:
		state = "playing"
		robot.input_enabled = true
		hud.enabled = true
		if str(level.get("type", "")) == "normal" and world_idx == 5:
			Audio.set_music("final")
		if typeof(level_id) == TYPE_INT and int(level.get("index", 0)) == 1:
			var intro_id := "world_%d_intro" % world_idx
			var intro_rec := GameState.get_record(intro_id)
			if not intro_rec.is_empty() and not GameState.has_record(intro_id):
				GameState.add_record(intro_id)
				_show_story(intro_rec, intro_id, false)

func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.name = "GameCamera"
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	add_child(camera)
	if robot != null and is_instance_valid(robot):
		camera.position = robot.global_position
	camera.limit_left = int(ROOM_OFFSET.x)
	camera.limit_top = int(ROOM_OFFSET.y)
	camera.limit_right = int(ROOM_OFFSET.x + ROOM_SIZE.x)
	camera.limit_bottom = int(ROOM_OFFSET.y + ROOM_SIZE.y)
	camera.make_current()
	camera.reset_smoothing()

func _on_viewport_resized() -> void:
	if room != null and is_instance_valid(room):
		room.position = ROOM_OFFSET
	if camera == null or not is_instance_valid(camera):
		return
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var tile := Room.TILE
	# Closer gameplay framing: target ~6.6 tiles vertically (≈11.7 tiles across
	# at 1280x720), strictly bounded to 10–14 tiles horizontally on any aspect.
	# Camera position stays smoothed and clamped to the 32x18 room bounds.
	var want_zoom_h := vp.y / (6.6 * tile)
	var zoom_for_min_width := vp.x / (14.0 * tile)  # widest view: 14 tiles
	var zoom_for_max_width := vp.x / (10.0 * tile)  # tightest view: 10 tiles
	var z := want_zoom_h
	if zoom_for_min_width < zoom_for_max_width:
		z = clampf(z, zoom_for_min_width, zoom_for_max_width)
	else:
		z = zoom_for_max_width
	z = clampf(z, 1.6, 4.2)
	camera.zoom = Vector2(z, z)
	camera.limit_left = int(ROOM_OFFSET.x)
	camera.limit_top = int(ROOM_OFFSET.y)
	camera.limit_right = int(ROOM_OFFSET.x + ROOM_SIZE.x)
	camera.limit_bottom = int(ROOM_OFFSET.y + ROOM_SIZE.y)
	camera.force_update_scroll()

func _update_camera() -> void:
	if camera == null or not is_instance_valid(camera):
		return
	if robot == null or not is_instance_valid(robot):
		return
	var target := robot.global_position
	if state == "playing":
		var look := robot.velocity * 0.07
		if look.length() > 26.0:
			look = look.normalized() * 26.0
		target += look + Vector2(0, -5.0)
	camera.position = target
	var shake := Vector2.ZERO
	if _shake_time > 0.0:
		var k := _shake_time / 0.08
		var now := Time.get_ticks_msec() * 0.001
		shake = Vector2(sin(now * 97.0), cos(now * 83.0)) * _shake_strength * k
		shake += _shake_dir * sin(now * 68.0) * _shake_strength * 0.55 * k
	camera.offset = shake

func _apply_base_music() -> void:
	if boss != null:
		Audio.set_music("boss")
		return
	var t := str(level.get("type", ""))
	if t == "secret":
		Audio.set_music("secret")
	elif int(level.get("index", 1)) <= 3 and int(level.get("world", 1)) == 1 and t == "normal":
		Audio.set_music("explore")
	else:
		Audio.set_music("puzzle")

func _show_boss_intro() -> void:
	state = "intro"
	robot.input_enabled = false
	hud.enabled = false
	if hud != null:
		hud.release_input()
	get_tree().paused = true
	_overlay = Overlays.boss_intro(self, level, _on_boss_intro_done)

func _on_boss_intro_done() -> void:
	_overlay = null
	get_tree().paused = false
	state = "playing"
	robot.input_enabled = true
	hud.enabled = true
	if boss != null:
		boss.activate()
	Audio.set_music("boss")

func _process(delta: float) -> void:
	if state == "playing":
		elapsed += delta
		if trial_limit_time > 0.0:
			trial_time_left -= delta
			_update_trial_hud()
			if trial_time_left <= 0.0:
				_fail(GameState.txt("Время испытания истекло.", "Trial time expired."))
		# desktop keyboard movement fallback
		if robot != null and is_instance_valid(robot):
			var kb := Input.get_axis("ui_left", "ui_right")
			var axis := touch_axis if absf(touch_axis) > 0.01 else kb
			robot.set_move_axis(axis)
		if boss != null and hud != null and boss.has_method("status_text"):
			hud.set_trial_text(str(boss.status_text()))
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
	_update_camera()
	if hud != null:
		hud.elapsed = elapsed

func _on_gravity_direction_changed(dir: Vector2) -> void:
	# Very light micro-kick only: <= 1.5 px for 0.08 s, never a screen shake.
	_shake_time = 0.08
	_shake_strength = 1.5
	_shake_dir = dir
	if hud != null and is_instance_valid(hud):
		hud.notify_gravity_shift(dir)

func _update_trial_hud() -> void:
	if hud == null:
		return
	if trial_limit_swipes >= 0:
		hud.set_trial_text(GameState.txt("Свайпов осталось: %d" % maxi(0, trial_limit_swipes - swipes), "Swipes left: %d" % maxi(0, trial_limit_swipes - swipes)))
	elif trial_limit_time > 0.0:
		var t := maxf(0.0, trial_time_left)
		hud.set_trial_text(GameState.txt("Время: %02d:%02d" % [int(t / 60.0), int(t) % 60], "Time: %02d:%02d" % [int(t / 60.0), int(t) % 60]))

func _update_boss_hud() -> void:
	if boss == null or hud == null:
		return
	var left := 0
	for c in boss.cores:
		if c.get("alive", false):
			left += 1
	if boss.has_method("status_text"):
		hud.set_trial_text(str(boss.status_text()))
	else:
		hud.set_trial_text("")
	hud.update_boss(left, boss.phase)

func _on_move(axis: float) -> void:
	touch_axis = axis
	if state == "playing" and robot != null:
		robot.set_move_axis(axis)

func _on_swipe(dir: int) -> void:
	if state != "playing" or gravity_ctrl == null:
		return
	if not gravity_ctrl.can_switch(dir):
		return
	if gravity_ctrl.set_direction(dir):
		swipes += 1
		if trial_limit_swipes >= 0:
			_update_trial_hud()
			if swipes > trial_limit_swipes:
				_fail(GameState.txt("Превышен лимит смен гравитации.", "Gravity swipe limit exceeded."))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE or key == KEY_P:
			if state == "playing":
				_on_pause_pressed()
			elif state == "paused":
				_resume()
		elif key == KEY_R and state == "playing":
			_restart()
		elif key == KEY_H and state == "playing":
			_on_hint_pressed()
		elif state == "playing":
			if key == KEY_1:
				_on_swipe(GravityController.Dir.DOWN)
			elif key == KEY_2:
				_on_swipe(GravityController.Dir.UP)
			elif key == KEY_3:
				_on_swipe(GravityController.Dir.LEFT)
			elif key == KEY_4:
				_on_swipe(GravityController.Dir.RIGHT)

func _on_robot_hp(hp: int, _max_hp: int) -> void:
	if state != "playing" or boss != null:
		return
	if hp <= 1:
		Audio.set_music("danger")
	elif hp > 1:
		_apply_base_music()

func _on_robot_died() -> void:
	_fail(GameState.txt("Робот потерял все сердца. Протокол комнаты будет перезапущен.", "The robot lost all hearts. The room protocol will restart."))

func _on_pause_pressed() -> void:
	if state != "playing":
		return
	state = "paused"
	_paused_overlay_open = true
	robot.input_enabled = false
	hud.enabled = false
	hud.release_input()
	get_tree().paused = true
	_overlay = Overlays.pause_menu(self, _resume, _restart, _to_menu)

func _resume() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	_paused_overlay_open = false
	if state != "paused":
		return
	get_tree().paused = false
	state = "playing"
	touch_axis = 0.0
	robot.set_move_axis(0.0)
	robot.input_enabled = true
	hud.enabled = true

func _on_hint_pressed() -> void:
	if state != "playing":
		return
	hud.show_hint()
	Audio.play_sfx("sfx_robot", 1.12)

func _on_settings_pressed() -> void:
	if state != "playing":
		return
	state = "paused"
	_paused_overlay_open = true
	robot.input_enabled = false
	hud.enabled = false
	hud.release_input()
	get_tree().paused = true
	_overlay = Overlays.hud_settings(self, palette, _resume)

func _restart() -> void:
	get_tree().paused = false
	if main != null:
		main.show_gameplay(level_id)

func _to_menu() -> void:
	get_tree().paused = false
	Audio.set_music("menu")
	if main != null:
		main.show_menu()

func _fail(reason: String) -> void:
	if state != "playing":
		return
	state = "failed"
	deaths += 1
	robot.input_enabled = false
	hud.enabled = false
	hud.release_input()
	get_tree().paused = true
	_overlay = Overlays.failure(self, reason, _restart, _to_menu)

func _on_collectible_taken(uid: String, def_id: String) -> void:
	if uid == "" or uid in collected_this_level:
		return
	collected_this_level.append(uid)
	GameState.collect_item(uid, def_id)
	if hud != null:
		hud.collectibles_found = collected_this_level.size()
	var item := GameState.get_item(def_id)
	if hud != null and not item.is_empty():
		hud.show_toast(GameState.txt("Находка: ", "Found: ") + GameState.item_name(item), 2.4, "collectible")
	elif hud != null:
		hud.show_toast(GameState.txt("Находка найдена", "Collectible found"), 2.2, "collectible")
	if robot != null:
		room.spawn_burst(robot.position, Color("#7b5cff"), 8)

func _on_story_found(record_id: String) -> void:
	if state != "playing" or record_id == "":
		return
	var rec := GameState.get_record(record_id)
	if rec.is_empty():
		return
	var already := GameState.has_record(record_id)
	GameState.add_record(record_id)
	_show_story(rec, record_id, already)

func _show_story(rec: Dictionary, record_id: String, already: bool) -> void:
	if state == "paused" or state == "failed" or state == "complete":
		return
	state = "story"
	robot.input_enabled = false
	if hud != null:
		hud.enabled = false
		hud.release_input()
	get_tree().paused = true
	_overlay = Overlays.story_popup(self, rec, func() -> void: _close_story(record_id), already)

func _close_story(record_id: String) -> void:
	_overlay = null
	GameState.mark_record_viewed(record_id)
	get_tree().paused = false
	if state == "story":
		state = "playing"
		robot.input_enabled = true
		if hud != null:
			hud.enabled = true
			var rec := GameState.get_record(record_id)
			if not rec.is_empty():
				var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
				var title := str(rec.get("title_ru" if is_ru else "title_en", ""))
				if record_id.begins_with("secret_"):
					hud.show_toast(GameState.txt("Секрет: ", "Secret: ") + title, 2.8, "secret")
				else:
					hud.show_toast(GameState.txt("Запись: ", "Log: ") + title, 2.4, "info")

func _on_boss_core(left: int) -> void:
	if boss != null and hud != null:
		_update_boss_hud()
		if left <= 0 and str(boss.data.get("key", "")) != "station_ai":
			hud.show_toast(GameState.txt("Босс повержен!", "Boss defeated!"), 2.8, "boss")

func _on_boss_phase(phase: int) -> void:
	if boss != null and hud != null:
		_update_boss_hud()
	if hud != null:
		var pname := ""
		if boss != null and boss.has_method("phase_name"):
			pname = str(boss.phase_name())
		var label := GameState.txt("Фаза босса: %d" % phase, "Boss phase: %d" % phase)
		if pname != "":
			label += " · " + pname
		hud.show_toast(label, 2.4, "boss")

func _on_boss_defeated(_key: String) -> void:
	if state != "playing":
		return
	var rec_id := "boss_%d" % int(level.get("id", 0))
	var rec := GameState.get_record(rec_id)
	if not rec.is_empty() and not GameState.has_record(rec_id):
		GameState.add_record(rec_id)
		_show_story(rec, rec_id, false)

func _on_exit_reached() -> void:
	if state != "playing":
		return
	if boss != null and is_instance_valid(boss) and not boss.is_defeated:
		return
	_complete_level()

func _complete_level() -> void:
	state = "complete"
	robot.input_enabled = false
	if hud != null:
		hud.enabled = false
		hud.release_input()
	robot.win()
	var secret_unlock := str(level.get("secret_unlock", ""))
	var stats := {
		"time": elapsed,
		"collectibles": collected_this_level.duplicate(),
		"deaths": deaths,
		"swipes": swipes,
	}
	var lvl_id_copy = level_id
	GameState.complete_level(lvl_id_copy, stats)
	if typeof(lvl_id_copy) == TYPE_INT and int(lvl_id_copy) == 150:
		Audio.set_music("final")
		GameState.add_record("final")
		await get_tree().create_timer(0.6).timeout
		if not is_inside_tree():
			return
		get_tree().paused = true
		_overlay = Overlays.final_choice(self, _on_final_choice)
		return
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	Audio.set_music("puzzle")
	get_tree().paused = true
	var has_next := false
	if typeof(lvl_id_copy) == TYPE_INT:
		var next_id := int(lvl_id_copy) + 1
		has_next = next_id <= 150 and GameState.is_level_unlocked(next_id)
	var cols_total: int = level.get("collectibles", []).size()
	stats["collectibles_found"] = collected_this_level.size()
	stats["collectibles_total"] = cols_total
	stats["secret_unlocked"] = secret_unlock != ""
	stats["has_next"] = has_next
	var on_next := func() -> void:
		if main == null:
			return
		if typeof(lvl_id_copy) == TYPE_INT:
			main.show_gameplay(int(lvl_id_copy) + 1)
		else:
			main.show_menu()
	var on_replay := func() -> void:
		if main != null:
			main.show_gameplay(lvl_id_copy)
	_overlay = Overlays.results(self, level, stats, on_next, on_replay, _to_menu)

func _on_final_choice(choice: String) -> void:
	GameState.progress["final_choice"] = choice
	GameState.save_game()
	Audio.play_sfx("sfx_button", 0.85)
	_overlay = Overlays.ending(self, _to_menu)
