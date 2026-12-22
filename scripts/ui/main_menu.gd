extends Control
## Main menu: reference-driven composition for every world.
## World 1 (reference): light blue sky, white clouds, white stone ruins/arch, white platform,
## clean white/neon GRAVION emblem with compass star, large white/black "07" robot with scarf
## sitting on the right. Worlds 2-5 keep the same layout but retheme sky, ruins and accents.
## All visuals are procedural vector art (no baked reference text/buttons).

class GravionMenuButton:
	extends Button
	var label_text := ""
	var action_id := ""
	var icon_kind := "play"
	var primary := false
	var accent := Color("#3aa0ff")
	var accent2 := Color("#8fe6ff")
	var ink := Color("#ffffff")
	var ink_soft := Color("#d9ecff")
	var shadow_col := Color(0.01, 0.05, 0.16, 0.6)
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
		var live := 1.0 if not disabled else 0.40
		var pulse := 0.5 + 0.5 * sin(t * 2.1)
		var slide := 0.0
		if not disabled:
			slide = lerpf(0.0, 16.0, hv) - (5.0 if held else 0.0)
		var row_y := h * 0.5
		var fs := int(clampf(h * 0.40, 22.0, 31.0))
		var txt := label_text
		# icon (clean blue glyph like the reference list, no plate)
		var ir := minf(h * 0.20, 19.0)
		var ic_c := Vector2(16.0 + slide * 0.65, row_y)
		var icon_live := live * (0.76 + 0.24 * hv)
		if primary and not disabled:
			icon_live = minf(1.0, 0.86 + 0.14 * pulse)
		var fg := Color(ink.r, ink.g, ink.b, 0.92 * icon_live)
		var neon := Color(accent2.r, accent2.g, accent2.b, (0.68 + 0.32 * hv) * icon_live)
		if disabled:
			fg = Color(ink_soft.r, ink_soft.g, ink_soft.b, 0.34)
			neon = Color(accent2.r, accent2.g, accent2.b, 0.20)
		_draw_icon(ic_c, ir, fg, neon)
		# label (big modern typography, subtle dark lift for light skies)
		var tx := 46.0 + slide
		var max_tw := w - tx - 46.0
		var est := float(txt.length()) * float(fs) * 0.60
		if est > max_tw and max_tw > 24.0:
			fs = maxi(16, int(float(fs) * max_tw / est))
		var ty := row_y + float(fs) * 0.36
		var tc := Color(ink_soft.r, ink_soft.g, ink_soft.b, 0.90)
		if disabled:
			tc = Color(ink_soft.r, ink_soft.g, ink_soft.b, 0.42)
		elif primary:
			tc = Color(ink.r, ink.g, ink.b, 0.99)
		elif hv > 0.01:
			tc = tc.lerp(Color(ink.r, ink.g, ink.b, 1.0), hv)
		# soft neon glow on hover / active row
		if not disabled and (hv > 0.02 or primary):
			var ga := (0.12 + 0.20 * hv) + (0.05 * pulse if primary else 0.0)
			var gc := Color(accent2.r, accent2.g, accent2.b, ga)
			for off in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.6)]:
				var offv: Vector2 = off
				draw_string(font, Vector2(tx, ty) + offv, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, gc)
		if not disabled:
			draw_string(font, Vector2(tx + 1.3, ty + 2.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, shadow_col)
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
		# minimal accent: thin vertical line on the left
		var bar_h := h * lerpf(0.30, 0.62, hv)
		if primary and not disabled:
			bar_h = maxf(bar_h, h * 0.50)
		var bar_x := 2.0 + slide * 0.30
		var bar_col := Color(accent2.r, accent2.g, accent2.b, (0.30 + 0.62 * hv) * live)
		if primary and not disabled:
			bar_col = accent2.lerp(Color(1.0, 1.0, 1.0, 1.0), 0.35 + 0.20 * pulse)
		elif disabled:
			bar_col = Color(accent2.r, accent2.g, accent2.b, 0.22)
		if hv > 0.02 or primary or not disabled:
			draw_line(Vector2(bar_x, row_y - bar_h * 0.5), Vector2(bar_x, row_y + bar_h * 0.5), bar_col, 2.8, true)
			if not disabled and (hv > 0.02 or primary):
				draw_line(Vector2(bar_x + 2.0, row_y - bar_h * 0.5), Vector2(bar_x + 2.0, row_y + bar_h * 0.5), Color(accent2.r, accent2.g, accent2.b, (0.12 + 0.18 * hv) * live), 4.5, true)
		# thin separator + animated underline (no box)
		var line_x0 := 46.0
		var line_x1 := w - 30.0
		var line_y := h - 6.0
		draw_line(Vector2(line_x0, line_y), Vector2(line_x1, line_y), Color(ink.r, ink.g, ink.b, 0.13 * live), 1.0, true)
		var fill_ratio := hv
		if primary and not disabled:
			fill_ratio = maxf(0.34 + 0.10 * pulse, hv)
		if not disabled and fill_ratio > 0.01:
			var ux1 := line_x0 + (line_x1 - line_x0) * fill_ratio * 0.82
			draw_line(Vector2(line_x0, line_y), Vector2(ux1, line_y), Color(accent2.r, accent2.g, accent2.b, 0.60 + 0.28 * hv), 2.0, true)
			draw_circle(Vector2(ux1, line_y), 2.2 + 0.6 * hv, Color(1, 1, 1, 0.88 * maxf(hv, 0.55 if primary else 0.0)))
		# right affordance: lock or chevron
		var ax := w - 22.0 + hv * 4.0
		var ay := row_y
		if disabled:
			var lc := Color(ink_soft.r, ink_soft.g, ink_soft.b, 0.40)
			draw_arc(Vector2(ax, ay - 2.5), 4.6, PI, TAU, 12, lc, 1.8, true)
			draw_rect(Rect2(ax - 6.2, ay - 2.5, 12.4, 9.0), lc, false, 1.8)
			draw_circle(Vector2(ax, ay + 2.0), 1.3, lc)
		else:
			var ac := Color(accent2.r, accent2.g, accent2.b, 0.28 + 0.58 * hv)
			var off := 0.0
			if primary:
				ac = Color(accent2.r, accent2.g, accent2.b, 0.74 + 0.20 * pulse)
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
	_world = 1 if not has_save else clampi(int((unlocked - 1) / 30.0) + 1, 1, 5)
	_build_ui()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	call_deferred("_layout")
	if not GameState.language_changed.is_connected(_rebuild_labels):
		GameState.language_changed.connect(_rebuild_labels)
	call_deferred("_play_intro")

func _theme() -> Dictionary:
	# Full menu art direction per world; composition stays identical (logo top-left,
	# buttons left, ruins/arch centre, large robot on platform right).
	var th := {
		"sky_top": Color("#174fb8"), "sky_mid": Color("#3b8fe6"), "sky_low": Color("#b8e6ff"),
		"sun": Color("#f2fbff"), "cloud": Color("#ffffff"), "cloud_shade": Color("#b9d9f4"),
		"far": Color("#9fc2e8"), "mid": Color("#c8dcf2"), "stone": Color("#f5f9ff"),
		"stone_shade": Color("#b9d0e8"), "stone_line": Color("#6f93bd"),
		"veil": Color("#071c4a"), "accent": Color("#3aa5ff"), "accent2": Color("#8fe6ff"),
		"glow": Color("#ffffff"), "ink": Color("#ffffff"), "ink_soft": Color("#d9ecff"),
		"footer": Color("#cfe4ff"),
	}
	match _world:
		2:
			th["sky_top"] = Color("#170c07")
			th["sky_mid"] = Color("#5b2c0d")
			th["sky_low"] = Color("#d9791f")
			th["sun"] = Color("#ffd27a")
			th["cloud"] = Color("#2c1c14")
			th["cloud_shade"] = Color("#1a110d")
			th["far"] = Color("#3a2415")
			th["mid"] = Color("#5a381c")
			th["stone"] = Color("#c28d4d")
			th["stone_shade"] = Color("#6e4a25")
			th["stone_line"] = Color("#ffb347")
			th["veil"] = Color("#100805")
			th["accent"] = Color("#ff8a2b")
			th["accent2"] = Color("#ffd95a")
			th["glow"] = Color("#ffb347")
			th["ink"] = Color("#fff3de")
			th["ink_soft"] = Color("#ffe3bd")
			th["footer"] = Color("#ffd9a3")
		3:
			th["sky_top"] = Color("#0b4f52")
			th["sky_mid"] = Color("#2f9f98")
			th["sky_low"] = Color("#dffdf6")
			th["sun"] = Color("#f6fffd")
			th["cloud"] = Color("#ffffff")
			th["cloud_shade"] = Color("#c4e8e0")
			th["far"] = Color("#8dcfc6")
			th["mid"] = Color("#c6ebe5")
			th["stone"] = Color("#f6fffd")
			th["stone_shade"] = Color("#a8d9d0")
			th["stone_line"] = Color("#4d9f95")
			th["veil"] = Color("#053a3a")
			th["accent"] = Color("#2fe0c0")
			th["accent2"] = Color("#b8fff4")
			th["glow"] = Color("#eafffb")
			th["ink"] = Color("#ffffff")
			th["ink_soft"] = Color("#d6fff8")
			th["footer"] = Color("#c7f7ee")
		4:
			th["sky_top"] = Color("#0e0418")
			th["sky_mid"] = Color("#33104a")
			th["sky_low"] = Color("#7a1d63")
			th["sun"] = Color("#ff4d6a")
			th["cloud"] = Color("#3c1b52")
			th["cloud_shade"] = Color("#24102f")
			th["far"] = Color("#3a1d4f")
			th["mid"] = Color("#55256c")
			th["stone"] = Color("#9a63b5")
			th["stone_shade"] = Color("#4d2b63")
			th["stone_line"] = Color("#b6ff4a")
			th["veil"] = Color("#0c0315")
			th["accent"] = Color("#b6ff4a")
			th["accent2"] = Color("#c6ff5e")
			th["glow"] = Color("#b24dff")
			th["ink"] = Color("#f7ffe9")
			th["ink_soft"] = Color("#e1ffbf")
			th["footer"] = Color("#d9c9ff")
		5:
			th["sky_top"] = Color("#04031f")
			th["sky_mid"] = Color("#18105c")
			th["sky_low"] = Color("#4636b8")
			th["sun"] = Color("#f2ecff")
			th["cloud"] = Color("#3b2f9c")
			th["cloud_shade"] = Color("#231a6a")
			th["far"] = Color("#2b227a")
			th["mid"] = Color("#4a3fae")
			th["stone"] = Color("#d9d2ff")
			th["stone_shade"] = Color("#7a70c8")
			th["stone_line"] = Color("#bfb4ff")
			th["veil"] = Color("#03021a")
			th["accent"] = Color("#7b6bff")
			th["accent2"] = Color("#efe7ff")
			th["glow"] = Color("#ffffff")
			th["ink"] = Color("#ffffff")
			th["ink_soft"] = Color("#e6e0ff")
			th["footer"] = Color("#d2c9ff")
	return th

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
	var th := _theme()
	var accent: Color = th["accent"]
	var accent2: Color = th["accent2"]
	var ink: Color = th["ink"]
	var ink_soft: Color = th["ink_soft"]
	var shadow: Color = th["veil"]
	shadow.a = 0.62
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
		b.ink = ink
		b.ink_soft = ink_soft
		b.shadow_col = shadow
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
	var footer_col: Color = th["footer"]
	footer_col.a = 0.82
	_footer = UITheme.label("v1.0.0  •  " + world_txt, 13, footer_col)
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
	# Emblem: compass star + 36.6u lettering, total ~38u wide; height ~8.1u.
	var unit := minf(col_w / 38.2, vp.y * 0.0178)
	var logo_h := unit * 8.5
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

func _draw_ellipse(center: Vector2, radii: Vector2, tint: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(28):
		var a := TAU * float(i) / 28.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, tint)

func _soft_blob(c: Vector2, r: float, col: Color, steps := 8) -> void:
	for i in range(steps):
		var k := 1.0 - float(i) / float(steps)
		draw_circle(c, r * (0.30 + 0.70 * k), Color(col.r, col.g, col.b, col.a / float(steps)))

func _draw_cloud(c: Vector2, s: float, col: Color, shade: Color, alpha: float) -> void:
	var body := Color(col.r, col.g, col.b, alpha)
	var low := Color(shade.r, shade.g, shade.b, alpha * 0.85)
	# base shade bank
	_draw_ellipse(c + Vector2(0.0, s * 0.16), Vector2(s * 1.25, s * 0.30), low)
	# puffs
	_draw_ellipse(c + Vector2(-s * 0.62, s * 0.02), Vector2(s * 0.48, s * 0.32), body)
	_draw_ellipse(c + Vector2(-s * 0.18, -s * 0.14), Vector2(s * 0.56, s * 0.42), body)
	_draw_ellipse(c + Vector2(s * 0.34, -s * 0.08), Vector2(s * 0.50, s * 0.36), body)
	_draw_ellipse(c + Vector2(s * 0.76, s * 0.05), Vector2(s * 0.40, s * 0.25), body)
	# lit top highlight
	_draw_ellipse(c + Vector2(-s * 0.20, -s * 0.26), Vector2(s * 0.36, s * 0.20), Color(1, 1, 1, alpha * 0.35))

func _draw_poly(pts: PackedVector2Array, fill: Color, border: Color, bw := 1.0) -> void:
	draw_colored_polygon(pts, fill)
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, true)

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
		draw_line(a + n * w0 * 0.24, b + n * w1 * 0.24, Color(1, 1, 1, 0.16), maxf(0.8, bw * 0.7), true)

func _draw_star_4(c: Vector2, rv: float, rh: float, rd: float, rot: float, fill: Color, border: Color, bw := 1.0) -> void:
	var pts := PackedVector2Array()
	var main_pts := [Vector2(0.0, -rv), Vector2(rh, 0.0), Vector2(0.0, rv), Vector2(-rh, 0.0)]
	var diag_pts := [
		Vector2(rh * 0.70, -rv * 0.70).normalized() * rd,
		Vector2(rh * 0.70, rv * 0.70).normalized() * rd,
		Vector2(-rh * 0.70, rv * 0.70).normalized() * rd,
		Vector2(-rh * 0.70, -rv * 0.70).normalized() * rd,
	]
	for i in range(4):
		var mp: Vector2 = main_pts[i]
		var dp: Vector2 = diag_pts[i]
		pts.append(c + mp.rotated(rot))
		pts.append(c + (mp * 0.20 + dp * 0.20).rotated(rot))
		pts.append(c + dp.rotated(rot))
		pts.append(c + (dp * 0.20 + (main_pts[(i + 1) % 4] as Vector2) * 0.20).rotated(rot))
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, true)
	draw_colored_polygon(pts, fill)

# ---------------------------------------------------------------------------
# Clean animated GRAVION emblem: white compass star + upright geometric letters
# ---------------------------------------------------------------------------

func _draw_logo(origin: Vector2, u: float, accent: Color, accent2: Color, veil: Color, glow_on: bool, reveal: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.8)
	var ra := clampf(reveal, 0.0, 1.0)
	if ra <= 0.001:
		return
	var shadow := Color(veil.r, veil.g, veil.b, 0.62 * ra)
	var white_col := Color(0.985, 0.995, 1.0, 0.98 * ra)
	var soft_white := Color(0.86, 0.94, 1.0, 0.96 * ra)
	var glow_a := (0.16 + 0.06 * pulse) * ra
	var glow_a2 := (0.22 + 0.08 * pulse) * ra
	var glow_col := accent2.lerp(Color(1, 1, 1), 0.62)
	var glyphs := {
		"G": [[Vector2(4, 0.9), Vector2(3.1, 0), Vector2(0.9, 0), Vector2(0, 0.9), Vector2(0, 5.1), Vector2(0.9, 6), Vector2(3.1, 6), Vector2(4, 5.1), Vector2(4, 3.2), Vector2(2.2, 3.2)]],
		"R": [[Vector2(0, 6), Vector2(0, 0), Vector2(3.2, 0), Vector2(4, 0.8), Vector2(4, 2.2), Vector2(3.2, 3), Vector2(0, 3)], [Vector2(2.0, 3), Vector2(4, 6)]],
		"A": [[Vector2(0, 6), Vector2(2, 0), Vector2(4, 6)], [Vector2(0.75, 4.25), Vector2(3.25, 4.25)]],
		"V": [[Vector2(0, 0), Vector2(2, 6), Vector2(4, 0)]],
		"I": [[Vector2(0.5, 0), Vector2(0.5, 6)]],
		"N": [[Vector2(0, 6), Vector2(0, 0), Vector2(4, 6), Vector2(4, 0)]],
	}
	var off := 4.8
	var layout := [["G", 0.0], ["R", 5.0], ["A", 10.0], ["V", 15.0], ["I", 20.2], ["N", 27.8]]
	var stroke_w := u * 0.78
	var core_w := u * 0.34
	# --- compass star (reference logo mark, left of the wordmark) ---
	var sc := origin + Vector2(2.15 * u, 3.05 * u)
	var spin := sin(_t * 0.55) * 0.045
	if glow_on:
		draw_circle(sc, u * 3.4, Color(accent2.r, accent2.g, accent2.b, 0.10 * ra))
		draw_circle(sc, u * 2.2, Color(glow_col.r, glow_col.g, glow_col.b, 0.10 * ra + 0.04 * pulse * ra))
		draw_arc(sc, u * 3.35, 0.0, TAU, 40, Color(accent2.r, accent2.g, accent2.b, 0.30 * ra), u * 0.16, true)
	_draw_star_4(sc + Vector2(0.18 * u, 0.22 * u), u * 3.35, u * 2.05, u * 0.95, spin, shadow, shadow, 0.0)
	_draw_star_4(sc + Vector2(0.12 * u, 0.14 * u), u * 3.45, u * 2.12, u * 0.95, spin, shadow, shadow, 0.0)
	_draw_star_4(sc, u * 3.35, u * 2.05, u * 0.95, spin, white_col, Color(accent2.r, accent2.g, accent2.b, 0.75 * ra), u * 0.16)
	_draw_star_4(sc, u * 1.85, u * 1.10, u * 0.50, spin + 0.0, soft_white, Color(1, 1, 1, 0.0), 0.0)
	_draw_star_4(sc, u * 0.85, u * 0.48, u * 0.0, spin, Color(accent2.r, accent2.g, accent2.b, 0.95 * ra), Color(1, 1, 1, 0.65 * ra), u * 0.12)
	draw_circle(sc, u * 0.24, Color(1, 1, 1, 0.96 * ra))
	draw_circle(sc, u * 0.10, Color(accent.r, accent.g, accent.b, 0.95 * ra))
	# --- letters ---
	for li in range(layout.size()):
		var spec: Array = layout[li]
		var ch := str(spec[0])
		var xoff := (float(spec[1]) + off) * u
		var slices: Array = glyphs.get(ch, [])
		for stroke in slices:
			var pts := PackedVector2Array()
			for p in stroke:
				var pv: Vector2 = p
				pts.append(origin + Vector2(xoff + pv.x * u, pv.y * u))
			# dark drop shadow for readable white letters on bright sky
			var sh_pts := PackedVector2Array()
			for p in pts:
				sh_pts.append(p + Vector2(0.16 * u, 0.20 * u))
			draw_polyline(sh_pts, shadow, stroke_w * 1.30, true)
			if glow_on:
				draw_polyline(pts, Color(accent2.r, accent2.g, accent2.b, glow_a), stroke_w * 2.15, true)
				draw_polyline(pts, Color(accent.r, accent.g, accent.b, glow_a2), stroke_w * 1.42, true)
			draw_polyline(pts, white_col, stroke_w, true)
			draw_polyline(pts, soft_white, core_w, true)
			if pts.size() > 0:
				for p in pts:
					var pv2: Vector2 = p
					draw_circle(pv2, stroke_w * 0.5, white_col)
					draw_circle(pv2, core_w * 0.5, soft_white)
	# --- "O" as a clean luminous ring with a subtle orbit ---
	var oc := origin + Vector2((24.2 + off) * u, 3.0 * u)
	var orr := u * 2.35
	var orb_rx := u * 3.35
	var orb_ry := u * 1.12
	var orb_rot := -0.30
	var orb_sweep := 0.5 + 0.5 * sin(_t * 0.9)
	var back_pts := _orbit_points(oc, orb_rx, orb_ry, orb_rot, PI * 1.02, PI * 1.98, 24)
	if glow_on:
		draw_polyline(back_pts, Color(accent2.r, accent2.g, accent2.b, 0.10 * ra), 4.0, true)
	draw_polyline(back_pts, Color(accent2.r, accent2.g, accent2.b, 0.55 * ra), 1.5, true)
	draw_arc(oc + Vector2(0.16 * u, 0.20 * u), orr, 0.0, TAU, 44, shadow, stroke_w * 1.15, true)
	if glow_on:
		draw_circle(oc, orr * 1.55, Color(accent.r, accent.g, accent.b, (0.06 + 0.03 * pulse) * ra))
		draw_arc(oc, orr, 0.0, TAU, 44, Color(accent2.r, accent2.g, accent2.b, glow_a), stroke_w * 2.05, true)
		draw_arc(oc, orr, 0.0, TAU, 44, Color(accent.r, accent.g, accent.b, glow_a2), stroke_w * 1.32, true)
	draw_arc(oc, orr, 0.0, TAU, 44, white_col, stroke_w * 0.84, true)
	draw_arc(oc, orr, 0.0, TAU, 44, soft_white, core_w, true)
	# tiny energy core inside the O (keeps the gravity-lens idea, clean and subtle)
	var core_r := u * (0.36 + 0.045 * sin(_t * 2.6))
	if glow_on:
		draw_circle(oc, core_r * 2.4, Color(accent2.r, accent2.g, accent2.b, 0.16 * ra))
	draw_circle(oc, core_r * 1.25, Color(accent2.r, accent2.g, accent2.b, 0.45 * ra))
	draw_circle(oc, core_r, Color(1, 1, 1, 0.92 * ra))
	var front_pts := _orbit_points(oc, orb_rx, orb_ry, orb_rot, 0.02, PI - 0.02, 24)
	if glow_on:
		draw_polyline(front_pts, Color(accent2.r, accent2.g, accent2.b, 0.12 * ra), 4.0, true)
	draw_polyline(front_pts, Color(accent2.r, accent2.g, accent2.b, 0.74 * ra), 1.6, true)
	var sat_ang := _t * 0.85
	var sat := _orbit_point(oc, orb_rx, orb_ry, orb_rot, sat_ang)
	if glow_on:
		draw_circle(sat, u * 0.85, Color(accent2.r, accent2.g, accent2.b, 0.20 * ra))
	draw_circle(sat, u * 0.30, Color(accent2.r, accent2.g, accent2.b, 0.96 * ra))
	draw_circle(sat, u * 0.13, Color(1, 1, 1, 0.95 * ra))
	var sheen := _orbit_point(oc, orb_rx, orb_ry, orb_rot, PI + 0.6 + orb_sweep * 0.25)
	draw_circle(sheen, u * 0.14, Color(1, 1, 1, 0.55 * ra))

func _orbit_point(center: Vector2, rx: float, ry: float, rot: float, ang: float) -> Vector2:
	var p := Vector2(cos(ang) * rx, sin(ang) * ry)
	return center + p.rotated(rot)

func _orbit_points(center: Vector2, rx: float, ry: float, rot: float, a0: float, a1: float, segs := 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var ang := lerpf(a0, a1, float(i) / float(segs))
		pts.append(_orbit_point(center, rx, ry, rot, ang))
	return pts

# ---------------------------------------------------------------------------
# World-themed backdrop (composition identical to the reference for world 1)
# ---------------------------------------------------------------------------

func _draw_sky(th: Dictionary, vp: Vector2) -> void:
	var top: Color = th["sky_top"]
	var mid: Color = th["sky_mid"]
	var low: Color = th["sky_low"]
	for i in range(24):
		var kk := float(i) / 23.0
		var c := top.lerp(mid, clampf(kk * 1.6, 0.0, 1.0)) if kk < 0.62 else mid.lerp(low, clampf((kk - 0.62) / 0.38, 0.0, 1.0))
		draw_rect(Rect2(0.0, vp.y * kk, vp.x, vp.y / 23.0 + 1.0), c)

func _draw_clouds(th: Dictionary, vp: Vector2, t: float, px: float, py: float) -> void:
	var cloud: Color = th["cloud"]
	var shade: Color = th["cloud_shade"]
	var glow_on := bool(GameState.settings.get("glow", true))
	for i in range(8):
		var sd := _star(i + 20, 2.0)
		var depth := 0.35 + float(i % 3) * 0.28
		var drift := fposmod(t * (0.0045 + float(i % 4) * 0.0015) + sd.x, 1.25) - 0.12
		var cx := drift * vp.x - px * 18.0 * depth
		var cy := vp.y * (0.10 + sd.y * 0.42) - py * 9.0 * depth
		var s := (30.0 + float(i % 4) * 13.0) * clampf(vp.y / 720.0, 0.65, 1.25) * (0.8 + depth * 0.35)
		var a := 0.55 if _world == 2 or _world == 4 else 0.86
		_draw_cloud(Vector2(cx, cy), s, cloud, shade, a * (0.75 + 0.25 * depth))
		# extra lower wispy layer
		if i % 2 == 0:
			_draw_cloud(Vector2(fposmod(cx + vp.x * 0.46, vp.x), cy + vp.y * 0.17), s * 0.66, cloud, shade, a * 0.55)
	if glow_on and _world != 2 and _world != 4:
		# high thin sunlit cloud streaks
		for i in range(4):
			var y := vp.y * (0.16 + float(i) * 0.09)
			var x := fposmod(t * (4.0 + float(i) * 1.4) - px * 12.0 + vp.x * float(i) * 0.21, vp.x + 260.0) - 130.0
			draw_line(Vector2(x, y), Vector2(x + 180.0 + float(i) * 34.0, y), Color(1, 1, 1, 0.16), 2.0, true)

func _draw_sun(th: Dictionary, vp: Vector2, px: float, py: float, glow_on: bool) -> void:
	var sun: Color = th["sun"]
	var orb_pos := Vector2(vp.x * 0.68 - px * 10.0, vp.y * (0.30 if _world != 2 else 0.52) - py * 5.0)
	var orb_r := minf(vp.y * 0.10, 76.0)
	if _world == 2:
		orb_pos = Vector2(vp.x * 0.72 - px * 10.0, vp.y * 0.62 - py * 5.0)
		orb_r = minf(vp.y * 0.16, 120.0)
	if glow_on:
		draw_circle(orb_pos, orb_r * 3.4, Color(sun.r, sun.g, sun.b, 0.05))
		draw_circle(orb_pos, orb_r * 2.2, Color(sun.r, sun.g, sun.b, 0.08))
		draw_circle(orb_pos, orb_r * 1.45, Color(sun.r, sun.g, sun.b, 0.14))
	draw_circle(orb_pos, orb_r * 0.62, Color(sun.r, sun.g, sun.b, 0.88))
	if glow_on:
		draw_circle(orb_pos, orb_r * 0.38, Color(1, 1, 1, 0.90))

func _draw_far_islands(th: Dictionary, vp: Vector2, ground_y: float, t: float, px: float, py: float) -> void:
	var far: Color = th["far"]
	var mid: Color = th["mid"]
	var stone: Color = th["stone"]
	var shade: Color = th["stone_shade"]
	var line: Color = th["stone_line"]
	var scale_k := clampf(vp.y / 720.0, 0.72, 1.2)
	var glow_on := bool(GameState.settings.get("glow", true))
	# distant suspended islands / ruin masses
	var islands := [[0.34, 0.47, 96.0], [0.47, 0.57, 74.0], [0.59, 0.43, 64.0], [0.93, 0.52, 84.0]]
	for ii in range(islands.size()):
		var spec: Array = islands[ii]
		var ix := vp.x * float(spec[0]) - px * (7.0 + float(ii) * 2.0)
		var iy := vp.y * float(spec[1]) - py * 4.0 + sin(t * 0.25 + float(ii) * 1.3) * 4.0
		var iw := float(spec[2]) * scale_k
		# rock underside
		var under := PackedVector2Array([
			Vector2(ix - iw, iy), Vector2(ix + iw, iy),
			Vector2(ix + iw * 0.55, iy + iw * 0.30), Vector2(ix + iw * 0.12, iy + iw * 0.48),
			Vector2(ix - iw * 0.30, iy + iw * 0.28), Vector2(ix - iw * 0.72, iy + iw * 0.38),
		])
		draw_colored_polygon(under, Color(far.r, far.g, far.b, 0.78))
		# top terrace
		draw_rect(Rect2(ix - iw, iy - 5.0 * scale_k, iw * 2.0, 6.0 * scale_k), Color(mid.r, mid.g, mid.b, 0.88))
		# small ruin towers on the island
		for bi in range(3):
			var bw := (12.0 + float((ii * 7 + bi * 5) % 9)) * scale_k
			var bh := (22.0 + float((ii * 11 + bi * 17) % 38)) * scale_k
			var bx := ix - iw * 0.62 + float(bi) * iw * 0.55
			draw_rect(Rect2(bx, iy - 5.0 * scale_k - bh, bw, bh), Color(mid.r, mid.g, mid.b, 0.85))
			draw_rect(Rect2(bx, iy - 5.0 * scale_k - bh, bw, 3.0 * scale_k), Color(stone.r, stone.g, stone.b, 0.80))
			draw_line(Vector2(bx + bw * 0.5, iy - 5.0 * scale_k - bh), Vector2(bx + bw * 0.5, iy - 5.0 * scale_k - bh - 12.0 * scale_k), Color(line.r, line.g, line.b, 0.34), 1.4 * scale_k, true)
	# far horizon ruins silhouette
	for i in range(9):
		var bx2 := vp.x * (0.25 + float(i) * 0.095) - px * 12.0
		var bh2 := (34.0 + float((i * 37 + 19) % 92)) * scale_k
		var bw2 := (18.0 + float((i * 5) % 3) * 8.0) * scale_k
		var base_y := ground_y + 6.0
		draw_rect(Rect2(bx2, base_y - bh2, bw2, bh2), Color(far.r, far.g, far.b, 0.62))
		# broken tops / arches
		if i % 3 == 0:
			draw_arc(Vector2(bx2 + bw2 * 0.5, base_y - bh2), bw2 * 0.75, PI, TAU, 12, Color(far.r, far.g, far.b, 0.62), bw2 * 0.32, true)
		if i % 4 == 1:
			draw_line(Vector2(bx2 + bw2 * 0.5, base_y - bh2), Vector2(bx2 + bw2 * 0.5, base_y - bh2 - 26.0 * scale_k), Color(far.r, far.g, far.b, 0.62), 2.0 * scale_k, true)
		# sparse lit windows
		for j in range(int(bh2 / (24.0 * scale_k))):
			var wy := base_y - bh2 + 10.0 * scale_k + float(j) * 22.0 * scale_k
			var lit := (i * 5 + j * 3) % 4 == 0
			if lit:
				draw_rect(Rect2(bx2 + bw2 * 0.28, wy, bw2 * 0.42, 2.6 * scale_k), Color(line.r, line.g, line.b, 0.42))
	# world-specific distant landmarks
	match _world:
		1, 3:
			# floating white ruin fragments / birds
			for i in range(6):
				var rs := _star(i + 70, 5.0)
				var rx := vp.x * (0.36 + rs.x * 0.58) - px * 16.0
				var ry := vp.y * (0.13 + rs.y * 0.38) - py * 7.0
				var sz := (14.0 + rs.x * 18.0) * scale_k
				_draw_rot_rect(Vector2(rx, ry), Vector2(sz, sz * 0.42), rs.y * 1.2 + sin(t * 0.25 + float(i)) * 0.08, Color(stone.r, stone.g, stone.b, 0.66), Color(shade.r, shade.g, shade.b, 0.45), 1.0)
			# birds
			for i in range(4):
				var bp := Vector2(fposmod(t * (12.0 + float(i) * 3.0) + vp.x * (0.44 + float(i) * 0.11), vp.x + 80.0) - 40.0, vp.y * (0.16 + float(i) * 0.045) + sin(t * 1.4 + float(i)) * 8.0)
				var ws := 5.0 + float(i % 2) * 2.0
				draw_polyline(PackedVector2Array([bp + Vector2(-ws, -ws * 0.35), bp, bp + Vector2(ws, -ws * 0.35)]), Color(0.10, 0.20, 0.38, 0.55), 1.4, true)
		2:
			# smokestacks, cranes and heavy gears
			for i in range(5):
				var sx := vp.x * (0.34 + float(i) * 0.13) - px * 14.0
				var sh := (100.0 + float((i * 53) % 100)) * scale_k
				var sw := 24.0 * scale_k
				draw_rect(Rect2(sx, ground_y - sh, sw, sh + 20.0), Color(far.r, far.g, far.b, 0.86))
				draw_rect(Rect2(sx - 4.0 * scale_k, ground_y - sh - 6.0 * scale_k, sw + 8.0 * scale_k, 8.0 * scale_k), Color(mid.r, mid.g, mid.b, 0.92))
				# smoke puffs
				for k in range(3):
					var puff := Vector2(sx + sw * 0.5 + sin(t * 0.6 + float(i) + float(k)) * 10.0 + float(k) * 14.0, ground_y - sh - 16.0 * scale_k - float(k) * 22.0 * clampf(t * 0.2 + float(k) * 0.2, 0.2, 1.0))
					draw_circle(puff, (11.0 + float(k) * 5.0) * scale_k, Color(0.16, 0.11, 0.09, 0.22 - float(k) * 0.04))
			# gantry beam
			var crane_y := vp.y * 0.30
			draw_line(Vector2(vp.x * 0.42, crane_y), Vector2(vp.x * 0.94, crane_y - 14.0), Color(far.r, far.g, far.b, 0.85), 5.0 * scale_k, true)
			for i in range(6):
				var gx := vp.x * 0.46 + float(i) * vp.x * 0.085
				draw_line(Vector2(gx, crane_y), Vector2(gx, ground_y), Color(far.r, far.g, far.b, 0.40), 2.0 * scale_k, true)
			# giant slow gear
			var gc := Vector2(vp.x * 0.56 - px * 12.0, vp.y * 0.60)
			var gr := 58.0 * scale_k
			draw_arc(gc, gr, 0.0, TAU, 28, Color(mid.r, mid.g, mid.b, 0.70), 8.0 * scale_k, true)
			for i in range(12):
				var ga := t * 0.15 + TAU * float(i) / 12.0
				draw_line(gc + Vector2(cos(ga), sin(ga)) * gr, gc + Vector2(cos(ga), sin(ga)) * (gr + 12.0 * scale_k), Color(mid.r, mid.g, mid.b, 0.70), 6.0 * scale_k, true)
			draw_circle(gc, gr * 0.24, Color(far.r, far.g, far.b, 0.8))
		4:
			# corrupted twisted spires and acid veins
			for i in range(6):
				var sx2 := vp.x * (0.36 + float(i) * 0.11) - px * 13.0
				var sh2 := (130.0 + float((i * 61) % 110)) * scale_k
				var pts := PackedVector2Array([
					Vector2(sx2 - 16.0 * scale_k, ground_y + 8.0), Vector2(sx2 - 9.0 * scale_k, ground_y - sh2 * 0.55),
					Vector2(sx2 - 20.0 * scale_k, ground_y - sh2), Vector2(sx2 + 8.0 * scale_k, ground_y - sh2 * 0.78),
					Vector2(sx2 + 13.0 * scale_k, ground_y - sh2 * 0.4), Vector2(sx2 + 18.0 * scale_k, ground_y + 8.0),
				])
				draw_colored_polygon(pts, Color(far.r, far.g, far.b, 0.82))
				draw_line(Vector2(sx2, ground_y - sh2 * 0.7), Vector2(sx2 + 12.0 * scale_k, ground_y - sh2 * 0.96), Color(line.r, line.g, line.b, 0.34), 1.6 * scale_k, true)
				if glow_on:
					var vp2 := Vector2(sx2 + sin(t * 0.7 + float(i)) * 5.0 * scale_k, ground_y - sh2 * 0.52)
					draw_circle(vp2, 9.0 * scale_k, Color(line.r, line.g, line.b, 0.12))
					draw_circle(vp2, 3.2 * scale_k, Color(line.r, line.g, line.b, 0.65))
		5:
			# crystalline core spires + light beams
			for i in range(5):
				var sx3 := vp.x * (0.40 + float(i) * 0.12) - px * 12.0
				var sh3 := (120.0 + float((i * 59) % 120)) * scale_k
				var cp := PackedVector2Array([
					Vector2(sx3, ground_y - sh3), Vector2(sx3 + 18.0 * scale_k, ground_y),
					Vector2(sx3 - 18.0 * scale_k, ground_y),
				])
				draw_colored_polygon(cp, Color(far.r, far.g, far.b, 0.80))
				draw_polyline(PackedVector2Array([cp[0], cp[1], cp[2], cp[0]]), Color(line.r, line.g, line.b, 0.45), 1.5 * scale_k, true)
				if glow_on:
					draw_line(Vector2(sx3, ground_y - sh3), Vector2(sx3, ground_y - sh3 - 46.0 * scale_k), Color(1, 1, 1, 0.20 + 0.08 * sin(t + float(i))), 1.6 * scale_k, true)

func _draw_arch(th: Dictionary, vp: Vector2, ground_y: float, t: float, px: float, py: float, glow_on: bool) -> void:
	var stone: Color = th["stone"]
	var shade: Color = th["stone_shade"]
	var line: Color = th["stone_line"]
	var accent2: Color = th["accent2"]
	var scale_k := clampf(vp.y / 720.0, 0.72, 1.2)
	var r := vp.y * (0.255 if _world != 2 else 0.235)
	var ac := Vector2(vp.x * 0.565 - px * 10.0, ground_y - r * 0.58 - py * 5.0)
	var thick := maxf(14.0, r * 0.115) * scale_k
	var a0 := PI * 0.92
	var gap0 := PI * 1.76
	var gap1 := PI * 1.90
	var a1 := PI * 2.06
	# soft glow behind the white arch
	if glow_on:
		draw_arc(ac, r + thick * 1.4, a0, gap0, 40, Color(accent2.r, accent2.g, accent2.b, 0.08), thick * 2.2, true)
		draw_arc(ac, r + thick * 1.4, gap1, a1, 24, Color(accent2.r, accent2.g, accent2.b, 0.08), thick * 2.2, true)
	# dark under-stroke + main stone ring in two pieces (broken gap upper-right)
	for pass_i in range(3):
		var col := Color(shade.r, shade.g, shade.b, 0.85)
		var w := thick + 4.0 * scale_k
		if pass_i == 1:
			col = stone
			w = thick
		elif pass_i == 2:
			col = Color(1, 1, 1, 0.50)
			w = thick * 0.20
		var rad := r
		if pass_i == 2:
			rad = r - thick * 0.34
		draw_arc(ac, rad, a0, gap0, 42, col, w, true)
		draw_arc(ac, rad, gap1, a1, 26, col, w, true)
	# block seams along the ring
	var seam_col := Color(shade.r, shade.g, shade.b, 0.70)
	for i in range(17):
		var ang := lerpf(a0, gap0, float(i) / 16.0)
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(ac + dir * (r - thick * 0.46), ac + dir * (r + thick * 0.46), seam_col, 1.6 * scale_k, true)
	for i in range(8):
		var ang2 := lerpf(gap1, a1, float(i) / 7.0)
		var dir2 := Vector2(cos(ang2), sin(ang2))
		draw_line(ac + dir2 * (r - thick * 0.46), ac + dir2 * (r + thick * 0.46), seam_col, 1.6 * scale_k, true)
	# inner luminous trim
	if glow_on:
		draw_arc(ac, r - thick * 0.58, a0 + 0.06, gap0 - 0.04, 40, Color(accent2.r, accent2.g, accent2.b, 0.42), 2.2 * scale_k, true)
		draw_arc(ac, r - thick * 0.58, gap1 + 0.04, a1 - 0.06, 24, Color(accent2.r, accent2.g, accent2.b, 0.32), 2.0 * scale_k, true)
	# floating broken blocks near the gap
	for i in range(4):
		var ba := gap0 + 0.05 + float(i) * 0.085
		var bdir := Vector2(cos(ba), sin(ba))
		var bp := ac + bdir * (r + thick * (0.9 + 0.5 * sin(t * 0.6 + float(i))))
		var bsz := (thick * (0.42 - float(i) * 0.06))
		if bsz > 2.0:
			_draw_rot_rect(bp, Vector2(bsz * 1.25, bsz * 0.72), ba + 0.4 + sin(t * 0.4 + float(i)) * 0.12, Color(stone.r, stone.g, stone.b, 0.86), Color(shade.r, shade.g, shade.b, 0.7), 1.2)
	# arch feet / pillars anchored on the ground
	var foot_y := ground_y + 14.0 * scale_k
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		var px0 := ac.x + sf * r * 0.98
		var pw := thick * 1.30
		var ph := ground_y - ac.y - r * 0.18 + 12.0 * scale_k
		draw_rect(Rect2(px0 - pw * 0.5, ground_y - r * 0.10, pw, ph), Color(shade.r, shade.g, shade.b, 0.88))
		draw_rect(Rect2(px0 - pw * 0.6, foot_y - 8.0 * scale_k, pw * 1.2, 10.0 * scale_k), Color(stone.r, stone.g, stone.b, 0.94))
		draw_line(Vector2(px0 - pw * 0.5, ground_y - r * 0.10 + 6.0), Vector2(px0 - pw * 0.5, foot_y - 8.0), Color(1, 1, 1, 0.25), 1.4, true)
		# world-specific crystal / lamp / pipe accents
		if glow_on:
			var lc := Color(line.r, line.g, line.b, 0.55)
			draw_rect(Rect2(px0 - pw * 0.22, ground_y - r * 0.10 + 22.0 * scale_k, pw * 0.44, 5.0 * scale_k), lc)

func _draw_platform(th: Dictionary, rect: Rect2, t: float, glow_on: bool) -> void:
	var stone: Color = th["stone"]
	var shade: Color = th["stone_shade"]
	var accent2: Color = th["accent2"]
	var edge_col := Color(0.07, 0.12, 0.24, 0.45) if _world == 1 or _world == 3 else Color(0.02, 0.02, 0.06, 0.55)
	# underside support shadow
	draw_rect(Rect2(rect.position + Vector2(8.0, 10.0), rect.size), Color(0.0, 0.0, 0.03, 0.28), true)
	# main slab
	draw_rect(rect, stone, true)
	draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y * 0.62), Vector2(rect.size.x, rect.size.y * 0.38)), shade, true)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3.0)), Color(1, 1, 1, 0.55), true)
	draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - 2.4), Vector2(rect.size.x, 2.4)), edge_col, true)
	# block seams
	var seams := 8
	for i in range(1, seams):
		var sx := rect.position.x + rect.size.x * float(i) / float(seams)
		draw_line(Vector2(sx, rect.position.y + 3.0), Vector2(sx - 4.0, rect.position.y + rect.size.y - 3.0), Color(shade.r, shade.g, shade.b, 0.55), 1.4, true)
	draw_line(Vector2(rect.position.x + 6.0, rect.position.y + rect.size.y * 0.58), Vector2(rect.end.x - 6.0, rect.position.y + rect.size.y * 0.58), Color(shade.r, shade.g, shade.b, 0.45), 1.2, true)
	# glowing status strip
	for i in range(5):
		var lx := rect.position.x + rect.size.x * (0.12 + float(i) * 0.19)
		var lit := 0.30 + 0.26 * (0.5 + 0.5 * sin(t * 1.8 + float(i) * 1.2))
		draw_rect(Rect2(lx, rect.position.y + rect.size.y * 0.70, 22.0 + float(i % 2) * 10.0, 3.0), Color(accent2.r, accent2.g, accent2.b, lit))
		if glow_on and i == 1:
			draw_circle(Vector2(lx - 8.0, rect.position.y + rect.size.y * 0.70 + 1.5), 7.0, Color(accent2.r, accent2.g, accent2.b, 0.16))
	# stepped stone brackets below
	for i in range(4):
		var bx := rect.position.x + rect.size.x * (0.12 + float(i) * 0.24)
		var bh := rect.size.y * (0.65 + float(i % 2) * 0.25)
		draw_rect(Rect2(bx, rect.end.y, rect.size.x * 0.10, bh), Color(shade.r, shade.g, shade.b, 0.92))
		draw_line(Vector2(bx, rect.end.y + 3.0), Vector2(bx, rect.end.y + bh), Color(1, 1, 1, 0.16), 1.2, true)

func _draw_particles(th: Dictionary, vp: Vector2, t: float, px: float, py: float) -> void:
	if not bool(GameState.settings.get("particles", true)):
		return
	var accent: Color = th["accent"]
	var accent2: Color = th["accent2"]
	var glow: Color = th["glow"]
	for i in range(34):
		var sd := _star(i + 200, 4.0)
		var speed := 0.006 + float(i % 5) * 0.0018
		var mx := fposmod(sd.x - px * 0.03 + sin(t * 0.3 + float(i)) * 0.012, 1.0) * vp.x
		var my := 0.0
		if _world == 2:
			# rising embers
			my = vp.y * (1.0 - fposmod(sd.y + t * speed * 2.4, 1.0))
		else:
			my = fposmod(sd.y - t * speed - py * 0.02, 1.0) * vp.y
		var ma := 0.16 + 0.24 * sin(t * 1.6 + float(i) * 2.1)
		var mc: Color = accent2 if i % 3 == 0 else (glow if i % 5 == 0 else accent)
		var rad := 1.0 + float(i % 3) * 0.5
		draw_circle(Vector2(mx, my), rad, Color(mc.r, mc.g, mc.b, maxf(0.0, ma)))
		if glow_on_for_particles() and i % 7 == 0:
			draw_circle(Vector2(mx, my), rad * 3.2, Color(mc.r, mc.g, mc.b, maxf(0.0, ma * 0.22)))

func glow_on_for_particles() -> bool:
	return bool(GameState.settings.get("glow", true))

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var th := _theme()
	var accent: Color = th["accent"]
	var accent2: Color = th["accent2"]
	var veil: Color = th["veil"]
	var glow_on := bool(GameState.settings.get("glow", true))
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
	var ground_y := vp.y - clampf(vp.y * 0.145, 68.0, 104.0)

	# --- 1. sky gradient, sun/orb, drifting clouds, distant ruins ---
	_draw_sky(th, vp)
	_draw_sun(th, vp, px, py, glow_on)
	_draw_clouds(th, vp, t, px, py)
	_draw_far_islands(th, vp, ground_y, t, px, py)
	_draw_arch(th, vp, ground_y, t, px, py, glow_on)

	# --- 2. world-specific atmosphere effects ---
	if glow_on:
		if _world == 1 or _world == 3 or _world == 5:
			# soft light shafts
			draw_colored_polygon(PackedVector2Array([
				Vector2(vp.x * 0.50, 0.0), Vector2(vp.x * 0.76, 0.0),
				Vector2(vp.x * 0.58, vp.y), Vector2(vp.x * 0.22, vp.y),
			]), Color(1, 1, 1, 0.045 if _world == 1 or _world == 3 else 0.03))
		elif _world == 4:
			# toxic fog banks
			_soft_blob(Vector2(vp.x * 0.62, vp.y * 0.72), vmin * 0.40, Color(accent.r, accent.g, accent.b, 0.10), 6)
			_soft_blob(Vector2(vp.x * 0.86, vp.y * 0.56), vmin * 0.30, Color(accent2.r, accent2.g, accent2.b, 0.08), 5)
		else:
			# furnace haze
			_soft_blob(Vector2(vp.x * 0.66, vp.y * 0.66), vmin * 0.46, Color(accent.r, accent.g, accent.b, 0.12), 6)
			_soft_blob(Vector2(vp.x * 0.84, vp.y * 0.42), vmin * 0.26, Color(accent2.r, accent2.g, accent2.b, 0.06), 5)

	# --- 3. ground band behind platform ---
	var ground_col: Color = th["stone_shade"]
	var ground_dark := Color(veil.r, veil.g, veil.b, 0.92)
	draw_rect(Rect2(0.0, ground_y, vp.x, vp.y - ground_y), ground_dark)
	draw_rect(Rect2(0.0, ground_y, vp.x, 3.0), Color(ground_col.r, ground_col.g, ground_col.b, 0.55))
	for i in range(7):
		var gy := ground_y + 14.0 + float(i) * ((vp.y - ground_y) / 7.0)
		draw_line(Vector2(0.0, gy), Vector2(vp.x, gy), Color(1, 1, 1, 0.035), 1.0, true)

	# --- 4. left readability veil (reference deep blue gradient) ---
	var veil_w := col_x + col_w + vp.x * 0.13
	for i in range(16):
		var vk := float(i) / 15.0
		var a := 0.80 * pow(1.0 - vk, 1.55)
		if i == 15:
			a = 0.0
		draw_rect(Rect2(veil_w * vk, 0.0, veil_w / 15.0 + 1.0, vp.y), Color(veil.r, veil.g, veil.b, a))
	# bottom-left darkening for footer readability
	for i in range(8):
		var kk := float(i) / 7.0
		draw_rect(Rect2(0.0, vp.y * (0.78 + kk * 0.03), veil_w * (1.0 - kk * 0.5), vp.y * 0.03 + 1.0), Color(veil.r, veil.g, veil.b, 0.06))

	# --- 5. floating particles / motes ---
	_draw_particles(th, vp, t, px, py)

	# --- 6. clean white/neon GRAVION emblem with compass star ---
	var reveal_raw := clampf((_t - 0.03) / 0.55, 0.0, 1.0)
	var reveal := 1.0 - pow(1.0 - reveal_raw, 3.0)
	var logo_origin := Vector2(col_x + 4.0, logo_top + u * 0.7 + (1.0 - reveal) * u * 0.8)
	_draw_logo(logo_origin, u, accent, accent2, veil, glow_on, reveal)
	var sub := GameState.txt("ГРАВИТАЦИОННЫЕ ГОЛОВОЛОМКИ", "GRAVITY PUZZLE ADVENTURE")
	var sfs := int(clampf(u * 0.76, 9.0, 13.0))
	var sub_pos := Vector2(logo_origin.x + 5.0 * u, logo_origin.y + u * 7.42)
	draw_string(font, sub_pos + Vector2(1.0, 1.4), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(veil.r, veil.g, veil.b, 0.55 * reveal))
	var sub_col: Color = th["ink_soft"]
	draw_string(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(sub_col.r, sub_col.g, sub_col.b, 0.86 * reveal))
	var line_y := logo_origin.y + u * 8.02
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + col_w - 24.0, line_y), Color(accent2.r, accent2.g, accent2.b, 0.36 * reveal), 1.2, true)
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + col_w * 0.30, line_y), Color(accent2.r, accent2.g, accent2.b, 0.75 * reveal), 1.6, true)
	var dia := Vector2(col_x + col_w - 14.0, line_y)
	draw_colored_polygon(PackedVector2Array([dia + Vector2(0, -4), dia + Vector2(4, 0), dia + Vector2(0, 4), dia + Vector2(-4, 0)]), Color(accent2.r, accent2.g, accent2.b, 0.90 * reveal))

	# --- 7. right platform + large "07" robot with scarf ---
	var k := clampf(minf(vp.y / 720.0 * 3.85, vp.x / 1280.0 * 4.05), 1.90, 5.20)
	var plat_w := clampf(146.0 * k, 300.0, vp.x * 0.47)
	var pu := plat_w / 436.0
	var plat_h := clampf(24.0 * pu, 18.0, 36.0)
	var plat_x := vp.x - plat_w - clampf(vp.x * 0.035, 10.0, 54.0)
	var plat_y := ground_y - 2.0 * pu
	var plat := Rect2(plat_x, plat_y - plat_h, plat_w, plat_h)
	_draw_platform(th, plat, t, glow_on)
	var robot_pos := Vector2(plat.position.x + plat.size.x * 0.44, plat.position.y + 1.0)
	_draw_menu_robot(robot_pos, th, glow_on, k)

	# --- 8. foreground soft clouds/veil at bottom corners for depth ---
	if glow_on:
		_soft_blob(Vector2(vp.x * 0.90, vp.y * 0.98), vmin * 0.22, Color(veil.r, veil.g, veil.b, 0.16), 5)
		_soft_blob(Vector2(vp.x * 0.04, vp.y * 0.98), vmin * 0.20, Color(veil.r, veil.g, veil.b, 0.20), 5)

# ---------------------------------------------------------------------------
# Menu robot: white/black/grey "07" service robot with cyan visor, diamond core,
# twin antennas, ear sensors and a flowing white scarf/cape. Seated on the platform
# on the right, looking toward the menu; fully procedural and animated.
# ---------------------------------------------------------------------------

func _cape_poly(start: Vector2, flow: Vector2, length: float, width0: float, width1: float, wave: float, phase: float, lift: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var dir := flow.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(1, 0)
	var perp := Vector2(-dir.y, dir.x)
	var segs := 10
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	for i in range(segs + 1):
		var k := float(i) / float(segs)
		var wav := sin(phase - k * 5.2) * wave * k
		var center := start + dir * (length * k) + perp * wav
		center.y -= sin(k * PI) * lift
		var hw := lerpf(width0, width1, k) * (0.78 + 0.22 * sin(k * PI))
		left_pts.append(center + perp * hw)
		right_pts.append(center - perp * hw)
	for p in left_pts:
		pts.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		pts.append(right_pts[i])
	# tattered notch at the tail
	var tail_c := (left_pts[segs] + right_pts[segs]) * 0.5
	pts.append(tail_c - dir * 4.0)
	return pts

func _draw_menu_cape(start: Vector2, t: float, cloth: Color, shade: Color, accent2: Color, glow_on: bool) -> void:
	var flow := Vector2(0.94, 0.34)
	var wave := 3.4
	var lift := 2.0
	if _pose == 1:
		flow = Vector2(0.88, 0.46)
	elif _pose == 2:
		flow = Vector2(0.98, 0.24)
	elif _pose == 3:
		flow = Vector2(0.90, 0.40)
	if _react > 0.02:
		flow = flow + Vector2(-0.08, 0.12) * _react
		wave += 0.6 * _react
	var phase := t * 2.7
	# back layer
	var back := _cape_poly(start + Vector2(2.0, 1.0), (flow + Vector2(0.06, -0.18)).normalized(), 60.0, 5.6, 10.4, wave * 0.82, phase + 1.4, lift * 0.4)
	draw_colored_polygon(back, Color(shade.r, shade.g, shade.b, 0.94))
	# main white cape
	var main_poly := _cape_poly(start, flow, 68.0, 6.4, 12.0, wave, phase, lift)
	draw_colored_polygon(main_poly, Color(cloth.r, cloth.g, cloth.b, 0.97))
	# outline / highlight folds
	var edge_col := Color(shade.r, shade.g, shade.b, 0.82)
	var closed := PackedVector2Array(main_poly)
	closed.append(main_poly[0])
	draw_polyline(closed, edge_col, 1.0, true)
	var dir := flow.normalized()
	var perp := Vector2(-dir.y, dir.x)
	for fold in range(2):
		var off := (float(fold) - 0.5) * 4.6
		var fold_pts := PackedVector2Array()
		for i in range(7):
			var kk := float(i) / 6.0
			var wav := sin(phase - kk * 5.2) * wave * kk * 0.4
			fold_pts.append(start + dir * (8.0 + kk * 48.0) + perp * (off + wav) + Vector2(0, -sin(kk * PI) * lift * 0.4))
		draw_polyline(fold_pts, Color(shade.r, shade.g, shade.b, 0.44), 1.2, true)
	draw_polyline(PackedVector2Array([main_poly[0], main_poly[1], main_poly[2], main_poly[3], main_poly[4]]), Color(1, 1, 1, 0.55), 1.2, true)
	if glow_on:
		var tail_mid := start + dir * 58.0
		draw_circle(tail_mid, 16.0, Color(accent2.r, accent2.g, accent2.b, 0.045))

func _draw_menubot_leg(hip: Vector2, knee: Vector2, ankle: Vector2, foot_c: Vector2, edge_col: Color, armor: Color, shade: Color, dark: Color, joint: Color, glow_col: Color, glow_on: bool, is_back: bool) -> void:
	var arm := armor if not is_back else armor.darkened(0.12)
	var sh := shade if not is_back else shade.darkened(0.10)
	# thigh: dark core + white armor plate
	draw_line(hip, knee, edge_col, 15.0, true)
	draw_line(hip, knee, dark, 11.8, true)
	var td := (knee - hip).normalized()
	var tp := Vector2(-td.y, td.x)
	var thigh_plate := PackedVector2Array([
		hip + tp * 4.6 - td * 1.0, hip - tp * 4.2 - td * 1.0,
		knee - tp * 3.6 + td * 2.0, knee + tp * 4.0 + td * 2.0,
	])
	_draw_poly(thigh_plate, arm, edge_col, 1.4)
	draw_line(hip + tp * 2.2 - td * 1.0, knee + tp * 1.8 + td * 1.0, Color(1, 1, 1, 0.35), 1.1, true)
	# shin: greave
	draw_line(knee, ankle, edge_col, 13.6, true)
	draw_line(knee, ankle, dark, 10.4, true)
	var sd := (ankle - knee).normalized()
	var sp := Vector2(-sd.y, sd.x)
	var greave := PackedVector2Array([
		knee + sp * 5.0 + sd * 2.0, knee - sp * 4.6 + sd * 2.0,
		ankle - sp * 3.8 - sd * 1.4, ankle + sp * 4.0 - sd * 1.4,
	])
	_draw_poly(greave, arm, edge_col, 1.4)
	draw_line(knee + sp * 2.4 + sd * 4.0, ankle + sp * 1.8 - sd * 3.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.82 if not is_back else 0.42), 1.5, true)
	# knee joint
	draw_circle(knee, 6.6, edge_col)
	draw_circle(knee, 5.2, sh)
	draw_circle(knee, 2.6, joint)
	draw_circle(knee, 1.2, glow_col if glow_on else joint.lightened(0.2))
	# boot
	_draw_chamfer_rect(foot_c, Vector2(25.0, 10.5), 3.2, arm, edge_col, 1.6)
	draw_rect(Rect2(foot_c + Vector2(-10.4, 2.6), Vector2(20.8, 2.2)), dark, true)
	draw_line(foot_c + Vector2(-7.5, -3.2), foot_c + Vector2(7.5, -3.2), Color(1, 1, 1, 0.40), 1.2, true)
	draw_line(foot_c + Vector2(-2.0, -0.4), foot_c + Vector2(5.4, -0.4), Color(glow_col.r, glow_col.g, glow_col.b, 0.86 if not is_back else 0.40), 1.6, true)

func _draw_07_mark(c: Vector2, col: Color, s: float) -> void:
	var font := ThemeDB.fallback_font
	var txt := "07"
	var fw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(9.0 * s)).x
	draw_string(font, c + Vector2(-fw * 0.5, 3.2 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(9.0 * s), col)

func _draw_menu_robot(pos: Vector2, th: Dictionary, glow_on: bool, k: float) -> void:
	var t := _t
	var accent: Color = th["accent"]
	var accent2: Color = th["accent2"]
	var white_hi := Color(0.985, 0.993, 1.0)
	var white := Color(0.905, 0.932, 0.975)
	var white_shade := Color(0.685, 0.742, 0.840)
	var grey_mid := Color(0.455, 0.505, 0.605)
	var grey_dark := Color(0.205, 0.235, 0.305)
	var dark := Color(0.080, 0.096, 0.140)
	var deep := Color(0.032, 0.042, 0.070)
	var joint := Color(0.155, 0.185, 0.250)
	var visor := Color(0.020, 0.030, 0.060)
	var edge_col := Color(0.035, 0.050, 0.090, 0.94)
	var glow_col := accent2.lerp(Color("#48dcff"), 0.42)
	var eye_col := glow_col.lerp(Color(0.94, 0.995, 1.0), 0.62)
	if _react > 0.35:
		eye_col = eye_col.lerp(Color(1, 1, 1), 0.28)
	var cloth := Color(0.965, 0.975, 0.995).lerp(glow_col, 0.09)
	var cloth_shade := Color(0.635, 0.705, 0.820).lerp(accent, 0.10)
	var look_at_camera := absf(_look_h) < 0.2 and absf(_look_v) < 0.2

	# ground shadow / glow under the seated robot
	draw_set_transform(pos, 0.0, Vector2(k, k))
	_draw_ellipse(Vector2(-2.0, -0.5), Vector2(56.0, 5.2), Color(0, 0, 0, 0.26))
	if glow_on:
		_draw_ellipse(Vector2(-2.0, -1.0), Vector2(44.0, 2.8), Color(glow_col.r, glow_col.g, glow_col.b, 0.13))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# body animation: breathing, pose sway, reaction bounce
	var breath := sin(t * 1.8)
	var bob := breath * 0.55
	var sway := sin(t * 1.1) * 0.5
	var react_bounce := 0.0
	if _react > 0.0:
		react_bounce = -absf(sin(_react * PI * 2.0)) * 1.8 * _react
	var lift := bob + react_bounce
	var lean_x := 0.0
	var lean_y := 0.0
	if _pose == 1:
		lean_x = 1.6
		lean_y = -1.4
	elif _pose == 2:
		lean_x = -1.8
		lean_y = 1.0
	elif _pose == 3:
		lean_x = 1.0
		lean_y = 0.2

	draw_set_transform(pos + Vector2(0.0, lift) * k, 0.0, Vector2(k, k))

	# --- scarf / cape behind the body (flows to the right) ---
	_draw_menu_cape(Vector2(-2.0, -84.0 + lean_y), t, cloth, cloth_shade, glow_col, glow_on)

	# --- far arm (behind torso) ---
	var far_sh := Vector2(11.0 + lean_x * 0.4, -74.0)
	var far_el := Vector2(17.0 + sway * 0.5, -59.0)
	var far_hand := Vector2(6.0, -45.0)
	draw_line(far_sh, far_el, edge_col, 11.6, true)
	draw_line(far_el, far_hand, edge_col, 10.4, true)
	_draw_armor_segment(far_sh, far_el, 8.2, 7.4, white_shade, edge_col, 1.2)
	_draw_armor_segment(far_el, far_hand, 7.4, 6.6, grey_mid, edge_col, 1.2)
	draw_circle(far_el, 5.4, edge_col)
	draw_circle(far_el, 4.1, grey_dark)
	draw_circle(far_el, 1.6, glow_col if glow_on else joint)
	draw_circle(far_hand, 5.2, edge_col)
	draw_circle(far_hand, 4.0, joint)
	draw_circle(far_hand, 1.6, glow_col if glow_on else white_shade)

	# --- far leg ---
	_draw_menubot_leg(
		Vector2(8.0, -37.0 + lean_y * 0.3), Vector2(-18.0, -45.0), Vector2(-15.0, -9.0),
		Vector2(-24.0, -4.0), edge_col, white, white_shade, dark, joint, glow_col, glow_on, true)

	# --- pelvis / belt ---
	var pelvis_c := Vector2(2.0 + sway * 0.25, -34.0 + lean_y * 0.4)
	_draw_chamfer_rect(pelvis_c, Vector2(34.0, 14.0), 4.0, dark, edge_col, 1.5)
	draw_rect(Rect2(pelvis_c + Vector2(-12.0, -4.6), Vector2(24.0, 2.2)), Color(glow_col.r, glow_col.g, glow_col.b, 0.55), true)
	draw_line(pelvis_c + Vector2(-11.0, 4.2), pelvis_c + Vector2(11.0, 4.2), Color(1, 1, 1, 0.14), 1.2, true)
	_draw_chamfer_rect(pelvis_c + Vector2(-13.0, -5.0), Vector2(9.0, 8.0), 2.0, white_shade, edge_col, 1.0)
	_draw_chamfer_rect(pelvis_c + Vector2(13.0, -5.0), Vector2(9.0, 8.0), 2.0, white_shade, edge_col, 1.0)

	# --- near leg ---
	var knee_near := Vector2(-31.0, -41.0 - _hover_boost * 1.2)
	var ankle_near := Vector2(-26.0, -6.0)
	var foot_near := Vector2(-37.0, -4.0)
	if _pose == 2:
		knee_near.y -= 2.0
		ankle_near.y -= 0.8
	_draw_menubot_leg(
		Vector2(1.0 + sway * 0.25, -34.0 + lean_y * 0.4), knee_near, ankle_near,
		foot_near, edge_col, white_hi, white_shade, dark, joint, glow_col, glow_on, false)

	# --- torso: dark abdomen + white chest plate + glowing diamond core ---
	var torso_c := Vector2(-4.0 + lean_x + sway * 0.35, -64.0 + lean_y + breath * 0.45)
	_draw_chamfer_rect(Vector2(-2.0 + lean_x * 0.5, -45.5), Vector2(29.0, 13.0), 3.5, dark, edge_col, 1.4)
	draw_line(Vector2(-15.0, -45.0), Vector2(11.0, -45.0), Color(0, 0, 0, 0.45), 2.2, true)
	_draw_chamfer_rect(torso_c, Vector2(36.0, 31.0), 7.0, white, edge_col, 1.9)
	# upper chest highlight
	draw_line(torso_c + Vector2(-12.5, -13.4), torso_c + Vector2(12.5, -13.4), Color(1, 1, 1, 0.62), 1.4, true)
	draw_line(torso_c + Vector2(-15.6, -9.0), torso_c + Vector2(-15.6, 10.0), Color(1, 1, 1, 0.26), 1.2, true)
	draw_line(torso_c + Vector2(15.4, -8.6), torso_c + Vector2(15.4, 10.2), Color(0, 0, 0, 0.20), 1.2, true)
	# dark chest inset + side vents
	_draw_chamfer_rect(torso_c + Vector2(0.0, -1.2), Vector2(21.0, 16.5), 3.4, deep, Color(glow_col.r, glow_col.g, glow_col.b, 0.44), 1.0)
	for vi in range(3):
		var vy := -5.2 + float(vi) * 3.6
		draw_line(Vector2(-17.5 + torso_c.x, torso_c.y + vy), Vector2(-14.0 + torso_c.x, torso_c.y + vy), Color(grey_dark.r, grey_dark.g, grey_dark.b, 0.85), 1.1, true)
		draw_line(Vector2(14.0 + torso_c.x, torso_c.y + vy), Vector2(17.5 + torso_c.x, torso_c.y + vy), Color(grey_dark.r, grey_dark.g, grey_dark.b, 0.85), 1.1, true)
	# white abdomen plates
	_draw_chamfer_rect(torso_c + Vector2(0.0, 12.2), Vector2(26.0, 6.0), 2.0, white_shade, edge_col, 1.1)
	draw_line(torso_c + Vector2(-9.0, 12.2), torso_c + Vector2(9.0, 12.2), Color(0, 0, 0, 0.35), 1.2, true)
	# glowing diamond core
	var core_c := torso_c + Vector2(0.0, -1.4)
	var core_pulse := clampf(0.78 + 0.22 * sin(t * 3.6) + _hover_boost * 0.12, 0.0, 1.0)
	if glow_on:
		draw_circle(core_c, 8.8, Color(glow_col.r, glow_col.g, glow_col.b, 0.20 * core_pulse))
		draw_circle(core_c, 5.4, Color(glow_col.r, glow_col.g, glow_col.b, 0.26 * core_pulse))
	var cd_outer := PackedVector2Array([
		core_c + Vector2(0.0, -6.6), core_c + Vector2(4.8, 0.0),
		core_c + Vector2(0.0, 6.6), core_c + Vector2(-4.8, 0.0),
	])
	_draw_poly(cd_outer, Color(glow_col.r, glow_col.g, glow_col.b, 0.95 * core_pulse), Color(1, 1, 1, 0.55), 0.9)
	var cd_inner := PackedVector2Array([
		core_c + Vector2(0.0, -3.2), core_c + Vector2(2.3, 0.0),
		core_c + Vector2(0.0, 3.2), core_c + Vector2(-2.3, 0.0),
	])
	draw_colored_polygon(cd_inner, Color(1, 1, 1, 0.88 * core_pulse))
	# small chest bolts
	draw_circle(torso_c + Vector2(-12.4, 11.0), 1.0, joint)
	draw_circle(torso_c + Vector2(12.4, 11.0), 1.0, joint)

	# --- near arm (rests on knee; waves/points toward menu on hover/press) ---
	var near_sh := torso_c + Vector2(-13.0, -9.0)
	var near_el := Vector2(-29.0 + sway * 0.4, -57.0 + lean_y)
	var near_hand := Vector2(-37.0, -43.0)
	if _pose == 3:
		near_el = Vector2(-30.0, -62.0)
		near_hand = Vector2(-39.0, -52.0)
	if _button_hover >= 0 or _react > 0.05:
		var wv := sin(t * 8.5) * 3.2 * (0.4 + 0.6 * _react)
		near_el = Vector2(-31.0, -63.0)
		near_hand = Vector2(-48.0, -74.0 + wv)
	draw_line(near_sh, near_el, edge_col, 12.0, true)
	draw_line(near_el, near_hand, edge_col, 10.6, true)
	_draw_armor_segment(near_sh, near_el, 8.6, 7.6, white_shade, edge_col, 1.2)
	_draw_armor_segment(near_el, near_hand, 7.6, 6.6, white, edge_col, 1.2)
	draw_circle(near_el, 5.5, edge_col)
	draw_circle(near_el, 4.2, white_shade)
	draw_circle(near_el, 1.7, glow_col if glow_on else joint)
	# pincer hand
	var hdir := (near_hand - near_el).normalized()
	if hdir.length_squared() < 0.01:
		hdir = Vector2(-1, 0)
	var hside := Vector2(-hdir.y, hdir.x)
	draw_circle(near_hand, 5.5, edge_col)
	draw_circle(near_hand, 4.3, white_shade)
	draw_circle(near_hand, 1.7, glow_col if glow_on else joint)
	draw_line(near_hand, near_hand + hdir * 6.2 + hside * 2.6, edge_col, 2.6, true)
	draw_line(near_hand, near_hand + hdir * 6.2 - hside * 2.6, edge_col, 2.6, true)
	draw_line(near_hand, near_hand + hdir * 6.2 + hside * 2.6, white_hi, 1.2, true)
	draw_line(near_hand, near_hand + hdir * 6.2 - hside * 2.6, white_hi, 1.2, true)
	# near shoulder pauldron with "07"
	var sh_c := near_sh + Vector2(-1.4, -0.6)
	_draw_chamfer_rect(sh_c, Vector2(18.0, 16.0), 4.6, white_hi, edge_col, 1.7)
	draw_line(sh_c + Vector2(-5.4, -5.4), sh_c + Vector2(5.0, -5.4), Color(1, 1, 1, 0.62), 1.2, true)
	draw_circle(sh_c + Vector2(4.4, 3.8), 1.7, joint)
	draw_circle(sh_c + Vector2(4.4, 3.8), 0.8, glow_col if glow_on else white_shade)
	_draw_07_mark(sh_c + Vector2(-2.2, -1.2), Color(0.14, 0.17, 0.24, 0.95), 0.78)

	# --- neck + scarf collar wrapped around it ---
	draw_rect(Rect2(-11.0 + lean_x, -88.0, 14.0, 7.0), dark, true)
	draw_line(Vector2(-10.0 + lean_x, -84.0), Vector2(2.0 + lean_x, -84.0), Color(glow_col.r, glow_col.g, glow_col.b, 0.55), 1.2, true)
	var neck := Vector2(-4.0 + lean_x, -85.5)
	var collar := PackedVector2Array([
		neck + Vector2(-9.5, -3.4), neck + Vector2(-3.0, -5.6),
		neck + Vector2(7.4, -5.0), neck + Vector2(11.2, -1.6),
		neck + Vector2(6.0, 3.4), neck + Vector2(-4.6, 3.8),
		neck + Vector2(-10.4, 1.0),
	])
	_draw_poly(collar, cloth, Color(cloth_shade.r, cloth_shade.g, cloth_shade.b, 0.85), 1.1)
	draw_line(neck + Vector2(-7.0, -1.4), neck + Vector2(7.2, -1.0), Color(1, 1, 1, 0.58), 1.2, true)
	draw_line(neck + Vector2(-5.8, 1.2), neck + Vector2(7.8, 0.6), Color(cloth_shade.r, cloth_shade.g, cloth_shade.b, 0.62), 1.1, true)
	if glow_on:
		draw_circle(neck + Vector2(5.4, -1.4), 3.2, Color(glow_col.r, glow_col.g, glow_col.b, 0.24))
	draw_circle(neck + Vector2(5.4, -1.4), 1.5, glow_col)
	draw_circle(neck + Vector2(5.4, -1.4), 0.7, Color(1, 1, 1, 0.9))

	# --- head (independent look/tilt/blink) ---
	var head_c := Vector2(-7.0 + lean_x + _look_h * 4.6, -103.0 + lean_y + _look_v * 2.3 + breath * 0.25)
	if _react > 0.0:
		head_c.y -= 1.0 * _react
	var head_rot := _look_h * 0.115 - _look_v * 0.085 + sin(t * 0.7) * 0.02
	if _pose == 1:
		head_rot -= 0.05
	elif _pose == 2:
		head_rot += 0.04
	draw_set_transform(pos + (head_c + Vector2(0.0, lift)) * k, head_rot, Vector2(k, k))
	# twin antennas with glowing sensors
	for side in [-1.0, 1.0]:
		var asf: float = float(side)
		var ant_sway := sin(t * 4.4 + asf * 1.2) * 1.2 + _react * 1.3
		var ant_base := Vector2(asf * 9.4, -11.0)
		var ant_tip := Vector2(asf * 12.4 + ant_sway * 0.5, -22.0 - (2.4 if asf > 0.0 else 0.0))
		draw_line(ant_base, ant_tip, edge_col, 4.0, true)
		draw_line(ant_base, ant_tip, white_hi, 2.1, true)
		if glow_on:
			draw_circle(ant_tip, 5.2, Color(glow_col.r, glow_col.g, glow_col.b, 0.18 + 0.10 * _react))
		draw_circle(ant_tip, 2.0, glow_col)
		draw_circle(ant_tip, 0.8, Color(1, 1, 1, 0.9))
	# round ear sensors
	for side in [-1.0, 1.0]:
		var esf: float = float(side)
		var ear := Vector2(esf * 17.0, 1.0)
		draw_circle(ear, 6.2, edge_col)
		draw_circle(ear, 5.2, grey_dark)
		draw_circle(ear, 3.8, white_shade if esf > 0.0 else grey_mid)
		draw_arc(ear, 3.0, 0.0, TAU, 18, Color(glow_col.r, glow_col.g, glow_col.b, 0.78), 1.2, true)
		if glow_on:
			draw_circle(ear, 1.8, Color(glow_col.r, glow_col.g, glow_col.b, 0.75))
	# white helmet shell
	_draw_chamfer_rect(Vector2.ZERO, Vector2(31.0, 22.5), 6.0, white, edge_col, 2.0)
	_draw_chamfer_rect(Vector2(-0.5, -8.0), Vector2(21.0, 5.0), 1.8, white_hi, Color(edge_col.r, edge_col.g, edge_col.b, 0.40), 1.0)
	draw_line(Vector2(-8.6, -8.6), Vector2(7.6, -8.6), Color(1, 1, 1, 0.62), 1.3, true)
	draw_line(Vector2(-13.8, -5.0), Vector2(-13.8, 5.4), Color(1, 1, 1, 0.28), 1.2, true)
	draw_line(Vector2(13.6, -4.6), Vector2(13.6, 5.6), Color(0, 0, 0, 0.22), 1.2, true)
	_draw_chamfer_rect(Vector2(-11.4, 6.0), Vector2(5.2, 6.8), 1.4, white_shade, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), 0.9)
	_draw_chamfer_rect(Vector2(11.4, 6.0), Vector2(5.2, 6.8), 1.4, white_shade, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), 0.9)
	# dark glass visor
	_draw_chamfer_rect(Vector2(-0.6, -0.8), Vector2(24.0, 13.0), 3.4, visor, Color(glow_col.r, glow_col.g, glow_col.b, 0.52), 1.2)
	draw_rect(Rect2(Vector2(-11.8, -6.4), Vector2(22.0, 2.8)), Color(0.10, 0.16, 0.30, 0.55), true)
	draw_line(Vector2(-10.4, 5.0), Vector2(9.6, 5.0), Color(glow_col.r, glow_col.g, glow_col.b, 0.18), 1.0, true)
	if glow_on:
		var scan_k := fposmod(t * 0.40 + _hover_boost * 0.25, 1.0)
		var scan_x := lerpf(-10.6, 10.2, scan_k)
		draw_line(Vector2(scan_x, -5.8), Vector2(scan_x, 4.6), Color(glow_col.r, glow_col.g, glow_col.b, 0.24 + 0.18 * _hover_boost), 1.1, true)
	# glowing cyan eyes (vertical pills, blink)
	var blink_k := 0.14 if _blink_left > 0.0 else 1.0
	var eye_h := 7.4 * blink_k
	var eye_w := 3.8 if not look_at_camera else 4.2
	var eye_y := -0.8 + (7.4 - eye_h) * 0.5 + _look_v * 0.9
	var eye_x := _look_h * 2.2
	for side in [-1.0, 1.0]:
		var esf2: float = float(side)
		var eye_c := Vector2(esf2 * 5.2 + eye_x - 0.6, eye_y)
		if glow_on:
			draw_circle(eye_c, 5.8, Color(glow_col.r, glow_col.g, glow_col.b, 0.16 + _react * 0.05))
			draw_circle(eye_c, 8.6, Color(glow_col.r, glow_col.g, glow_col.b, 0.06))
		if eye_h > 1.6:
			_draw_chamfer_rect(eye_c, Vector2(eye_w, eye_h), minf(1.8, eye_h * 0.45), eye_col, Color(1, 1, 1, 0.24), 0.6)
			if eye_h > 3.4:
				draw_rect(Rect2(eye_c + Vector2(-eye_w * 0.20, -eye_h * 0.32), Vector2(maxf(0.9, eye_w * 0.26), eye_h * 0.64)), Color(1, 1, 1, 0.80), true)
		else:
			draw_line(eye_c + Vector2(-eye_w * 0.5, 0.0), eye_c + Vector2(eye_w * 0.5, 0.0), Color(eye_col.r, eye_col.g, eye_col.b, 0.85), 1.2, true)
	# tiny cheek light
	draw_circle(Vector2(9.8, 5.8), 0.9, Color(glow_col.r, glow_col.g, glow_col.b, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- hero light / scan arc near the head ---
	var head_screen := pos + (head_c + Vector2(0.0, lift)) * k
	if glow_on:
		_soft_blob(head_screen + Vector2(0.0, 10.0), 104.0 * k / 3.85, Color(glow_col.r, glow_col.g, glow_col.b, 0.05 + 0.03 * _hover_boost), 4)
	if _button_hover >= 0 or _react > 0.0:
		var aa := 0.24 + 0.12 * sin(t * 5.0)
		draw_arc(head_screen, 92.0 * k / 3.85, -PI * 0.92, -PI * 0.56, 16, Color(glow_col.r, glow_col.g, glow_col.b, aa), 1.4, true)
		var ap := head_screen + Vector2(cos(-PI * 0.74), sin(-PI * 0.74)) * 92.0 * k / 3.85
		draw_circle(ap, 1.8, Color(glow_col.r, glow_col.g, glow_col.b, 0.55))
