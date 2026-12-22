extends Control
## Main menu: cold blue / teal / violet sci-fi station title screen (refs/*.png).
## Layered parallax space background (stars, nebula, planet, orbital rings, station fragments,
## holo grid, energy arcs, scanning beam, particles, pointer glow), clean animated GRAVION
## emblem, large minimal text buttons (no heavy boxes) and a big detailed menu robot.

class GravionMenuButton:
	extends Button
	var label_text := ""
	var action_id := ""
	var icon_kind := "play"
	var primary := false
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")
	var t := 0.0
	var hover := 0.0
	var held := false
	var _hovered := false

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
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)
		button_down.connect(_on_button_down_evt)
		button_up.connect(_on_button_up_evt)

	func _on_mouse_entered() -> void:
		_hovered = true

	func _on_mouse_exited() -> void:
		_hovered = false
		held = false

	func _on_button_down_evt() -> void:
		held = true

	func _on_button_up_evt() -> void:
		held = false

	func set_label(txt: String) -> void:
		label_text = txt
		queue_redraw()

	func _process(delta: float) -> void:
		t += delta
		hover = move_toward(hover, 1.0 if ((_hovered or has_focus()) and not disabled) else 0.0, delta * 8.0)
		pivot_offset = size * 0.5
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 16.0 or h < 12.0:
			return
		var font := ThemeDB.fallback_font
		var hv := hover
		var live := 1.0 if not disabled else 0.42
		var pulse := 0.5 + 0.5 * sin(t * 2.1)
		var slide := 0.0
		if not disabled:
			slide = lerpf(0.0, 16.0, hv) - (5.0 if held else 0.0)
		var row_y := h * 0.5
		var fs := int(clampf(h * 0.39, 22.0, 31.0))
		var txt := label_text
		# icon (thin outline glyph, no plate)
		var ir := minf(h * 0.20, 19.0)
		var ic_c := Vector2(16.0 + slide * 0.65, row_y)
		var icon_live := live * (0.74 + 0.26 * hv)
		if primary and not disabled:
			icon_live = minf(1.0, 0.88 + 0.12 * pulse)
		var fg := Color(0.84, 0.93, 1.0, 0.90 * icon_live)
		var neon := Color(accent2.r, accent2.g, accent2.b, (0.62 + 0.38 * hv) * icon_live)
		if disabled:
			fg = Color(0.52, 0.62, 0.84, 0.34)
			neon = Color(0.52, 0.62, 0.84, 0.24)
		_draw_icon(ic_c, ir, fg, neon)
		# label (big modern typography)
		var tx := 46.0 + slide
		var max_tw := w - tx - 46.0
		var est := float(txt.length()) * float(fs) * 0.60
		if est > max_tw and max_tw > 24.0:
			fs = maxi(16, int(float(fs) * max_tw / est))
		var ty := row_y + float(fs) * 0.36
		var tc := Color(0.74, 0.84, 1.0, 0.88)
		if disabled:
			tc = Color(0.53, 0.62, 0.83, 0.42)
		elif primary:
			tc = Color(0.96, 0.98, 1.0, 0.99)
		elif hv > 0.01:
			tc = tc.lerp(Color(1, 1, 1, 0.99), hv)
		# soft neon text glow on hover / active row
		if not disabled and (hv > 0.02 or primary):
			var ga := (0.10 + 0.20 * hv) + (0.05 * pulse if primary else 0.0)
			var gc := Color(accent2.r, accent2.g, accent2.b, ga)
			for off in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.6)]:
				var offv: Vector2 = off
				draw_string(font, Vector2(tx, ty) + offv, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, gc)
		if not disabled:
			draw_string(font, Vector2(tx + 1.4, ty + 1.8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.0, 0.0, 0.05, 0.48))
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
		# minimal accent: thin vertical line on the left
		var bar_h := h * lerpf(0.30, 0.62, hv)
		if primary and not disabled:
			bar_h = maxf(bar_h, h * 0.50)
		var bar_x := 2.0 + slide * 0.30
		var bar_col := Color(accent2.r, accent2.g, accent2.b, (0.26 + 0.66 * hv) * live)
		if primary and not disabled:
			bar_col = accent2.lerp(Color(0.92, 0.99, 1.0, 1.0), 0.35 + 0.20 * pulse)
		elif disabled:
			bar_col = Color(0.45, 0.55, 0.80, 0.22)
		if hv > 0.02 or primary or not disabled:
			draw_line(Vector2(bar_x, row_y - bar_h * 0.5), Vector2(bar_x, row_y + bar_h * 0.5), bar_col, 2.8, true)
			if not disabled and (hv > 0.02 or primary):
				draw_line(Vector2(bar_x + 2.0, row_y - bar_h * 0.5), Vector2(bar_x + 2.0, row_y + bar_h * 0.5), Color(accent2.r, accent2.g, accent2.b, (0.10 + 0.18 * hv) * live), 4.5, true)
		# thin separator + animated underline (no box)
		var line_x0 := 46.0
		var line_x1 := w - 30.0
		var line_y := h - 6.0
		draw_line(Vector2(line_x0, line_y), Vector2(line_x1, line_y), Color(0.56, 0.72, 1.0, 0.11 * live), 1.0, true)
		var fill_ratio := hv
		if primary and not disabled:
			fill_ratio = maxf(0.34 + 0.10 * pulse, hv)
		if not disabled and fill_ratio > 0.01:
			var ux1 := line_x0 + (line_x1 - line_x0) * fill_ratio * 0.82
			draw_line(Vector2(line_x0, line_y), Vector2(ux1, line_y), Color(accent2.r, accent2.g, accent2.b, 0.58 + 0.30 * hv), 2.0, true)
			draw_circle(Vector2(ux1, line_y), 2.2 + 0.6 * hv, Color(0.88, 0.98, 1.0, 0.85 * maxf(hv, 0.55 if primary else 0.0)))
		# right affordance: lock or chevron
		var ax := w - 22.0 + hv * 4.0
		var ay := row_y
		if disabled:
			var lc := Color(0.55, 0.64, 0.85, 0.40)
			draw_arc(Vector2(ax, ay - 2.5), 4.6, PI, TAU, 12, lc, 1.8, true)
			draw_rect(Rect2(ax - 6.2, ay - 2.5, 12.4, 9.0), lc, false, 1.8)
			draw_circle(Vector2(ax, ay + 2.0), 1.3, lc)
		else:
			var ac := Color(accent2.r, accent2.g, accent2.b, 0.24 + 0.62 * hv)
			var off := 0.0
			if primary:
				ac = Color(accent2.r, accent2.g, accent2.b, 0.72 + 0.20 * pulse)
				off = sin(t * 2.4) * 1.8
			draw_polyline(PackedVector2Array([
				Vector2(ax - 4.5 + off, ay - 5.5), Vector2(ax + 2.0 + off, ay), Vector2(ax - 4.5 + off, ay + 5.5)
			]), ac, 1.9, true)

	func _draw_icon(c: Vector2, r: float, fg: Color, neon: Color) -> void:
		match icon_kind:
			"play":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.42, -r * 0.62), c + Vector2(r * 0.66, 0.0),
					c + Vector2(-r * 0.42, r * 0.62), c + Vector2(-r * 0.42, -r * 0.62)
				]), fg, maxf(1.9, r * 0.16), true)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.28, -r * 0.38), c + Vector2(r * 0.42, 0.0), c + Vector2(-r * 0.28, r * 0.38)
				]), Color(fg.r, fg.g, fg.b, fg.a * 0.55))
			"new":
				draw_line(c + Vector2(-r * 0.64, 0.0), c + Vector2(r * 0.64, 0.0), fg, maxf(2.0, r * 0.17), true)
				draw_line(c + Vector2(0.0, -r * 0.64), c + Vector2(0.0, r * 0.64), fg, maxf(2.0, r * 0.17), true)
				draw_arc(c, r * 0.90, -0.68, 0.68, 10, neon, 1.5, true)
				draw_arc(c, r * 0.90, PI - 0.68, PI + 0.68, 10, neon, 1.5, true)
			"levels":
				for gx in range(2):
					for gy in range(2):
						var q := c + Vector2((float(gx) - 0.5) * r * 0.94, (float(gy) - 0.5) * r * 0.94)
						var rr := Rect2(q - Vector2(r * 0.29, r * 0.29), Vector2(r * 0.58, r * 0.58))
						var lit := gx == 1 and gy == 0
						if lit:
							draw_rect(rr, Color(neon.r, neon.g, neon.b, 0.30), true)
						draw_rect(rr, neon if lit else Color(fg.r, fg.g, fg.b, 0.62), false, 1.5)
			"archive":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.74, -r * 0.52), c + Vector2(-r * 0.06, -r * 0.38),
					c + Vector2(-r * 0.06, r * 0.60), c + Vector2(-r * 0.74, r * 0.44), c + Vector2(-r * 0.74, -r * 0.52)
				]), fg, 1.6, true)
				draw_polyline(PackedVector2Array([
					c + Vector2(r * 0.74, -r * 0.52), c + Vector2(r * 0.06, -r * 0.38),
					c + Vector2(r * 0.06, r * 0.60), c + Vector2(r * 0.74, r * 0.44), c + Vector2(r * 0.74, -r * 0.52)
				]), fg, 1.6, true)
				draw_line(c + Vector2(0.0, -r * 0.40), c + Vector2(0.0, r * 0.58), neon, 1.5, true)
			"settings":
				draw_arc(c, r * 0.36, 0.0, TAU, 18, fg, maxf(1.8, r * 0.15), true)
				draw_circle(c, r * 0.13, fg)
				for i in range(6):
					var a := TAU * float(i) / 6.0 + 0.35
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.48, c + Vector2(cos(a), sin(a)) * r * 0.82, fg, maxf(1.8, r * 0.15), true)
				draw_arc(c, r * 0.86, 0.2, 1.55, 8, neon, 1.4, true)
			"about":
				draw_arc(c, r * 0.78, 0.0, TAU, 22, fg, maxf(1.8, r * 0.14), true)
				draw_circle(c + Vector2(0.0, -r * 0.34), r * 0.12, fg)
				draw_line(c + Vector2(0.0, -r * 0.08), c + Vector2(0.0, r * 0.42), fg, maxf(2.0, r * 0.16), true)
				draw_arc(c, r * 1.0, -0.5, 0.5, 10, neon, 1.4, true)
			_:
				draw_circle(c, r * 0.45, fg)

var main: Node
var _t := 0.0
var _pose := 0
var _pose_timer := 0.0
var _look_h := 0.0
var _look_v := 0.0
var _look_target_h := 0.0
var _look_target_v := 0.0
var _look_timer := 1.8
var _look_step := 0
var _blink_timer := 2.4
var _blink_left := 0.0
var _react := 0.0
var _react_timer := 4.2
var _panel: VBoxContainer
var _footer: Label
var _buttons: Array = []
var _button_hover := -1
var _world := 1
var _parallax := Vector2.ZERO
var _parallax_target := Vector2.ZERO
var _mouse_seen := false
var _hover_boost := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	# No save yet -> always world 1 background, footer "World 1 / 5" and disabled Continue.
	var has_save := not bool(GameState.progress.get("new_game", true))
	var unlocked := 1
	if has_save:
		unlocked = clampi(int(GameState.progress.get("unlocked_main", 1)), 1, 150)
	_world = 1 if not has_save else clampi(((unlocked - 1) / 30) + 1, 1, 5)
	_build_ui()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	call_deferred("_layout")
	if not GameState.language_changed.is_connected(_rebuild_labels):
		GameState.language_changed.connect(_rebuild_labels)
	call_deferred("_play_intro")

func _menu_palette() -> Dictionary:
	# Strictly cold reference palette (deep indigo + cyan/blue/violet neon).
	# World progression may shift the cold accent slightly, never to warm/brown.
	var pal: Dictionary = UITheme.WORLD_DEFAULT.duplicate(true)
	match _world:
		2:
			pal["accent"] = "#4f7cff"
			pal["accent2"] = "#39d5ff"
			pal["glow"] = "#5f8dff"
		3:
			pal["accent"] = "#2ee6c8"
			pal["accent2"] = "#39d5ff"
			pal["glow"] = "#48d8ff"
		4:
			pal["accent"] = "#7b5cff"
			pal["accent2"] = "#56e0ff"
			pal["glow"] = "#8a6dff"
		5:
			pal["accent"] = "#9b5cff"
			pal["accent2"] = "#39d5ff"
			pal["glow"] = "#a86dff"
	return pal

func _build_ui() -> void:
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 8)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var specs := [
		["continue", GameState.txt("Продолжить", "Continue"), "play", true],
		["new", GameState.txt("Новая игра", "New Game"), "new", false],
		["levels", GameState.txt("Выбор уровней", "Level Select"), "levels", false],
		["archive", GameState.txt("Архив находок", "Archive"), "archive", false],
		["settings", GameState.txt("Настройки", "Settings"), "settings", false],
		["about", GameState.txt("Об игре", "About"), "about", false],
	]
	var pal := _menu_palette()
	var accent := UITheme.col(pal, "accent")
	var accent2 := UITheme.col(pal, "accent2")
	_buttons.clear()
	for i in range(specs.size()):
		var spec: Array = specs[i]
		var b := GravionMenuButton.new()
		b.label_text = str(spec[1])
		b.action_id = str(spec[0])
		b.icon_kind = str(spec[2])
		b.primary = bool(spec[3])
		b.accent = accent
		b.accent2 = accent2
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(360, 64)
		var action_id := str(spec[0])
		b.pressed.connect(_on_action.bind(action_id))
		b.mouse_entered.connect(_on_button_hover.bind(i))
		b.mouse_exited.connect(_on_button_unhover.bind(i))
		b.focus_entered.connect(_on_button_hover.bind(i))
		b.focus_exited.connect(_on_button_unhover.bind(i))
		b.button_down.connect(_on_button_down.bind(i))
		b.button_up.connect(_on_button_up.bind(i))
		_panel.add_child(b)
		_buttons.append(b)
	if bool(GameState.progress.get("new_game", true)):
		var cb: GravionMenuButton = _buttons[0]
		cb.disabled = true
		cb.primary = false
	var world_txt := GameState.txt("Мир %d / 5" % _world, "World %d / 5" % _world)
	_footer = UITheme.label("v1.0.0  •  " + world_txt, 13, Color(0.66, 0.78, 0.98, 0.72))
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_footer)

func _rebuild_labels() -> void:
	if main == null or not is_inside_tree():
		return
	main.show_menu()

func _column_geometry(vp: Vector2) -> Dictionary:
	var x := clampf(vp.x * 0.058, 26.0, 92.0)
	var col_w := clampf(vp.x * 0.36, 310.0, 470.0)
	var logo_top := clampf(vp.y * 0.05, 12.0, 44.0)
	# Emblem: 31.8u wide, glyph height 6u + subtitle/divider => ~8.4u tall.
	var unit := minf(col_w / 33.6, vp.y * 0.0178)
	var logo_h := unit * 8.4
	var buttons_y := logo_top + logo_h + clampf(vp.y * 0.016, 5.0, 14.0)
	var footer_h := 24.0
	var bottom_pad := clampf(vp.y * 0.028, 8.0, 22.0)
	var gap := clampf(vp.y * 0.015, 4.0, 10.0)
	var avail := vp.y - buttons_y - footer_h - bottom_pad - gap * 5.0 - 2.0
	var btn_h := clampf(avail / 6.0, 36.0, 84.0)
	return {
		"x": x, "w": col_w, "logo_top": logo_top, "unit": unit, "logo_h": logo_h,
		"buttons_y": buttons_y, "btn_h": btn_h, "gap": gap,
		"footer_h": footer_h, "bottom_pad": bottom_pad,
	}

func _layout() -> void:
	if _panel == null:
		return
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var g := _column_geometry(vp)
	var col_w := float(g["w"])
	var btn_h := float(g["btn_h"])
	var gap := float(g["gap"])
	var total_h := btn_h * 6.0 + gap * 5.0
	_panel.add_theme_constant_override("separation", int(round(gap)))
	_panel.position = Vector2(float(g["x"]), float(g["buttons_y"]))
	_panel.custom_minimum_size = Vector2(col_w, total_h)
	_panel.size = Vector2(col_w, total_h)
	for bi in _buttons:
		var b: Control = bi
		if not is_instance_valid(b):
			continue
		b.custom_minimum_size = Vector2(col_w, btn_h)
		b.size = Vector2(col_w, btn_h)
		b.pivot_offset = b.size * 0.5
	_panel.queue_sort()
	if _footer != null and is_instance_valid(_footer):
		_footer.position = Vector2(float(g["x"]) + 2.0, vp.y - float(g["bottom_pad"]) - float(g["footer_h"]))
		_footer.size = Vector2(col_w, float(g["footer_h"]))
		_footer.add_theme_font_size_override("font_size", int(clampf(vp.y * 0.021, 11.0, 14.0)))

func _input(event: InputEvent) -> void:
	var p := Vector2(-1, -1)
	if event is InputEventMouseMotion:
		p = (event as InputEventMouseMotion).position
	elif event is InputEventScreenDrag:
		p = (event as InputEventScreenDrag).position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			p = mb.position
			_react = maxf(_react, 0.65)
		else:
			return
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			p = st.position
			_react = maxf(_react, 0.65)
		else:
			return
	else:
		return
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var nx := clampf((p.x / maxf(1.0, vp.x)) - 0.5, -0.5, 0.5) * 2.0
	var ny := clampf((p.y / maxf(1.0, vp.y)) - 0.5, -0.5, 0.5) * 2.0
	_parallax_target = Vector2(nx, ny)
	_mouse_seen = true

func _play_intro() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.modulate = Color(1, 1, 1, 0)
		var twp := _panel.create_tween()
		twp.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		twp.tween_property(_panel, "modulate:a", 1.0, 0.35)
	for i in range(_buttons.size()):
		var b: Control = _buttons[i]
		if not is_instance_valid(b):
			continue
		b.modulate = Color(1, 1, 1, 0)
		b.scale = Vector2(0.94, 0.94)
		var tw := b.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_interval(0.10 + float(i) * 0.055)
		tw.tween_property(b, "modulate:a", 1.0, 0.24)
		tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.24)

func _tween_button(b: Control, target: Vector2, dur := 0.12) -> void:
	if b == null or not is_instance_valid(b):
		return
	b.pivot_offset = b.size * 0.5
	var old = null
	if b.has_meta("tw"):
		old = b.get_meta("tw")
	if is_instance_valid(old) and old is Tween:
		var old_tw: Tween = old as Tween
		if old_tw.is_valid():
			old_tw.kill()
	var tw := b.create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "scale", target, dur)
	b.set_meta("tw", tw)

func _on_button_hover(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if b.disabled or _button_hover == i:
		return
	_button_hover = i
	_react = maxf(_react, 0.45)
	_look_target_h = -0.62
	_look_target_v = 0.22
	_tween_button(b, Vector2(1.018, 1.018), 0.12)
	Audio.play_sfx("sfx_robot", 1.28)

func _on_button_unhover(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if not is_instance_valid(b):
		return
	_tween_button(b, Vector2.ONE, 0.14)
	if _button_hover == i and not b.has_focus():
		_button_hover = -1

func _on_button_down(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if b.disabled:
		return
	_react = 1.0
	_look_target_h = -0.68
	_look_target_v = 0.3
	_tween_button(b, Vector2(0.975, 0.975), 0.07)
	Audio.play_sfx("sfx_button", 1.1)

func _on_button_up(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if not is_instance_valid(b):
		return
	var target := Vector2(1.018, 1.018) if _button_hover == i and not b.disabled else Vector2.ONE
	_tween_button(b, target, 0.12)

func _on_action(action: String) -> void:
	match action:
		"continue":
			main.show_gameplay(GameState.continue_level())
		"new":
			_start_new_game()
		"levels":
			main.show_level_select()
		"archive":
			main.show_archive()
		"settings":
			main.show_settings()
		"about":
			main.show_about()

func _start_new_game() -> void:
	var has_progress: bool = not bool(GameState.progress.get("new_game", true)) or int(GameState.progress.get("unlocked_main", 1)) > 1 or not GameState.progress.get("completed", {}).is_empty()
	if has_progress:
		Overlays.confirm(self, GameState.txt("Начать новую игру?", "Start a new game?"),
			GameState.txt("Текущий прогресс будет сброшен. Настройки сохранятся.", "Current progress will be reset. Settings are kept."),
			_do_new_game,
			GameState.txt("Новая игра", "New Game"), GameState.txt("Отмена", "Cancel"))
	else:
		_do_new_game()

func _do_new_game() -> void:
	GameState.new_game()
	var intro := GameState.get_record("intro")
	GameState.add_record("intro")
	if intro.is_empty():
		main.show_gameplay(1)
		return
	var layer := Overlays.story_popup(self, intro, _on_intro_closed)
	if layer != null:
		Audio.play_sfx("sfx_pickup")

func _on_intro_closed() -> void:
	GameState.mark_record_viewed("intro")
	if main != null:
		main.show_gameplay(1)

func _process(delta: float) -> void:
	_t += delta
	if not _mouse_seen:
		_parallax_target = Vector2(sin(_t * 0.18) * 0.35, sin(_t * 0.13) * 0.18)
	_parallax = _parallax.lerp(_parallax_target, clampf(delta * 2.2, 0.0, 1.0))
	_pose_timer += delta
	if _pose_timer > 5.2:
		_pose_timer = 0.0
		_pose = (_pose + 1) % 4
	# autonomous look schedule: menu -> up -> down -> camera -> right -> centre
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(1.9, 3.5)
		_look_step = (_look_step + 1) % 6
		match _look_step:
			0:
				_look_target_h = -0.7
				_look_target_v = 0.1
			1:
				_look_target_h = 0.15
				_look_target_v = -0.75
			2:
				_look_target_h = 0.05
				_look_target_v = 0.68
			3:
				_look_target_h = 0.0
				_look_target_v = 0.0
			4:
				_look_target_h = 0.62
				_look_target_v = -0.12
			_:
				_look_target_h = 0.15
				_look_target_v = 0.18
	if _button_hover >= 0:
		_look_target_h = -0.62
		_look_target_v = 0.22
	_look_h = lerpf(_look_h, _look_target_h, clampf(delta * 4.2, 0.0, 1.0))
	_look_v = lerpf(_look_v, _look_target_v, clampf(delta * 4.2, 0.0, 1.0))
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.2, 4.8)
		_blink_left = 0.13
	if _blink_left > 0.0:
		_blink_left = maxf(0.0, _blink_left - delta)
	_react_timer -= delta
	if _react_timer <= 0.0:
		_react_timer = randf_range(4.5, 8.0)
		_react = 1.0
	if _react > 0.0:
		_react = maxf(0.0, _react - delta * 1.55)
	_hover_boost = move_toward(_hover_boost, 1.0 if _button_hover >= 0 else 0.0, delta * 3.2)
	queue_redraw()
func _star(i: int, salt: float) -> Vector2:
	var sx := fposmod(sin(float(i) * 127.1 + salt) * 43758.5453, 1.0)
	var sy := fposmod(sin(float(i) * 269.5 + salt * 1.7) * 23421.631, 1.0)
	return Vector2(sx, sy)

func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := TAU * float(i) / 28.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)

func _soft_blob(c: Vector2, r: float, col: Color, steps := 8) -> void:
	for i in range(steps):
		var k := 1.0 - float(i) / float(steps)
		draw_circle(c, r * (0.30 + 0.70 * k), Color(col.r, col.g, col.b, col.a / float(steps)))

func _orbit_point(center: Vector2, rx: float, ry: float, rot: float, ang: float) -> Vector2:
	var p := Vector2(cos(ang) * rx, sin(ang) * ry)
	return center + p.rotated(rot)

func _orbit_points(center: Vector2, rx: float, ry: float, rot: float, a0: float, a1: float, segs := 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var ang := lerpf(a0, a1, float(i) / float(segs))
		pts.append(_orbit_point(center, rx, ry, rot, ang))
	return pts

func _draw_chamfer_rect(center: Vector2, box: Vector2, cut: float, fill: Color, border: Color, bw := 1.0) -> void:
	var hx := box.x * 0.5
	var hy := box.y * 0.5
	var c := minf(cut, minf(hx, hy) * 0.9)
	var pts := PackedVector2Array([
		center + Vector2(-hx + c, -hy), center + Vector2(hx - c, -hy),
		center + Vector2(hx, -hy + c), center + Vector2(hx, hy - c),
		center + Vector2(hx - c, hy), center + Vector2(-hx + c, hy),
		center + Vector2(-hx, hy - c), center + Vector2(-hx, -hy + c),
	])
	draw_colored_polygon(pts, fill)
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, true)

func _draw_rot_rect(c: Vector2, sz: Vector2, rot: float, fill: Color, border: Color, bw := 0.0) -> void:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var corners := [Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)]
	var pts := PackedVector2Array()
	for p in corners:
		pts.append(c + (p as Vector2).rotated(rot))
	draw_colored_polygon(pts, fill)
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, true)

func color(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

# ---------------------------------------------------------------------------
# Clean animated GRAVION emblem: upright geometric vector letters + gravity lens "O"
# ---------------------------------------------------------------------------

func _draw_logo(origin: Vector2, u: float, accent: Color, accent2: Color, glow_on: bool, reveal: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.8)
	var ra := clampf(reveal, 0.0, 1.0)
	if ra <= 0.001:
		return
	var glyphs := {
		"G": [[Vector2(4, 0.9), Vector2(3.1, 0), Vector2(0.9, 0), Vector2(0, 0.9), Vector2(0, 5.1), Vector2(0.9, 6), Vector2(3.1, 6), Vector2(4, 5.1), Vector2(4, 3.2), Vector2(2.2, 3.2)]],
		"R": [[Vector2(0, 6), Vector2(0, 0), Vector2(3.2, 0), Vector2(4, 0.8), Vector2(4, 2.2), Vector2(3.2, 3), Vector2(0, 3)], [Vector2(2.0, 3), Vector2(4, 6)]],
		"A": [[Vector2(0, 6), Vector2(2, 0), Vector2(4, 6)], [Vector2(0.75, 4.25), Vector2(3.25, 4.25)]],
		"V": [[Vector2(0, 0), Vector2(2, 6), Vector2(4, 0)]],
		"I": [[Vector2(0.5, 0), Vector2(0.5, 6)]],
		"N": [[Vector2(0, 6), Vector2(0, 0), Vector2(4, 6), Vector2(4, 0)]],
	}
	var layout := [["G", 0.0], ["R", 5.0], ["A", 10.0], ["V", 15.0], ["I", 20.2], ["N", 27.8]]
	var stroke_w := u * 0.78
	var core_w := u * 0.32
	var body_col := Color(accent.r, accent.g, accent.b, 0.55).lerp(Color(0.82, 0.90, 1.0, 0.96), 0.62)
	body_col.a = 0.96 * ra
	var core_col := Color(0.96, 0.99, 1.0, 0.98 * ra)
	var glow_a := (0.10 + 0.05 * pulse) * ra
	var glow_a2 := (0.13 + 0.06 * pulse) * ra
	for li in range(layout.size()):
		var spec: Array = layout[li]
		var ch := str(spec[0])
		var xoff := float(spec[1]) * u
		var slices: Array = glyphs.get(ch, [])
		for stroke in slices:
			var pts := PackedVector2Array()
			for p in stroke:
				var pv: Vector2 = p
				pts.append(origin + Vector2(xoff + pv.x * u, pv.y * u))
			if glow_on:
				draw_polyline(pts, Color(accent.r, accent.g, accent.b, glow_a), stroke_w * 2.15, true)
				draw_polyline(pts, Color(accent2.r, accent2.g, accent2.b, glow_a2), stroke_w * 1.38, true)
			draw_polyline(pts, body_col, stroke_w, true)
			draw_polyline(pts, core_col, core_w, true)
			if pts.size() > 0:
				for p in pts:
					var pv2: Vector2 = p
					draw_circle(pv2, stroke_w * 0.5, body_col)
					draw_circle(pv2, core_w * 0.5, core_col)
	# --- "O" as a clean gravity lens / orbital ring ---
	var oc := origin + Vector2(24.2 * u, 3.0 * u)
	var orr := u * 2.35
	var orb_rx := u * 3.55
	var orb_ry := u * 1.28
	var orb_rot := -0.32
	var orb_sweep := 0.5 + 0.5 * sin(_t * 0.9)
	# back half of the thin orbit ring (behind the letter)
	var back_pts := _orbit_points(oc, orb_rx, orb_ry, orb_rot, PI * 1.02, PI * 1.98, 26)
	if glow_on:
		draw_polyline(back_pts, Color(accent2.r, accent2.g, accent2.b, 0.10 * ra), 4.5, true)
	draw_polyline(back_pts, Color(accent2.r, accent2.g, accent2.b, 0.42 * ra), 1.6, true)
	# O glow + tube body + bright core
	if glow_on:
		draw_circle(oc, orr * 1.65, Color(accent.r, accent.g, accent.b, (0.06 + 0.03 * pulse) * ra))
		draw_arc(oc, orr, 0.0, TAU, 44, Color(accent.r, accent.g, accent.b, glow_a), stroke_w * 2.1, true)
		draw_arc(oc, orr, 0.0, TAU, 44, Color(accent2.r, accent2.g, accent2.b, glow_a2), stroke_w * 1.35, true)
	draw_arc(oc, orr, 0.0, TAU, 44, body_col, stroke_w * 0.82, true)
	draw_arc(oc, orr, 0.0, TAU, 44, core_col, core_w, true)
	# gravitational funnel arms (two clean spiral arcs inside the O)
	for arm in range(2):
		var sp := PackedVector2Array()
		for k in range(18):
			var kk := float(k) / 17.0
			var rr := orr * lerpf(0.66, 0.14, kk)
			var ang := float(arm) * PI + _t * 0.55 + kk * 3.9
			sp.append(oc + Vector2(cos(ang), sin(ang)) * rr)
		draw_polyline(sp, Color(accent2.r, accent2.g, accent2.b, 0.72 * ra), 1.8, true)
		draw_polyline(sp, Color(0.96, 0.99, 1.0, 0.55 * ra), 0.8, true)
	# lens core gently pulsing
	var core_r := u * (0.40 + 0.05 * sin(_t * 2.6))
	draw_circle(oc, core_r * 2.2, Color(accent2.r, accent2.g, accent2.b, 0.20 * ra))
	draw_circle(oc, core_r * 1.35, Color(accent2.r, accent2.g, accent2.b, 0.55 * ra))
	draw_circle(oc, core_r, core_col)
	# front half of the orbit ring + travelling satellite
	var front_pts := _orbit_points(oc, orb_rx, orb_ry, orb_rot, 0.02, PI - 0.02, 26)
	if glow_on:
		draw_polyline(front_pts, Color(accent2.r, accent2.g, accent2.b, 0.10 * ra), 4.5, true)
	draw_polyline(front_pts, Color(accent2.r, accent2.g, accent2.b, 0.64 * ra), 1.8, true)
	var sat_ang := _t * 0.85
	var sat := _orbit_point(oc, orb_rx, orb_ry, orb_rot, sat_ang)
	if glow_on:
		draw_circle(sat, u * 0.95, Color(accent2.r, accent2.g, accent2.b, 0.18 * ra))
	draw_circle(sat, u * 0.34, Color(accent2.r, accent2.g, accent2.b, 0.95 * ra))
	draw_circle(sat, u * 0.16, core_col)
	# small subtle lens sheen dot (soft breathing highlight on orbit)
	var sheen := _orbit_point(oc, orb_rx, orb_ry, orb_rot, PI + 0.6 + orb_sweep * 0.25)
	draw_circle(sheen, u * 0.16, Color(1, 1, 1, 0.55 * ra))

# ---------------------------------------------------------------------------
# Title screen composition
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Backdrop ambient helpers
# ---------------------------------------------------------------------------

func _draw_arc_bolt(a: Vector2, b: Vector2, seed_i: int, amp: float, col: Color, segs := 12) -> void:
	var d := b - a
	if d.length_squared() < 1.0:
		return
	var n := Vector2(-d.y, d.x).normalized()
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var kk := float(i) / float(segs)
		var j := sin(float(seed_i) * 3.7 + kk * 17.0) * 0.6 + sin(float(seed_i) * 1.9 + kk * 31.0) * 0.4
		pts.append(a + d * kk + n * j * amp * sin(kk * PI))
	draw_polyline(pts, Color(col.r, col.g, col.b, col.a * 0.22), 4.2, true)
	draw_polyline(pts, col, 1.3, true)

func _draw_fragment(c: Vector2, sz: float, rot: float, dark: Color, edge: Color, seed_i: int) -> void:
	var main_pts := PackedVector2Array()
	var half := sz * 0.5
	var corners := [Vector2(-half, -half * 0.42), Vector2(half * 0.86, -half * 0.42), Vector2(half, half * 0.42), Vector2(-half * 0.8, half * 0.42)]
	for p in corners:
		main_pts.append(c + (p as Vector2).rotated(rot))
	draw_colored_polygon(main_pts, dark)
	var closed := PackedVector2Array(main_pts)
	closed.append(main_pts[0])
	draw_polyline(closed, Color(edge.r, edge.g, edge.b, 0.30), 1.2, true)
	for i in range(3):
		var lp := c + Vector2((float(i) - 1.0) * half * 0.52, -half * 0.12).rotated(rot)
		var blink := 0.35 + 0.40 * sin(_t * 1.7 + float(seed_i + i) * 2.1)
		draw_circle(lp, maxf(1.0, sz * 0.045), Color(edge.r, edge.g, edge.b, blink))
	# small mast
	var m0 := c + Vector2(half * 0.5, -half * 0.40).rotated(rot)
	var m1 := c + Vector2(half * 0.5, -half * 0.86).rotated(rot)
	draw_line(m0, m1, Color(dark.r, dark.g, dark.b, 0.95), maxf(1.2, sz * 0.04), true)
	draw_circle(m1, maxf(1.2, sz * 0.05), Color(edge.r, edge.g, edge.b, 0.55 + 0.35 * sin(_t * 2.6 + float(seed_i))))

# ---------------------------------------------------------------------------
# Title screen composition
# ---------------------------------------------------------------------------

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var pal := _menu_palette()
	var accent := UITheme.col(pal, "accent")
	var accent2 := UITheme.col(pal, "accent2")
	var wall := UITheme.col(pal, "wall")
	var edge := UITheme.col(pal, "wall_edge")
	var glow_on := bool(GameState.settings.get("glow", true))
	var particles_on := bool(GameState.settings.get("particles", true))
	var px := _parallax.x
	var py := _parallax.y
	var g := _column_geometry(vp)
	var col_x := float(g["x"])
	var col_w := float(g["w"])
	var u := float(g["unit"])
	var logo_top := float(g["logo_top"])
	var font := ThemeDB.fallback_font
	var t := _t
	var vmin := minf(vp.x, vp.y)

	# --- deep cold space gradient (world 1: dark indigo; later worlds tint subtly) ---
	var deep_a := Color("#020513")
	var deep_b := Color("#08163a")
	if _world > 1:
		deep_b = deep_b.lerp(UITheme.col(pal, "accent").darkened(0.62), 0.24)
	for i in range(22):
		var kk := float(i) / 21.0
		var c := deep_a.lerp(deep_b, pow(kk, 0.85))
		draw_rect(Rect2(0.0, vp.y * kk, vp.x, vp.y / 21.0 + 1.0), c)
	# soft diagonal atmospheric light pillars (cold blue/violet)
	draw_colored_polygon(PackedVector2Array([
		Vector2(vp.x * 0.50, 0.0), Vector2(vp.x * 0.84, 0.0),
		Vector2(vp.x * 0.60, vp.y), Vector2(vp.x * 0.14, vp.y),
	]), Color(accent2.r, accent2.g, accent2.b, 0.028))
	draw_colored_polygon(PackedVector2Array([
		Vector2(vp.x * 0.18, 0.0), Vector2(vp.x * 0.30, 0.0),
		Vector2(vp.x * 0.08, vp.y), Vector2(vp.x * 0.0, vp.y),
	]), Color(accent.r, accent.g, accent.b, 0.020))
	# layered nebula clouds (violet, cyan, deep blue), drifting with parallax + time
	if glow_on:
		_soft_blob(Vector2(vp.x * 0.72 - px * 20.0 + sin(t * 0.11) * 26.0, vp.y * 0.23 - py * 10.0), vmin * 0.64, Color(accent.r, accent.g, accent.b, 0.23))
		_soft_blob(Vector2(vp.x * 0.48 - px * 13.0 + cos(t * 0.09) * 22.0, vp.y * 0.58 - py * 7.0), vmin * 0.46, Color(accent2.r, accent2.g, accent2.b, 0.12))
		_soft_blob(Vector2(vp.x * 0.90 - px * 24.0, vp.y * 0.82 - py * 12.0 + sin(t * 0.13) * 18.0), vmin * 0.40, Color(accent.r, accent.g, accent.b, 0.14))
		_soft_blob(Vector2(vp.x * 0.60 - px * 16.0, vp.y * 0.40 - py * 8.0), vmin * 0.34, Color(0.20, 0.46, 1.0, 0.07))
		_soft_blob(Vector2(vp.x * 0.36 - px * 8.0, vp.y * 0.86), vmin * 0.30, Color(accent2.r, accent2.g, accent2.b, 0.06))

	# --- starfield (parallax layer 1) ---
	for i in range(96):
		var st := _star(i, 1.0)
		var depth := 0.35 + float(i % 3) * 0.25
		var sx := fposmod(st.x - px * 0.014 * depth, 1.0) * vp.x
		var sy := fposmod(st.y - py * 0.009 * depth, 1.0) * vp.y
		var tw := 0.24 + 0.18 * sin(t * 1.15 + float(i) * 1.7)
		var sr := 0.6 + float(i % 4) * 0.30
		var sc := Color(0.84, 0.90, 1.0, tw)
		if i % 9 == 0:
			sc = Color(accent2.r, accent2.g, accent2.b, tw + 0.08)
		elif i % 13 == 0:
			sc = Color(0.78, 0.68, 1.0, tw + 0.04)
		draw_circle(Vector2(sx, sy), sr, sc)
		if i % 23 == 0 and glow_on:
			draw_circle(Vector2(sx, sy), sr * 2.8, Color(accent2.r, accent2.g, accent2.b, 0.10))
			draw_line(Vector2(sx - 4.5, sy), Vector2(sx + 4.5, sy), Color(1, 1, 1, 0.20), 0.8)
			draw_line(Vector2(sx, sy - 4.5), Vector2(sx, sy + 4.5), Color(1, 1, 1, 0.20), 0.8)
	for i in range(24):
		var ns := _star(i + 400, 3.0)
		var nx := fposmod(ns.x - px * 0.032, 1.0) * vp.x
		var ny := fposmod(ns.y - py * 0.022 - t * 0.004 * float(i % 3 + 1), 1.0) * vp.y
		draw_circle(Vector2(nx, ny), 1.0 + float(i % 3) * 0.35, Color(0.76, 0.86, 1.0, 0.28 + 0.14 * sin(t + float(i) * 1.3)))
	# occasional subtle shooting star
	var comet_phase := fposmod(t, 9.5)
	if comet_phase < 0.85:
		var ck := comet_phase / 0.85
		var cpos := Vector2(vp.x * 0.48, vp.y * 0.07) + Vector2(vp.x * 0.30, vp.y * 0.20) * ck
		var ctail := Vector2(62.0, 38.0) * (1.0 - ck * 0.35)
		draw_line(cpos, cpos - ctail, Color(0.82, 0.92, 1.0, (1.0 - ck) * 0.5), 1.8, true)
		draw_circle(cpos, 2.0, Color(1, 1, 1, (1.0 - ck) * 0.9))

	# --- holographic scan grid (faint right-side layer, drifts with parallax/time) ---
	if glow_on:
		var grid_left := vp.x * 0.46
		var grid_bottom := vp.y - clampf(vp.y * 0.145, 68.0, 104.0)
		var grid_ox := fposmod(-px * 10.0 + t * 4.5, 76.0)
		var grid_oy := fposmod(-py * 6.0 - t * 3.0, 68.0)
		var gcol := Color(accent2.r, accent2.g, accent2.b, 0.034)
		var gxi := 0
		var gx := grid_left + grid_ox
		while gx < vp.x:
			draw_line(Vector2(gx, 0.0), Vector2(gx, grid_bottom), gcol, 1.0, true)
			gxi += 1
			gx += 76.0
		var gyi := 0
		var gy := grid_oy
		while gy < grid_bottom:
			draw_line(Vector2(grid_left, gy), Vector2(vp.x, gy), gcol, 1.0, true)
			var ix := grid_left + grid_ox + float((gyi * 3) % 6) * 76.0
			if ix < vp.x:
				var ic := Color(accent2.r, accent2.g, accent2.b, 0.15 + 0.08 * sin(t * 1.7 + float(gyi)))
				draw_line(Vector2(ix - 2.5, gy), Vector2(ix + 2.5, gy), ic, 1.2, true)
				draw_line(Vector2(ix, gy - 2.5), Vector2(ix, gy + 2.5), ic, 1.2, true)
			gyi += 1
			gy += 68.0
		var sweep_y := fposmod(t * 0.045, 1.0) * grid_bottom
		draw_line(Vector2(grid_left, sweep_y), Vector2(vp.x, sweep_y), Color(accent2.r, accent2.g, accent2.b, 0.070), 1.4, true)
		draw_line(Vector2(grid_left, sweep_y + 2.0), Vector2(vp.x, sweep_y + 2.0), Color(accent.r, accent.g, accent.b, 0.035), 3.0, true)

	# --- orbital rings behind the planet (layer 0b) ---
	var orb_c := Vector2(vp.x * 0.78 - px * 12.0, vp.y * 0.36 - py * 6.0)
	var orb_rot := -0.36 + sin(t * 0.05) * 0.03
	for ri in range(3):
		var rx_o := vmin * (0.34 + float(ri) * 0.085)
		var ry_o := rx_o * (0.28 + float(ri) * 0.035)
		var a0_o := 0.10 + 0.04 * sin(t * 0.22 + float(ri) * 1.1)
		var ring_c := Color(accent2.r, accent2.g, accent2.b, a0_o) if ri % 2 == 0 else Color(accent.r, accent.g, accent.b, a0_o)
		draw_polyline(_orbit_points(orb_c, rx_o, ry_o, orb_rot, 0.0, TAU, 72), ring_c, 1.2 if ri > 0 else 1.6, true)
		if ri == 0:
			for d in range(5):
				var oa := fposmod(t * 0.06 + float(d) * 1.31, TAU)
				var op := _orbit_point(orb_c, rx_o, ry_o, orb_rot, oa)
				draw_circle(op, 1.8, Color(accent2.r, accent2.g, accent2.b, 0.45 + 0.30 * sin(t * 1.8 + float(d))))

	# --- large cold planet limb on the right ---
	var planet_c := Vector2(vp.x * 0.80 - px * 14.0, vp.y * 0.34 - py * 7.0)
	var planet_r := minf(vp.y * 0.46, 330.0)
	if glow_on:
		draw_circle(planet_c, planet_r * 1.24, Color(accent2.r, accent2.g, accent2.b, 0.028))
		draw_circle(planet_c, planet_r * 1.10, Color(accent2.r, accent2.g, accent2.b, 0.050))
		draw_circle(planet_c, planet_r * 1.02, Color(accent.r, accent.g, accent.b, 0.035))
	draw_circle(planet_c, planet_r, Color(0.050, 0.085, 0.25, 0.98))
	draw_circle(planet_c + Vector2(-planet_r * 0.30, planet_r * 0.20), planet_r * 0.94, Color(deep_a.r, deep_a.g, deep_a.b, 0.55))
	draw_circle(planet_c + Vector2(planet_r * 0.20, -planet_r * 0.36), planet_r * 0.55, Color(0.10, 0.16, 0.42, 0.22))
	# soft cloud bands
	for i in range(5):
		var by := planet_c.y - planet_r * 0.60 + float(i) * planet_r * 0.26
		draw_arc(Vector2(planet_c.x, by + planet_r * 0.95), planet_r * 0.82, -PI * 0.88, -PI * 0.16, 32, Color(accent.r, accent.g, accent.b, 0.050 + 0.016 * float(i)), 8.0, true)
	# tiny cyan lights on the lit crescent
	for i in range(22):
		var ls := _star(i + 80, 7.0)
		var la := PI + (ls.x - 0.5) * 1.8
		var lr := sqrt(ls.y) * planet_r * 0.86
		var lp := planet_c + Vector2(cos(la), sin(la)) * lr
		if lp.x < planet_c.x + planet_r * 0.12:
			var lt := 0.30 + 0.30 * sin(t * 1.3 + float(i) * 2.3)
			draw_circle(lp, 1.0 + float(i % 3) * 0.4, Color(accent2.r, accent2.g, accent2.b, lt))
	# atmospheric rim (cyan/teal) + subtle violet outer haze
	draw_arc(planet_c, planet_r + 3.0, PI * 0.42, PI * 1.50, 44, Color(accent2.r, accent2.g, accent2.b, 0.11), 11.0, true)
	draw_arc(planet_c, planet_r - 1.5, PI * 0.42, PI * 1.50, 44, Color(accent2.r, accent2.g, accent2.b, 0.62), 3.2, true)
	draw_arc(planet_c, planet_r - 1.5, -PI * 0.92, -PI * 0.24, 28, Color(accent.r, accent.g, accent.b, 0.32), 1.8, true)
	# thin orbital arcs sweeping across planet
	for si in range(2):
		var s_rx := planet_r * (1.20 + float(si) * 0.22)
		var s_ry := s_rx * 0.34
		var s_deg := -0.42 + float(si) * 0.18
		var s_sweep := fposmod(t * (0.08 + float(si) * 0.03), TAU)
		var s_pts := _orbit_points(planet_c, s_rx, s_ry, s_deg, s_sweep, s_sweep + 2.1, 24)
		draw_polyline(s_pts, Color(accent2.r, accent2.g, accent2.b, 0.20 - float(si) * 0.06), 1.5, true)
		var s_head: Vector2 = s_pts[s_pts.size() - 1]
		draw_circle(s_head, 2.2, Color(0.86, 0.97, 1.0, 0.65))

	# --- distant ring station silhouette (compact, clean, not full-screen) ---
	var st_c := Vector2(vp.x * 0.72 - px * 9.0, vp.y * 0.54 - py * 4.5)
	var st_r := vmin * 0.155
	var sil_dark := Color(0.024, 0.042, 0.13, 0.95)
	var sil_mid := Color(0.055, 0.090, 0.24, 0.96)
	var ring_thick := 3.0 + 4.0 * clampf(vmin / 720.0, 0.6, 1.2)
	draw_arc(st_c, st_r, -PI * 0.88, -PI * 0.12, 36, sil_dark, ring_thick, true)
	draw_arc(st_c, st_r + ring_thick * 0.5, -PI * 0.86, -PI * 0.14, 36, Color(edge.r, edge.g, edge.b, 0.24), 1.2, true)
	draw_arc(st_c, st_r * 0.42, PI * 0.10, PI * 0.90, 20, Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.86), ring_thick * 0.6, true)
	for i in range(5):
		var ma := -PI * 0.82 + float(i) * PI * 0.16
		var mp := st_c + Vector2(cos(ma), sin(ma)) * st_r
		draw_circle(mp, 2.4, sil_mid)
		draw_circle(mp, 1.3, Color(accent2.r, accent2.g, accent2.b, 0.50 + 0.35 * sin(t * 2.0 + float(i))))
	var spoke_top := st_c + Vector2(0.0, -st_r + 4.0)
	draw_line(st_c + Vector2(0.0, -st_r * 0.4), spoke_top, sil_dark, 2.2, true)
	draw_circle(spoke_top, 2.0, Color(accent2.r, accent2.g, accent2.b, 0.65))
	draw_line(st_c + Vector2(st_r * 0.82, -st_r * 0.58), st_c + Vector2(st_r * 1.08, st_r * 0.10), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.70), 1.4, true)

	# --- drifting station fragments / debris panels (layer 1b) ---
	var frag_specs := [
		[0.56, 0.16, 20.0, -0.35, 0.0], [0.90, 0.11, 16.0, 0.40, 1.4],
		[0.48, 0.34, 13.0, 0.22, 2.6], [0.95, 0.45, 18.0, -0.18, 0.8],
		[0.62, 0.07, 11.0, 0.55, 3.4],
	]
	for fi in range(frag_specs.size()):
		var fs: Array = frag_specs[fi]
		var fc := Vector2(vp.x * float(fs[0]) - px * (10.0 + float(fi) * 2.0), vp.y * float(fs[1]) - py * 5.0 + sin(t * 0.35 + float(fs[4])) * 5.0)
		_draw_fragment(fc, float(fs[2]) * clampf(vmin / 720.0, 0.7, 1.2), float(fs[3]) + sin(t * 0.18 + float(fi)) * 0.05, sil_dark, edge, fi)

	# --- energy arcs between distant spires / station nodes (flicker) ---
	if glow_on:
		var arc_anchor := st_c + Vector2(-st_r * 0.85, st_r * 0.35)
		var arc_target := Vector2(vp.x * 0.62, vp.y * 0.62)
		var flick := 0.18 + 0.22 * absf(sin(t * 1.9)) * absf(sin(t * 0.7 + 1.3))
		if fmod(t, 4.2) < 2.6:
			_draw_arc_bolt(arc_anchor, arc_target, 3 + int(t * 0.5), 16.0, Color(accent2.r, accent2.g, accent2.b, flick), 12)
		if fmod(t + 1.7, 5.6) < 1.9:
			var a2 := Vector2(vp.x * 0.86, vp.y * 0.44)
			var b2 := Vector2(vp.x * 0.96, vp.y * 0.28)
			_draw_arc_bolt(a2, b2, 9 + int(t * 0.7), 10.0, Color(accent.r, accent.g, accent.b, flick * 0.9), 10)

	# --- mid station towers / spires (parallax layer 2) ---
	var off3 := Vector2(-px * 18.0, -py * 8.0)
	var ground_y := vp.y - clampf(vp.y * 0.145, 68.0, 104.0)
	for i in range(11):
		var bx := vp.x * (0.32 + float(i) * 0.075) + off3.x
		while bx < -90.0:
			bx += vp.x
		if bx > vp.x + 90.0:
			continue
		var bh := (54.0 + float((i * 47 + 23) % 150)) * clampf(vp.y / 720.0, 0.7, 1.15)
		var bw := 20.0 + float((i * 3) % 3) * 9.0
		draw_rect(Rect2(bx, ground_y - bh + off3.y, bw, bh + 110.0), Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.90))
		draw_rect(Rect2(bx, ground_y - bh + off3.y, 2.0, bh), Color(edge.r, edge.g, edge.b, 0.24))
		# stepped roof / spire
		draw_rect(Rect2(bx + bw * 0.25, ground_y - bh - 10.0 + off3.y, bw * 0.5, 10.0), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.85))
		var rows := int(bh / 24.0)
		for j in range(rows):
			var wy := ground_y - bh + 12.0 + float(j) * 22.0 + off3.y
			var lit := (i * 7 + j * 5) % 4 == 0
			var wc := Color(accent2.r, accent2.g, accent2.b, 0.46) if lit else Color(accent.r, accent.g, accent.b, 0.12)
			# pulsing lights on some panels
			if lit and (i + j) % 3 == 0:
				wc = Color(accent2.r, accent2.g, accent2.b, 0.30 + 0.25 * (0.5 + 0.5 * sin(t * 2.1 + float(i + j))))
			draw_rect(Rect2(bx + 6.0, wy, bw - 12.0, 2.6), wc)
		if i % 3 == 0:
			var ax := bx + bw * 0.5
			var atop := ground_y - bh - 32.0 + off3.y
			draw_line(Vector2(ax, ground_y - bh - 10.0 + off3.y), Vector2(ax, atop), Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.92), 1.8)
			var blink2 := 0.5 + 0.5 * sin(t * 2.2 + float(i))
			draw_circle(Vector2(ax, atop), 1.9, Color(accent2.r, accent2.g, accent2.b, 0.45 + 0.40 * blink2))
			if glow_on:
				draw_circle(Vector2(ax, atop), 6.0 + 3.0 * blink2, Color(accent2.r, accent2.g, accent2.b, 0.06 + 0.05 * blink2))

	# --- drifting energy motes ---
	if particles_on:
		for i in range(34):
			var mp := _star(i + 200, 4.0)
			var drift := fposmod(t * (0.006 + float(i % 5) * 0.002), 1.0)
			var mx := fposmod(mp.x - px * 0.03 + sin(t * 0.3 + float(i)) * 0.01, 1.0) * vp.x
			var my := fposmod(mp.y - drift - py * 0.02, 1.0) * vp.y
			var ma := 0.12 + 0.22 * sin(t * 1.6 + float(i) * 2.1)
			var mc := accent2 if i % 3 == 0 else accent
			draw_circle(Vector2(mx, my), 1.0 + float(i % 3) * 0.5, Color(mc.r, mc.g, mc.b, maxf(0.0, ma)))

	# --- pointer-reactive glow (soft follow light, cold colors only) ---
	if glow_on:
		var pg := Vector2(vp.x * 0.5 + px * vp.x * 0.24, vp.y * 0.5 + py * vp.y * 0.22)
		_soft_blob(pg, vmin * 0.26, Color(accent2.r, accent2.g, accent2.b, 0.035 + 0.02 * _hover_boost), 5)

	# --- left readability veil + slim technical rail ---
	for i in range(10):
		var vk := float(i) / 9.0
		var vw := (col_x + col_w + 90.0) * (1.0 - vk * 0.62)
		draw_rect(Rect2(0.0, 0.0, vw, vp.y), Color(0.006, 0.012, 0.045, 0.040))
	var bottom_line_y := vp.y - float(g["bottom_pad"]) - 12.0
	if glow_on:
		var rail_x := col_x - 4.0
		draw_line(Vector2(rail_x, logo_top + u * 1.5), Vector2(rail_x, bottom_line_y), Color(accent2.r, accent2.g, accent2.b, 0.20), 1.2, true)
		for i in range(9):
			var ty := lerpf(logo_top + u * 1.5, bottom_line_y, float(i) / 8.0)
			draw_line(Vector2(rail_x, ty), Vector2(rail_x + 4.0, ty), Color(accent2.r, accent2.g, accent2.b, 0.38), 1.2, true)
		var scan_y := fposmod(t * 30.0, maxf(1.0, vp.y - 60.0)) + 30.0
		draw_line(Vector2(rail_x, scan_y), Vector2(rail_x, scan_y + 22.0), Color(accent2.r, accent2.g, accent2.b, 0.48), 1.8, true)

	# --- clean animated GRAVION emblem ---
	var reveal_raw := clampf((_t - 0.03) / 0.55, 0.0, 1.0)
	var reveal := 1.0 - pow(1.0 - reveal_raw, 3.0)
	var logo_origin := Vector2(col_x + 4.0, logo_top + u * 0.7 + (1.0 - reveal) * u * 0.8)
	_draw_logo(logo_origin, u, accent, accent2, glow_on, reveal)
	var sub := GameState.txt("ГРАВИТАЦИОННЫЕ ГОЛОВОЛОМКИ", "GRAVITY PUZZLE ADVENTURE")
	var sfs := int(clampf(u * 0.76, 9.0, 13.0))
	var sub_pos := Vector2(logo_origin.x + 1.0, logo_origin.y + u * 7.20)
	draw_string(font, sub_pos + Vector2(1.0, 1.4), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.0, 0.01, 0.05, 0.55 * reveal))
	draw_string(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.70, 0.83, 1.0, 0.86 * reveal))
	var line_y := logo_origin.y + u * 7.92
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + col_w - 24.0, line_y), Color(accent2.r, accent2.g, accent2.b, 0.30 * reveal), 1.2, true)
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + col_w * 0.30, line_y), Color(accent2.r, accent2.g, accent2.b, 0.68 * reveal), 1.6, true)
	var dia := Vector2(col_x + col_w - 14.0, line_y)
	draw_colored_polygon(PackedVector2Array([dia + Vector2(0, -4), dia + Vector2(4, 0), dia + Vector2(0, 4), dia + Vector2(-4, 0)]), Color(accent2.r, accent2.g, accent2.b, 0.85 * reveal))

	# --- near station floor / catwalk ---
	var floor_top := ground_y
	draw_rect(Rect2(0.0, floor_top, vp.x, vp.y - floor_top), Color(0.016, 0.030, 0.095, 0.98))
	var floor_grad := Color(wall.r, wall.g, wall.b, 0.25)
	draw_rect(Rect2(0.0, floor_top + 3.0, vp.x, (vp.y - floor_top) * 0.5), floor_grad)
	draw_rect(Rect2(0.0, floor_top, vp.x, 2.4), Color(edge.r, edge.g, edge.b, 0.52))
	draw_rect(Rect2(0.0, floor_top + 5.0, vp.x, 1.0), Color(edge.r, edge.g, edge.b, 0.14))
	# holographic perspective grid on the floor (subtle cyan lines)
	for i in range(8):
		var gyy := floor_top + 8.0 + pow(float(i) / 7.0, 1.5) * (vp.y - floor_top - 8.0)
		draw_line(Vector2(0.0, gyy), Vector2(vp.x, gyy), Color(accent2.r, accent2.g, accent2.b, 0.05 + 0.02 * float(i % 2)), 1.0, true)
	for i in range(17):
		var gx0 := vp.x * 0.5 + (float(i) - 8.0) * vp.x * 0.030 + fposmod(px * 8.0, 40.0)
		var gx1 := vp.x * 0.5 + (float(i) - 8.0) * vp.x * 0.115 + fposmod(px * 8.0, 40.0) * 2.0
		draw_line(Vector2(gx0, floor_top + 6.0), Vector2(gx1, vp.y), Color(accent2.r, accent2.g, accent2.b, 0.055), 1.0, true)
	# panel seams + inner cyan/violet status strips (no hazard/orange stripes)
	for i in range(12):
		var gx := float(i) * (vp.x / 11.0) + fposmod(px * 8.0, vp.x / 11.0)
		draw_line(Vector2(gx, floor_top + 8.0), Vector2(gx - 24.0, vp.y), Color(0.0, 0.0, 0.0, 0.28), 1.6)
	for i in range(8):
		var vx := vp.x * 0.18 + float(i) * 132.0
		if vx > vp.x - 16.0:
			continue
		draw_rect(Rect2(vx, floor_top + 18.0, 30.0, 3.0), Color(0.0, 0.0, 0.0, 0.28))
		var sp := 0.32 + 0.26 * (0.5 + 0.5 * sin(t * 1.8 + float(i) * 1.1))
		draw_rect(Rect2(vx + 3.0, floor_top + 18.5, 11.0, 2.0), Color(accent2.r, accent2.g, accent2.b, sp))
	draw_line(Vector2(0.0, floor_top + 44.0), Vector2(vp.x * 0.52, floor_top + 44.0), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.50), 4.2)
	draw_line(Vector2(0.0, floor_top + 45.0), Vector2(vp.x * 0.52, floor_top + 45.0), Color(1, 1, 1, 0.07), 1.0)

	# --- slow scanning beam across the whole scene ---
	if glow_on:
		var beam_x := fposmod(t * 0.035, 1.35) * vp.x - vp.x * 0.12
		draw_colored_polygon(PackedVector2Array([
			Vector2(beam_x, 0.0), Vector2(beam_x + vp.x * 0.08, 0.0),
			Vector2(beam_x - vp.x * 0.05, vp.y), Vector2(beam_x - vp.x * 0.13, vp.y)
		]), Color(accent2.r, accent2.g, accent2.b, 0.024))
		draw_line(Vector2(beam_x + vp.x * 0.08, 0.0), Vector2(beam_x - vp.x * 0.05, vp.y), Color(accent2.r, accent2.g, accent2.b, 0.055), 1.2, true)

	# --- platform + BIG detailed cold-palette robot on the right ---
	var k := clampf(minf(vp.y / 720.0 * 3.85, vp.x / 1280.0 * 4.05), 1.90, 5.40)
	var plat_w := clampf(146.0 * k, 300.0, vp.x * 0.46)
	var pu := plat_w / 436.0
	var plat_h := clampf(24.0 * pu, 18.0, 34.0)
	var plat_x := vp.x - plat_w - clampf(vp.x * 0.045, 14.0, 64.0)
	var plat_y := floor_top - 5.0 * pu
	var plat := Rect2(plat_x, plat_y, plat_w, plat_h)
	draw_rect(Rect2(plat.position + Vector2(0.0, 5.0 * pu), plat.size), Color(0.0, 0.0, 0.0, 0.35), true)
	draw_rect(plat, Color(0.040, 0.070, 0.19, 0.98))
	draw_rect(Rect2(plat.position, Vector2(plat.size.x, 2.4)), Color(edge.r, edge.g, edge.b, 0.62))
	draw_rect(Rect2(plat.position + Vector2(0.0, plat_h - 4.0), Vector2(plat.size.x, 4.0)), Color(0.0, 0.0, 0.0, 0.36))
	draw_line(Vector2(plat.position.x + 12.0 * pu, plat.position.y + 16.0 * pu), Vector2(plat.position.x + plat.size.x - 12.0 * pu, plat.position.y + 16.0 * pu), Color(1, 1, 1, 0.08), 1.0)
	for i in range(7):
		var rx := plat.position.x + (18.0 + float(i) * 62.0) * pu
		draw_rect(Rect2(rx, plat.position.y + 8.0 * pu, 30.0 * pu, 7.0 * pu), Color(0.0, 0.0, 0.0, 0.22))
		if i % 2 == 0 and glow_on:
			var psp := 0.34 + 0.26 * (0.5 + 0.5 * sin(t * 2.0 + float(i) * 0.9))
			draw_rect(Rect2(rx + 5.0 * pu, plat.position.y + 10.5 * pu, 20.0 * pu, 2.0 * pu), Color(accent2.r, accent2.g, accent2.b, psp))
	for i in range(3):
		var sx := plat.position.x + (44.0 + float(i) * 164.0) * pu
		draw_rect(Rect2(sx, plat.end.y, 22.0 * pu, 46.0 * pu), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.90))
		draw_line(Vector2(sx + 4.0, plat.end.y + 4.0), Vector2(sx + 4.0, plat.end.y + 42.0 * pu), Color(edge.r, edge.g, edge.b, 0.16), 1.4)
	# scan halo under hover / reaction
	if glow_on and _hover_boost > 0.02:
		var halo_c := Vector2(plat.position.x + plat.size.x * 0.5, plat_y)
		draw_arc(halo_c, plat_w * (0.42 + 0.05 * sin(t * 3.0)), PI, TAU, 36, Color(accent2.r, accent2.g, accent2.b, 0.16 + 0.16 * _hover_boost), 2.0, true)
	var robot_pos := Vector2(plat.position.x + plat.size.x * 0.50, plat_y - 1.0)
	_draw_menu_robot(robot_pos, accent, accent2, edge, glow_on, k)
# ---------------------------------------------------------------------------
# Detailed cold-palette menu robot (procedural vector art, living animation)
# ---------------------------------------------------------------------------

func _draw_armor_segment(a: Vector2, b: Vector2, w0: float, w1: float, fill: Color, border: Color, bw := 1.4) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized()
	var p0 := a + n * w0 * 0.5
	var p1 := a - n * w0 * 0.5
	var p2 := b - n * w1 * 0.5
	var p3 := b + n * w1 * 0.5
	draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), fill)
	if bw > 0.0:
		draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), border, bw, true)
		draw_line(a + n * w0 * 0.24, b + n * w1 * 0.24, Color(1, 1, 1, 0.12), maxf(0.8, bw * 0.7), true)

func _draw_menu_robot(pos: Vector2, accent: Color, accent2: Color, edge: Color, glow_on: bool, k: float) -> void:
	var t := _t
	var sc := k / 2.15
	var bob := sin(t * 1.8) * 0.65
	var crouch := 0.0
	if _pose == 2:
		crouch = 5.5 + sin(t * 2.2) * 0.6
		bob = 0.0
	elif _pose == 1:
		bob -= 1.2
	var react_bounce := 0.0
	if _react > 0.0:
		react_bounce = -absf(sin(_react * PI * 2.0)) * 2.5 * _react
	var lift := bob + react_bounce
	# cold blue-violet metal palette with pale blue ram-light outline
	var outline := Color(0.76, 0.86, 1.0, 0.92)
	var outline_soft := Color(0.52, 0.68, 0.96, 0.62)
	var metal_deep := Color(0.045, 0.065, 0.17)
	var metal_dark := Color(0.075, 0.105, 0.255)
	var metal_mid := Color(0.155, 0.225, 0.475)
	var metal_light := Color(0.265, 0.36, 0.675)
	var metal_hi := Color(0.47, 0.62, 0.93)
	var joint := Color(0.095, 0.14, 0.33)
	var visor := Color(0.018, 0.028, 0.10)
	var eye_col := accent2.lerp(Color(0.86, 0.97, 1.0), 0.55)
	if _react > 0.35:
		eye_col = eye_col.lerp(Color(1, 1, 1), 0.30)
	var look_at_camera := absf(_look_h) < 0.2 and absf(_look_v) < 0.2

	# soft ambient glow behind the robot
	if glow_on:
		_soft_blob(pos + Vector2(0.0, -84.0 * k), 166.0 * sc, Color(accent.r, accent.g, accent.b, 0.18), 6)
		_soft_blob(pos + Vector2(0.0, -78.0 * k), 94.0 * sc, Color(accent2.r, accent2.g, accent2.b, 0.08), 5)
	# shadow + cyan contact light on the platform
	_draw_ellipse(pos + Vector2(0.0, 2.0 * sc), Vector2(104.0, 11.0) * sc, Color(0, 0, 0, 0.42))
	if glow_on:
		_draw_ellipse(pos + Vector2(0.0, 0.0), Vector2(86.0, 6.5) * sc, Color(accent2.r, accent2.g, accent2.b, 0.12))

	draw_set_transform(pos, 0.0, Vector2(k, k))
	var base := Vector2(0.0, lift)

	# --- back canisters behind torso ---
	_draw_chamfer_rect(base + Vector2(-27.0, -78.0), Vector2(12.0, 28.0), 3.5, metal_deep, outline_soft, 1.1)
	_draw_chamfer_rect(base + Vector2(27.0, -78.0), Vector2(12.0, 28.0), 3.5, metal_deep, outline_soft, 1.1)
	draw_line(base + Vector2(-27.0, -87.0), base + Vector2(-27.0, -69.0), Color(accent2.r, accent2.g, accent2.b, 0.55), 1.6, true)
	draw_line(base + Vector2(27.0, -87.0), base + Vector2(27.0, -69.0), Color(accent2.r, accent2.g, accent2.b, 0.55), 1.6, true)

	# --- legs: thigh / shin armor, knee joints, detailed boots ---
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		var hip := base + Vector2(sf * 13.5, -47.0 + crouch * 0.25)
		var knee := base + Vector2(sf * (16.5 + crouch * 0.8), -28.0 + crouch * 0.55)
		var ankle := base + Vector2(sf * (15.0 + crouch * 0.45), -9.5 + crouch * 0.15)
		_draw_armor_segment(hip, knee, 13.0, 11.5, metal_mid, outline, 1.6)
		draw_line(hip + Vector2(sf * 2.0, -2.0), knee + Vector2(sf * 1.0, 2.5), Color(1, 1, 1, 0.10), 1.4, true)
		_draw_armor_segment(knee, ankle, 11.5, 10.5, metal_dark.lerp(metal_mid, 0.35), outline, 1.5)
		draw_line(knee + Vector2(sf * 2.2, 2.0), ankle + Vector2(sf * 1.8, -1.0), Color(accent2.r, accent2.g, accent2.b, 0.40), 1.3, true)
		# knee joint
		draw_circle(knee, 6.2, outline)
		draw_circle(knee, 4.8, metal_light)
		draw_circle(knee, 2.4, joint)
		draw_arc(knee, 3.6, 0.0, TAU, 14, Color(accent2.r, accent2.g, accent2.b, 0.55), 0.9, true)
		# hip joint
		draw_circle(hip, 6.4, outline)
		draw_circle(hip, 5.0, metal_mid)
		draw_circle(hip, 2.2, joint)
		# boot
		var boot_c := base + Vector2(sf * 16.5, -4.5 + crouch * 0.1)
		_draw_chamfer_rect(boot_c, Vector2(26.0, 11.5), 3.5, metal_light, outline, 1.8)
		draw_rect(Rect2(boot_c + Vector2(-11.5, 3.2), Vector2(23.0, 2.4)), metal_deep, true)
		draw_line(boot_c + Vector2(-8.0, -3.4), boot_c + Vector2(8.0, -3.4), Color(1, 1, 1, 0.24), 1.5, true)
		draw_rect(Rect2(boot_c + Vector2(sf * 4.5 - 1.4, 0.3), Vector2(2.8, 2.6)), Color(accent2.r, accent2.g, accent2.b, 0.72), true)
		draw_line(boot_c + Vector2(sf * 9.0, -4.5), boot_c + Vector2(sf * 9.0, 3.8), Color(0, 0, 0, 0.25), 1.2, true)

	# --- pelvis / belt ---
	var pelvis_c := base + Vector2(0.0, -52.5 - crouch * 0.30)
	_draw_chamfer_rect(pelvis_c, Vector2(42.0, 16.0), 4.5, metal_dark, outline, 1.8)
	draw_rect(Rect2(pelvis_c + Vector2(-15.0, -5.5), Vector2(30.0, 2.6)), Color(accent.r, accent.g, accent.b, 0.55), true)
	draw_line(pelvis_c + Vector2(-13.0, 5.0), pelvis_c + Vector2(13.0, 5.0), Color(1, 1, 1, 0.12), 1.2, true)
	draw_circle(pelvis_c + Vector2(0.0, 3.0), 2.6, accent2)
	draw_circle(pelvis_c + Vector2(0.0, 3.0), 1.1, Color(1, 1, 1, 0.85))

	# --- torso / chest armor with glowing core ---
	var torso_c := base + Vector2(0.0, -78.0 - crouch * 0.45 + sin(t * 1.9) * 0.45)
	_draw_chamfer_rect(torso_c, Vector2(54.0, 38.0), 7.0, metal_mid, outline, 2.2)
	draw_line(torso_c + Vector2(-18.0, -16.5), torso_c + Vector2(18.0, -16.5), Color(1, 1, 1, 0.30), 1.8, true)
	draw_line(torso_c + Vector2(-23.0, -11.0), torso_c + Vector2(-23.0, 12.0), Color(1, 1, 1, 0.11), 1.4, true)
	draw_line(torso_c + Vector2(23.0, -10.0), torso_c + Vector2(23.0, 12.0), Color(0, 0, 0, 0.20), 1.4, true)
	_draw_chamfer_rect(torso_c + Vector2(0.0, -16.0), Vector2(42.0, 9.0), 3.0, metal_dark, outline_soft, 1.2)
	_draw_chamfer_rect(torso_c + Vector2(0.0, 2.0), Vector2(40.0, 25.0), 5.5, metal_dark, Color(accent2.r, accent2.g, accent2.b, 0.34), 1.3)
	for i in range(3):
		draw_line(torso_c + Vector2(-24.0, -4.0 + float(i) * 4.2), torso_c + Vector2(-19.5, -4.0 + float(i) * 4.2), Color(0, 0, 0, 0.38), 1.3, true)
		draw_line(torso_c + Vector2(19.5, -4.0 + float(i) * 4.2), torso_c + Vector2(24.0, -4.0 + float(i) * 4.2), Color(0, 0, 0, 0.38), 1.3, true)
	draw_rect(Rect2(torso_c + Vector2(-13.0, 8.0), Vector2(8.0, 1.8)), Color(accent2.r, accent2.g, accent2.b, 0.65), true)
	draw_rect(Rect2(torso_c + Vector2(-3.0, 8.0), Vector2(5.0, 1.8)), Color(accent.r, accent.g, accent.b, 0.55), true)
	var core_c := torso_c + Vector2(0.0, -3.0)
	var core_pulse := clampf(0.78 + 0.22 * sin(t * 3.4) + _hover_boost * 0.12, 0.0, 1.0)
	if glow_on:
		draw_circle(core_c, 14.0, Color(accent.r, accent.g, accent.b, 0.20))
		draw_circle(core_c, 9.0, Color(accent2.r, accent2.g, accent2.b, 0.16))
		for ri in range(6):
			var ra_ang := t * 0.35 + float(ri) * TAU / 6.0
			var ra_dir := Vector2(cos(ra_ang), sin(ra_ang))
			draw_line(core_c + ra_dir * 9.5, core_c + ra_dir * (12.5 + 2.8 * core_pulse), Color(accent2.r, accent2.g, accent2.b, 0.20 + 0.20 * core_pulse), 1.2, true)
	# pulsing side vent indicators
	for si in range(2):
		var sy_off := -9.0 + float(si) * 5.0
		var vp_a := 0.30 + 0.32 * (0.5 + 0.5 * sin(t * 2.4 + float(si) * 1.4))
		draw_rect(Rect2(torso_c + Vector2(-26.0, sy_off), Vector2(3.2, 2.2)), Color(accent2.r, accent2.g, accent2.b, vp_a), true)
		draw_rect(Rect2(torso_c + Vector2(22.8, sy_off), Vector2(3.2, 2.2)), Color(accent.r, accent.g, accent.b, vp_a * 0.95), true)
	var cd_outer := PackedVector2Array([
		core_c + Vector2(0.0, -9.0), core_c + Vector2(7.0, 0.0),
		core_c + Vector2(0.0, 9.0), core_c + Vector2(-7.0, 0.0),
	])
	draw_colored_polygon(cd_outer, Color(accent.r, accent.g, accent.b, core_pulse))
	draw_polyline(PackedVector2Array([cd_outer[0], cd_outer[1], cd_outer[2], cd_outer[3], cd_outer[0]]), outline, 1.4, true)
	var cd_inner := PackedVector2Array([
		core_c + Vector2(0.0, -4.2), core_c + Vector2(3.3, 0.0),
		core_c + Vector2(0.0, 4.2), core_c + Vector2(-3.3, 0.0),
	])
	draw_colored_polygon(cd_inner, Color(1, 1, 1, 0.85 * core_pulse))
	draw_circle(torso_c + Vector2(-19.0, -11.5), 1.1, Color(1, 1, 1, 0.35))
	draw_circle(torso_c + Vector2(19.0, -11.5), 1.1, Color(1, 1, 1, 0.35))

	# --- arms: shoulder pauldrons, armored segments, elbow joints, pincer claws ---
	for side in [-1.0, 1.0]:
		var sf2: float = float(side)
		var shoulder := torso_c + Vector2(sf2 * 29.0, -11.0)
		var arm_sway := sin(t * 1.7 + sf2 * 0.8) * 1.8
		var elbow := base + Vector2(sf2 * 37.5 + arm_sway * 0.35, -68.0 + arm_sway * 0.3)
		var hand := base + Vector2(sf2 * 38.5 + arm_sway * 0.5, -45.5 - arm_sway * 0.2)
		var claw := 0.0
		if sf2 > 0.0 and _react > 0.0:
			var wv := sin(t * 8.5) * 4.0
			elbow = base + Vector2(sf2 * 45.0, -87.0 + wv * 0.35)
			hand = base + Vector2(sf2 * (42.0 + wv * 1.3), -112.0 + wv)
			claw = 4.0
		elif _pose == 3 and sf2 < 0.0:
			elbow = base + Vector2(sf2 * 43.0, -66.0)
			hand = base + Vector2(sf2 * 25.0, -55.0)
		elif _button_hover >= 0 and sf2 < 0.0:
			elbow = base + Vector2(sf2 * 42.0, -71.0)
			hand = base + Vector2(sf2 * 60.0, -80.0)
			claw = 2.2
		elif _pose == 1 and sf2 > 0.0:
			elbow = base + Vector2(sf2 * 40.0, -70.0)
			hand = base + Vector2(sf2 * 42.0, -48.0)
		_draw_armor_segment(shoulder, elbow, 12.0, 10.5, metal_mid, outline, 1.5)
		_draw_armor_segment(elbow, hand, 10.5, 9.0, metal_light.lerp(metal_mid, 0.30), outline, 1.5)
		draw_circle(elbow, 5.4, outline)
		draw_circle(elbow, 4.0, metal_light)
		draw_circle(elbow, 1.7, accent2)
		# shoulder pauldron
		_draw_chamfer_rect(shoulder + Vector2(sf2 * 0.5, -1.0), Vector2(20.0, 20.0), 5.5, metal_light, outline, 1.9)
		draw_line(shoulder + Vector2(sf2 * -5.0, -7.0), shoulder + Vector2(sf2 * 5.0, -7.0), Color(1, 1, 1, 0.28), 1.4, true)
		draw_circle(shoulder + Vector2(sf2 * 0.5, 0.0), 3.0, metal_dark)
		draw_circle(shoulder + Vector2(sf2 * 0.5, 0.0), 1.6, accent2 if sf2 > 0.0 else accent)
		var sh_p := 0.5 + 0.5 * sin(t * 2.6 + sf2)
		if glow_on:
			draw_arc(shoulder + Vector2(sf2 * 0.5, 0.0), 6.8, 0.0, TAU, 16, Color(accent2.r, accent2.g, accent2.b, 0.18 + 0.28 * sh_p), 1.2, true)
		# hand + pincers
		var hdir := (hand - elbow).normalized()
		if hdir.length_squared() < 0.01:
			hdir = Vector2(0, 1)
		var hside := Vector2(-hdir.y, hdir.x)
		draw_circle(hand, 5.8, outline)
		draw_circle(hand, 4.5, metal_light)
		draw_circle(hand, 1.9, accent2)
		var prong_len := 6.5 + claw
		draw_line(hand, hand + hdir * prong_len + hside * 3.8, outline, 3.2, true)
		draw_line(hand, hand + hdir * prong_len - hside * 3.8, outline, 3.2, true)
		draw_line(hand, hand + hdir * prong_len + hside * 3.8, metal_hi, 1.6, true)
		draw_line(hand, hand + hdir * prong_len - hside * 3.8, metal_hi, 1.6, true)

	# --- neck / collar ---
	_draw_chamfer_rect(base + Vector2(0.0, -99.5 - crouch * 0.38), Vector2(18.0, 8.0), 2.2, metal_deep, outline_soft, 1.2)
	draw_line(base + Vector2(-7.0, -99.0 - crouch * 0.38), base + Vector2(7.0, -99.0 - crouch * 0.38), Color(accent2.r, accent2.g, accent2.b, 0.55), 1.6, true)

	# --- head (looks around, tilts and blinks independently) ---
	var head_c := base + Vector2(_look_h * 9.0, -121.0 + _look_v * 3.5 - crouch * 0.35 + sin(t * 1.9) * 0.25)
	var head_rot := _look_h * 0.12 - _look_v * 0.08 + sin(t * 0.7) * 0.022 - _react * 0.035
	draw_set_transform(pos + head_c * k, head_rot, Vector2(k, k))
	var hsway := sin(t * 4.0) * 1.4 + _react * 1.6
	var ant_base := Vector2(18.0, -19.0)
	var ant_tip := Vector2(23.0 + hsway * 0.4, -34.0)
	draw_line(ant_base, ant_tip, outline.darkened(0.15), 3.8, true)
	draw_line(ant_base, ant_tip, metal_hi, 2.0, true)
	if glow_on:
		draw_circle(ant_tip, 8.0, Color(accent2.r, accent2.g, accent2.b, 0.20 + _react * 0.10))
	draw_circle(ant_tip, 3.4, accent2)
	draw_circle(ant_tip, 1.4, Color(1, 1, 1, 0.88))
	if glow_on and (_react > 0.05 or _button_hover >= 0):
		for sp_i in range(3):
			var sa := t * 4.5 + float(sp_i) * TAU / 3.0
			draw_line(ant_tip, ant_tip + Vector2(cos(sa), sin(sa)) * (6.0 + 4.0 * _react), Color(accent2.r, accent2.g, accent2.b, 0.34 + 0.34 * _react), 1.2, true)
	# side ear sensors
	for side in [-1.0, 1.0]:
		var esf: float = float(side)
		var ear := Vector2(esf * 33.0, 0.0)
		draw_circle(ear, 10.8, outline.darkened(0.10))
		draw_circle(ear, 8.8, metal_dark)
		draw_arc(ear, 6.6, 0.0, TAU, 20, Color(accent2.r, accent2.g, accent2.b, 0.70), 1.8, true)
		if glow_on:
			draw_circle(ear, 3.8, Color(accent2.r, accent2.g, accent2.b, 0.45))
		draw_circle(ear, 2.6, Color(1, 1, 1, 0.9) if _react > 0.5 else accent2)
	# helmet shell + armor plates
	_draw_chamfer_rect(Vector2.ZERO, Vector2(64.0, 42.0), 10.5, metal_light, outline, 2.4)
	_draw_chamfer_rect(Vector2(0.0, -15.5), Vector2(46.0, 8.0), 2.8, metal_hi.lerp(metal_light, 0.45), outline_soft, 1.2)
	draw_line(Vector2(-16.0, -15.5), Vector2(16.0, -15.5), Color(1, 1, 1, 0.32), 1.3, true)
	_draw_chamfer_rect(Vector2(-24.0, 8.0), Vector2(9.0, 15.0), 2.5, metal_mid, outline_soft, 1.1)
	_draw_chamfer_rect(Vector2(24.0, 8.0), Vector2(9.0, 15.0), 2.5, metal_mid, outline_soft, 1.1)
	draw_line(Vector2(-20.0, -18.5), Vector2(19.0, -18.5), Color(1, 1, 1, 0.26), 1.8, true)
	draw_line(Vector2(-29.5, -8.0), Vector2(-29.5, 10.5), Color(1, 1, 1, 0.12), 1.5, true)
	draw_line(Vector2(29.5, -7.0), Vector2(29.5, 11.0), Color(0, 0, 0, 0.20), 1.5, true)
	_draw_chamfer_rect(Vector2(0.0, 13.5), Vector2(38.0, 7.0), 2.5, metal_dark, outline_soft, 1.1)
	for i in range(3):
		draw_circle(Vector2(-5.0 + float(i) * 5.0, 13.8), 1.0, Color(accent2.r, accent2.g, accent2.b, 0.62))
	# dark glass visor with an occasional scanning sweep
	_draw_chamfer_rect(Vector2(0.0, -1.5), Vector2(50.0, 26.0), 7.0, visor, Color(accent.r, accent.g, accent.b, 0.52), 1.6)
	draw_rect(Rect2(Vector2(-22.0, -12.5), Vector2(44.0, 6.0)), Color(0.08, 0.13, 0.30, 0.55), true)
	draw_line(Vector2(-21.0, 11.0), Vector2(21.0, 11.0), Color(accent.r, accent.g, accent.b, 0.16), 1.1, true)
	if glow_on:
		var scan_k := fposmod(t * 0.42 + _hover_boost * 0.25, 1.0)
		var scan_x := lerpf(-22.0, 22.0, scan_k)
		draw_line(Vector2(scan_x, -11.5), Vector2(scan_x, 10.0), Color(accent2.r, accent2.g, accent2.b, 0.26 + 0.16 * _hover_boost), 1.2, true)
	for i in range(2):
		var refl := Vector2(-16.0 + float(i) * 10.0, -9.0)
		draw_line(refl, refl + Vector2(7.0, 0.0), Color(0.55, 0.82, 1.0, 0.16), 1.0, true)
	# glowing vertical pill eyes
	var blink_k := 0.12 if _blink_left > 0.0 else 1.0
	var eye_h := 16.0 * blink_k
	var eye_w := 8.2 if not look_at_camera else 9.0
	var eye_y := -4.0 + (16.0 - eye_h) * 0.5 + _look_v * 1.6
	var eye_x_off := _look_h * 4.4
	for side in [-1.0, 1.0]:
		var esf2: float = float(side)
		var eye_c := Vector2(esf2 * 11.5 + eye_x_off, eye_y)
		if glow_on:
			draw_circle(eye_c, 12.0, Color(accent2.r, accent2.g, accent2.b, 0.14 + _react * 0.04))
			draw_circle(eye_c, 18.0, Color(accent2.r, accent2.g, accent2.b, 0.06))
		if eye_h > 2.0:
			_draw_chamfer_rect(eye_c, Vector2(eye_w, eye_h), minf(3.0, eye_h * 0.45), eye_col, Color(1, 1, 1, 0.20), 0.8)
			if eye_h > 6.0:
				draw_rect(Rect2(eye_c + Vector2(-eye_w * 0.22, -eye_h * 0.34), Vector2(maxf(1.4, eye_w * 0.28), eye_h * 0.68)), Color(1, 1, 1, 0.75), true)
		else:
			draw_line(eye_c + Vector2(-eye_w * 0.5, 0.0), eye_c + Vector2(eye_w * 0.5, 0.0), Color(eye_col.r, eye_col.g, eye_col.b, 0.85), 1.6, true)
	draw_circle(Vector2(21.0, 10.0), 1.5, Color(accent2.r, accent2.g, accent2.b, 0.80))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# small scan arc near the head on hover / reaction
	if _button_hover >= 0 or _react > 0.0:
		var head_screen := pos + head_c * k
		var aa := 0.24 + 0.12 * sin(t * 5.0)
		draw_arc(head_screen, 94.0 * sc, -PI * 0.92, -PI * 0.56, 16, Color(accent2.r, accent2.g, accent2.b, aa), 1.4, true)
		var ap := head_screen + Vector2(cos(-PI * 0.74), sin(-PI * 0.74)) * 94.0 * sc
		draw_circle(ap, 1.8, Color(accent2.r, accent2.g, accent2.b, 0.55))
