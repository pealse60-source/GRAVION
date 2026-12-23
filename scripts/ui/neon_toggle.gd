class_name NeonToggle
extends Control
## Custom glass toggle switch with glowing knob.

signal toggled(on: bool)

var button_pressed := false
var accent := Color("#7b5cff")
var accent2 := Color("#39d5ff")
var _anim := 0.0
var _hovered := false
var _hover := 0.0
var _last_fire_ms := -100000
var _sb: StyleBoxFlat = null
var _anim_timer: Timer = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(64.0, 34.0)
	_anim = 1.0 if button_pressed else 0.0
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
	_anim_timer.wait_time = 0.05
	_anim_timer.timeout.connect(_on_anim_tick)
	add_child(_anim_timer)

func _on_enter() -> void:
	_hovered = true
	Audio.play_sfx("sfx_ui_hover", 0.95)
	_start_anim()
	queue_redraw()

func _on_exit() -> void:
	_hovered = false
	_start_anim()
	queue_redraw()

func _on_focus() -> void:
	_start_anim()
	queue_redraw()

func set_pressed_silent(on: bool) -> void:
	button_pressed = on
	_anim = 1.0 if on else 0.0
	queue_redraw()

func _want_anim() -> bool:
	return absf(_anim - (1.0 if button_pressed else 0.0)) > 0.0004 \
		or absf(_hover - (1.0 if (_hovered or has_focus()) else 0.0)) > 0.0004

func _start_anim() -> void:
	if _anim_timer != null and _want_anim() and _anim_timer.is_stopped():
		_anim_timer.start()

func _on_anim_tick() -> void:
	if _anim_timer == null:
		return
	var dt := _anim_timer.wait_time
	var prev_anim := _anim
	var prev_hover := _hover
	_anim = move_toward(_anim, 1.0 if button_pressed else 0.0, dt * 9.0)
	_hover = move_toward(_hover, 1.0 if (_hovered or has_focus()) else 0.0, dt * 9.0)
	if absf(_anim - prev_anim) > 0.0004 or absf(_hover - prev_hover) > 0.0004:
		queue_redraw()
	if not _want_anim():
		_anim_timer.stop()

func _toggle() -> void:
	Audio.play_sfx("sfx_ui_press", 1.0)
	button_pressed = not button_pressed
	_start_anim()
	queue_redraw()
	toggled.emit(button_pressed)

func _gui_input(event: InputEvent) -> void:
	var fire := false
	var now := Time.get_ticks_msec()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			fire = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			fire = true
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER):
			fire = true
	if fire:
		# Android/editor may emulate a mouse press from the same touch: keep one toggle per tap.
		if now - _last_fire_ms < 180:
			accept_event()
			return
		_last_fire_ms = now
		_toggle()
		grab_focus()
		accept_event()
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		accept_event()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 12.0 or h < 8.0:
		return
	var rad := h * 0.5
	var track := Rect2(0.0, 0.0, w, h)
	var off_col := Color(0.055, 0.085, 0.22, 0.88)
	var on_col := Color(0.16, 0.18, 0.56, 0.94).lerp(accent2.darkened(0.35), 0.35)
	var fill := off_col.lerp(on_col, _anim)
	var border := Color(0.42, 0.56, 0.94, 0.36).lerp(Color(accent2.r, accent2.g, accent2.b, 0.85), _anim)
	border = border.lerp(Color(0.80, 0.94, 1.0, 0.90), _hover * 0.35)
	if _anim > 0.01:
		for gi in range(2):
			draw_circle(Vector2(w - rad, h * 0.5), rad + 4.0 + float(gi) * 5.0, Color(accent2.r, accent2.g, accent2.b, 0.07 * _anim))
	var sb: StyleBoxFlat = _sb if _sb != null else StyleBoxFlat.new()
	_sb = sb
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(ceil(rad)))
	sb.anti_aliasing = false
	draw_style_box(sb, track)
	var knob_x := lerpf(rad + 1.0, w - rad - 1.0, _anim)
	var kr := rad - 5.0 + _hover * 0.6
	draw_circle(Vector2(knob_x, h * 0.5), kr + 2.0, Color(0.0, 0.01, 0.06, 0.35))
	draw_circle(Vector2(knob_x, h * 0.5), kr, Color(0.72, 0.84, 1.0, 0.82).lerp(Color(0.93, 0.99, 1.0, 0.99), _anim))
	draw_circle(Vector2(knob_x, h * 0.5), kr * 0.42, Color(accent2.r, accent2.g, accent2.b, 0.25 + 0.60 * _anim))
