class_name HUD
extends Control
## Touch HUD: sci-fi glass panels, big thumb controls, gravity compass with cooldown ring.
## Swipe recognition is a strict state machine: one new touch = at most one gravity change,
## blocked while gravity is transitioning or cooling down.

signal move_changed(axis: float)
signal swipe_gravity(direction: int)
signal pause_pressed
signal hint_pressed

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
var _left_rect := Rect2()
var _right_rect := Rect2()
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

func setup(p_level: Dictionary, p_palette: Dictionary, p_gravity: GravityController, p_robot: Robot) -> void:
	level_data = p_level
	palette = p_palette
	gravity_ctrl = p_gravity
	robot = p_robot
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_style_hud_button(_pause_btn)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause_btn)
	_hint_btn = Button.new()
	_hint_btn.text = "?"
	_hint_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint_btn.focus_mode = Control.FOCUS_NONE
	_style_hud_button(_hint_btn)
	_hint_btn.pressed.connect(func() -> void: hint_pressed.emit())
	add_child(_hint_btn)
	collectibles_total = level_data.get("collectibles", []).size()
	_layout()
	get_viewport().size_changed.connect(_layout)

func _style_hud_button(btn: Button) -> void:
	var accent := UITheme.col(palette if not palette.is_empty() else UITheme.WORLD_DEFAULT, "accent")
	var accent2 := UITheme.col(palette if not palette.is_empty() else UITheme.WORLD_DEFAULT, "accent2")
	var bg := Color(0.05, 0.07, 0.20, 0.78)
	btn.add_theme_stylebox_override("normal", UITheme.style(bg, Color(accent.r, accent.g, accent.b, 0.7), 18, 2))
	btn.add_theme_stylebox_override("hover", UITheme.style(Color(0.09, 0.12, 0.32, 0.92), accent2, 18, 2))
	btn.add_theme_stylebox_override("pressed", UITheme.style(Color(0.16, 0.14, 0.42, 0.95), accent2, 18, 3))
	btn.add_theme_stylebox_override("disabled", UITheme.style(Color(0.05, 0.06, 0.14, 0.5), Color(0.4, 0.45, 0.65, 0.4), 18, 1))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0, 0.95))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.55, 0.72, 0.7))
	btn.add_theme_font_size_override("font_size", 20)

func _layout() -> void:
	if _pause_btn == null:
		return
	var vp := get_viewport_rect().size
	var s := clampf(float(GameState.settings.get("hud_scale", 1.05)), 0.75, 1.5)
	var bsz := Vector2(62, 62) * s
	_pause_btn.size = bsz
	_pause_btn.position = Vector2(vp.x - bsz.x - 18 * s, 16 * s)
	_pause_btn.add_theme_font_size_override("font_size", int(19 * s))
	_hint_btn.size = bsz
	_hint_btn.position = Vector2(vp.x - bsz.x * 2.0 - 28 * s, 16 * s)
	_hint_btn.add_theme_font_size_override("font_size", int(22 * s))
	_hint_btn.visible = not bool(GameState.settings.get("hide_optional", false))
	_update_arrow_rects()
	queue_redraw()

func _update_arrow_rects() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var s := clampf(float(GameState.settings.get("hud_scale", 1.05)), 0.75, 1.5)
	# Default: large thumb-friendly pads (~140 px on a 720p landscape screen).
	var a := clampf(98.0 * float(GameState.settings.get("arrows_size", 1.2)) * float(GameState.settings.get("button_size", 1.15)) * s, 62.0, 176.0)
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
		toast_time -= delta
		if toast_time <= 0.0:
			toast_text = ""
	if _swipe_flash > 0.0:
		_swipe_flash = maxf(0.0, _swipe_flash - delta)
	if _gravity_pulse > 0.0:
		_gravity_pulse = maxf(0.0, _gravity_pulse - delta)
	if _hint_panel_time > 0.0:
		_hint_panel_time -= delta
		if _hint_panel_time <= 0.0:
			hint_visible = false
	# A gravity shift (even one initiated by a boss) locks horizontal input for its transition.
	if enabled and gravity_ctrl != null and gravity_ctrl.transitioning and (_left_active or _right_active):
		_cancel_move_inputs()
	queue_redraw()

func show_toast(text: String, duration := 2.2) -> void:
	toast_text = text
	toast_time = duration

func show_hint() -> void:
	hint_visible = true
	_hint_panel_time = 5.5
	toast_text = GameState.txt("Подсказка открыта", "Hint shown")
	toast_time = 1.6

func set_trial_text(text: String) -> void:
	trial_text = text

func notify_gravity_shift(dir: Vector2) -> void:
	_gravity_pulse = 0.45
	_gravity_pulse_dir = dir
	_swipe_flash = 0.35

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
	if _pause_btn != null and is_instance_valid(_pause_btn) and _pause_btn.visible and _pause_btn.get_global_rect().has_point(pos):
		return true
	if _hint_btn != null and is_instance_valid(_hint_btn) and _hint_btn.visible and _hint_btn.get_global_rect().has_point(pos):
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
	# Buttons keep GUI priority: pass touches/mouse over pause/hint through untouched.
	if _is_over_button(pos):
		return false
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
					_swipe_flash = 0.35
					_cancel_move_inputs()
					swipe_gravity.emit(dir)
			else:
				_swipe_flash = 0.35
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
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var s := clampf(float(GameState.settings.get("hud_scale", 1.05)), 0.75, 1.5)
	var opacity := clampf(float(GameState.settings.get("button_opacity", 0.85)), 0.3, 1.0)
	var palette_c := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette_c, "accent")
	var accent2 := UITheme.col(palette_c, "accent2")
	var text_col := UITheme.TEXT_WHITE
	var font := ThemeDB.fallback_font
	var fs := int(16 * s)
	var hide_optional := bool(GameState.settings.get("hide_optional", false))

	# --- directional gravity flash on the screen edge ---
	if _gravity_pulse > 0.0:
		_draw_gravity_flash(vp, accent, accent2, 1.0 - _gravity_pulse / 0.45)

	# --- top-left info panel ---
	var panel_w := (336.0 if not hide_optional else 226.0) * s
	var panel_h := 98.0 * s
	var panel_rect := Rect2(16 * s, 14 * s, panel_w, panel_h)
	var panel_bg := Color(0.045, 0.06, 0.17, 0.78 * maxf(opacity, 0.72))
	draw_style_box(UITheme.style(panel_bg, Color(accent.r, accent.g, accent.b, 0.62), 16, 2), panel_rect)
	# glass bevel + neon corner bracket
	draw_line(panel_rect.position + Vector2(14, 2), panel_rect.position + Vector2(panel_w - 14, 2), Color(1, 1, 1, 0.16), 1.5, true)
	draw_line(panel_rect.position + Vector2(2, 10), panel_rect.position + Vector2(2, panel_h - 10), Color(accent2.r, accent2.g, accent2.b, 0.32), 2.0, true)
	draw_polyline(PackedVector2Array([
		panel_rect.position + Vector2(panel_w - 22, 2), panel_rect.position + Vector2(panel_w - 2, 2),
		panel_rect.position + Vector2(panel_w - 2, panel_h - 18)
	]), Color(accent2.r, accent2.g, accent2.b, 0.55), 1.8, true)
	var hp := robot.hp if robot != null else 3
	var max_hp := robot.max_hp if robot != null else 3
	var heart_r := 11.0 * s
	for i in range(max_hp):
		_draw_heart(Vector2(panel_rect.position.x + 26 * s + i * 30 * s, panel_rect.position.y + 32 * s), heart_r, i < hp, Color("#ff6aa8") if i < hp else Color(1, 1, 1, 0.18))
	# collectible diamond + counter
	var cpos := Vector2(panel_rect.position.x + 34 * s + max_hp * 30 * s, panel_rect.position.y + 31 * s)
	_draw_diamond(cpos, 9.5 * s, accent2)
	var count_txt := "%d / %d" % [collectibles_found, collectibles_total] if collectibles_total > 0 else "0 / 0"
	draw_string(font, cpos + Vector2(17 * s, 6 * s), count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
	# level name
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var level_name := str(level_data.get("name_ru" if is_ru else "name_en", "GRAVION"))
	if level_name.length() > 20:
		level_name = level_name.substr(0, 19) + "…"
	draw_string(font, Vector2(panel_rect.position.x + 18 * s, panel_rect.position.y + 64 * s), level_name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(0.9, 0.94, 1.0, 0.92))
	var cols_line := GameState.txt("Собрано: %d / %d" % [collectibles_found, collectibles_total], "Collected: %d / %d" % [collectibles_found, collectibles_total])
	draw_string(font, Vector2(panel_rect.position.x + 18 * s, panel_rect.position.y + 84 * s), cols_line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(0.7, 0.78, 0.96, 0.82))
	# minimap (optional)
	if not hide_optional:
		var mm := Rect2(panel_rect.position.x + panel_w - 104 * s, panel_rect.position.y + 14 * s, 88 * s, 58 * s)
		draw_rect(mm, Color(0.02, 0.03, 0.10, 0.7), true)
		draw_rect(mm, Color(accent2.r, accent2.g, accent2.b, 0.42), false, 1.4)
		for i in range(1, 8):
			draw_line(Vector2(mm.position.x + mm.size.x * i / 8.0, mm.position.y), Vector2(mm.position.x + mm.size.x * i / 8.0, mm.end.y), Color(1, 1, 1, 0.07), 1.0)
			draw_line(Vector2(mm.position.x, mm.position.y + mm.size.y * i / 6.0), Vector2(mm.end.x, mm.position.y + mm.size.y * i / 6.0), Color(1, 1, 1, 0.07), 1.0)
		if robot != null:
			var ex: Dictionary = level_data.get("exit", {})
			if ex.has("x"):
				var ep := mm.position + Vector2(clampf(float(ex["x"]) / 31.0, 0.0, 1.0) * mm.size.x, clampf(float(ex["y"]) / 17.0, 0.0, 1.0) * mm.size.y)
				draw_circle(ep, 2.8 * s, Color(accent2.r, accent2.g, accent2.b, 0.95))
			if robot.get_parent() is Room:
				var rp := mm.position + Vector2(clampf((robot.position.x / (32.0 * 36.0)), 0.0, 1.0) * mm.size.x, clampf((robot.position.y / (18.0 * 36.0)), 0.0, 1.0) * mm.size.y)
				draw_circle(rp, 3.3 * s, Color("#ffffff"))
		draw_string(font, Vector2(mm.position.x, mm.end.y + 12 * s), GameState.txt("КАРТА", "MAP"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), Color(accent2.r, accent2.g, accent2.b, 0.7))

	# --- top center: gravity compass with cooldown/charge ring + timer ---
	var gdir := gravity_ctrl.direction if gravity_ctrl != null else 0
	var gc := Vector2(vp.x * 0.5, 52 * s)
	var gr := 34.0 * s
	var charge := gravity_ctrl.charge_fraction() if gravity_ctrl != null else 1.0
	var transitioning := gravity_ctrl.transitioning if gravity_ctrl != null else false
	_draw_gravity_indicator(gc, gr, gdir, accent, accent2, charge, transitioning, opacity)
	var ready_txt := GameState.txt("ЗАРЯД", "CHARGE") if charge < 0.999 else GameState.txt("ГОТОВО", "READY")
	var state_col := Color(0.65, 0.72, 0.92, 0.72) if charge < 0.999 else Color(accent2.r, accent2.g, accent2.b, 0.9)
	draw_string(font, Vector2(gc.x + gr + 16 * s, gc.y - 4 * s), GameState.txt("СМЕНА ГРАВИТАЦИИ", "GRAVITY SHIFT"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s), Color(0.85, 0.9, 1.0, 0.86))
	draw_string(font, Vector2(gc.x + gr + 16 * s, gc.y + 13 * s), ready_txt + "  •  " + GameState.txt("СВАЙП", "SWIPE"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), state_col)
	var t_txt := "%02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	draw_string(font, Vector2(gc.x - 40 * s, gc.y + gr + 24 * s), t_txt, HORIZONTAL_ALIGNMENT_CENTER, 80 * s, int(15 * s), Color(0.88, 0.93, 1.0, 0.88))
	if trial_text != "":
		draw_string(font, Vector2(vp.x * 0.5 - 170 * s, gc.y + gr + 44 * s), trial_text, HORIZONTAL_ALIGNMENT_CENTER, 340 * s, int(14 * s), Color("#ffd166"))

	# --- hint panel ---
	if hint_visible:
		var hint_ru := str(level_data.get("hint_ru", ""))
		var hint_en := str(level_data.get("hint_en", ""))
		var hint := hint_ru if is_ru else hint_en
		var hr := Rect2(vp.x * 0.5 - 280 * s, 148 * s, 560 * s, 84 * s)
		draw_style_box(UITheme.style(Color(0.045, 0.06, 0.17, 0.9), Color(accent.r, accent.g, accent.b, 0.6), 14, 2), hr)
		draw_string(font, hr.position + Vector2(20 * s, 27 * s), GameState.txt("ПОДСКАЗКА", "HINT"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), accent2)
		draw_multiline_string(font, hr.position + Vector2(20 * s, 48 * s), hint, HORIZONTAL_ALIGNMENT_LEFT, 520 * s, int(14 * s), 2, text_col)

	# --- large movement pads ---
	_update_arrow_rects()
	_draw_arrow_pad(_left_rect, true, _left_active, accent, accent2, opacity)
	_draw_arrow_pad(_right_rect, false, _right_active, accent, accent2, opacity)

	# --- swipe hint / active gesture trail ---
	if gravity_ctrl != null:
		if not hide_optional:
			_draw_swipe_hint(Vector2(vp.x - 76 * s, vp.y * 0.48), 26 * s, accent2, charge)
		if _swipe_active:
			var d := _swipe_current - _swipe_start
			if d.length() > 4.0:
				var dirn := d.normalized()
				var show_len := minf(d.length(), 120.0 * s)
				draw_line(_swipe_start, _swipe_start + dirn * show_len, Color(accent2.r, accent2.g, accent2.b, 0.75), 5.0, true)
				draw_line(_swipe_start, _swipe_start + dirn * show_len, Color(1, 1, 1, 0.4), 1.6, true)
				draw_circle(_swipe_start, 8.0, Color(accent2.r, accent2.g, accent2.b, 0.65))
				draw_circle(_swipe_start + dirn * show_len, 5.0, Color(1, 1, 1, 0.75))
		if _swipe_flash > 0.0:
			var fk := 1.0 - _swipe_flash / 0.35
			draw_arc(gc, gr + 10 * s + fk * 76 * s, 0.0, TAU, 36, Color(accent2.r, accent2.g, accent2.b, _swipe_flash / 0.35 * 0.9), 2.6, true)

	# --- toast ---
	if toast_text != "":
		var w := minf(460.0 * s, vp.x * 0.56)
		var tr := Rect2(vp.x * 0.5 - w * 0.5, vp.y - 112 * s, w, 46 * s)
		draw_style_box(UITheme.style(Color(0.045, 0.06, 0.17, 0.9), Color(accent2.r, accent2.g, accent2.b, 0.55), 14, 1), tr)
		draw_string(font, Vector2(tr.position.x, tr.position.y + 29 * s), toast_text, HORIZONTAL_ALIGNMENT_CENTER, w, int(16 * s), text_col)

func _draw_gravity_flash(vp: Vector2, accent: Color, accent2: Color, elapsed_ratio: float) -> void:
	var fade := 1.0 - clampf(elapsed_ratio, 0.0, 1.0)
	var d := _gravity_pulse_dir
	if d.length_squared() < 0.01:
		d = Vector2(0, 1)
	d = d.normalized()
	var a := fade * 0.15
	var c_mix := Color(accent.r, accent.g, accent.b, a).lerp(Color(accent2.r, accent2.g, accent2.b, a), 0.55)
	if absf(d.y) >= absf(d.x):
		var bands := 7
		var bh := vp.y * 0.20 / float(bands)
		for i in range(bands):
			var k := 1.0 - float(i) / float(bands)
			var y := (vp.y - bh * float(i + 1)) if d.y > 0.0 else (bh * float(i))
			draw_rect(Rect2(0, y, vp.x, bh + 1.0), Color(c_mix.r, c_mix.g, c_mix.b, c_mix.a * k))
	else:
		var bands2 := 7
		var bw := vp.x * 0.18 / float(bands2)
		for i in range(bands2):
			var k2 := 1.0 - float(i) / float(bands2)
			var x := (vp.x - bw * float(i + 1)) if d.x > 0.0 else (bw * float(i))
			draw_rect(Rect2(x, 0, bw + 1.0, vp.y), Color(c_mix.r, c_mix.g, c_mix.b, c_mix.a * k2))

func _draw_heart(center: Vector2, r: float, filled: bool, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var t := TAU * float(i) / 20.0
		var st := sin(t)
		var x := 16.0 * st * st * st
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(center + Vector2(x, y) * (r / 15.0))
	draw_colored_polygon(pts, color)
	if filled:
		draw_circle(center + Vector2(-r * 0.3, -r * 0.25), r * 0.18, Color(1, 1, 1, 0.55))

func _draw_diamond(center: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r * 0.75, 0), center + Vector2(0, r), center + Vector2(-r * 0.75, 0)]), color)
	draw_line(center + Vector2(0, -r), center + Vector2(0, r), Color(1, 1, 1, 0.6), 1.0)

func _draw_gravity_indicator(center: Vector2, r: float, dir: int, accent: Color, accent2: Color, charge: float, transitioning: bool, opacity: float) -> void:
	# glass disc
	draw_circle(center, r + 10.0, Color(0.03, 0.04, 0.13, 0.55 * maxf(opacity, 0.75)))
	draw_circle(center, r, Color(0.055, 0.075, 0.21, 0.88))
	draw_arc(center, r, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.55), 2.2, true)
	# cooldown / charge ring
	var ring_r := r + 6.0
	draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU, 44, Color(0.25, 0.3, 0.52, 0.5), 5.0, true)
	var clamped_charge := clampf(charge, 0.0, 1.0)
	if clamped_charge > 0.001:
		var ring_col := Color(accent2.r, accent2.g, accent2.b, 0.92) if clamped_charge >= 0.999 else Color(accent.r, accent.g, accent.b, 0.9)
		draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU * clamped_charge, maxi(4, int(44 * clamped_charge)), ring_col, 5.0, true)
	if transitioning:
		var pulse := 0.5 + 0.5 * sin(_t * 28.0)
		draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU, 44, Color(1, 1, 1, 0.25 + 0.35 * pulse), 2.0, true)
	# four directional arrows
	var dirs := [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]
	for i in range(4):
		var d: Vector2 = dirs[i]
		var active := i == dir
		var c := accent2 if active else Color(0.75, 0.82, 1.0, 0.48)
		var tip := center + d * (r * 0.86)
		var base := center + d * (r * 0.38)
		var side := Vector2(-d.y, d.x) * (r * 0.24)
		if active:
			draw_circle(center + d * (r * 0.58), r * 0.30, Color(accent2.r, accent2.g, accent2.b, 0.16))
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), c)
	# central energy orb pulses toward active direction
	var pulse_r := r * (0.16 + 0.02 * sin(_t * 5.0))
	draw_circle(center, pulse_r * 1.9, Color(accent.r, accent.g, accent.b, 0.20))
	draw_circle(center, pulse_r, accent.lerp(Color(1, 1, 1), 0.35))

func _draw_arrow_pad(rect: Rect2, points_left: bool, active: bool, accent: Color, accent2: Color, opacity: float) -> void:
	var c := rect.position + rect.size * 0.5
	var rad := rect.size.x * 0.26
	# active glow halo
	if active:
		draw_style_box(UITheme.style(Color(accent2.r, accent2.g, accent2.b, 0.10), Color(accent2.r, accent2.g, accent2.b, 0.0), int(rad), 0), rect.grow(9.0))
	var bg := Color(0.065, 0.09, 0.26, (0.82 if active else 0.58) * maxf(opacity, 0.5))
	var border := accent2 if active else Color(accent.r, accent.g, accent.b, 0.82)
	var sb := UITheme.style(bg, border, int(rad), 3 if active else 2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 8
	draw_style_box(sb, rect)
	# glass bevel + inner frame + corner brackets
	draw_line(rect.position + Vector2(rect.size.x * 0.18, 3.0), rect.position + Vector2(rect.size.x * 0.82, 3.0), Color(1, 1, 1, 0.20), 2.0, true)
	draw_line(rect.position + Vector2(3.0, rect.size.y * 0.2), rect.position + Vector2(3.0, rect.size.y * 0.8), Color(accent2.r, accent2.g, accent2.b, 0.30 if not active else 0.62), 2.0, true)
	var inner := rect.grow(-rect.size.x * 0.10)
	draw_rect(inner, Color(1, 1, 1, 0.055 if not active else 0.10), false, 1.2)
	draw_polyline(PackedVector2Array([
		rect.position + Vector2(rect.size.x - 3.0, rect.size.y * 0.20),
		rect.position + Vector2(rect.size.x - 3.0, rect.size.y * 0.80),
		rect.position + Vector2(rect.size.x * 0.80, rect.size.y - 3.0)
	]), Color(accent2.r, accent2.g, accent2.b, 0.48 if not active else 0.85), 1.8, true)
	# big chevron arrow with glow/shadow
	var w := rect.size.x * 0.27
	var h := rect.size.y * 0.21
	var arrow_col := Color(1, 1, 1, 0.96) if active else Color(0.86, 0.91, 1.0, 0.88)
	var pts: PackedVector2Array
	if points_left:
		pts = PackedVector2Array([c + Vector2(w * 0.42, -h), c + Vector2(-w * 0.58, 0), c + Vector2(w * 0.42, h)])
	else:
		pts = PackedVector2Array([c + Vector2(-w * 0.42, -h), c + Vector2(w * 0.58, 0), c + Vector2(-w * 0.42, h)])
	var stroke_w := maxf(4.0, rect.size.x * 0.075)
	if active:
		draw_polyline(pts, Color(accent2.r, accent2.g, accent2.b, 0.42), stroke_w + 8.0, true)
	draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.38), stroke_w + 3.0, true)
	draw_polyline(pts, arrow_col, stroke_w, true)
	# tiny directional kick bars inside pad
	var bar_col := Color(accent2.r, accent2.g, accent2.b, 0.72 if active else 0.28)
	var bar_x := rect.position.x + (rect.size.x * 0.20 if points_left else rect.size.x * 0.80)
	if points_left:
		bar_x = rect.position.x + rect.size.x * 0.20
		for i in range(3):
			var by := c.y - rect.size.y * 0.13 + float(i) * rect.size.y * 0.13
			draw_line(Vector2(bar_x + 5.0, by), Vector2(bar_x, by), bar_col, 2.4, true)
	else:
		bar_x = rect.position.x + rect.size.x * 0.80
		for i in range(3):
			var by := c.y - rect.size.y * 0.13 + float(i) * rect.size.y * 0.13
			draw_line(Vector2(bar_x - 5.0, by), Vector2(bar_x, by), bar_col, 2.4, true)

func _draw_swipe_hint(center: Vector2, r: float, color: Color, charge: float) -> void:
	var alpha := 0.38 + 0.08 * sin(_t * 2.4)
	if charge < 0.999:
		alpha *= 0.45
	draw_circle(center, r * 1.28, Color(0.05, 0.07, 0.17, 0.42))
	draw_arc(center, r * 1.28, 0.0, TAU, 28, Color(color.r, color.g, color.b, alpha * 0.65), 1.4, true)
	for dv in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var d: Vector2 = dv
		var tip: Vector2 = center + d * r
		var base: Vector2 = center + d * (r * 0.5)
		var side: Vector2 = Vector2(-d.y, d.x) * (r * 0.22)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(color.r, color.g, color.b, alpha + 0.2))
	draw_circle(center, r * 0.2, Color(color.r, color.g, color.b, alpha + 0.35))
