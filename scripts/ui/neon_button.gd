class_name NeonButton
extends Button
## Custom glass/neon button drawn procedurally. No default Godot styles.
## Variants: "glass", "primary", "danger", "ghost".

var label_text := ""
var variant := "glass"
var accent := Color("#7b5cff")
var accent2 := Color("#39d5ff")
var font_size := 18
var icon_kind := ""
var show_chevron := false
var align_left := false
var _hover := 0.0
var _hovered := false
var _held := false
var _t := 0.0
var _anim_timer: Timer = null

func _ready() -> void:
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if not mouse_entered.is_connected(_on_enter):
		mouse_entered.connect(_on_enter)
	if not mouse_exited.is_connected(_on_exit):
		mouse_exited.connect(_on_exit)
	if not button_down.is_connected(_on_down):
		button_down.connect(_on_down)
	if not button_up.is_connected(_on_up):
		button_up.connect(_on_up)
	if not focus_entered.is_connected(_on_focus):
		focus_entered.connect(_on_focus)
	if not focus_exited.is_connected(_on_focus):
		focus_exited.connect(_on_focus)
	if not pressed.is_connected(_on_pressed_sfx):
		pressed.connect(_on_pressed_sfx)
	_anim_timer = Timer.new()
	_anim_timer.one_shot = false
	_anim_timer.wait_time = 0.066
	_anim_timer.timeout.connect(_on_anim_tick)
	add_child(_anim_timer)
	_start_anim()

func _on_pressed_sfx() -> void:
	if icon_kind == "back":
		Audio.play_sfx("sfx_ui_back", 1.0)

func _on_enter() -> void:
	if not disabled:
		Audio.play_sfx("sfx_ui_hover", 1.0)
	_hovered = true
	_start_anim()
	queue_redraw()

func _on_exit() -> void:
	_hovered = false
	_held = false
	_start_anim()
	queue_redraw()

func _on_down() -> void:
	if not disabled:
		Audio.play_sfx("sfx_ui_press", 1.0)
	_held = true
	queue_redraw()

func _on_up() -> void:
	_held = false
	queue_redraw()

func _on_focus() -> void:
	_start_anim()
	queue_redraw()

func set_variant(v: String) -> void:
	if variant != v:
		variant = v
		_start_anim()
		queue_redraw()

func set_label(txt: String) -> void:
	label_text = txt
	queue_redraw()

func _want_anim() -> bool:
	var target := 1.0 if ((_hovered or has_focus()) and not disabled) else 0.0
	if absf(_hover - target) > 0.0004:
		return true
	return variant == "primary" and not disabled and GameState.fx_extra_enabled()

func _start_anim() -> void:
	if _anim_timer != null and _want_anim() and _anim_timer.is_stopped():
		_anim_timer.start()

func _on_anim_tick() -> void:
	if _anim_timer == null:
		return
	var dt := _anim_timer.wait_time
	_t += dt
	var active := (_hovered or has_focus()) and not disabled
	var target := 1.0 if active else 0.0
	var prev := _hover
	_hover = move_toward(_hover, target, dt * 8.0)
	var pulse_on := variant == "primary" and not disabled and GameState.fx_extra_enabled()
	if absf(_hover - prev) > 0.0004 or (pulse_on and absf(_hover - target) <= 0.0004):
		queue_redraw()
	if not _want_anim():
		_anim_timer.stop()

func _round_pts(r: Rect2, rad: float) -> PackedVector2Array:
	var rr := maxf(0.0, minf(rad, minf(r.size.x, r.size.y) * 0.5))
	if rr <= 0.01:
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var pts := PackedVector2Array()
	var cc_list: Array[Vector2] = [
		Vector2(r.end.x - rr, r.position.y + rr),
		Vector2(r.end.x - rr, r.end.y - rr),
		Vector2(r.position.x + rr, r.end.y - rr),
		Vector2(r.position.x + rr, r.position.y + rr),
	]
	var a0_list: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
	for ci in range(4):
		var cc: Vector2 = cc_list[ci]
		var a0: float = a0_list[ci]
		for k in range(5):
			var ang: float = a0 + (PI * 0.5) * float(k) / 4.0
			pts.append(cc + Vector2(cos(ang), sin(ang)) * rr)
	return pts

func _draw_icon(c: Vector2, r: float, fg: Color, neon: Color) -> void:
	match icon_kind:
		"back":
			draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.28, -r * 0.55), c + Vector2(-r * 0.32, 0.0), c + Vector2(r * 0.28, r * 0.55)
			]), fg, maxf(2.2, r * 0.22), false)
		"reset":
			draw_arc(c, r * 0.62, -PI * 0.85, PI * 0.55, 18, fg, maxf(2.0, r * 0.18), false)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.22, -r * 0.86), c + Vector2(r * 0.72, -r * 0.42), c + Vector2(r * 0.10, -r * 0.30)
			]), fg)
		"play":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.42, -r * 0.62), c + Vector2(r * 0.62, 0.0), c + Vector2(-r * 0.42, r * 0.62)
			]), fg)
		"check":
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.55, 0.0), c + Vector2(-r * 0.10, r * 0.45), c + Vector2(r * 0.62, -r * 0.45)
			]), fg, maxf(2.0, r * 0.20), false)
		_:
			draw_circle(c, r * 0.32, fg)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 8.0 or h < 8.0:
		return
	var font := ThemeDB.fallback_font
	var live := 1.0 if not disabled else 0.40
	var hv := _hover * live
	var press_off := 1.5 if _held and not disabled else 0.0
	var rad := minf(h * 0.34, 18.0)
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)

	var fill := Color(0.055, 0.085, 0.21, 0.72)
	var border := Color(accent.r, accent.g, accent.b, 0.30)
	var text_col := Color(0.86, 0.92, 1.0, 0.94)
	var glow_col := accent
	var glow_amt := 0.0
	match variant:
		"primary":
			fill = Color(0.17, 0.12, 0.52, 0.92).lerp(Color(0.12, 0.23, 0.60, 0.95), pulse * 0.35)
			border = Color(0.58, 0.86, 1.0, 0.72 + 0.14 * pulse)
			text_col = Color(1.0, 0.995, 1.0, 0.98)
			glow_col = accent2
			glow_amt = 0.11 + 0.05 * pulse
		"danger":
			fill = Color(0.22, 0.065, 0.17, 0.86)
			border = Color(UITheme.DANGER.r, UITheme.DANGER.g, UITheme.DANGER.b, 0.60)
			text_col = Color(1.0, 0.88, 0.93, 0.96)
			glow_col = UITheme.DANGER
			glow_amt = 0.04
		"ghost":
			fill = Color(0.05, 0.08, 0.20, 0.10)
			border = Color(accent.r, accent.g, accent.b, 0.14)
			text_col = Color(0.84, 0.91, 1.0, 0.92)
		_:
			pass
	if not disabled:
		fill = fill.lerp(Color(0.11, 0.17, 0.42, 0.86), hv * 0.75)
		border = border.lerp(Color(accent2.r, accent2.g, accent2.b, 0.88), hv * 0.65)
		text_col = text_col.lerp(Color(1, 1, 1, 1), hv * 0.45)
		glow_amt = maxf(glow_amt, 0.05 + 0.10 * hv)
	else:
		fill = Color(0.035, 0.050, 0.125, 0.52)
		border = Color(0.40, 0.50, 0.76, 0.20)
		text_col = Color(0.55, 0.64, 0.86, 0.46)
	var box := Rect2(0.0, press_off, w, h)

	# soft outer glow (no heavy plate)
	if not disabled and glow_amt > 0.01:
		for gi in range(2, -1, -1):
			var grow := 2.0 + float(gi) * 3.0
			var ga := glow_amt * (0.46 - float(gi) * 0.10)
			draw_colored_polygon(_round_pts(Rect2(box.position - Vector2(grow, grow), box.size + Vector2(grow, grow) * 2.0), rad + grow), Color(glow_col.r, glow_col.g, glow_col.b, ga * 0.35))
	# glass body
	draw_colored_polygon(_round_pts(box, rad), fill)
	# top sheen
	var sheen := Rect2(box.position + Vector2(3.0, 2.0), Vector2(w - 6.0, h * 0.44))
	draw_colored_polygon(_round_pts(sheen, maxf(2.0, rad - 2.0)), Color(0.62, 0.82, 1.0, (0.045 if not disabled else 0.015) + 0.04 * hv))
	# thin border
	var outline := _round_pts(box, rad)
	outline.append(outline[0])
	draw_polyline(outline, border, 1.5, false)
	# left accent marker (minimal line, not a frame)
	if variant != "ghost" or hv > 0.05:
		var bar_x := box.position.x + 8.0
		var bar_h := h * lerpf(0.34, 0.58, hv)
		if variant == "primary" and not disabled:
			bar_h = maxf(bar_h, h * 0.58)
		var bar_col := Color(accent2.r, accent2.g, accent2.b, (0.34 + 0.56 * hv) * live)
		if variant == "danger":
			bar_col = Color(UITheme.DANGER.r, UITheme.DANGER.g, UITheme.DANGER.b, (0.42 + 0.48 * hv) * live)
		elif variant == "primary" and not disabled:
			bar_col = Color(0.72, 0.94, 1.0, 0.78 + 0.20 * pulse)
		draw_line(Vector2(bar_x, box.position.y + (h - bar_h) * 0.5), Vector2(bar_x, box.position.y + (h + bar_h) * 0.5), bar_col, 2.6, false)

	# text layout
	var fs := font_size
	var txt := label_text
	var tx := box.position.x
	var max_tw := w - 28.0
	if icon_kind != "":
		var ir := minf(h * 0.24, 14.0)
		var ic_c := Vector2(box.position.x + h * 0.42, box.position.y + h * 0.5)
		var ic_col := text_col
		if not disabled and (variant == "primary" or hv > 0.1):
			ic_col = Color(0.75, 0.94, 1.0, 0.95)
		_draw_icon(ic_c, ir, ic_col, accent2)
		tx = box.position.x + h * 0.78 + hv * 2.0
		max_tw = w - (h * 0.78) - (h * 0.46 if show_chevron else 18.0)
	elif align_left:
		tx = box.position.x + 20.0 + hv * 3.0
		max_tw = w - 40.0 - (22.0 if show_chevron else 0.0)
	else:
		tx = box.position.x + (hv * 2.0)
		max_tw = w - 24.0
	if max_tw < 12.0:
		max_tw = 12.0
	var est := float(txt.length()) * float(fs) * 0.58
	if est > max_tw and est > 0.0:
		fs = maxi(11, int(float(fs) * max_tw / est))
	var ty := box.position.y + h * 0.5 + float(fs) * 0.36
	if icon_kind != "" or align_left:
		draw_string(font, Vector2(tx + 1.0, ty + 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.0, 0.0, 0.03, 0.55))
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
	else:
		draw_string(font, Vector2(tx + 1.0, ty + 1.5), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 4.0, fs, Color(0.0, 0.0, 0.03, 0.55))
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 4.0, fs, text_col)

	if show_chevron and not disabled:
		var cx := box.position.x + w - 18.0 + hv * 2.0
		var cy := box.position.y + h * 0.5
		var cc := Color(accent2.r, accent2.g, accent2.b, 0.38 + 0.52 * live * hv + (0.20 if variant == "primary" else 0.0))
		draw_polyline(PackedVector2Array([
			Vector2(cx - 4.0, cy - 5.0), Vector2(cx + 1.5, cy), Vector2(cx - 4.0, cy + 5.0)
		]), cc, 1.8, false)
