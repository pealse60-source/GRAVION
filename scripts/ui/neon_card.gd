class_name NeonCard
extends Button
## Glass level/selection card: world accent, status badge, completion stars,
## lock icon + muted pattern for closed levels, current/next highlight and
## smooth hover/press feedback. Pure procedural drawing, redraws only on
## hover/press/focus or while a highlighted card pulses.

var tag := ""
var title := ""
var lines: Array = []
var status_text := ""
var accent := Color("#7b5cff")
var accent2 := Color("#39d5ff")
var completed := false
var boss := false
var locked := false
var current := false
var next_level := false
var stars := -1
var _hover := 0.0
var _hovered := false
var _held := false
var _t := 0.0
var _anim_timer: Timer = null
var _tag_sb: StyleBoxFlat = null
var _status_sb: StyleBoxFlat = null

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
	_start_anim()
	queue_redraw()

func _on_up() -> void:
	_held = false
	_start_anim()
	queue_redraw()

func _on_focus() -> void:
	_start_anim()
	queue_redraw()

func _pulse_on() -> bool:
	return (boss or current or next_level) and not disabled and GameState.fx_ambient_enabled()

func _want_anim() -> bool:
	var target := 1.0 if ((_hovered or has_focus()) and not disabled) else 0.0
	if absf(_hover - target) > 0.0004:
		return true
	if _held and not disabled:
		return true
	return _pulse_on()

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
	var pulse_on := _pulse_on()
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

func _draw_star(c: Vector2, r: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var ang := -PI * 0.5 + TAU * float(i) / 10.0
		var rad := r if i % 2 == 0 else r * 0.44
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	if filled:
		draw_colored_polygon(pts, col)
		draw_line(c + Vector2(-r * 0.30, -r * 0.25), c + Vector2(0.0, -r * 0.70), Color(1, 1, 1, 0.42), 1.0, false)
	else:
		var outline := PackedVector2Array(pts)
		outline.append(pts[0])
		draw_polyline(outline, Color(col.r, col.g, col.b, 0.42), 1.2, false)

func _draw_check(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, Color(col.r, col.g, col.b, 0.18))
	draw_arc(c, r * 0.86, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.82), 1.5, false)
	draw_polyline(PackedVector2Array([
		c + Vector2(-r * 0.40, r * 0.02), c + Vector2(-r * 0.08, r * 0.34), c + Vector2(r * 0.44, -r * 0.32)
	]), Color(0.88, 0.99, 1.0, 0.96), 2.0, false)

func _draw_lock(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, Color(col.r, col.g, col.b, 0.14))
	draw_arc(c + Vector2(0.0, -r * 0.14), r * 0.42, PI, TAU, 12, col, 1.8, false)
	draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.10), Vector2(r * 1.10, r * 0.82)), col, true)
	draw_circle(c + Vector2(0.0, r * 0.26), r * 0.14, Color(0.04, 0.05, 0.12, 0.92))
	draw_line(c + Vector2(0.0, r * 0.26), c + Vector2(0.0, r * 0.50), Color(0.04, 0.05, 0.12, 0.92), 1.6, false)

func _draw_locked_pattern(r: Rect2, col: Color) -> void:
	if r.size.x < 20.0 or r.size.y < 14.0:
		return
	# muted diagonal hazard stripes in the lower half of locked cards
	var y0 := r.position.y + r.size.y * 0.62
	var x := r.position.x + 4.0
	while x < r.end.x - 8.0:
		var p1 := Vector2(x, minf(r.end.y - 2.0, y0 + 9.0))
		var p2 := Vector2(minf(r.end.x - 2.0, x + 9.0), y0)
		draw_line(p1, p2, col, 1.6, false)
		x += 15.0
	draw_line(Vector2(r.position.x + 4.0, y0 - 4.0), Vector2(r.end.x - 4.0, y0 - 4.0), Color(col.r, col.g, col.b, col.a * 0.7), 1.0, false)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 20.0 or h < 20.0:
		return
	var font := ThemeDB.fallback_font
	var hv := _hover if not disabled else 0.0
	var lift := -2.0 * hv
	if _held and not disabled:
		lift += 2.4
	# neon pulse only while a highlighted card is animating
	var pulse := 0.5 + 0.5 * sin(_t * 2.6)
	var hilite := current or next_level
	var rad := 14.0
	var box := Rect2(0.0, lift, w, h)
	var edge_col := accent2
	if locked:
		edge_col = Color(0.44, 0.53, 0.76)
	elif next_level:
		edge_col = accent2.lerp(Color("#ffe066"), 0.42)
	elif current:
		edge_col = accent2.lerp(Color(1.0, 1.0, 1.0), 0.22)
	elif boss:
		edge_col = Color("#ffd166")
	elif completed:
		edge_col = accent2
	else:
		edge_col = accent

	# outer glow halo (hover / completed / boss / current / next)
	if hv > 0.02 or completed or boss or hilite:
		var ga := 0.04 + 0.07 * hv
		if completed:
			ga += 0.025
		if boss:
			ga += 0.025 * (0.6 + 0.4 * pulse)
		if hilite:
			ga += 0.06 + 0.05 * pulse
		for gi in range(3, -1, -1):
			var grow := 1.5 + float(gi) * 2.6
			draw_colored_polygon(_round_pts(Rect2(box.position - Vector2(grow, grow), box.size + Vector2(grow, grow) * 2.0), rad + grow), Color(edge_col.r, edge_col.g, edge_col.b, ga * (0.34 - float(gi) * 0.07)))

	# card body
	var fill := Color(0.040, 0.062, 0.155, 0.84)
	if completed:
		fill = Color(0.052, 0.095, 0.235, 0.88)
	if locked:
		fill = Color(0.028, 0.040, 0.105, 0.66)
	if not disabled:
		fill = fill.lerp(Color(0.10, 0.16, 0.40, 0.92), hv * 0.72)
	draw_colored_polygon(_round_pts(box, rad), fill)
	# world accent tint: top band + bottom wash
	draw_colored_polygon(_round_pts(Rect2(box.position + Vector2(2.0, 2.0), Vector2(w - 4.0, h * 0.44)), rad - 2.0), Color(edge_col.r, edge_col.g, edge_col.b, 0.045 + 0.035 * hv + (0.025 * pulse if hilite else 0.0)))
	draw_colored_polygon(_round_pts(Rect2(box.position + Vector2(2.0, h * 0.70), Vector2(w - 4.0, h * 0.30 - 2.0)), rad - 2.0), Color(accent.r, accent.g, accent.b, 0.07 if not locked else 0.03))
	# top glass sheen
	draw_polyline(PackedVector2Array([
		box.position + Vector2(rad, 2.0), box.position + Vector2(w - rad, 2.0)
	]), Color(1, 1, 1, 0.18 + 0.10 * hv), 1.6, false)

	if locked:
		_draw_locked_pattern(Rect2(box.position + Vector2(8.0, 8.0), box.size - Vector2(16.0, 16.0)), Color(edge_col.r, edge_col.g, edge_col.b, 0.12))

	# border (double line for current/next highlight)
	var border := Color(edge_col.r, edge_col.g, edge_col.b, 0.34 if not locked else 0.22)
	if completed:
		border = Color(accent2.r, accent2.g, accent2.b, 0.62)
	if boss and not locked:
		border = Color(1.0, 0.82, 0.42, 0.64)
	if hilite:
		border = Color(edge_col.r, edge_col.g, edge_col.b, 0.82 + 0.16 * pulse)
	border = border.lerp(Color(edge_col.r, edge_col.g, edge_col.b, 0.96), hv * 0.85)
	var outline := _round_pts(box, rad)
	outline.append(outline[0])
	draw_polyline(outline, border, 1.8 if hilite else 1.4, false)
	if hilite:
		var outline2 := _round_pts(Rect2(box.position + Vector2(4.0, 4.0), box.size - Vector2(8.0, 8.0)), rad - 3.0)
		outline2.append(outline2[0])
		draw_polyline(outline2, Color(edge_col.r, edge_col.g, edge_col.b, 0.22 + 0.20 * pulse), 1.2, false)

	# left accent bar
	if not locked:
		var bar_h := h * lerpf(0.30, 0.64, hv)
		if hilite:
			bar_h = maxf(bar_h, h * 0.54)
		draw_line(Vector2(box.position.x + 6.5, box.position.y + (h - bar_h) * 0.5), Vector2(box.position.x + 6.5, box.position.y + (h + bar_h) * 0.5), Color(edge_col.r, edge_col.g, edge_col.b, 0.46 + 0.48 * hv), 2.6, false)

	# top-left tag chip
	var tag_fs := 11
	var tag_w := maxf(30.0, float(tag.length()) * 7.2 + 16.0)
	var tag_rect := Rect2(box.position.x + 15.0, box.position.y + 10.0, tag_w, 19.0)
	if tag != "":
		var tag_sb: StyleBoxFlat = _tag_sb if _tag_sb != null else StyleBoxFlat.new()
		_tag_sb = tag_sb
		var tag_tint := violet_shift(tag_rect.position.x)
		tag_sb.bg_color = Color(tag_tint.r, tag_tint.g, tag_tint.b, 0.22 if not locked else 0.10)
		tag_sb.border_color = Color(tag_tint.r, tag_tint.g, tag_tint.b, 0.56 if not locked else 0.22)
		tag_sb.set_border_width_all(1)
		tag_sb.set_corner_radius_all(6)
		draw_style_box(tag_sb, tag_rect)
		var tag_col := Color(0.86, 0.95, 1.0, 0.96) if not locked else Color(0.58, 0.67, 0.84, 0.50)
		draw_string(font, Vector2(tag_rect.position.x, tag_rect.position.y + 14.0), tag, HORIZONTAL_ALIGNMENT_CENTER, tag_rect.size.x, tag_fs, tag_col)

	# top-right status badge / centered card state icon
	var stat := status_text
	if tag != "":
		if stat == "":
			stat = GameState.txt("ПРОЙДЕН" if completed else ("ЗАКРЫТО" if locked else "ОТКРЫТ"), "CLEARED" if completed else ("LOCKED" if locked else "OPEN"))
		var stat_fs := 10
		var icon_space := 15.0 if locked else (14.0 if completed else 0.0)
		var stat_w := float(stat.length()) * float(stat_fs) * 0.60 + 16.0 + icon_space
		stat_w = minf(stat_w, maxf(48.0, w - tag_rect.size.x - 42.0))
		var stat_rect := Rect2(box.end.x - stat_w - 11.0, box.position.y + 10.0, stat_w, 19.0)
		var stat_sb: StyleBoxFlat = _status_sb if _status_sb != null else StyleBoxFlat.new()
		_status_sb = stat_sb
		var stat_col := edge_col
		if completed:
			stat_col = accent2
		elif locked:
			stat_col = Color(0.52, 0.61, 0.82)
		elif hilite:
			stat_col = edge_col
		stat_sb.bg_color = Color(stat_col.r * 0.45, stat_col.g * 0.45, stat_col.b * 0.55, 0.34 if not locked else 0.18)
		stat_sb.border_color = Color(stat_col.r, stat_col.g, stat_col.b, 0.62 if not locked else 0.30)
		stat_sb.set_border_width_all(1)
		stat_sb.set_corner_radius_all(9)
		draw_style_box(stat_sb, stat_rect)
		var text_x := stat_rect.position.x
		var text_w := stat_rect.size.x
		if locked:
			_draw_lock(Vector2(stat_rect.position.x + 9.5, stat_rect.position.y + 9.5), 6.0, Color(0.72, 0.80, 0.96, 0.82))
			text_x += 13.0
			text_w -= 13.0
		elif completed:
			draw_circle(Vector2(stat_rect.position.x + 9.5, stat_rect.position.y + 9.5), 5.4, Color(accent2.r, accent2.g, accent2.b, 0.26))
			draw_polyline(PackedVector2Array([
				Vector2(stat_rect.position.x + 7.0, stat_rect.position.y + 9.6), Vector2(stat_rect.position.x + 9.0, stat_rect.position.y + 11.6), Vector2(stat_rect.position.x + 12.4, stat_rect.position.y + 7.4)
			]), Color(0.88, 0.99, 1.0, 0.96), 1.6, false)
			text_x += 12.0
			text_w -= 12.0
		var stat_txt_col := Color(0.90, 0.98, 1.0, 0.96) if not locked else Color(0.64, 0.72, 0.88, 0.78)
		if hilite and not completed and not locked:
			stat_txt_col = Color(1.0, 0.98, 0.92, 0.98)
		draw_string(font, Vector2(text_x, stat_rect.position.y + 13.6), _clip_text(stat, text_w - 6.0, float(stat_fs)), HORIZONTAL_ALIGNMENT_CENTER, text_w, stat_fs, stat_txt_col)
	else:
		# centered cards (secrets / trials): compact state icon at top-right
		var ic := Vector2(box.end.x - 20.0, box.position.y + 20.0)
		if locked:
			_draw_lock(ic, 9.0, Color(0.58, 0.68, 0.88, 0.62))
		elif completed:
			_draw_check(ic, 9.5, accent2)
		else:
			draw_arc(ic, 7.0, 0.0, TAU, 16, Color(accent2.r, accent2.g, accent2.b, 0.55), 1.4, false)
			draw_circle(ic, 2.6, Color(accent2.r, accent2.g, accent2.b, 0.82))

	# title
	var inner_l := box.position.x + 16.0 + hv * 2.0
	if tag != "":
		var tfs := _fit(title, 16, maxf(40.0, w - 32.0))
		var ty := box.position.y + 53.0
		var title_draw := _clip_text(title, w - 32.0, float(tfs))
		draw_string(font, Vector2(inner_l + 1.0, ty + 1.4), title_draw, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, tfs, Color(0.0, 0.0, 0.03, 0.5))
		draw_string(font, Vector2(inner_l, ty), title_draw, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, tfs, Color(0.94, 0.97, 1.0, 0.98) if not locked else Color(0.60, 0.69, 0.86, 0.56))
	else:
		var tfs2 := _fit(title, 17, maxf(60.0, w - 54.0))
		var ty2 := box.position.y + h * 0.34
		var title_draw2 := _clip_text(title, w - 26.0, float(tfs2))
		draw_string(font, Vector2(box.position.x + 1.0, ty2 + 1.4), title_draw2, HORIZONTAL_ALIGNMENT_CENTER, w, tfs2, Color(0.0, 0.0, 0.03, 0.5))
		draw_string(font, Vector2(box.position.x, ty2), title_draw2, HORIZONTAL_ALIGNMENT_CENTER, w, tfs2, Color(0.94, 0.97, 1.0, 0.98) if not locked else Color(0.60, 0.69, 0.86, 0.56))

	# completion stars (main cards)
	var has_star_row := tag != "" and completed and stars >= 0
	if has_star_row:
		var count := clampi(stars, 0, 3)
		var sx0 := box.position.x + 16.0 + hv * 2.0 + 6.0
		var sy := box.position.y + 69.0
		for si in range(3):
			var sc := Color("#ffd166") if si < count else Color(0.60, 0.68, 0.88, 0.55)
			_draw_star(Vector2(sx0 + float(si) * 15.0, sy), 5.6, sc, si < count)

	# detail lines
	var line_fs := 12
	var line_y0 := box.position.y + 78.0
	if tag != "":
		line_y0 = box.position.y + (88.0 if has_star_row else 74.0)
	var line_step := 16.0
	for i in range(lines.size()):
		var ln := str(lines[i])
		var lcol := Color(0.70, 0.81, 0.99, 0.86)
		if locked:
			lcol = Color(0.50, 0.59, 0.78, 0.46)
		elif i == 0 and not completed:
			lcol = Color(accent2.r, accent2.g, accent2.b, 0.86)
		elif i == lines.size() - 1 and completed:
			lcol = Color(accent2.r, accent2.g, accent2.b, 0.90)
		if tag != "":
			draw_string(font, Vector2(inner_l, line_y0 + float(i) * line_step), _clip_text(ln, w - 34.0, float(line_fs)), HORIZONTAL_ALIGNMENT_LEFT, w - 34.0, _fit(ln, line_fs, maxf(40.0, w - 32.0)), lcol)
		else:
			var ly := box.position.y + h * 0.56 + float(i) * 17.0
			draw_string(font, Vector2(box.position.x, ly), _clip_text(ln, w - 26.0, float(line_fs)), HORIZONTAL_ALIGNMENT_CENTER, w, _fit(ln, line_fs, maxf(40.0, w - 26.0)), lcol)

	# bottom hover/pulse line
	if not locked and (hv > 0.02 or hilite):
		var ly2 := box.end.y - 5.0
		var lw := (w - 32.0) * maxf(hv, 0.45 + 0.25 * pulse if hilite else hv)
		var lcol2 := Color(edge_col.r, edge_col.g, edge_col.b, (0.40 + 0.55 * hv) if not hilite else (0.46 + 0.32 * pulse))
		draw_line(Vector2(box.position.x + 16.0, ly2 + lift * 0.0), Vector2(box.position.x + 16.0 + lw, ly2), lcol2, 1.6, false)

func _clip_text(txt: String, width: float, fs: float) -> String:
	if txt == "" or width <= 6.0:
		return ""
	var char_w := maxf(4.0, fs * 0.56)
	var max_chars := maxi(1, int(width / char_w))
	if txt.length() <= max_chars:
		return txt
	if max_chars <= 1:
		return "…"
	return txt.substr(0, max_chars - 1) + "…"

func violet_shift(_x: float) -> Color:
	if boss:
		return Color("#ffd166")
	if completed:
		return accent2
	return accent
