class_name HUD
extends Control
## Touch HUD: modern sci-fi glass panels, segmented integrity cells, gravity compass
## with charge/cooldown ring, collapsible room mini-map, boss core bar and toasts.
## Swipe recognition is a strict state machine: one new touch = at most one gravity
## change, blocked while gravity is transitioning or cooling down.

signal move_changed(axis: float)
signal swipe_gravity(direction: int)
signal pause_pressed
signal hint_pressed
signal settings_pressed

var level_data: Dictionary = {}
var palette: Dictionary = {}
var gravity_ctrl: GravityController
var robot: Robot
var elapsed := 0.0
var collectibles_found := 0
var collectibles_total := 0
var toast_text := ""
var toast_time := 0.0
var hint_visible := false
var trial_text := ""
var enabled := true

var _pause_btn: Button
var _hint_btn: Button
var _settings_btn: Button
var _left_rect := Rect2()
var _right_rect := Rect2()
var _map_rect := Rect2()
var _map_toggle_rect := Rect2()
var _left_active := false
var _right_active := false
var _left_touch := -99
var _right_touch := -99
var _swipe_id := -99
var _swipe_start := Vector2.ZERO
var _swipe_current := Vector2.ZERO
var _swipe_active := false
var _swipe_flash := 0.0
var _gravity_pulse := 0.0
var _gravity_pulse_dir := Vector2(0, 1)
var _t := 0.0
var _hint_panel_time := 0.0
## Unified pointer table: pointer id -> "left" | "right" | "swipe" | "swipe_done" | "blocked" ...
## Touch fingers use indices >= 0, mouse uses -1. This allows multi-touch move + swipe
## without touch/emulated-mouse double handling.
var _pointers: Dictionary = {}
var _pointer_start: Dictionary = {}
var _mouse_down := false
var _mouse_press_ms := -100000
var _last_touch_ms := -100000
var _last_hp := 3
var _last_max_hp := 3
var _hp_flash := 0.0
var _hp_shake := 0.0
var _minimap_open := true
var _toast_queue: Array = []
var _toast_kind := "info"
var _toast_total := 2.2
var _boss_visible := false
var _boss_name_ru := ""
var _boss_name_en := ""
var _boss_total := 0
var _boss_left := 0
var _boss_phase := 1
var _boss_max_phases := 3
var _boss_flash := 0.0
var _boss_phase_flash := 0.0
var _boss_defeated := false
var _ui_timer: Timer = null
var _last_sig := ""

func setup(p_level: Dictionary, p_palette: Dictionary, p_gravity: GravityController, p_robot: Robot) -> void:
	level_data = p_level
	palette = p_palette
	gravity_ctrl = p_gravity
	robot = p_robot
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pal_c := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	var p_accent := UITheme.col(pal_c, "accent")
	var p_accent2 := UITheme.col(pal_c, "accent2")
	_pause_btn = _make_hud_button("II", 20, p_accent, p_accent2)
	(_pause_btn as NeonButton).pressed.connect(func() -> void: pause_pressed.emit())
	_hint_btn = _make_hud_button("?", 22, p_accent, p_accent2)
	(_hint_btn as NeonButton).pressed.connect(func() -> void: hint_pressed.emit())
	_settings_btn = _make_hud_button("≡", 24, p_accent, p_accent2)
	(_settings_btn as NeonButton).pressed.connect(func() -> void: settings_pressed.emit())
	collectibles_total = level_data.get("collectibles", []).size()
	if robot != null:
		_last_hp = robot.hp
		_last_max_hp = robot.max_hp
		if not robot.hp_changed.is_connected(_on_robot_hp_changed):
			robot.hp_changed.connect(_on_robot_hp_changed)
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	_layout()
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	# HUD state is polled at most 10 times per second and redrawn only when a
	# displayed value changes or a short-lived feedback animation is active.
	_ui_timer = Timer.new()
	_ui_timer.one_shot = false
	_ui_timer.wait_time = 0.1
	_ui_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_timer.timeout.connect(_on_ui_tick)
	add_child(_ui_timer)
	_ui_timer.start()

func _make_hud_button(label: String, fs: int, accent: Color, accent2: Color) -> NeonButton:
	var btn := NeonButton.new()
	btn.label_text = label
	btn.variant = "glass"
	btn.accent = accent
	btn.accent2 = accent2
	btn.font_size = fs
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.focus_mode = Control.FOCUS_NONE
	btn.show_chevron = false
	add_child(btn)
	return btn

func _on_settings_changed() -> void:
	_layout()

func _on_robot_hp_changed(hp: int, max_hp: int) -> void:
	if hp < _last_hp or max_hp < _last_max_hp:
		_hp_flash = 0.42
		_hp_shake = 0.42
	_last_hp = hp
	_last_max_hp = max_hp
	queue_redraw()

func _hud_scale() -> float:
	return clampf(float(GameState.settings.get("hud_scale", 1.05)), 0.75, 1.5)

func _draw_scale() -> float:
	# Enlarged HUD (POLISH_TASK_8): ~1.25-1.4x over the old compact layout while
	# still honouring the user HUD scale setting.
	return clampf(_hud_scale() * 1.28, 0.95, 1.90)

func _layout_scale() -> float:
	return clampf(_hud_scale() * 1.18, 0.90, 1.80)

func _layout() -> void:
	if _pause_btn == null:
		return
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var s := _layout_scale()
	var bsz_px := clampf(64.0 * s, 52.0, minf(96.0, vp.y * 0.16))
	var bsz := Vector2(bsz_px, bsz_px)
	var gap := 10.0 * s
	var margin := 16.0 * s
	var top := 14.0 * s
	_pause_btn.size = bsz
	_pause_btn.position = Vector2(vp.x - bsz.x - margin, top)
	_pause_btn.add_theme_font_size_override("font_size", int(clampf(21.0 * s, 15.0, 32.0)))
	if _pause_btn is NeonButton:
		(_pause_btn as NeonButton).font_size = int(clampf(21.0 * s, 15.0, 32.0))
	_hint_btn.size = bsz
	_hint_btn.position = Vector2(_pause_btn.position.x - bsz.x - gap, top)
	_hint_btn.add_theme_font_size_override("font_size", int(clampf(23.0 * s, 16.0, 34.0)))
	if _hint_btn is NeonButton:
		(_hint_btn as NeonButton).font_size = int(clampf(23.0 * s, 16.0, 34.0))
	_settings_btn.size = bsz
	_settings_btn.position = Vector2(_hint_btn.position.x - bsz.x - gap, top)
	_settings_btn.add_theme_font_size_override("font_size", int(clampf(25.0 * s, 17.0, 36.0)))
	if _settings_btn is NeonButton:
		(_settings_btn as NeonButton).font_size = int(clampf(25.0 * s, 17.0, 36.0))
	# Keep all three buttons on-screen on narrow aspect ratios.
	if _settings_btn.position.x < 8.0:
		var shift := 8.0 - _settings_btn.position.x
		_settings_btn.position.x += shift
		_hint_btn.position.x += shift
		_pause_btn.position.x += shift
	_hint_btn.visible = not bool(GameState.settings.get("hide_optional", false))
	# Pack settings next to pause when the optional hint button is hidden.
	var anchor_btn: Button = _hint_btn if _hint_btn.visible else _pause_btn
	_settings_btn.position.x = anchor_btn.position.x - bsz.x - gap
	if _settings_btn.position.x < 8.0:
		_settings_btn.position.x = 8.0
	var btn_alpha := clampf(float(GameState.settings.get("button_opacity", 0.85)), 0.35, 1.0)
	for btn in [_pause_btn, _hint_btn, _settings_btn]:
		if btn is CanvasItem:
			(btn as CanvasItem).modulate = Color(1.0, 1.0, 1.0, btn_alpha)
	_update_arrow_rects()
	queue_redraw()

func _update_arrow_rects() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var s := _layout_scale()
	# Default: large thumb-friendly pads (~150-170 px on a 720p landscape screen).
	var a := clampf(96.0 * float(GameState.settings.get("arrows_size", 1.2)) * float(GameState.settings.get("button_size", 1.15)) * _hud_scale() * 1.16, 64.0, 182.0)
	a = minf(a, minf(vp.x * 0.30, vp.y * 0.34))
	var gap := 16.0 * s
	var ox := float(GameState.settings.get("button_offset_x", 0.0))
	var oy := float(GameState.settings.get("button_offset_y", 0.0))
	var mode := int(GameState.settings.get("arrows_position", 2))
	var margin := 22.0 * s
	var y := clampf(vp.y - a - margin + oy, 8.0, maxf(8.0, vp.y - a - 6.0))
	var left_x := margin + ox
	var right_x := margin + ox + a + gap
	if mode == 1:
		right_x = vp.x - margin - a + ox
		left_x = right_x - a - gap
	elif mode == 2:
		left_x = margin + ox
		right_x = vp.x - margin - a + ox
	left_x = clampf(left_x, 6.0, maxf(6.0, vp.x - a - 6.0))
	right_x = clampf(right_x, 6.0, maxf(6.0, vp.x - a - 6.0))
	_left_rect = Rect2(left_x, y, a, a)
	_right_rect = Rect2(right_x, y, a, a)

func _process(delta: float) -> void:
	_t += delta
	if not enabled:
		release_input()
	if toast_time > 0.0:
		toast_time = maxf(0.0, toast_time - delta)
		if toast_time <= 0.0:
			toast_text = ""
			_next_toast()
	if _swipe_flash > 0.0:
		_swipe_flash = maxf(0.0, _swipe_flash - delta)
	if _gravity_pulse > 0.0:
		_gravity_pulse = maxf(0.0, _gravity_pulse - delta)
	if _hint_panel_time > 0.0:
		_hint_panel_time -= delta
		if _hint_panel_time <= 0.0:
			hint_visible = false
	if _hp_flash > 0.0:
		_hp_flash = maxf(0.0, _hp_flash - delta)
	if _hp_shake > 0.0:
		_hp_shake = maxf(0.0, _hp_shake - delta)
	if _boss_flash > 0.0:
		_boss_flash = maxf(0.0, _boss_flash - delta)
	if _boss_phase_flash > 0.0:
		_boss_phase_flash = maxf(0.0, _boss_phase_flash - delta)
	# A gravity shift (even one initiated by a boss) locks horizontal input for its transition.
	if enabled and gravity_ctrl != null and gravity_ctrl.transitioning and (_left_active or _right_active):
		_cancel_move_inputs()

func _hud_signature() -> String:
	var hp := -1
	var mhp := -1
	if robot != null and is_instance_valid(robot):
		hp = robot.hp
		mhp = robot.max_hp
	var gdir := gravity_ctrl.direction if gravity_ctrl != null else 0
	var trans := gravity_ctrl.transitioning if gravity_ctrl != null else false
	var chg := 0
	if gravity_ctrl != null:
		chg = int(clampf(gravity_ctrl.charge_fraction(), 0.0, 1.0) * 20.0)
	return "%d|%d|%d|%s|%d|%s|%s|%d|%d|%s|%s|%s|%d|%d|%d|%d|%d|%s|%s|%d" % [
		hp, mhp, gdir, str(trans), chg, str(_minimap_open), toast_text,
		collectibles_found, collectibles_total, str(hint_visible), trial_text,
		str(_boss_visible), _boss_left, _boss_phase, _boss_total, _boss_max_phases,
		int(elapsed), str(_boss_defeated),
		str(GameState.settings.get("language", "ru")), int(GameState.settings.get("hud_scale", 1.05) * 100.0)]

func _hud_animating() -> bool:
	return _hp_flash > 0.0 or _hp_shake > 0.0 or _swipe_flash > 0.0 \
		or _gravity_pulse > 0.0 or _boss_flash > 0.0 or _boss_phase_flash > 0.0 \
		or toast_time > 0.0 or _hint_panel_time > 0.0 or _swipe_active \
		or _left_active or _right_active

func _on_ui_tick() -> void:
	if not is_visible_in_tree():
		return
	var sig := _hud_signature()
	if sig != _last_sig or _hud_animating():
		_last_sig = sig
		queue_redraw()

func show_toast(text: String, duration := 2.2, kind := "info") -> void:
	if text == "":
		return
	_toast_queue.append({"text": text, "duration": maxf(0.3, duration), "kind": kind})
	if toast_time <= 0.0 and toast_text == "":
		_next_toast()

func _next_toast() -> void:
	if _toast_queue.is_empty():
		toast_text = ""
		toast_time = 0.0
		return
	var item: Dictionary = _toast_queue.pop_front()
	toast_text = str(item.get("text", ""))
	toast_time = float(item.get("duration", 2.2))
	_toast_total = maxf(0.3, toast_time)
	_toast_kind = str(item.get("kind", "info"))

func show_hint() -> void:
	hint_visible = true
	_hint_panel_time = 5.5
	show_toast(GameState.txt("Подсказка открыта", "Hint shown"), 1.6, "info")

func set_trial_text(text: String) -> void:
	trial_text = text

func notify_gravity_shift(dir: Vector2) -> void:
	_gravity_pulse = 0.22
	_gravity_pulse_dir = dir
	_swipe_flash = 0.22

func setup_boss(data: Dictionary, cores_total: int, phase: int, max_phases: int) -> void:
	_boss_visible = true
	_boss_name_ru = str(data.get("name_ru", "Страж"))
	_boss_name_en = str(data.get("name_en", "Guardian"))
	_boss_total = maxi(1, cores_total)
	_boss_left = _boss_total
	_boss_phase = clampi(phase, 1, maxi(1, max_phases))
	_boss_max_phases = maxi(1, max_phases)
	_boss_defeated = false
	_boss_flash = 0.0
	_boss_phase_flash = 0.0
	queue_redraw()

func update_boss(left: int, phase: int) -> void:
	if not _boss_visible:
		return
	left = clampi(left, 0, _boss_total)
	if left < _boss_left:
		_boss_flash = 0.38
	if phase > _boss_phase:
		_boss_phase_flash = 0.55
		_boss_flash = maxf(_boss_flash, 0.42)
	_boss_left = left
	_boss_phase = clampi(phase, 1, _boss_max_phases)
	if left <= 0:
		_boss_defeated = true
	queue_redraw()

func _swipe_area_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var area := clampf(float(GameState.settings.get("swipe_area", 0.8)), 0.3, 1.0)
	return Rect2(0, 0, vp.x, vp.y * area)

func _in_swipe_zone(pos: Vector2) -> bool:
	if not _swipe_area_rect().has_point(pos):
		return false
	# The swipe zone never covers the movement pads or the top buttons.
	if _left_rect.has_point(pos) or _right_rect.has_point(pos):
		return false
	if _is_over_button(pos):
		return false
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_input()

func _is_over_button(pos: Vector2) -> bool:
	for b in [_pause_btn, _hint_btn, _settings_btn]:
		if b != null and is_instance_valid(b) and b.visible and b.get_global_rect().has_point(pos):
			return true
	return false

func _input_locked() -> bool:
	return gravity_ctrl != null and gravity_ctrl.transitioning

func _can_start_swipe() -> bool:
	if gravity_ctrl == null:
		return false
	return gravity_ctrl.can_switch()

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	var now := Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_last_touch_ms = now
		var handled := false
		if st.pressed:
			handled = _pointer_down(st.index, st.position, now)
		else:
			handled = _pointer_up(st.index)
		if handled:
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_last_touch_ms = now
		if _pointer_move(sd.index, sd.position):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_mouse_down = mb.pressed
		# Android/editor can emulate mouse from touch; ignore the duplicate stream briefly.
		if now - _last_touch_ms < 450:
			return
		var handled_mouse := false
		if mb.pressed:
			_mouse_press_ms = now
			handled_mouse = _pointer_down(-1, mb.position, now)
		else:
			handled_mouse = _pointer_up(-1)
		if handled_mouse:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if now - _last_touch_ms < 450:
			return
		if _mouse_down:
			if _pointer_move(-1, mm.position):
				get_viewport().set_input_as_handled()

func _pointer_down(index: int, pos: Vector2, now: int) -> bool:
	if _pointers.has(index):
		_pointer_up(index)
	_update_arrow_rects()
	# Buttons keep GUI priority: pass touches/mouse over pause/hint/settings through untouched.
	if _is_over_button(pos):
		return false
	# Collapsible mini-map toggle (top-left info panel) consumes the tap.
	if _map_toggle_rect.size.x > 1.0 and _map_toggle_rect.has_point(pos):
		_minimap_open = not _minimap_open
		Audio.play_sfx("sfx_button", 1.1)
		queue_redraw()
		return true
	# Some Android setups deliver a mouse press first and the ScreenTouch right after
	# for the same finger: migrate the active pointer instead of double-handling it.
	if index >= 0 and _pointers.has(-1) and now - _mouse_press_ms <= 450:
		var prev: String = str(_pointers[-1])
		var prev_pos: Vector2 = _pointer_start.get(-1, Vector2(-9999, -9999))
		if prev != "" and prev_pos.distance_to(pos) < 48.0:
			_pointers.erase(-1)
			_pointer_start.erase(-1)
			_pointers[index] = prev
			_pointer_start[index] = pos
			if prev == "left":
				_left_touch = index
			elif prev == "right":
				_right_touch = index
			elif prev == "swipe":
				_swipe_id = index
				_swipe_start = pos
				_swipe_current = pos
			_mouse_down = false
			return true
	if _left_rect.has_point(pos):
		if _input_locked():
			_pointers[index] = "blocked"
			_pointer_start[index] = pos
			return true
		if _left_active:
			_pointers[index] = "left_dup"
			_pointer_start[index] = pos
			return true
		_pointers[index] = "left"
		_pointer_start[index] = pos
		_left_touch = index
		_left_active = true
		_emit_move()
		return true
	if _right_rect.has_point(pos):
		if _input_locked():
			_pointers[index] = "blocked"
			_pointer_start[index] = pos
			return true
		if _right_active:
			_pointers[index] = "right_dup"
			_pointer_start[index] = pos
			return true
		_pointers[index] = "right"
		_pointer_start[index] = pos
		_right_touch = index
		_right_active = true
		_emit_move()
		return true
	if _in_swipe_zone(pos):
		_pointer_start[index] = pos
		if _swipe_active:
			_pointers[index] = "swipe_dup"
		elif not _can_start_swipe():
			# Touch began during transition/cooldown: ignore the whole gesture.
			_pointers[index] = "swipe_blocked"
		else:
			_pointers[index] = "swipe"
			_swipe_id = index
			_swipe_start = pos
			_swipe_current = pos
			_swipe_active = true
		return true
	return false

func _pointer_move(index: int, pos: Vector2) -> bool:
	if not _pointers.has(index):
		return false
	var action: String = str(_pointers[index])
	if action == "swipe":
		_swipe_current = pos
		var delta := _swipe_current - _swipe_start
		var min_len := clampf(float(GameState.settings.get("swipe_min_length", 42.0)), 20.0, 120.0)
		var sens := clampf(float(GameState.settings.get("swipe_sensitivity", 1.0)), 0.2, 3.0)
		var threshold := maxf(16.0, min_len / sens)
		if delta.length() >= threshold:
			# Consume this gesture regardless of outcome: one touch can never fire twice.
			_pointers[index] = "swipe_done"
			_swipe_active = false
			_swipe_id = -99
			_swipe_current = pos
			var dir := 0
			if absf(delta.x) >= absf(delta.y):
				dir = GravityController.Dir.RIGHT if delta.x > 0.0 else GravityController.Dir.LEFT
			else:
				dir = GravityController.Dir.DOWN if delta.y > 0.0 else GravityController.Dir.UP
			if gravity_ctrl != null:
				if gravity_ctrl.can_switch(dir) and not _input_locked():
					_swipe_flash = 0.22
					_cancel_move_inputs()
					swipe_gravity.emit(dir)
			else:
				_swipe_flash = 0.22
				swipe_gravity.emit(dir)
		return true
	if action == "swipe_blocked" or action == "swipe_dup" or action == "swipe_done":
		return true
	return action == "left" or action == "right" or action == "left_dup" or action == "right_dup" or action == "blocked"

func _promote_duplicate(action: String) -> bool:
	var dup_action := action + "_dup"
	for key in _pointers.keys():
		if str(_pointers[key]) == dup_action:
			var idx: int = int(key)
			_pointers[idx] = action
			if action == "left":
				_left_touch = idx
				_left_active = true
			else:
				_right_touch = idx
				_right_active = true
			return true
	return false

func _pointer_up(index: int) -> bool:
	if not _pointers.has(index):
		return false
	var action: String = str(_pointers[index])
	_pointers.erase(index)
	_pointer_start.erase(index)
	if action == "left":
		if _left_touch == index:
			_left_touch = -99
		if not _promote_duplicate("left"):
			_left_active = false
			_emit_move()
	elif action == "right":
		if _right_touch == index:
			_right_touch = -99
		if not _promote_duplicate("right"):
			_right_active = false
			_emit_move()
	elif action == "swipe":
		if _swipe_id == index:
			_swipe_id = -99
		_swipe_active = false
	return true

func _cancel_move_inputs() -> void:
	var changed := false
	for key in _pointers.keys():
		var a: String = str(_pointers[key])
		if a == "left" or a == "right" or a == "left_dup" or a == "right_dup":
			_pointers.erase(key)
			_pointer_start.erase(key)
			changed = true
	if changed or _left_active or _right_active:
		_left_active = false
		_right_active = false
		_left_touch = -99
		_right_touch = -99
		_emit_move()

func release_input() -> void:
	var was_active := not _pointers.is_empty() or _left_active or _right_active or _swipe_active
	_pointers.clear()
	_pointer_start.clear()
	_left_touch = -99
	_right_touch = -99
	_swipe_id = -99
	_left_active = false
	_right_active = false
	_swipe_active = false
	_mouse_down = false
	if was_active:
		_emit_move()

func _emit_move() -> void:
	var axis := (1.0 if _right_active else 0.0) - (1.0 if _left_active else 0.0)
	if gravity_ctrl != null and gravity_ctrl.transitioning:
		axis = 0.0
	move_changed.emit(axis)

# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------

func _clip_to_width(txt: String, width: float, fsize: float) -> String:
	if txt == "" or width <= 4.0:
		return ""
	var char_w := maxf(4.0, fsize * 0.56)
	var max_chars := maxi(1, int(width / char_w))
	if txt.length() <= max_chars:
		return txt
	if max_chars <= 1:
		return "…"
	return txt.substr(0, max_chars - 1) + "…"

func _draw_chamfer(rect: Rect2, cut: float, fill: Color, border: Color, bw := 1.4) -> void:
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.45)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var pts := PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1 - c, y0), Vector2(x1, y0 + c), Vector2(x1, y1 - c),
		Vector2(x1 - c, y1), Vector2(x0 + c, y1), Vector2(x0, y1 - c), Vector2(x0, y0 + c)
	])
	draw_colored_polygon(pts, fill)
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, false)

func _draw_core_icon(center: Vector2, r: float, accent: Color, accent2: Color, pulse: float, damaged: bool) -> void:
	# compact chassis/shield emblem with glowing core diamond and two eyes
	var body_col := Color(0.10, 0.13, 0.30, 0.96)
	var border := Color(accent2.r, accent2.g, accent2.b, 0.72)
	if damaged:
		body_col = Color(0.20, 0.08, 0.18, 0.96)
		border = Color(1.0, 0.38, 0.5, 0.86)
	_draw_chamfer(Rect2(center - Vector2(r, r * 0.84), Vector2(r * 2.0, r * 1.68)), r * 0.34, body_col, border, 1.5)
	draw_line(center + Vector2(-r * 0.58, r * 0.56), center + Vector2(r * 0.58, r * 0.56), Color(accent.r, accent.g, accent.b, 0.72), maxf(1.0, r * 0.10), false)
	# small ears
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		draw_circle(center + Vector2(sf * r * 1.03, -r * 0.08), r * 0.22, border)
		draw_circle(center + Vector2(sf * r * 1.03, -r * 0.08), r * 0.10, accent2)
	# visor band + eyes
	draw_rect(Rect2(center + Vector2(-r * 0.62, -r * 0.48), Vector2(r * 1.24, r * 0.52)), Color(0.03, 0.05, 0.14, 0.95), true)
	for side in [-1.0, 1.0]:
		var sf2: float = float(side)
		draw_rect(Rect2(center + Vector2(sf2 * r * 0.34 - r * 0.11, -r * 0.38), Vector2(r * 0.22, r * 0.32)), Color(accent2.r, accent2.g, accent2.b, 0.92), true)
	# chest core diamond
	var core_c := center + Vector2(0, r * 0.34)
	var glow_a := 0.20 + 0.16 * pulse
	draw_circle(core_c, r * 0.42, Color(accent2.r, accent2.g, accent2.b, glow_a))
	var core_col := accent2 if not damaged else Color("#ff6a8a")
	draw_colored_polygon(PackedVector2Array([
		core_c + Vector2(0, -r * 0.30), core_c + Vector2(r * 0.24, 0),
		core_c + Vector2(0, r * 0.30), core_c + Vector2(-r * 0.24, 0)
	]), Color(core_col.r, core_col.g, core_col.b, 0.72 + 0.25 * pulse))
	draw_circle(core_c, r * 0.10, Color(1, 1, 1, 0.78))

func _draw_minimap(map_rect: Rect2, accent: Color, accent2: Color, opacity: float) -> void:
	draw_rect(map_rect, Color(0.02, 0.03, 0.10, 0.84 * maxf(opacity, 0.7)), true)
	draw_rect(map_rect, Color(accent2.r, accent2.g, accent2.b, 0.46), false, 1.4, false)
	for i in range(1, 4):
		draw_line(Vector2(map_rect.position.x + map_rect.size.x * float(i) / 4.0, map_rect.position.y),
			Vector2(map_rect.position.x + map_rect.size.x * float(i) / 4.0, map_rect.end.y), Color(1, 1, 1, 0.055), 1.0, false)
	for i in range(1, 3):
		draw_line(Vector2(map_rect.position.x, map_rect.position.y + map_rect.size.y * float(i) / 3.0),
			Vector2(map_rect.end.x, map_rect.position.y + map_rect.size.y * float(i) / 3.0), Color(1, 1, 1, 0.055), 1.0, false)
	var grid: Array = level_data.get("grid", [])
	if not grid.is_empty():
		var rows := grid.size()
		var cols := 32
		var first_row = grid[0]
		if first_row is String:
			cols = maxi(1, (first_row as String).length())
		var pad := 4.0
		var cw := (map_rect.size.x - pad * 2.0) / float(cols)
		var ch := (map_rect.size.y - pad * 2.0) / float(maxi(1, rows))
		for ry in range(rows):
			var row_str := str(grid[ry])
			for cx in range(mini(cols, row_str.length())):
				var cell := row_str.substr(cx, 1)
				if cell == "." or cell == " ":
					continue
				var pos := Vector2(map_rect.position.x + pad + float(cx) * cw, map_rect.position.y + pad + float(ry) * ch)
				if cell == "#":
					draw_rect(Rect2(pos, Vector2(maxf(1.0, cw + 0.4), maxf(1.0, ch + 0.4))), Color(accent2.r, accent2.g, accent2.b, 0.24), true)
				else:
					draw_rect(Rect2(pos, Vector2(maxf(1.2, cw), maxf(1.2, ch))), Color(accent.r, accent.g, accent.b, 0.55), true)
		# exit marker from grid / level data
		var ex: Dictionary = level_data.get("exit", {})
		if ex.has("x") and ex.has("y") and cols > 0 and rows > 0:
			var ep := map_rect.position + Vector2(pad + (clampf(float(ex["x"]) + 0.5, 0.0, float(cols)) / float(cols)) * (map_rect.size.x - pad * 2.0),
				pad + (clampf(float(ex["y"]) + 0.5, 0.0, float(rows)) / float(rows)) * (map_rect.size.y - pad * 2.0))
			draw_circle(ep, maxf(2.5, map_rect.size.y * 0.055), Color(accent2.r, accent2.g, accent2.b, 0.95))
			draw_arc(ep, maxf(4.5, map_rect.size.y * 0.09), 0.0, TAU, 12, Color(accent2.r, accent2.g, accent2.b, 0.45), 1.2, false)
	if robot != null and robot.get_parent() is Room:
		var room_node := robot.get_parent() as Room
		if room_node != null and room_node.grid.size() > 0:
			var rows2 := room_node.grid.size()
			var cols2 := 32
			var fr = room_node.grid[0]
			if fr is String:
				cols2 = maxi(1, (fr as String).length())
			var rpos := robot.position
			var rx := clampf((rpos.x / maxf(1.0, float(cols2) * Room.TILE)), 0.0, 1.0)
			var ry2 := clampf((rpos.y / maxf(1.0, float(rows2) * Room.TILE)), 0.0, 1.0)
			var rp := map_rect.position + Vector2(4.0 + rx * (map_rect.size.x - 8.0), 4.0 + ry2 * (map_rect.size.y - 8.0))
			var blink := 0.75 + 0.25 * sin(_t * 7.0)
			draw_circle(rp, maxf(3.2, map_rect.size.y * 0.07), Color(1, 1, 1, 0.95 * blink))
			draw_arc(rp, maxf(5.6, map_rect.size.y * 0.12), 0.0, TAU, 14, Color(1, 1, 1, 0.36), 1.2, false)

func _draw_map_chevron(c: Vector2, r: float, open: bool, accent2: Color) -> void:
	draw_circle(c, r, Color(0.05, 0.08, 0.22, 0.86))
	draw_arc(c, r, 0.0, TAU, 16, Color(accent2.r, accent2.g, accent2.b, 0.62), 1.3, false)
	var d := 0.36 if open else -0.36
	draw_polyline(PackedVector2Array([
		c + Vector2(-r * 0.40, -r * d), c + Vector2(0, r * d), c + Vector2(r * 0.40, -r * d)
	]), Color(accent2.r, accent2.g, accent2.b, 0.92), 1.8, false)

# ---------------------------------------------------------------------------
# Main HUD draw
# ---------------------------------------------------------------------------

func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var s := _draw_scale()
	var opacity := clampf(float(GameState.settings.get("button_opacity", 0.85)), 0.3, 1.0)
	var palette_c := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette_c, "accent")
	var accent2 := UITheme.col(palette_c, "accent2")
	var text_col := UITheme.TEXT_WHITE
	var font := ThemeDB.fallback_font
	var hide_optional := bool(GameState.settings.get("hide_optional", false))
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var dmg_k := clampf(_hp_flash / 0.42, 0.0, 1.0)
	var shake_k := clampf(_hp_shake / 0.42, 0.0, 1.0)
	var glass_a := maxf(opacity, 0.72)

	# ================= gravity compass geometry (computed before the panel) =================
	var gdir := gravity_ctrl.direction if gravity_ctrl != null else 0
	var gr := clampf(42.0 * s, 34.0, 66.0)
	var gc := Vector2(vp.x * 0.5, 64.0 * s)
	var charge := gravity_ctrl.charge_fraction() if gravity_ctrl != null else 1.0
	var transitioning := gravity_ctrl.transitioning if gravity_ctrl != null else false
	var dir_ru := ["ВНИЗ", "ВВЕРХ", "ВЛЕВО", "ВПРАВО"]
	var dir_en := ["DOWN", "UP", "LEFT", "RIGHT"]
	var dir_txt: String = str(dir_ru[clampi(gdir, 0, 3)] if is_ru else dir_en[clampi(gdir, 0, 3)])
	var swipe_word := GameState.txt("СВАЙП", "SWIPE")
	var state_word := ""
	if transitioning:
		state_word = GameState.txt("ПЕРЕХОД", "SHIFTING")
	elif charge < 0.999:
		state_word = GameState.txt("ЗАРЯД %d%%" % int(round(charge * 100.0)), "CHARGE %d%%" % int(round(charge * 100.0)))
	else:
		state_word = GameState.txt("ГОТОВО", "READY")
	var pill_txt := dir_txt
	var pill_sub := swipe_word + " / " + state_word
	var pill_fs := int(clampf(13.0 * s, 10.0, 20.0))
	var pill_sub_fs := int(clampf(10.5 * s, 8.5, 16.0))
	var pill_w := clampf(maxf(float(pill_txt.length()) * float(pill_fs) * 0.62, float(pill_sub.length()) * float(pill_sub_fs) * 0.60) + 28.0 * s, 138.0 * s, vp.x * 0.34)
	var pill_h := 42.0 * s
	var pill_rect := Rect2(gc.x - pill_w * 0.5, gc.y + gr + 14.0 * s, pill_w, pill_h)

	# ================= top-left: info / integrity / collectibles panel =================
	var show_map := not hide_optional and _minimap_open
	var panel_x := 14.0 * s
	var panel_w := (372.0 if show_map else 272.0) * s
	# Never let the enlarged info panel collide with the centered gravity compass/pill
	# cluster on short/narrow screens or at high HUD scale.
	panel_w = minf(panel_w, vp.x * (0.42 if show_map else 0.34))
	var clear_right := pill_rect.position.x - 8.0 * s
	panel_w = minf(panel_w, maxf(150.0 * s, clear_right - panel_x))
	var panel_h := minf(120.0 * s, vp.y * 0.34)
	var panel_rect := Rect2(panel_x, 12.0 * s, panel_w, panel_h)
	var panel_bg := Color(0.035, 0.050, 0.140, 0.82 * glass_a)
	var panel_border := Color(accent.r, accent.g, accent.b, 0.62)
	if dmg_k > 0.0:
		panel_bg = panel_bg.lerp(Color(0.34, 0.06, 0.15, 0.88), 0.55 * dmg_k)
		panel_border = panel_border.lerp(Color(1.0, 0.38, 0.5, 0.95), 0.8 * dmg_k)
	draw_style_box(UITheme.style(panel_bg, panel_border, int(18.0 * s), 2), panel_rect)
	# glass sheen + neon accent line + corner bracket
	draw_line(panel_rect.position + Vector2(16.0 * s, 2.0 * s), panel_rect.position + Vector2(panel_w - 16.0 * s, 2.0 * s), Color(1, 1, 1, 0.16), 1.5, false)
	draw_line(panel_rect.position + Vector2(2.0 * s, 12.0 * s), panel_rect.position + Vector2(2.0 * s, panel_h - 12.0 * s), Color(accent2.r, accent2.g, accent2.b, 0.46), 2.4, false)
	draw_polyline(PackedVector2Array([
		panel_rect.position + Vector2(panel_w - 24.0 * s, 2.0 * s), panel_rect.position + Vector2(panel_w - 2.0 * s, 2.0 * s),
		panel_rect.position + Vector2(panel_w - 2.0 * s, 20.0 * s)
	]), Color(accent2.r, accent2.g, accent2.b, 0.55), 1.8, false)

	# --- header: level number chip, name, world label ---
	var lvl_type := str(level_data.get("type", "normal"))
	var lvl_index := int(level_data.get("index", 0))
	var chip_txt: String = "#%02d" % lvl_index if lvl_type == "normal" else ("S%02d" % lvl_index if lvl_type == "secret" else "T%02d" % lvl_index)
	var chip_fs := int(clampf(12.0 * s, 9.5, 18.0))
	var chip_w := maxf(46.0 * s, float(chip_txt.length()) * float(chip_fs) * 0.64 + 16.0 * s)
	var chip_rect := Rect2(panel_rect.position.x + 14.0 * s, panel_rect.position.y + 11.0 * s, chip_w, 22.0 * s)
	draw_style_box(UITheme.style(Color(accent.r, accent.g, accent.b, 0.34), Color(accent2.r, accent2.g, accent2.b, 0.82), int(7.0 * s), 1), chip_rect)
	draw_string(font, Vector2(chip_rect.position.x, chip_rect.position.y + 15.5 * s), chip_txt, HORIZONTAL_ALIGNMENT_CENTER, chip_w, chip_fs, Color(0.95, 0.98, 1.0, 0.98))

	var name_x := chip_rect.end.x + 9.0 * s
	var map_w := 100.0 * s
	var map_h := 55.0 * s
	var map_x := panel_rect.end.x - map_w - 10.0 * s
	var map_y := panel_rect.position.y + 10.0 * s
	_map_rect = Rect2(map_x, map_y, map_w, map_h) if show_map else Rect2()
	var header_right := (map_x - 8.0 * s) if show_map else (panel_rect.end.x - (38.0 * s if not hide_optional else 12.0 * s))
	var name_max_w := maxf(40.0, header_right - name_x)
	var name_fs := int(clampf(16.5 * s, 13.0, 26.0))
	var level_name := str(level_data.get("name_ru" if is_ru else "name_en", "GRAVION"))
	level_name = _clip_to_width(level_name, name_max_w, float(name_fs))
	draw_string(font, Vector2(name_x, panel_rect.position.y + 28.0 * s), level_name, HORIZONTAL_ALIGNMENT_LEFT, name_max_w, name_fs, Color(0.96, 0.98, 1.0, 0.99))
	var world_idx := int(level_data.get("world", 1))
	var world_name := ""
	var wd: Array = GameState.world_data
	if world_idx >= 1 and world_idx <= wd.size():
		world_name = str(wd[world_idx - 1].get("name_ru" if is_ru else "name_en", ""))
	var world_txt := GameState.txt("МИР %d" % world_idx, "WORLD %d" % world_idx)
	if world_name != "":
		world_txt += "  ·  " + world_name
	var world_fs := int(clampf(11.0 * s, 9.5, 17.0))
	world_txt = _clip_to_width(world_txt, name_max_w, float(world_fs))
	draw_string(font, Vector2(name_x, panel_rect.position.y + 44.5 * s), world_txt, HORIZONTAL_ALIGNMENT_LEFT, name_max_w, world_fs, Color(accent2.r, accent2.g, accent2.b, 0.86))

	# --- collapsible minimap + chevron toggle ---
	if hide_optional:
		_map_toggle_rect = Rect2()
	elif show_map:
		_draw_minimap(_map_rect, accent, accent2, opacity)
		_map_toggle_rect = Rect2(_map_rect.end.x - 12.0 * s, _map_rect.position.y - 4.0 * s, 24.0 * s, 24.0 * s)
	else:
		_map_toggle_rect = Rect2(panel_rect.end.x - 30.0 * s, panel_rect.position.y + 6.0 * s, 24.0 * s, 24.0 * s)
	if not hide_optional:
		_draw_map_chevron(_map_toggle_rect.position + _map_toggle_rect.size * 0.5, 10.5 * s, _minimap_open, accent2)

	# --- segmented integrity cells with core/body icon ---
	var max_hp := 3
	var hp_val := 3
	if robot != null:
		max_hp = clampi(robot.max_hp, 1, 5)
		hp_val = clampi(robot.hp, 0, max_hp)
	var seg_count := clampi(max_hp, 3, 5)
	var hp_row_x := panel_rect.position.x + 54.0 * s + (sin(_t * 74.0) * 3.2 * s * shake_k)
	var hp_row_y := panel_rect.position.y + 67.0 * s + (cos(_t * 61.0) * 2.2 * s * shake_k)
	var icon_c := Vector2(panel_rect.position.x + 29.0 * s + (sin(_t * 74.0) * 2.4 * s * shake_k), panel_rect.position.y + 74.5 * s + (cos(_t * 61.0) * 2.0 * s * shake_k))
	var icon_pulse := 0.5 + 0.5 * sin(_t * 3.2)
	_draw_core_icon(icon_c, 15.0 * s, accent, accent2, icon_pulse, hp_val <= 1)
	var integ_label := GameState.txt("ЦЕЛОСТНОСТЬ КОРПУСА", "HULL INTEGRITY")
	var integ_fs := int(clampf(10.5 * s, 8.5, 16.0))
	var integ_w := maxf(36.0, header_right - 42.0 * s - hp_row_x)
	draw_string(font, Vector2(hp_row_x, panel_rect.position.y + 61.0 * s), _clip_to_width(integ_label, integ_w, float(integ_fs)), HORIZONTAL_ALIGNMENT_LEFT, integ_w, integ_fs, Color(0.78, 0.87, 1.0, 0.90))
	var seg_gap := 6.0 * s
	var seg_avail := panel_rect.end.x - 12.0 * s - hp_row_x
	var seg_w := clampf((seg_avail - seg_gap * float(seg_count - 1)) / float(seg_count), 14.0 * s, 104.0 * s)
	var seg_h := 18.0 * s
	for i in range(seg_count):
		var sr := Rect2(hp_row_x + float(i) * (seg_w + seg_gap), hp_row_y, seg_w, seg_h)
		var filled := i < hp_val
		var seg_fill := Color(0.07, 0.09, 0.22, 0.82)
		var seg_border := Color(0.42, 0.52, 0.78, 0.38)
		if filled:
			if hp_val <= 1:
				seg_fill = Color(1.0, 0.25, 0.40, 0.90).lerp(Color(1.0, 0.42, 0.55, 0.95), 0.25 * icon_pulse)
				seg_border = Color(1.0, 0.65, 0.74, 0.95)
			elif hp_val == 2:
				seg_fill = Color(accent.r, accent.g, accent.b, 0.88).lerp(Color(accent2.r, accent2.g, accent2.b, 0.92), 0.22 * icon_pulse)
				seg_border = Color(accent2.r, accent2.g, accent2.b, 0.86)
			else:
				seg_fill = Color(accent2.r, accent2.g, accent2.b, 0.82).lerp(Color(accent.r, accent.g, accent.b, 0.86), 0.30 * icon_pulse)
				seg_border = Color(accent2.r, accent2.g, accent2.b, 0.92)
			if _hp_flash > 0.0:
				seg_fill = seg_fill.lerp(Color(1, 1, 1, 0.96), 0.5 * dmg_k)
				seg_border = seg_border.lerp(Color(1.0, 0.82, 0.86, 1.0), 0.7 * dmg_k)
		_draw_chamfer(sr, 4.5 * s, seg_fill, seg_border, 1.5)
		if filled:
			draw_line(Vector2(sr.position.x + 5.0 * s, sr.position.y + 3.0 * s), Vector2(sr.end.x - 5.0 * s, sr.position.y + 3.0 * s), Color(1, 1, 1, 0.34), 1.4, false)
			draw_line(Vector2(sr.position.x + 4.0 * s, sr.position.y + 5.5 * s), Vector2(sr.position.x + 4.0 * s, sr.end.y - 4.0 * s), Color(1, 1, 1, 0.22), 1.5, false)
		else:
			draw_line(Vector2(sr.position.x + 5.0 * s, sr.position.y + sr.size.y * 0.5), Vector2(sr.end.x - 5.0 * s, sr.position.y + sr.size.y * 0.5), Color(0.45, 0.55, 0.78, 0.24), 1.2, false)
	# hp number tiny label at the right end of row
	var hp_txt := "%d/%d" % [hp_val, max_hp]
	draw_string(font, Vector2(header_right - 40.0 * s, panel_rect.position.y + 61.0 * s), hp_txt, HORIZONTAL_ALIGNMENT_RIGHT, 40.0 * s, int(clampf(11.0 * s, 8.5, 16.0)), Color(0.90, 0.95, 1.0, 0.90) if hp_val > 1 else Color(1.0, 0.58, 0.68, 0.98))

	# --- bottom row: collectibles counter + optional timer ---
	var bottom_y := panel_rect.position.y + panel_h - 10.0 * s
	var col_c := Vector2(panel_rect.position.x + 25.0 * s, bottom_y - 4.0 * s)
	_draw_diamond(col_c, 7.6 * s, accent2 if collectibles_total <= 0 or collectibles_found < collectibles_total else UITheme.GOLD)
	if collectibles_total > 0 and collectibles_found >= collectibles_total:
		draw_circle(col_c, 11.0 * s, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.16))
	var count_txt := "%d / %d" % [collectibles_found, collectibles_total] if collectibles_total > 0 else "0 / 0"
	draw_string(font, Vector2(panel_rect.position.x + 44.0 * s, bottom_y), count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(14.5 * s, 11.0, 22.0)), Color(0.95, 0.98, 1.0, 0.98))
	var col_lbl := GameState.txt("НАХОДКИ", "FINDS")
	draw_string(font, Vector2(panel_rect.position.x + 44.0 * s, bottom_y - 15.0 * s), col_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(9.5 * s, 8.0, 13.0)), Color(accent2.r, accent2.g, accent2.b, 0.82))
	if not hide_optional:
		# time readout pill
		var t_txt := "%02d:%02d" % [int(elapsed / 60.0), int(elapsed) % 60]
		var t_fs := int(clampf(14.0 * s, 10.5, 21.0))
		var tw := maxf(76.0 * s, float(t_txt.length()) * float(t_fs) * 0.62 + 32.0 * s)
		var t_rect := Rect2(panel_rect.end.x - tw - 12.0 * s, bottom_y - 18.0 * s, tw, 25.0 * s)
		draw_style_box(UITheme.style(Color(0.07, 0.10, 0.25, 0.80), Color(accent2.r, accent2.g, accent2.b, 0.48), int(9.0 * s), 1), t_rect)
		var clk_c := Vector2(t_rect.position.x + 13.0 * s, t_rect.position.y + t_rect.size.y * 0.5)
		draw_arc(clk_c, 5.8 * s, 0.0, TAU, 14, Color(accent2.r, accent2.g, accent2.b, 0.90), 1.6, false)
		draw_line(clk_c, clk_c + Vector2(0, -3.6 * s), Color(accent2.r, accent2.g, accent2.b, 0.92), 1.4, false)
		draw_line(clk_c, clk_c + Vector2(2.7 * s, 1.3 * s), Color(accent2.r, accent2.g, accent2.b, 0.92), 1.4, false)
		draw_string(font, Vector2(t_rect.position.x + 7.0 * s, t_rect.position.y + 17.5 * s), t_txt, HORIZONTAL_ALIGNMENT_CENTER, tw, t_fs, Color(0.94, 0.97, 1.0, 0.97))

	# ================= top-center: gravity compass =================
	_draw_gravity_indicator(gc, gr, gdir, accent, accent2, charge, transitioning, opacity, s)
	# --- compass readout pill: direction on top, "СВАЙП / ГОТОВО" below ---
	var pill_border := Color(accent2.r, accent2.g, accent2.b, 0.72) if charge >= 0.999 and not transitioning else Color(accent.r, accent.g, accent.b, 0.62)
	draw_style_box(UITheme.style(Color(0.035, 0.052, 0.145, 0.88 * glass_a), pill_border, int(12.0 * s), 1), pill_rect)
	draw_line(pill_rect.position + Vector2(14.0 * s, 2.0 * s), pill_rect.position + Vector2(pill_w - 14.0 * s, 2.0 * s), Color(1, 1, 1, 0.14), 1.4, false)
	draw_string(font, Vector2(pill_rect.position.x, pill_rect.position.y + 18.0 * s), pill_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, pill_fs, Color(0.96, 0.98, 1.0, 0.98))
	var sub_col := Color(accent2.r, accent2.g, accent2.b, 0.96) if charge >= 0.999 and not transitioning else Color(0.84, 0.80, 1.0, 0.90)
	if transitioning:
		sub_col = Color(1.0, 0.84, 0.62, 0.96)
	draw_string(font, Vector2(pill_rect.position.x, pill_rect.position.y + 33.5 * s), pill_sub, HORIZONTAL_ALIGNMENT_CENTER, pill_w, pill_sub_fs, sub_col)
	# swipe charge progress underline
	var prog_w := (pill_w - 16.0 * s) * clampf(charge if not transitioning else 0.0, 0.0, 1.0)
	if prog_w > 1.0:
		draw_line(Vector2(pill_rect.position.x + 8.0 * s, pill_rect.end.y - 3.0 * s), Vector2(pill_rect.position.x + 8.0 * s + prog_w, pill_rect.end.y - 3.0 * s), Color(accent2.r, accent2.g, accent2.b, 0.78), 2.2, false)

	# trial text pill
	if trial_text != "":
		var tr_fs := int(clampf(12.0 * s, 9.0, 18.0))
		var tr_w := clampf(float(trial_text.length()) * float(tr_fs) * 0.60 + 26.0 * s, 150.0 * s, vp.x * 0.46)
		var tr_y := pill_rect.end.y + 7.0 * s
		var tr_rect := Rect2(vp.x * 0.5 - tr_w * 0.5, tr_y, tr_w, 23.0 * s)
		draw_style_box(UITheme.style(Color(0.11, 0.08, 0.03, 0.84 * glass_a), Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.56), int(11.0 * s), 1), tr_rect)
		draw_string(font, Vector2(tr_rect.position.x, tr_rect.position.y + 16.0 * s), trial_text, HORIZONTAL_ALIGNMENT_CENTER, tr_w, tr_fs, Color(1.0, 0.88, 0.56, 0.96))

	# ================= boss health bar =================
	var hint_top := 148.0 * s
	if _boss_visible:
		var boss_y := (pill_rect.end.y + (31.0 * s if trial_text != "" else 12.0 * s))
		hint_top = _draw_boss_bar(vp, s, boss_y, accent, accent2, glass_a, is_ru, font) + 12.0 * s
	else:
		hint_top = maxf(hint_top, pill_rect.end.y + (34.0 * s if trial_text != "" else 14.0 * s))

	# ================= hint panel =================
	_update_arrow_rects()
	if hint_visible:
		var hint_ru := str(level_data.get("hint_ru", ""))
		var hint_en := str(level_data.get("hint_en", ""))
		var hint := hint_ru if is_ru else hint_en
		var hp_w := minf(560.0 * s, vp.x * 0.72)
		var hp_h := 84.0 * s
		var hr := Rect2(vp.x * 0.5 - hp_w * 0.5, hint_top, hp_w, hp_h)
		draw_style_box(UITheme.style(Color(0.035, 0.05, 0.15, 0.90 * glass_a), Color(accent.r, accent.g, accent.b, 0.64), int(14.0 * s), 2), hr)
		draw_line(hr.position + Vector2(14.0 * s, 2.0 * s), hr.position + Vector2(hp_w - 14.0 * s, 2.0 * s), Color(1, 1, 1, 0.16), 1.5, false)
		draw_string(font, hr.position + Vector2(18.0 * s, 24.0 * s), GameState.txt("ПОДСКАЗКА", "HINT"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(11.5 * s, 9.0, 17.0)), Color(accent2.r, accent2.g, accent2.b, 0.95))
		draw_multiline_string(font, hr.position + Vector2(18.0 * s, 45.0 * s), hint, HORIZONTAL_ALIGNMENT_LEFT, hp_w - 36.0 * s, int(clampf(13.5 * s, 10.0, 20.0)), 2, text_col)

	# ================= large movement pads =================
	_draw_arrow_pad(_left_rect, true, _left_active, accent, accent2, opacity)
	_draw_arrow_pad(_right_rect, false, _right_active, accent, accent2, opacity)

	# ================= swipe hint / active gesture trail =================
	if gravity_ctrl != null:
		if not hide_optional:
			# keep the swipe hint clear of both the top buttons and the right thumb pad
			var swipe_y := minf(vp.y * 0.47, _right_rect.position.y - 68.0 * s)
			swipe_y = maxf(swipe_y, 104.0 * s)
			_draw_swipe_hint(Vector2(vp.x - 62.0 * s, swipe_y), 26.0 * s, accent2, charge, s, font)
		if _swipe_active:
			var d := _swipe_current - _swipe_start
			if d.length() > 4.0:
				var dirn := d.normalized()
				var show_len := minf(d.length(), 120.0 * s)
				draw_line(_swipe_start, _swipe_start + dirn * show_len, Color(accent2.r, accent2.g, accent2.b, 0.75), 5.0, false)
				draw_line(_swipe_start, _swipe_start + dirn * show_len, Color(1, 1, 1, 0.4), 1.6, false)
				draw_circle(_swipe_start, 8.0, Color(accent2.r, accent2.g, accent2.b, 0.65))
				draw_circle(_swipe_start + dirn * show_len, 5.0, Color(1, 1, 1, 0.75))
		# compact directional compass confirmation (no expanding HUD-wide rings)
		if _gravity_pulse > 0.0:
			var pk := clampf(_gravity_pulse / 0.22, 0.0, 1.0)
			var pdir := _gravity_pulse_dir
			if pdir.length_squared() < 0.01:
				pdir = Vector2(0, 1)
			pdir = pdir.normalized()
			var pside := Vector2(-pdir.y, pdir.x)
			var ptip := gc + pdir * (gr + 20.0 * s + (1.0 - pk) * 4.0 * s)
			var pbase := ptip - pdir * 7.0 * s
			draw_polyline(PackedVector2Array([
				pbase + pside * 4.4 * s, ptip, pbase - pside * 4.4 * s
			]), Color(accent2.r, accent2.g, accent2.b, 0.42 * pk), 1.8, false)
		if _swipe_flash > 0.0:
			var fk := 1.0 - _swipe_flash / 0.22
			draw_arc(gc, gr + 10.5 * s + fk * 3.0 * s, 0.0, TAU, 36, Color(accent2.r, accent2.g, accent2.b, (1.0 - fk) * 0.38), 1.8, false)

	# ================= toast notifications =================
	if toast_text != "":
		var total := maxf(0.3, _toast_total)
		var elapsed_t := clampf(total - toast_time, 0.0, total)
		var fade_k := clampf(minf(elapsed_t * 6.0, toast_time * 6.0), 0.0, 1.0)
		var toast_w := minf(470.0 * s, vp.x * 0.56)
		var toast_h := 48.0 * s
		var slide := (1.0 - fade_k) * 8.0 * s
		var toast_rect := Rect2(vp.x * 0.5 - toast_w * 0.5, vp.y - 150.0 * s + slide, toast_w, toast_h)
		var kind_acc := accent2
		if _toast_kind == "collectible":
			kind_acc = UITheme.GOLD
		elif _toast_kind == "secret":
			kind_acc = accent2.lerp(UITheme.GOLD, 0.45)
		elif _toast_kind == "boss":
			kind_acc = UITheme.DANGER
		elif _toast_kind == "alert":
			kind_acc = UITheme.DANGER
		var toast_bg := Color(0.035, 0.050, 0.145, 0.92 * glass_a)
		draw_style_box(UITheme.style(toast_bg, Color(kind_acc.r, kind_acc.g, kind_acc.b, 0.62), int(14.0 * s), 2), toast_rect)
		draw_line(toast_rect.position + Vector2(14.0 * s, 2.0 * s), toast_rect.position + Vector2(toast_w - 14.0 * s, 2.0 * s), Color(1, 1, 1, 0.14), 1.4, false)
		var ticon := Vector2(toast_rect.position.x + 25.0 * s, toast_rect.position.y + toast_h * 0.5)
		if _toast_kind == "collectible":
			_draw_diamond(ticon, 8.5 * s, kind_acc)
		elif _toast_kind == "secret":
			# star burst
			for k in range(4):
				var ang := TAU * float(k) / 4.0 + PI * 0.25
				draw_line(ticon, ticon + Vector2(cos(ang), sin(ang)) * 8.5 * s, kind_acc, 1.8, false)
			draw_circle(ticon, 3.4 * s, Color(1, 1, 1, 0.86))
		elif _toast_kind == "boss" or _toast_kind == "alert":
			draw_colored_polygon(PackedVector2Array([
				ticon + Vector2(0, -8.5 * s), ticon + Vector2(8.5 * s, 7.0 * s), ticon + Vector2(-8.5 * s, 7.0 * s)
			]), Color(kind_acc.r, kind_acc.g, kind_acc.b, 0.88))
			draw_line(ticon + Vector2(0, -3.0 * s), ticon + Vector2(0, 2.2 * s), Color(0.04, 0.05, 0.12, 0.9), 1.8, false)
			draw_circle(ticon + Vector2(0, 4.6 * s), 1.2 * s, Color(0.04, 0.05, 0.12, 0.9))
		else:
			draw_arc(ticon, 7.0 * s, 0.0, TAU, 18, kind_acc, 2.2, false)
			draw_circle(ticon, 2.5 * s, kind_acc)
		var t_fs := int(clampf(15.0 * s, 11.0, 22.0))
		var t_txt := _clip_to_width(toast_text, toast_w - 64.0 * s, float(t_fs))
		draw_string(font, Vector2(toast_rect.position.x + 44.0 * s, toast_rect.position.y + 30.0 * s), t_txt, HORIZONTAL_ALIGNMENT_LEFT, toast_w - 58.0 * s, t_fs, Color(0.95, 0.97, 1.0, 0.97))
		var bar_w := (toast_w - 24.0 * s) * clampf(toast_time / total, 0.0, 1.0)
		if bar_w > 1.0:
			draw_line(Vector2(toast_rect.position.x + 12.0 * s, toast_rect.end.y - 4.0 * s), Vector2(toast_rect.position.x + 12.0 * s + bar_w, toast_rect.end.y - 4.0 * s), Color(kind_acc.r, kind_acc.g, kind_acc.b, 0.78), 2.2, false)

func _draw_boss_bar(vp: Vector2, s: float, top_y: float, accent: Color, accent2: Color, glass_a: float, is_ru: bool, font: Font) -> float:
	var bar_w := clampf(520.0 * s, 260.0, vp.x * 0.62)
	var bar_h := 46.0 * s
	var rect := Rect2(vp.x * 0.5 - bar_w * 0.5, top_y, bar_w, bar_h)
	var flash_k := clampf(_boss_flash / 0.38, 0.0, 1.0)
	var phase_k := clampf(_boss_phase_flash / 0.55, 0.0, 1.0)
	if _boss_defeated:
		flash_k = 0.0
	var danger_col := Color(1.0, 0.30, 0.46)
	var bg := Color(0.045, 0.038, 0.115, 0.86 * glass_a)
	var border := Color(danger_col.r, danger_col.g, danger_col.b, 0.62)
	if phase_k > 0.0:
		bg = bg.lerp(Color(0.26, 0.07, 0.16, 0.9), 0.5 * phase_k)
		border = border.lerp(Color(1.0, 0.78, 0.62, 0.95), 0.7 * phase_k)
	var shake_off := Vector2(sin(_t * 80.0) * 3.0 * s * maxf(flash_k, phase_k), 0.0)
	rect.position += shake_off
	draw_style_box(UITheme.style(bg, border, int(14.0 * s), 2), rect)
	draw_line(rect.position + Vector2(14.0 * s, 2.0 * s), rect.position + Vector2(bar_w - 14.0 * s, 2.0 * s), Color(1, 1, 1, 0.15), 1.4, false)
	# boss name + phase label
	var boss_name := _boss_name_ru if is_ru else _boss_name_en
	if boss_name == "":
		boss_name = GameState.txt("БОСС", "BOSS")
	var name_fs := int(clampf(13.0 * s, 10.0, 20.0))
	var phase_txt := GameState.txt("ФАЗА %d/%d" % [_boss_phase, _boss_max_phases], "PHASE %d/%d" % [_boss_phase, _boss_max_phases])
	var phase_fs := int(clampf(10.5 * s, 8.0, 16.0))
	var phase_w := float(phase_txt.length()) * float(phase_fs) * 0.62 + 18.0 * s
	var name_x := rect.position.x + 16.0 * s
	var name_w := maxf(50.0, bar_w - 32.0 * s - phase_w)
	draw_string(font, Vector2(name_x, rect.position.y + 18.0 * s), _clip_to_width(boss_name, name_w, float(name_fs)), HORIZONTAL_ALIGNMENT_LEFT, name_w, name_fs, Color(1.0, 0.94, 0.97, 0.97))
	draw_string(font, Vector2(rect.end.x - phase_w - 12.0 * s, rect.position.y + 17.0 * s), phase_txt, HORIZONTAL_ALIGNMENT_RIGHT, phase_w, phase_fs, Color(1.0, 0.72, 0.80, 0.92))
	# segmented core bar
	var seg_gap := 4.0 * s
	var seg_x := rect.position.x + 14.0 * s
	var seg_y := rect.position.y + 25.0 * s
	var seg_w_total := bar_w - 28.0 * s
	var seg_h := 12.0 * s
	var n := maxi(1, _boss_total)
	var sw := maxf(6.0, (seg_w_total - seg_gap * float(n - 1)) / float(n))
	for i in range(n):
		var sr := Rect2(seg_x + float(i) * (sw + seg_gap), seg_y, sw, seg_h)
		var alive := i < _boss_left
		var fill := Color(0.09, 0.08, 0.20, 0.82)
		var brd := Color(0.55, 0.42, 0.62, 0.36)
		if alive:
			fill = Color(0.72, 0.22, 0.46, 0.84).lerp(Color(1.0, 0.42, 0.58, 0.94), 0.4 + 0.25 * sin(_t * 4.0 + float(i)))
			brd = Color(1.0, 0.64, 0.78, 0.86)
			if flash_k > 0.0:
				fill = fill.lerp(Color(1, 1, 1, 0.96), 0.55 * flash_k)
			elif phase_k > 0.0:
				fill = fill.lerp(Color(1.0, 0.80, 0.55, 0.95), 0.35 * phase_k)
		_draw_chamfer(sr, 3.5 * s, fill, brd, 1.3)
		if alive:
			draw_line(Vector2(sr.position.x + 4.0 * s, sr.position.y + 2.6 * s), Vector2(sr.end.x - 4.0 * s, sr.position.y + 2.6 * s), Color(1, 1, 1, 0.30), 1.1, false)
	# tiny core counter pill on the right edge of the bar (optional detail)
	draw_circle(rect.position + Vector2(8.0 * s, rect.size.y * 0.5), 3.0 * s, Color(accent.r, accent.g, accent.b, 0.78))
	draw_circle(rect.end - Vector2(8.0 * s, rect.size.y * 0.5), 3.0 * s, Color(accent2.r, accent2.g, accent2.b, 0.62))
	return rect.end.y

func _draw_heart(center: Vector2, r: float, filled: bool, tint: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var t := TAU * float(i) / 20.0
		var st := sin(t)
		var x := 16.0 * st * st * st
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(center + Vector2(x, y) * (r / 15.0))
	draw_colored_polygon(pts, tint)
	if filled:
		draw_circle(center + Vector2(-r * 0.3, -r * 0.25), r * 0.18, Color(1, 1, 1, 0.55))

func _draw_diamond(center: Vector2, r: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.75, 0), center + Vector2(0, r), center + Vector2(-r * 0.75, 0)]), tint)
	draw_line(center + Vector2(0, -r), center + Vector2(0, r), Color(1, 1, 1, 0.6), 1.0, false)

func _draw_gravity_indicator(center: Vector2, r: float, dir: int, accent: Color, accent2: Color, charge: float, transitioning: bool, opacity: float, s: float) -> void:
	# soft outer halo + glass capsule shadow
	draw_circle(center, r + 13.0 * s, Color(0.02, 0.03, 0.10, 0.42 * maxf(opacity, 0.75)))
	# glass disc with radial sheen
	draw_circle(center, r + 2.0 * s, Color(0.035, 0.050, 0.140, 0.90 * maxf(opacity, 0.8)))
	draw_circle(center, r, Color(0.055, 0.075, 0.21, 0.92))
	draw_circle(center + Vector2(0, -r * 0.18), r * 0.82, Color(0.11, 0.15, 0.34, 0.30))
	draw_arc(center, r, 0.0, TAU, 44, Color(accent.r, accent.g, accent.b, 0.66), 2.4, false)
	draw_arc(center, r - 4.0 * s, -PI * 0.85, -PI * 0.18, 18, Color(1, 1, 1, 0.16), 1.8, false)
	# cardinal ticks
	for k in range(4):
		var ta := TAU * float(k) / 4.0
		var tv := Vector2(cos(ta + PI * 0.5), sin(ta + PI * 0.5))
		draw_line(center + tv * (r - 1.5 * s), center + tv * (r + 4.0 * s), Color(accent2.r, accent2.g, accent2.b, 0.48), 2.0, false)
	# cooldown / charge ring (thicker, clearly visible)
	var ring_r := r + 6.0 * s
	draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU, 52, Color(0.22, 0.27, 0.48, 0.62), 5.5 * s, false)
	var clamped_charge := clampf(charge, 0.0, 1.0)
	if clamped_charge > 0.001:
		var ring_col := Color(accent2.r, accent2.g, accent2.b, 0.96) if clamped_charge >= 0.999 else Color(accent.r, accent.g, accent.b, 0.94)
		draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU * clamped_charge, maxi(6, int(52 * clamped_charge)), ring_col, 5.5 * s, false)
		# bright leading cap dot on charge ring
		var cap_ang := -PI * 0.5 + TAU * clamped_charge
		draw_circle(center + Vector2(cos(cap_ang), sin(cap_ang)) * ring_r, 3.4 * s, Color(1, 1, 1, 0.88))
	if clamped_charge >= 0.999 and not transitioning:
		# ready pulse halo around ring
		var rp := 0.5 + 0.5 * sin(_t * 3.4)
		draw_arc(center, ring_r + 3.0 * s, 0.0, TAU, 44, Color(accent2.r, accent2.g, accent2.b, 0.12 + 0.10 * rp), 1.6, false)
	if transitioning:
		var pulse := 0.5 + 0.5 * sin(_t * 28.0)
		draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU, 52, Color(1, 1, 1, 0.25 + 0.35 * pulse), 2.2, false)
	# four direction arrows, active one enlarged/glowing with crisp outline
	var dirs := [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]
	for i in range(4):
		var d: Vector2 = dirs[i]
		var active := i == dir
		var c := Color(0.80, 0.92, 1.0, 1.0) if active else Color(0.80, 0.86, 1.0, 0.66)
		var side := Vector2(-d.y, d.x)
		var tip := center + d * (r * (0.90 if active else 0.80))
		var base := center + d * (r * (0.28 if active else 0.34))
		var sw := r * (0.32 if active else 0.25)
		var tri := PackedVector2Array([tip, base + side * sw, base - side * sw])
		if active:
			draw_arc(center, r - 1.0 * s, atan2(d.y, d.x) - 0.46, atan2(d.y, d.x) + 0.46, 14, Color(accent2.r, accent2.g, accent2.b, 0.95), 3.0 * s, false)
			draw_circle(center + d * (r * 0.58), r * 0.36, Color(accent2.r, accent2.g, accent2.b, 0.20))
			draw_line(center + d * (r * 0.26), center + d * (r * 0.74), Color(accent2.r, accent2.g, accent2.b, 0.42), r * 0.24, false)
			draw_polyline(PackedVector2Array([base + side * sw, tip, base - side * sw]), Color(accent2.r, accent2.g, accent2.b, 0.55), 4.0 * s, false)
		else:
			draw_polyline(PackedVector2Array([base + side * sw, tip, base - side * sw]), Color(0.02, 0.03, 0.10, 0.55), 1.6, false)
		draw_colored_polygon(tri, c)
		# crisp bevel highlight on the active arrow
		draw_line(base + side * (sw * 0.55), tip, Color(1, 1, 1, 0.72 if active else 0.30), 1.2 * s, false)
		# tiny direction dot at ring
		draw_circle(center + d * (r + 0.5 * s), 2.4 * s, Color(c.r, c.g, c.b, 1.0 if active else 0.66))
		if active:
			draw_circle(center + d * (r + 0.5 * s), 1.1 * s, Color(1, 1, 1, 0.92))
	# central energy orb pulses toward active direction
	var active_d: Vector2 = dirs[clampi(dir, 0, 3)]
	var pulse_r := r * (0.15 + 0.02 * sin(_t * 5.0))
	draw_circle(center + active_d * (pulse_r * 0.55), pulse_r * 2.3, Color(accent.r, accent.g, accent.b, 0.20))
	draw_circle(center, pulse_r * 1.8, Color(accent.r, accent.g, accent.b, 0.26))
	draw_circle(center, pulse_r, accent.lerp(Color(1, 1, 1), 0.38))
	draw_circle(center + active_d * pulse_r * 0.8, pulse_r * 0.52, Color(accent2.r, accent2.g, accent2.b, 0.92))

func _draw_arrow_pad(rect: Rect2, points_left: bool, active: bool, accent: Color, accent2: Color, opacity: float) -> void:
	var c := rect.position + rect.size * 0.5
	var rad := rect.size.x * 0.27
	var base_a := maxf(opacity, 0.5)
	# active glow halo (drawn as simple rects/circles, no extra shadow pass)
	if active:
		var halo := Color(accent2.r, accent2.g, accent2.b, 0.10)
		draw_rect(rect.grow(6.0), halo, true)
		draw_rect(rect.grow(3.0), Color(accent2.r, accent2.g, accent2.b, 0.16), true)
		draw_circle(c, rect.size.x * 0.46, Color(accent2.r, accent2.g, accent2.b, 0.09))
	# glass body with brighter rim, top glass sheen and inner glow
	var bg := Color(0.050, 0.075, 0.220, (0.88 if active else 0.68) * base_a)
	var border := accent2 if active else Color(accent.r, accent.g, accent.b, 0.80)
	var sb := UITheme.style(bg, border, int(rad), 3 if active else 2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 8
	draw_style_box(sb, rect)
	var inner := rect.grow(-rect.size.x * 0.085)
	var inner_sb := UITheme.style(Color(0.10, 0.15, 0.36, 0.26 if active else 0.12), Color(1.0, 1.0, 1.0, 0.10 if active else 0.06), int(maxf(6.0, rad - rect.size.x * 0.085)), 1)
	draw_style_box(inner_sb, inner)
	draw_line(rect.position + Vector2(rect.size.x * 0.16, rect.size.y * 0.045), rect.position + Vector2(rect.size.x * 0.84, rect.size.y * 0.045), Color(1, 1, 1, 0.22), 2.0, false)
	draw_line(rect.position + Vector2(rect.size.x * 0.045, rect.size.y * 0.20), rect.position + Vector2(rect.size.x * 0.045, rect.size.y * 0.80), Color(accent2.r, accent2.g, accent2.b, 0.36 if not active else 0.72), 2.0, false)
	# inner neon orb glow behind the chevron
	var ac := c + Vector2(0.0, -rect.size.y * 0.045)
	draw_circle(ac, rect.size.x * 0.33, Color(accent2.r, accent2.g, accent2.b, 0.12 if active else 0.06))
	draw_circle(ac, rect.size.x * 0.25, Color(accent2.r, accent2.g, accent2.b, 0.10 if active else 0.04))
	draw_arc(ac, rect.size.x * 0.315, 0.0, TAU, 40, Color(accent2.r, accent2.g, accent2.b, 0.32 if active else 0.14), 1.4, false)
	draw_arc(c, rect.size.x * 0.43, -PI * 0.85, -PI * 0.15, 20, Color(1, 1, 1, 0.12 if active else 0.06), 1.2, false)
	draw_polyline(PackedVector2Array([
		rect.position + Vector2(rect.size.x - 3.0, rect.size.y * 0.18),
		rect.position + Vector2(rect.size.x - 3.0, rect.size.y * 0.72),
		rect.position + Vector2(rect.size.x * 0.80, rect.size.y - 3.0)
	]), Color(accent2.r, accent2.g, accent2.b, 0.50 if not active else 0.90), 1.8, false)
	# big chevron arrow with glow/shadow (+ subtle kick when held)
	var w := rect.size.x * 0.23
	var h := rect.size.y * 0.18
	var kick := 0.0
	if active:
		kick = 1.0 + 1.2 * sin(_t * 11.0)
	var ac2 := ac + Vector2(-kick if points_left else kick, 0.0)
	var arrow_col := Color(1, 1, 1, 0.99) if active else Color(0.88, 0.93, 1.0, 0.93)
	var pts: PackedVector2Array
	if points_left:
		pts = PackedVector2Array([ac2 + Vector2(w * 0.42, -h), ac2 + Vector2(-w * 0.58, 0), ac2 + Vector2(w * 0.42, h)])
	else:
		pts = PackedVector2Array([ac2 + Vector2(-w * 0.42, -h), ac2 + Vector2(w * 0.58, 0), ac2 + Vector2(-w * 0.42, h)])
	var stroke_w := maxf(4.4, rect.size.x * 0.070)
	if active:
		draw_polyline(pts, Color(accent2.r, accent2.g, accent2.b, 0.52), stroke_w + 9.0, false)
	draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.40), stroke_w + 3.4, false)
	draw_polyline(pts, arrow_col, stroke_w, false)
	# tiny directional kick bars inside pad
	var bar_col := Color(accent2.r, accent2.g, accent2.b, 0.78 if active else 0.32)
	var bar_x := rect.position.x + (rect.size.x * 0.17 if points_left else rect.size.x * 0.83)
	for i in range(3):
		var by := ac.y - rect.size.y * 0.12 + float(i) * rect.size.y * 0.12
		if points_left:
			draw_line(Vector2(bar_x + 5.0, by), Vector2(bar_x, by), bar_col, 2.4, false)
		else:
			draw_line(Vector2(bar_x - 5.0, by), Vector2(bar_x, by), bar_col, 2.4, false)
	# neat hold label pill near the bottom edge ("ВЛЕВО" / "ВПРАВО")
	var lbl := GameState.txt("ВЛЕВО", "LEFT") if points_left else GameState.txt("ВПРАВО", "RIGHT")
	var lbl_fs := maxi(9, int(rect.size.x * 0.082))
	var lbl_h := maxf(17.0, rect.size.y * 0.125)
	var lbl_w := minf(rect.size.x * 0.72, float(lbl.length()) * float(lbl_fs) * 0.64 + 18.0)
	var lbl_rect := Rect2(c.x - lbl_w * 0.5, rect.end.y - lbl_h - rect.size.y * 0.055, lbl_w, lbl_h)
	draw_style_box(UITheme.style(Color(0.03, 0.045, 0.12, 0.70 if not active else 0.80), Color(accent2.r, accent2.g, accent2.b, 0.34 if not active else 0.66), int(lbl_h * 0.5), 1), lbl_rect)
	draw_string(ThemeDB.fallback_font, Vector2(lbl_rect.position.x, lbl_rect.position.y + lbl_h * 0.72), lbl, HORIZONTAL_ALIGNMENT_CENTER, lbl_w, lbl_fs, Color(0.84, 0.91, 1.0, 0.72 if not active else 0.98))

func _draw_swipe_hint(center: Vector2, r: float, tint: Color, charge: float, s: float, font: Font) -> void:
	var alpha := 0.40 + 0.08 * sin(_t * 2.4)
	if charge < 0.999:
		alpha *= 0.48
	var glass_r := r * 1.55
	draw_circle(center, glass_r + 4.0 * s, Color(0.02, 0.03, 0.10, 0.34))
	draw_circle(center, glass_r, Color(0.045, 0.065, 0.175, 0.62))
	draw_arc(center, glass_r, 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, alpha * 0.70), 1.6, false)
	# charge arc around hint
	if charge > 0.001 and charge < 0.999:
		draw_arc(center, glass_r, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge, 0.0, 1.0), 28, Color(tint.r, tint.g, tint.b, 0.75), 2.4, false)
	for dv in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var d: Vector2 = dv
		var tip: Vector2 = center + d * r
		var base: Vector2 = center + d * (r * 0.48)
		var side: Vector2 = Vector2(-d.y, d.x) * (r * 0.22)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(tint.r, tint.g, tint.b, minf(1.0, alpha + 0.25)))
	draw_circle(center, r * 0.20, Color(tint.r, tint.g, tint.b, minf(1.0, alpha + 0.38)))
	draw_string(font, Vector2(center.x - 38.0 * s, center.y + glass_r + 13.0 * s), GameState.txt("СВАЙП", "SWIPE"), HORIZONTAL_ALIGNMENT_CENTER, 76.0 * s, int(clampf(9.5 * s, 8.0, 13.0)), Color(tint.r, tint.g, tint.b, 0.78))
