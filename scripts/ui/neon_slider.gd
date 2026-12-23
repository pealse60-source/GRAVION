class_name NeonSlider
extends Control
## Custom modern slider: thin glass track, glowing fill and knob, touch + mouse drag.

signal value_changed(value: float)

var min_value := 0.0
var max_value := 1.0
var step := 0.05
var value := 0.0
var accent := Color("#7b5cff")
var accent2 := Color("#39d5ff")
var _dragging := false
var _hovered := false
var _hover := 0.0
var _t := 0.0
var _touch_index := -99
var _base_sb: StyleBoxFlat = null
var _fill_sb: StyleBoxFlat = null
var _anim_timer: Timer = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(260.0, 38.0)
	if not mouse_entered.is_connected(_on_enter):
		mouse_entered.connect(_on_enter)
	if not mouse_exited.is_connected(_on_exit):
		mouse_exited.connect(_on_exit)
	if not focus_entered.is_connected(_on_focus):
		focus_entered.connect(_on_focus)
	if not focus_exited.is_connected(_on_focus):
		focus_exited.connect(_on_focus)
	_anim_timer = Timer.new()
	_anim_timer.one_shot = false
	_anim_timer.wait_time = 0.066
	_anim_timer.timeout.connect(_on_anim_tick)
	add_child(_anim_timer)

func _on_enter() -> void:
	_hovered = true
	Audio.play_sfx("sfx_ui_hover", 0.9)
	_start_anim()
	queue_redraw()

func _on_exit() -> void:
	_hovered = false
	_start_anim()
	queue_redraw()

func _on_focus() -> void:
	_start_anim()
	queue_redraw()

func set_value_silent(v: float) -> void:
	var nv := clampf(v, min_value, max_value)
	if absf(nv - value) > 0.000001:
		value = nv
		queue_redraw()

func _want_anim() -> bool:
	var target := 1.0 if (_hovered or _dragging or has_focus()) else 0.0
	return absf(_hover - target) > 0.0004

func _start_anim() -> void:
	if _anim_timer != null and _want_anim() and _anim_timer.is_stopped():
		_anim_timer.start()

func _on_anim_tick() -> void:
	if _anim_timer == null:
		return
	var dt := _anim_timer.wait_time
	_t += dt
	var prev := _hover
	_hover = move_toward(_hover, 1.0 if (_hovered or _dragging or has_focus()) else 0.0, dt * 9.0)
	if absf(_hover - prev) > 0.0004:
		queue_redraw()
	if not _want_anim():
		_anim_timer.stop()

func _ratio() -> float:
	if absf(max_value - min_value) < 0.00001:
		return 0.0
	return clampf((value - min_value) / (max_value - min_value), 0.0, 1.0)

func _local_x(pos: Vector2) -> float:
	# ScreenTouch/ScreenDrag positions are in viewport space in _gui_input; convert to local.
	return (get_global_transform_with_canvas().affine_inverse() * pos).x

func _set_from_x(x: float) -> void:
	var pad := 14.0
	var usable := maxf(1.0, size.x - pad * 2.0)
	var ratio := clampf((x - pad) / usable, 0.0, 1.0)
	var raw := min_value + ratio * (max_value - min_value)
	var next := raw
	if step > 0.0:
		next = round(raw / step) * step
	next = clampf(next, min_value, max_value)
	if absf(next - value) > 0.000001:
		value = next
		queue_redraw()
		value_changed.emit(value)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				Audio.play_sfx("sfx_ui_press", 0.92)
				_set_from_x(mb.position.x)
				grab_focus()
				_start_anim()
			else:
				_dragging = false
				_start_anim()
			accept_event()
	elif event is InputEventMouseMotion:
		if _dragging:
			_set_from_x((event as InputEventMouseMotion).position.x)
			accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_index = st.index
			_dragging = true
			Audio.play_sfx("sfx_ui_press", 0.92)
			_set_from_x(_local_x(st.position))
			_start_anim()
		elif st.index == _touch_index or _touch_index == -99:
			_touch_index = -99
			_dragging = false
			_start_anim()
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _dragging and (sd.index == _touch_index or _touch_index == -99):
			_set_from_x(_local_x(sd.position))
			accept_event()
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and (ke.keycode == KEY_LEFT or ke.keycode == KEY_RIGHT):
			var d := step if step > 0.0 else (max_value - min_value) * 0.05
			if ke.keycode == KEY_LEFT:
				d = -d
			var nv := clampf(value + d, min_value, max_value)
			if absf(nv - value) > 0.000001:
				value = nv
				value_changed.emit(value)
			accept_event()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 20.0 or h < 10.0:
		return
	var cy := h * 0.5
	var pad := 14.0
	var track_h := 6.0
	var track := Rect2(pad, cy - track_h * 0.5, w - pad * 2.0, track_h)
	# track base
	var base: StyleBoxFlat = _base_sb if _base_sb != null else StyleBoxFlat.new()
	_base_sb = base
	base.bg_color = Color(0.055, 0.085, 0.22, 0.90)
	base.border_color = Color(0.35, 0.50, 0.90, 0.28)
	base.set_border_width_all(1)
	base.set_corner_radius_all(4)
	draw_style_box(base, track)
	var ratio := _ratio()
	var kx := pad + ratio * (w - pad * 2.0)
	# filled part
	if ratio > 0.002:
		var fill_r := Rect2(pad, cy - track_h * 0.5, maxf(track_h, kx - pad), track_h)
		var fill_sb: StyleBoxFlat = _fill_sb if _fill_sb != null else StyleBoxFlat.new()
		_fill_sb = fill_sb
		fill_sb.bg_color = accent.lerp(accent2, 0.55)
		fill_sb.set_corner_radius_all(4)
		fill_sb.shadow_color = Color(accent2.r, accent2.g, accent2.b, 0.28 + 0.16 * _hover)
		fill_sb.shadow_size = 6
		draw_style_box(fill_sb, fill_r)
	# subtle glow under knob
	var kr := 9.0 + 1.0 * _hover
	if _hover > 0.01 or _dragging:
		for gi in range(3):
			draw_circle(Vector2(kx, cy), kr + 4.0 + float(gi) * 4.0, Color(accent2.r, accent2.g, accent2.b, (0.07 + 0.05 * _hover) / float(gi + 1)))
	# knob
	draw_circle(Vector2(kx, cy), kr + 2.2, Color(0.48, 0.66, 1.0, 0.55))
	draw_circle(Vector2(kx, cy), kr, Color(0.10, 0.16, 0.38, 0.98))
	draw_arc(Vector2(kx, cy), kr - 1.0, 0.0, TAU, 24, Color(accent2.r, accent2.g, accent2.b, 0.92), 2.0, false)
	var inner_r := 3.2 + 0.6 * _hover
	draw_circle(Vector2(kx, cy), inner_r + 2.0, Color(accent2.r, accent2.g, accent2.b, 0.30))
	draw_circle(Vector2(kx, cy), inner_r, Color(0.93, 0.98, 1.0, 0.98))
	# tiny end ticks
	draw_line(Vector2(pad, cy - 7.0), Vector2(pad, cy - 4.0), Color(0.60, 0.74, 1.0, 0.30), 1.0, false)
	draw_line(Vector2(w - pad, cy - 7.0), Vector2(w - pad, cy - 4.0), Color(0.60, 0.74, 1.0, 0.30), 1.0, false)
