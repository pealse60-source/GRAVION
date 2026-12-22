class_name HUD
extends Control
## Touch HUD: hearts, collectibles, timer, minimap, arrows and swipe recognition.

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
var _t := 0.0
var _hint_panel_time := 0.0
## Unified pointer table: pointer id -> "left" | "right" | "swipe" | "swipe_done".
## Touch fingers use indices >= 0, mouse uses -1. This keeps touch + emulated mouse
## from fighting each other and allows multi-touch movement + swipe.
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
	UITheme.apply_button(_pause_btn, false, false)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause_btn)
	_hint_btn = Button.new()
	_hint_btn.text = "?"
	_hint_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_button(_hint_btn, false, false)
	_hint_btn.focus_mode = Control.FOCUS_NONE
	_hint_btn.pressed.connect(func() -> void: hint_pressed.emit())
	add_child(_hint_btn)
	collectibles_total = level_data.get("collectibles", []).size()
	_layout()
	get_viewport().size_changed.connect(_layout)

func _layout() -> void:
	if _pause_btn == null:
		return
	var vp := get_viewport_rect().size
	var s := clampf(float(GameState.settings.get("hud_scale", 1.0)), 0.75, 1.5)
	var bs := Vector2(54, 54) * s
	_pause_btn.size = bs
	_pause_btn.position = Vector2(vp.x - bs.x - 16, 16)
	_pause_btn.add_theme_font_size_override("font_size", int(18 * s))
	_hint_btn.size = bs
	_hint_btn.position = Vector2(vp.x - bs.x * 2.0 - 26, 16)
	_hint_btn.add_theme_font_size_override("font_size", int(20 * s))
	_hint_btn.visible = not bool(GameState.settings.get("hide_optional", false))
	_update_arrow_rects()
	queue_redraw()

func _update_arrow_rects() -> void:
	var vp := get_viewport_rect().size
	var s := clampf(float(GameState.settings.get("hud_scale", 1.0)), 0.75, 1.5)
	var a := clampf(84.0 * float(GameState.settings.get("arrows_size", 1.0)) * float(GameState.settings.get("button_size", 1.0)) * s, 52.0, 130.0)
	var gap := 14.0 * s
	var ox := float(GameState.settings.get("button_offset_x", 0.0))
	var oy := float(GameState.settings.get("button_offset_y", 0.0))
	var mode := int(GameState.settings.get("arrows_position", 0))
	var margin := 18.0 * s
	var y := vp.y - a - margin + oy
	var left_x := margin + ox
	var right_x := margin + ox + a + gap
	if mode == 1:
		right_x = vp.x - margin - a + ox
		left_x = right_x - a - gap
	elif mode == 2:
		left_x = margin + ox
		right_x = vp.x - margin - a + ox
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
	if _hint_panel_time > 0.0:
		_hint_panel_time -= delta
		if _hint_panel_time <= 0.0:
			hint_visible = false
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

func _swipe_area_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var area := clampf(float(GameState.settings.get("swipe_area", 0.75)), 0.3, 1.0)
	return Rect2(0, 0, vp.x, vp.y * area)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_input()

func _is_over_button(pos: Vector2) -> bool:
	if _pause_btn != null and is_instance_valid(_pause_btn) and _pause_btn.visible and _pause_btn.get_global_rect().has_point(pos):
		return true
	if _hint_btn != null and is_instance_valid(_hint_btn) and _hint_btn.visible and _hint_btn.get_global_rect().has_point(pos):
		return true
	return false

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
	if _swipe_area_rect().has_point(pos):
		_pointers[index] = "swipe_dup" if _swipe_active else "swipe"
		_pointer_start[index] = pos
		if not _swipe_active:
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
		var min_len := float(GameState.settings.get("swipe_min_length", 46.0))
		var sens := clampf(float(GameState.settings.get("swipe_sensitivity", 1.0)), 0.2, 3.0)
		var threshold := maxf(16.0, min_len / sens)
		if delta.length() >= threshold:
			var dir := 0
			if absf(delta.x) >= absf(delta.y):
				dir = GravityController.Dir.RIGHT if delta.x > 0.0 else GravityController.Dir.LEFT
			else:
				dir = GravityController.Dir.DOWN if delta.y > 0.0 else GravityController.Dir.UP
			_pointers[index] = "swipe_done"
			_swipe_active = false
			_swipe_id = -99
			_swipe_flash = 0.35
			swipe_gravity.emit(dir)
		return true
	return action == "left" or action == "right" or action == "left_dup" or action == "right_dup" or action == "swipe_done" or action == "swipe_dup"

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
	move_changed.emit(axis)

func _draw() -> void:
	var vp := get_viewport_rect().size
	var s := clampf(float(GameState.settings.get("hud_scale", 1.0)), 0.75, 1.5)
	var opacity := clampf(float(GameState.settings.get("button_opacity", 0.8)), 0.3, 1.0)
	var palette_c := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette_c, "accent")
	var accent2 := UITheme.col(palette_c, "accent2")
	var text_col := UITheme.TEXT_WHITE
	var font := ThemeDB.fallback_font
	var fs := int(16 * s)
	# --- top-left info panel ---
	var panel_w := (292.0 if not bool(GameState.settings.get("hide_optional", false)) else 190.0) * s
	var panel_h := 88.0 * s
	var panel_rect := Rect2(16, 14, panel_w, panel_h)
	var pstyle := UITheme.style(Color(0.05, 0.07, 0.17, 0.72 * opacity), Color(accent.r, accent.g, accent.b, 0.5), 14, 2)
	draw_style_box(pstyle, panel_rect)
	var hp := robot.hp if robot != null else 3
	var max_hp := robot.max_hp if robot != null else 3
	for i in range(max_hp):
		_draw_heart(Vector2(38 + i * 26 * s, 38), 9.0 * s, i < hp, Color("#ff6aa8") if i < hp else Color(1, 1, 1, 0.18))
	# collectible diamond + counter
	var cpos := Vector2(38 + max_hp * 26 * s + 16 * s, 36)
	_draw_diamond(cpos, 8.0 * s, accent2)
	var count_txt := "%d / %d" % [collectibles_found, collectibles_total] if collectibles_total > 0 else "0 / 0"
	draw_string(font, cpos + Vector2(14 * s, 5 * s), count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
	# level name
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var level_name := str(level_data.get("name_ru" if is_ru else "name_en", "GRAVION"))
	if level_name.length() > 20:
		level_name = level_name.substr(0, 19) + "…"
	draw_string(font, Vector2(30, 66 * s), level_name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color(0.85, 0.9, 1.0, 0.88))
	var cols_line := GameState.txt("Собрано: %d / %d" % [collectibles_found, collectibles_total], "Collected: %d / %d" % [collectibles_found, collectibles_total])
	draw_string(font, Vector2(30, 85 * s), cols_line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(0.7, 0.78, 0.96, 0.8))
	# minimap (optional)
	if not bool(GameState.settings.get("hide_optional", false)):
		var mm := Rect2(panel_rect.position.x + panel_rect.size.x - 96 * s, 26, 80 * s, 50 * s)
		draw_rect(mm, Color(0.02, 0.03, 0.10, 0.65), true)
		draw_rect(mm, Color(accent2.r, accent2.g, accent2.b, 0.35), false, 1.0)
		for i in range(1, 8):
			draw_line(Vector2(mm.position.x + mm.size.x * i / 8.0, mm.position.y), Vector2(mm.position.x + mm.size.x * i / 8.0, mm.end.y), Color(1, 1, 1, 0.06), 1.0)
			draw_line(Vector2(mm.position.x, mm.position.y + mm.size.y * i / 6.0), Vector2(mm.end.x, mm.position.y + mm.size.y * i / 6.0), Color(1, 1, 1, 0.06), 1.0)
		if robot != null:
			var ps: Dictionary = level_data.get("player_start", {})
			var df := maxf(1.0, float(ps.get("x", 2)))
			var ex: Dictionary = level_data.get("exit", {})
			var exf := maxf(1.0, float(ex.get("x", 29)))
			if ex.has("x"):
				var ep := mm.position + Vector2(clampf(float(ex["x"]) / 31.0, 0.0, 1.0) * mm.size.x, clampf(float(ex["y"]) / 17.0, 0.0, 1.0) * mm.size.y)
				draw_circle(ep, 2.6 * s, Color(accent2.r, accent2.g, accent2.b, 0.9))
			if robot.get_parent() is Room:
				var room: Room = robot.get_parent()
				var rp := mm.position + Vector2(clampf((robot.position.x / (32.0 * 36.0)), 0.0, 1.0) * mm.size.x, clampf((robot.position.y / (18.0 * 36.0)), 0.0, 1.0) * mm.size.y)
				draw_circle(rp, 3.2 * s, Color("#ffffff"))
	# --- top center: gravity indicator + timer ---
	var gdir := gravity_ctrl.direction if gravity_ctrl != null else 0
	var gc := Vector2(vp.x * 0.5, 48 * s)
	_draw_gravity_indicator(gc, 27.0 * s, gdir, accent, accent2)
	var t_txt := "%02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	draw_string(font, Vector2(vp.x * 0.5 - 26, gc.y + 50 * s), t_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(0.85, 0.9, 1.0, 0.85))
	if trial_text != "":
		draw_string(font, Vector2(vp.x * 0.5 - 120, 18), trial_text, HORIZONTAL_ALIGNMENT_CENTER, 240, int(15 * s), Color("#ffd166"))
	# --- hint panel ---
	if hint_visible:
		var hint_ru := str(level_data.get("hint_ru", ""))
		var hint_en := str(level_data.get("hint_en", ""))
		var hint := hint_ru if is_ru else hint_en
		var hr := Rect2(vp.x * 0.5 - 270, 104 * s, 540, 78)
		draw_style_box(UITheme.style(Color(0.05, 0.07, 0.17, 0.86), Color(accent.r, accent.g, accent.b, 0.55), 12, 2), hr)
		draw_string(font, hr.position + Vector2(18, 28), GameState.txt("ПОДСКАЗКА", "HINT"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), accent2)
		draw_multiline_string(font, hr.position + Vector2(18, 48), hint, HORIZONTAL_ALIGNMENT_LEFT, 504, int(14 * s), 2, text_col)
	# --- arrow pads ---
	_update_arrow_rects()
	_draw_arrow_pad(_left_rect, true, _left_active, accent, accent2, opacity)
	_draw_arrow_pad(_right_rect, false, _right_active, accent, accent2, opacity)
	# swipe prompt in right center
	if gravity_ctrl != null:
		var swipe_hint_pos := Vector2(vp.x - 78 * s, vp.y * 0.5)
		_draw_swipe_hint(swipe_hint_pos, 24 * s, accent2)
		if _swipe_active:
			var d := _swipe_current - _swipe_start
			if d.length() > 4.0:
				draw_line(_swipe_start, _swipe_start + d.normalized() * minf(d.length(), 90.0), Color(accent2.r, accent2.g, accent2.b, 0.75), 4.0)
				draw_circle(_swipe_start, 6.0, Color(accent2.r, accent2.g, accent2.b, 0.6))
		if _swipe_flash > 0.0:
			draw_arc(gc, 32.0 * s + (0.35 - _swipe_flash) * 60.0, 0, TAU, 28, Color(accent2.r, accent2.g, accent2.b, _swipe_flash * 1.4), 2.0)
	# toast
	if toast_text != "":
		var w := 420.0
		var tr := Rect2(vp.x * 0.5 - w * 0.5, vp.y - 120 * s, w, 44)
		draw_style_box(UITheme.style(Color(0.05, 0.07, 0.17, 0.86), Color(accent2.r, accent2.g, accent2.b, 0.5), 12, 1), tr)
		draw_string(font, Vector2(tr.position.x, tr.position.y + 28), toast_text, HORIZONTAL_ALIGNMENT_CENTER, w, int(16 * s), text_col)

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

func _draw_gravity_indicator(center: Vector2, r: float, dir: int, accent: Color, accent2: Color) -> void:
	draw_circle(center, r, Color(0.05, 0.07, 0.17, 0.68))
	draw_arc(center, r, 0, TAU, 30, Color(accent.r, accent.g, accent.b, 0.6), 2.0)
	var dirs := [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]
	for i in range(4):
		var d: Vector2 = dirs[i]
		var active := i == dir
		var c := accent2 if active else Color(0.8, 0.86, 1.0, 0.55)
		var tip := center + d * (r - 4.0)
		var base := center + d * (r * 0.45)
		var side := Vector2(-d.y, d.x) * (r * 0.22)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), c)
		if active:
			draw_circle(center, r * 0.2, c)
	draw_circle(center, r * 0.16, accent)

func _draw_arrow_pad(rect: Rect2, points_left: bool, active: bool, accent: Color, accent2: Color, opacity: float) -> void:
	var bg := Color(0.14, 0.18, 0.42, (0.9 if active else 0.62) * opacity)
	var border := accent2 if active else Color(accent.r, accent.g, accent.b, 0.75)
	var style := UITheme.style(bg, border, 18, 2 if not active else 3)
	draw_style_box(style, rect)
	var c := rect.position + rect.size * 0.5
	var w := rect.size.x * 0.30
	var h := rect.size.y * 0.22
	var col := Color(1, 1, 1, 0.95) if active else Color(0.85, 0.9, 1.0, 0.85)
	if points_left:
		draw_polyline(PackedVector2Array([c + Vector2(w * 0.4, -h), c + Vector2(-w * 0.6, 0), c + Vector2(w * 0.4, h)]), col, maxf(3.0, rect.size.x * 0.055), true)
	else:
		draw_polyline(PackedVector2Array([c + Vector2(-w * 0.4, -h), c + Vector2(w * 0.6, 0), c + Vector2(-w * 0.4, h)]), col, maxf(3.0, rect.size.x * 0.055), true)

func _draw_swipe_hint(center: Vector2, r: float, color: Color) -> void:
	draw_circle(center, r * 1.25, Color(0.05, 0.07, 0.17, 0.45))
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var tip: Vector2 = center + d * r
		var base: Vector2 = center + d * (r * 0.5)
		var side := Vector2(-d.y, d.x) * (r * 0.22)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(color.r, color.g, color.b, 0.55))
	draw_circle(center, r * 0.2, Color(color.r, color.g, color.b, 0.75))
