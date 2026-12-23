class_name NeonCard
extends Button
## Glass level/selection card with tag chip, title, status lines and hover glow.

var tag := ""
var title := ""
var lines: Array = []
var accent := Color("#7b5cff")
var accent2 := Color("#39d5ff")
var completed := false
var boss := false
var locked := false
var _hover := 0.0
var _hovered := false
var _held := false
var _t := 0.0
var _anim_timer: Timer = null
var _tag_sb: StyleBoxFlat = null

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
	disabled = locked
	_anim_timer = Timer.new()
	_anim_timer.one_shot = false
	_anim_timer.wait_time = 0.083
	_anim_timer.timeout.connect(_on_anim_tick)
	add_child(_anim_timer)
	_start_anim()

func _on_enter() -> void:
	_hovered = true
	if not disabled:
		Audio.play_sfx("sfx_ui_hover", 0.95)
	_start_anim()
	queue_redraw()

func _on_exit() -> void:
	_hovered = false
	_held = false
	_start_anim()
	queue_redraw()

func _on_down() -> void:
	_held = true
	if not disabled:
		Audio.play_sfx("sfx_ui_press", 1.0)
	queue_redraw()

func _on_up() -> void:
	_held = false
	queue_redraw()

func _on_focus() -> void:
	_start_anim()
	queue_redraw()

func _want_anim() -> bool:
	var target := 1.0 if ((_hovered or has_focus()) and not disabled) else 0.0
	if absf(_hover - target) > 0.0004:
		return true
	return boss and not disabled and GameState.fx_ambient_enabled()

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
	_hover = move_toward(_hover, target, dt * 9.0)
	var pulse_on := boss and not disabled and GameState.fx_ambient_enabled()
	if absf(_hover - prev) > 0.0004 or (pulse_on and absf(_hover - target) <= 0.0004):
		queue_redraw()
	if not _want_anim():
		_anim_timer.stop()

func _round_pts(r: Rect2, rad: float) -> PackedVector2Array:
	var rr := maxf(0.0, minf(rad, minf(r.size.x, r.size.y) * 0.5))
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

func _fit(txt: String, fs: int, max_w: float) -> int:
	var est := float(txt.length()) * float(fs) * 0.58
	if est > max_w and est > 0.0:
		return maxi(9, int(float(fs) * max_w / est))
	return fs

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 20.0 or h < 20.0:
		return
	var font := ThemeDB.fallback_font
	var hv := _hover if not disabled else 0.0
	var press_off := 1.5 if _held and not disabled else 0.0
	var pulse := 0.5 + 0.5 * sin(_t * 2.4)
	var rad := 14.0
	var box := Rect2(0.0, press_off, w, h)
	var edge_col := accent2
	if boss:
		edge_col = Color("#c08cff")
	elif completed:
		edge_col = Color("#6fe8ff")
	# outer hover glow
	if hv > 0.02 or completed or boss:
		var gcol := edge_col if (completed or boss) else accent2
		var ga := 0.05 + 0.08 * hv + (0.03 * pulse if boss else 0.0)
		for gi in range(2, -1, -1):
			var grow := 2.0 + float(gi) * 3.0
			draw_colored_polygon(_round_pts(Rect2(box.position - Vector2(grow, grow), box.size + Vector2(grow, grow) * 2.0), rad + grow), Color(gcol.r, gcol.g, gcol.b, ga * (0.42 - float(gi) * 0.10)))
	var fill := Color(0.045, 0.070, 0.185, 0.72)
	if completed:
		fill = Color(0.060, 0.105, 0.255, 0.80)
	if locked:
		fill = Color(0.035, 0.050, 0.125, 0.50)
	if not disabled:
		fill = fill.lerp(Color(0.10, 0.16, 0.40, 0.88), hv * 0.75)
	draw_colored_polygon(_round_pts(box, rad), fill)
	# top sheen
	draw_colored_polygon(_round_pts(Rect2(box.position + Vector2(3.0, 2.0), Vector2(w - 6.0, h * 0.42)), rad - 2.0), Color(0.62, 0.82, 1.0, 0.045 + 0.04 * hv))
	# border
	var border := Color(accent.r, accent.g, accent.b, 0.30)
	if completed:
		border = Color(accent2.r, accent2.g, accent2.b, 0.55)
	if boss:
		border = Color(0.78, 0.55, 1.0, 0.62)
	if locked:
		border = Color(0.36, 0.46, 0.72, 0.18)
	border = border.lerp(Color(edge_col.r, edge_col.g, edge_col.b, 0.90), hv * 0.85)
	var outline := _round_pts(box, rad)
	outline.append(outline[0])
	draw_polyline(outline, border, 1.4, false)
	# left accent vertical line
	if not locked:
		var bar_h := h * lerpf(0.36, 0.64, hv)
		draw_line(Vector2(box.position.x + 7.0, box.position.y + (h - bar_h) * 0.5), Vector2(box.position.x + 7.0, box.position.y + (h + bar_h) * 0.5), Color(edge_col.r, edge_col.g, edge_col.b, 0.42 + 0.50 * hv), 2.4, false)

	# tag chip
	var tag_fs := 11
	var tag_w := maxf(30.0, float(tag.length()) * 7.2 + 16.0)
	var tag_rect := Rect2(box.position.x + 16.0, box.position.y + 11.0, tag_w, 19.0)
	var tag_sb: StyleBoxFlat = _tag_sb if _tag_sb != null else StyleBoxFlat.new()
	_tag_sb = tag_sb
	var tag_shift := violet_shift(tag_rect.position.x)
	tag_sb.bg_color = Color(tag_shift.r, tag_shift.g, tag_shift.b, 0.20 if not locked else 0.10)
	tag_sb.border_color = Color(tag_shift.r, tag_shift.g, tag_shift.b, 0.50 if not locked else 0.20)
	tag_sb.set_border_width_all(1)
	tag_sb.set_corner_radius_all(6)
	draw_style_box(tag_sb, tag_rect)
	var tag_col := Color(0.80, 0.93, 1.0, 0.92) if not locked else Color(0.55, 0.64, 0.82, 0.45)
	draw_string(font, Vector2(tag_rect.position.x, tag_rect.position.y + 14.0), tag, HORIZONTAL_ALIGNMENT_CENTER, tag_rect.size.x, tag_fs, tag_col)
	if completed:
		var cc := Vector2(box.end.x - 20.0, box.position.y + 20.0)
		draw_circle(cc, 9.0, Color(0.25, 0.85, 0.85, 0.18))
		draw_arc(cc, 8.0, 0.0, TAU, 20, Color(accent2.r, accent2.g, accent2.b, 0.75), 1.4, false)
		draw_polyline(PackedVector2Array([cc + Vector2(-3.4, 0.2), cc + Vector2(-0.8, 2.8), cc + Vector2(3.6, -2.6)]), Color(0.85, 0.98, 1.0, 0.95), 1.8, false)
	elif locked:
		var lc := Color(0.55, 0.64, 0.85, 0.38)
		var lc_p := Vector2(box.end.x - 20.0, box.position.y + 21.0)
		draw_arc(lc_p + Vector2(0.0, -2.0), 4.0, PI, TAU, 10, lc, 1.6, false)
		draw_rect(Rect2(lc_p + Vector2(-5.5, -2.0), Vector2(11.0, 8.5)), lc, false, 1.6, false)

	# title
	var inner_l := box.position.x + 16.0 + hv * 2.0
	var inner_w := box.size.x - 54.0
	if tag != "":
		var tfs := _fit(title, 16, maxf(40.0, inner_w))
		var ty := box.position.y + 50.0
		draw_string(font, Vector2(inner_l + 1.0, ty + 1.4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(0.0, 0.0, 0.03, 0.5))
		draw_string(font, Vector2(inner_l, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(0.92, 0.96, 1.0, 0.97) if not locked else Color(0.62, 0.70, 0.86, 0.55))
	else:
		# centered card (secrets / trials)
		var tfs2 := _fit(title, 17, maxf(60.0, box.size.x - 30.0))
		draw_string(font, Vector2(box.position.x + 1.0, box.position.y + h * 0.36 + 1.4), title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, tfs2, Color(0.0, 0.0, 0.03, 0.5))
		draw_string(font, Vector2(box.position.x, box.position.y + h * 0.36), title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, tfs2, Color(0.92, 0.96, 1.0, 0.97) if not locked else Color(0.62, 0.70, 0.86, 0.55))
	# detail lines
	var line_fs := 12
	for i in range(lines.size()):
		var ln := str(lines[i])
		var ly := 0.0
		var lx := inner_l
		var align := HORIZONTAL_ALIGNMENT_LEFT
		var lw := -1.0
		if tag != "":
			ly = box.position.y + 72.0 + float(i) * 17.0
		else:
			lx = box.position.x
			ly = box.position.y + h * 0.60 + float(i) * 18.0
			align = HORIZONTAL_ALIGNMENT_CENTER
			lw = box.size.x
		var lcol := Color(0.66, 0.78, 0.98, 0.82)
		if locked:
			lcol = Color(0.50, 0.59, 0.78, 0.42)
		elif i == lines.size() - 1 and completed:
			lcol = Color(accent2.r, accent2.g, accent2.b, 0.90)
		elif i == 0 and tag == "":
			lcol = Color(0.78, 0.88, 1.0, 0.86)
		var lfs := _fit(ln, line_fs, maxf(40.0, box.size.x - 30.0)) if tag == "" else line_fs
		if lw > 0.0:
			draw_string(font, Vector2(lx, ly), ln, align, lw, lfs, lcol)
		else:
			draw_string(font, Vector2(lx, ly), ln, align, -1, lfs, lcol)
	# bottom hover line
	if hv > 0.02 and not disabled:
		var ly2 := box.end.y - 5.0
		draw_line(Vector2(box.position.x + 16.0, ly2), Vector2(box.position.x + 16.0 + (box.size.x - 32.0) * hv, ly2), Color(accent2.r, accent2.g, accent2.b, 0.55 * hv), 1.5, false)

func violet_shift(_x: float) -> Color:
	if boss:
		return Color("#c08cff")
	if completed:
		return accent2
	return accent
