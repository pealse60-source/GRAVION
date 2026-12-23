extends Control
## Main menu built on the prepared reference artwork.
## World 1 is the clean light-blue sky / white clouds / white arch / ruins / platform
## composition from refs; worlds 2-5 are the same clean composition retinted with the
## dark, distinct world palettes (steel+orange, teal lab, purple+acid, core blue/purple).
## The sitting cape-wearing robot is split into cape/body/head PNG layers so it can
## breathe, turn its head and flutter its cape live over the drifting clouds, birds and
## particles. The GRAVION wordmark pulses gently. All animation is procedural here.

const LOGO_TEX := preload("res://assets/ui/logo_gravion.png")
const BG_TEX := [
	preload("res://assets/ui/menu_bg_w1.png"),
	preload("res://assets/ui/menu_bg_w2.png"),
	preload("res://assets/ui/menu_bg_w3.png"),
	preload("res://assets/ui/menu_bg_w4.png"),
	preload("res://assets/ui/menu_bg_w5.png"),
]
const ROBOT_CAPE_TEX := preload("res://assets/ui/menu_robot_cape.png")
const ROBOT_BODY_TEX := preload("res://assets/ui/menu_robot_body.png")
const ROBOT_HEAD_TEX := preload("res://assets/ui/menu_robot_head.png")
const ROBOT_HEAD_BLINK_TEX := preload("res://assets/ui/menu_robot_head_blink.png")
const ROBOT_CROP := Rect2(700.0, 230.0, 580.0, 470.0)

class GravionMenuButton:
	extends Button
	var label_text := ""
	var action_id := ""
	var icon_kind := "play"
	var primary := false
	var accent2 := Color("#d8f3ff")
	var ink := Color("#ffffff")
	var ink_soft := Color("#dcecff")
	var t := 0.0
	var hover := 0.0
	var held := false
	var _anim_timer: Timer = null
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
		if not resized.is_connected(_on_resized):
			resized.connect(_on_resized)
		if not focus_entered.is_connected(_on_focus_evt):
			focus_entered.connect(_on_focus_evt)
		if not focus_exited.is_connected(_on_focus_evt):
			focus_exited.connect(_on_focus_evt)
		_anim_timer = Timer.new()
		_anim_timer.one_shot = false
		_anim_timer.wait_time = 0.066
		_anim_timer.timeout.connect(_on_anim_tick)
		add_child(_anim_timer)
		_ensure_anim()

	func _want_anim() -> bool:
		var target := 1.0 if ((_hovered or has_focus()) and not disabled) else 0.0
		if absf(hover - target) > 0.0004:
			return true
		return primary and not disabled and GameState.fx_extra_enabled()

	func _ensure_anim() -> void:
		if _anim_timer != null and _want_anim() and _anim_timer.is_stopped():
			_anim_timer.start()

	func _on_focus_evt() -> void:
		_ensure_anim()
		queue_redraw()

	func _on_anim_tick() -> void:
		if _anim_timer == null:
			return
		var dt := _anim_timer.wait_time
		t += dt
		var active := (_hovered or has_focus()) and not disabled
		var target := 1.0 if active else 0.0
		var prev := hover
		hover = move_toward(hover, target, dt * 13.0)
		var pulse_on := primary and not disabled and GameState.fx_extra_enabled()
		if absf(hover - prev) > 0.0004 or (pulse_on and absf(hover - target) <= 0.0004):
			queue_redraw()
		if not _want_anim():
			_anim_timer.stop()

	func _on_mouse_entered() -> void:
		_hovered = true
		if not disabled:
			Audio.play_sfx("sfx_ui_hover", 1.0)
		_ensure_anim()

	func _on_mouse_exited() -> void:
		_hovered = false
		held = false
		_ensure_anim()
		queue_redraw()

	func _on_button_down_evt() -> void:
		held = true
		if not disabled:
			Audio.play_sfx("sfx_ui_press", 1.0)
		_ensure_anim()
		queue_redraw()

	func _on_button_up_evt() -> void:
		held = false
		_ensure_anim()
		queue_redraw()

	func set_label(txt: String) -> void:
		label_text = txt
		queue_redraw()

	func _on_resized() -> void:
		pivot_offset = size * 0.5
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 24.0 or h < 16.0:
			return
		var font := ThemeDB.fallback_font
		var hv := hover
		var live := 1.0 if not disabled else 0.34
		var pulse := 0.5 + 0.5 * sin(t * 2.9)
		var slide := lerpf(0.0, 12.0, hv) - (2.5 if held else 0.0)
		if disabled:
			slide = 0.0
		var row_y := h * 0.5
		var fs := int(clampf(h * 0.43, 22.0, 32.0))
		var icon_r := minf(h * 0.19, 17.0)
		var icon_c := Vector2(20.0 + slide * 0.35, row_y)
		var icon_a := live * (0.66 + 0.34 * hv)
		if primary and not disabled:
			icon_a = 0.90 + 0.10 * pulse
		var fg := Color(ink.r, ink.g, ink.b, icon_a)
		var neon := Color(accent2.r, accent2.g, accent2.b, icon_a)
		_draw_icon(icon_c, icon_r, fg, neon)

		var tx := 50.0 + slide
		var max_tw := w - tx - 16.0
		var est := float(label_text.length()) * float(fs) * 0.58
		if est > max_tw and max_tw > 24.0:
			fs = maxi(17, int(float(fs) * max_tw / est))
		var ty := row_y + float(fs) * 0.36
		var tc := Color(ink_soft.r, ink_soft.g, ink_soft.b, 0.82 * live)
		if primary and not disabled:
			tc = Color(ink.r, ink.g, ink.b, 0.99)
		elif hv > 0.01 and not disabled:
			tc = tc.lerp(Color(ink.r, ink.g, ink.b, 1.0), hv)
		if disabled:
			tc = Color(ink_soft.r, ink_soft.g, ink_soft.b, 0.32)
		# soft dark lift keeps the white reference typography readable on clouds
		if not disabled:
			draw_string(font, Vector2(tx + 1.4, ty + 2.2), label_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.01, 0.03, 0.10, 0.55))
		draw_string(font, Vector2(tx, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)

		# minimal reference-style active marker (no boxes)
		var bar_a := (0.34 + 0.50 * hv) * live
		if primary and not disabled:
			bar_a = 0.62 + 0.26 * pulse
		if bar_a > 0.02:
			var bh := h * (0.34 + 0.24 * hv)
			var bx := 3.0 + slide * 0.22
			draw_line(Vector2(bx, row_y - bh * 0.5), Vector2(bx, row_y + bh * 0.5),
				Color(accent2.r, accent2.g, accent2.b, bar_a), 2.6, false)

	func _draw_icon(c: Vector2, r: float, fg: Color, neon: Color) -> void:
		match icon_kind:
			"play":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.38, -r * 0.62), c + Vector2(r * 0.62, 0.0),
					c + Vector2(-r * 0.38, r * 0.62)
				]), Color(fg.r, fg.g, fg.b, fg.a * 0.86))
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.38, -r * 0.62), c + Vector2(r * 0.62, 0.0),
					c + Vector2(-r * 0.38, r * 0.62), c + Vector2(-r * 0.38, -r * 0.62)
				]), fg, maxf(1.7, r * 0.15), false)
			"new":
				draw_line(c + Vector2(-r * 0.62, 0.0), c + Vector2(r * 0.62, 0.0), fg,
					maxf(2.0, r * 0.17), false)
				draw_line(c + Vector2(0.0, -r * 0.62), c + Vector2(0.0, r * 0.62), fg,
					maxf(2.0, r * 0.17), false)
				draw_arc(c, r * 0.88, -0.66, 0.66, 10, neon, 1.5, false)
				draw_arc(c, r * 0.88, PI - 0.66, PI + 0.66, 10, neon, 1.5, false)
			"levels":
				for gx in range(2):
					for gy in range(2):
						var q := c + Vector2((float(gx) - 0.5) * r * 0.94, (float(gy) - 0.5) * r * 0.94)
						var rr := Rect2(q - Vector2(r * 0.28, r * 0.28), Vector2(r * 0.56, r * 0.56))
						var lit := gx == 1 and gy == 0
						if lit:
							draw_rect(rr, Color(neon.r, neon.g, neon.b, 0.30), true)
						draw_rect(rr, neon if lit else Color(fg.r, fg.g, fg.b, 0.62), false, 1.5, false)
			"archive":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.72, -r * 0.50), c + Vector2(-r * 0.05, -r * 0.36),
					c + Vector2(-r * 0.05, r * 0.58), c + Vector2(-r * 0.72, r * 0.42),
					c + Vector2(-r * 0.72, -r * 0.50)
				]), fg, 1.6, false)
				draw_polyline(PackedVector2Array([
					c + Vector2(r * 0.72, -r * 0.50), c + Vector2(r * 0.05, -r * 0.36),
					c + Vector2(r * 0.05, r * 0.58), c + Vector2(r * 0.72, r * 0.42),
					c + Vector2(r * 0.72, -r * 0.50)
				]), fg, 1.6, false)
				draw_line(c + Vector2(0.0, -r * 0.38), c + Vector2(0.0, r * 0.56), neon, 1.5, false)
			"settings":
				draw_arc(c, r * 0.35, 0.0, TAU, 18, fg, maxf(1.8, r * 0.15), false)
				draw_circle(c, r * 0.12, fg)
				for i in range(6):
					var a := TAU * float(i) / 6.0 + 0.35
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.47,
						c + Vector2(cos(a), sin(a)) * r * 0.80, fg, maxf(1.8, r * 0.15), false)
				draw_arc(c, r * 0.84, 0.2, 1.55, 8, neon, 1.4, false)
			"about":
				draw_arc(c, r * 0.76, 0.0, TAU, 22, fg, maxf(1.8, r * 0.14), false)
				draw_circle(c + Vector2(0.0, -r * 0.32), r * 0.11, fg)
				draw_line(c + Vector2(0.0, -r * 0.06), c + Vector2(0.0, r * 0.40), fg,
					maxf(2.0, r * 0.16), false)
				draw_arc(c, r * 0.98, -0.48, 0.48, 10, neon, 1.4, false)
			_:
				draw_circle(c, r * 0.42, fg)

var main: Node
var _t := 0.0
var _panel: VBoxContainer
var _footer: Label
var _buttons: Array = []
var _button_hover := -1
var _button_held := -1
var _world := 1
var _blink_timer := 3.0
var _blink_left := 0.0
var _look := 0.0
var _glance_timer := 7.0
var _glance_left := 0.0
var _parallax := Vector2.ZERO
var _parallax_target := Vector2.ZERO
var _mouse_seen := false
var _anim_timer: Timer = null
var _veil_tex: GradientTexture2D = null
var _veil_world := -1
var _cloud_tex: ImageTexture = null
var _theme_cache: Dictionary = {}
var _theme_world := -1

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
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	_blink_timer = randf_range(3.0, 6.0)
	_glance_timer = randf_range(6.5, 11.0)
	_setup_anim_timer()
	_apply_anim_mode(true)
	call_deferred("_play_intro")

func _on_settings_changed() -> void:
	if not GameState.fx_parallax_enabled():
		_parallax_target = Vector2.ZERO
		_parallax = Vector2.ZERO
	_veil_tex = null
	_veil_world = -1
	_theme_cache.clear()
	_apply_anim_mode(true)

func _setup_anim_timer() -> void:
	if _anim_timer != null:
		return
	_anim_timer = Timer.new()
	_anim_timer.one_shot = false
	_anim_timer.wait_time = 0.066
	_anim_timer.timeout.connect(_on_anim_tick)
	add_child(_anim_timer)

func _apply_anim_mode(force_redraw := false) -> void:
	if _anim_timer == null:
		return
	if not GameState.fx_ambient_enabled():
		# Low quality: static prepared backdrop/logo, redrawn only on events.
		# Advance past the intro reveal once so the wordmark is visible.
		if _t < 0.5:
			_t = 0.5
			force_redraw = true
		_blink_left = 0.0
		_glance_left = 0.0
		_parallax = Vector2.ZERO
		_parallax_target = Vector2.ZERO
		_anim_timer.stop()
	else:
		# High runs extra layers at ~15 Hz; Medium keeps the robot/parallax at
		# ~10 Hz without clouds/birds/motes; Low is frozen above.
		_anim_timer.wait_time = 0.066 if GameState.fx_extra_enabled() else 0.1
		if _anim_timer.is_stopped():
			_anim_timer.start()
	if force_redraw:
		queue_redraw()

func _on_anim_tick() -> void:
	if _anim_timer == null or not GameState.fx_ambient_enabled():
		_apply_anim_mode(true)
		return
	var delta := _anim_timer.wait_time
	_t += delta
	if GameState.fx_parallax_enabled():
		if not _mouse_seen:
			_parallax_target = Vector2(sin(_t * 0.224) * 0.30, sin(_t * 0.154) * 0.16)
		_parallax = _parallax.lerp(_parallax_target, clampf(delta * 3.4, 0.0, 1.0))
	else:
		_parallax = Vector2.ZERO
	# Periodic blink (every 3-6 s) and occasional glance toward the menu column.
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(3.0, 6.0)
		_blink_left = 0.15
	if _blink_left > 0.0:
		_blink_left = maxf(0.0, _blink_left - delta)
	_glance_timer -= delta
	if _glance_timer <= 0.0:
		_glance_timer = randf_range(6.5, 11.5)
		_glance_left = randf_range(0.8, 1.35)
	if _glance_left > 0.0:
		_glance_left = maxf(0.0, _glance_left - delta)
	var look_target := 0.0
	if _button_hover >= 0 or _button_held >= 0:
		look_target = 1.0
	elif _glance_left > 0.0:
		look_target = 0.62
	_look = move_toward(_look, look_target, delta * 4.6)
	queue_redraw()

func _veil_texture(veil: Color) -> GradientTexture2D:
	if _veil_tex != null and _veil_world == _world:
		return _veil_tex
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	var stops := 10
	for i in range(stops):
		var k := float(i) / float(stops - 1)
		offs.append(k)
		cols.append(Color(veil.r, veil.g, veil.b, 0.74 * pow(1.0 - k, 1.45)))
	g.offsets = offs
	g.colors = cols
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 2
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_veil_tex = tex
	_veil_world = _world
	return tex

func _theme() -> Dictionary:
	# White typography like the reference; the veil, cloud drift, birds, particles and
	# accent marker follow the current world's distinct palette.
	if _theme_world == _world and not _theme_cache.is_empty():
		return _theme_cache
	var th := {
		"veil": Color("#06142e"), "accent": Color("#8fd2ff"), "accent2": Color("#d8f3ff"),
		"ink": Color("#ffffff"), "ink_soft": Color("#dcecff"), "footer": Color("#c6dcf7"),
		"cloud": Color("#ffffff"), "cloud_a": 0.11, "bird": Color(0.05, 0.12, 0.28, 0.48),
		"particle": Color("#e8f6ff"), "robot_tint": Color(1.0, 1.0, 1.0),
	}
	match _world:
		2:
			# Industrial: dark steel/smoke base, orange-yellow furnace accents.
			th["veil"] = Color("#080a0d")
			th["accent"] = Color("#ff8a2b")
			th["accent2"] = Color("#ffd45c")
			th["footer"] = Color("#ffe0b0")
			th["cloud"] = Color("#c9d2de")
			th["cloud_a"] = 0.055
			th["bird"] = Color(1.0, 0.66, 0.28, 0.42)
			th["particle"] = Color("#ffb85c")
			th["robot_tint"] = Color(1.0, 0.94, 0.86)
		3:
			# Science: dark blue-green base, cold turquoise-green/white light.
			th["veil"] = Color("#031417")
			th["accent"] = Color("#2ee6c8")
			th["accent2"] = Color("#c8fff4")
			th["footer"] = Color("#cdf8ee")
			th["cloud"] = Color("#9fe8dc")
			th["cloud_a"] = 0.055
			th["bird"] = Color(0.72, 1.0, 0.95, 0.46)
			th["particle"] = Color("#9dffea")
			th["robot_tint"] = Color(0.86, 1.0, 0.96)
		4:
			# Infected: dark purple/black base, acid-green + crimson/magenta accents.
			th["veil"] = Color("#0a0414")
			th["accent"] = Color("#ff3d8f")
			th["accent2"] = Color("#c6ff5c")
			th["footer"] = Color("#f2d8ff")
			th["cloud"] = Color("#8a4fc4")
			th["cloud_a"] = 0.07
			th["bird"] = Color(0.82, 1.0, 0.48, 0.44)
			th["particle"] = Color("#d2ff6a")
			th["robot_tint"] = Color(0.94, 0.82, 1.0)
		5:
			# Core: deep blue/purple base, blue/violet/magenta/white glow.
			th["veil"] = Color("#030524")
			th["accent"] = Color("#6d7bff")
			th["accent2"] = Color("#f2ecff")
			th["footer"] = Color("#d6e2ff")
			th["cloud"] = Color("#8f86ff")
			th["cloud_a"] = 0.065
			th["bird"] = Color(0.86, 0.9, 1.0, 0.46)
			th["particle"] = Color("#e6e1ff")
			th["robot_tint"] = Color(0.82, 0.88, 1.0)
	_theme_world = _world
	_theme_cache = th
	return th

func _build_ui() -> void:
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 6)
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
	var accent2: Color = th["accent2"]
	var ink: Color = th["ink"]
	var ink_soft: Color = th["ink_soft"]
	_buttons.clear()
	for i in range(specs.size()):
		var spec: Array = specs[i]
		var b := GravionMenuButton.new()
		b.label_text = str(spec[1])
		b.action_id = str(spec[0])
		b.icon_kind = str(spec[2])
		b.primary = bool(spec[3])
		b.accent2 = accent2
		b.ink = ink
		b.ink_soft = ink_soft
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(380, 62)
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
	footer_col.a = 0.80
	_footer = UITheme.label("v1.0.0  •  " + world_txt, 13, footer_col)
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_footer)

func _rebuild_labels() -> void:
	if main == null or not is_inside_tree():
		return
	main.show_menu()

func _column_geometry(vp: Vector2) -> Dictionary:
	var x := clampf(vp.x * 0.055, 26.0, 86.0)
	var col_w := clampf(vp.x * 0.36, 300.0, 462.0)
	var logo_top := clampf(vp.y * 0.045, 14.0, 42.0)
	var logo_w := clampf(vp.x * 0.43, 270.0, 680.0)
	var tex_aspect := float(LOGO_TEX.get_height()) / float(maxi(1, LOGO_TEX.get_width()))
	var logo_h := logo_w * tex_aspect
	var buttons_y := logo_top + logo_h + clampf(vp.y * 0.062, 16.0, 50.0)
	var footer_h := 24.0
	var bottom_pad := clampf(vp.y * 0.028, 8.0, 22.0)
	var gap := clampf(vp.y * 0.009, 4.0, 9.0)
	var avail := vp.y - buttons_y - footer_h - bottom_pad - gap * 5.0 - 4.0
	var btn_h := clampf(avail / 6.0, 40.0, 70.0)
	return {
		"x": x, "w": col_w, "logo_top": logo_top, "logo_w": logo_w, "logo_h": logo_h,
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
		var fy := vp.y - float(g["bottom_pad"]) - float(g["footer_h"])
		_footer.position = Vector2(float(g["x"]) + 2.0, fy)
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
		else:
			return
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			p = st.position
		else:
			return
	else:
		return
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var nx := clampf((p.x / maxf(1.0, vp.x)) - 0.5, -0.5, 0.5) * 2.0
	var ny := clampf((p.y / maxf(1.0, vp.y)) - 0.5, -0.5, 0.5) * 2.0
	if GameState.fx_parallax_enabled():
		_parallax_target = Vector2(nx, ny)
		_mouse_seen = true

func _play_intro() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.modulate = Color(1, 1, 1, 0)
		var twp := _panel.create_tween()
		twp.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		twp.tween_property(_panel, "modulate:a", 1.0, 0.24)
	for i in range(_buttons.size()):
		var b: Control = _buttons[i]
		if not is_instance_valid(b):
			continue
		b.modulate = Color(1, 1, 1, 0)
		b.scale = Vector2(0.96, 0.96)
		var tw := b.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_interval(0.055 + float(i) * 0.034)
		tw.tween_property(b, "modulate:a", 1.0, 0.155)
		tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.155)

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
	_tween_button(b, Vector2(1.012, 1.012), 0.085)

func _on_button_unhover(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if not is_instance_valid(b):
		return
	if _button_held == i:
		_button_held = -1
	_tween_button(b, Vector2.ONE, 0.10)
	if _button_hover == i and not b.has_focus():
		_button_hover = -1

func _on_button_down(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if b.disabled:
		return
	_button_held = i
	_tween_button(b, Vector2(0.985, 0.985), 0.05)
	Audio.play_sfx("sfx_button", 1.1)

func _on_button_up(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if not is_instance_valid(b):
		return
	if _button_held == i:
		_button_held = -1
	var target := Vector2(1.012, 1.012) if _button_hover == i and not b.disabled else Vector2.ONE
	_tween_button(b, target, 0.085)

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
	var has_progress: bool = (not bool(GameState.progress.get("new_game", true))
		or int(GameState.progress.get("unlocked_main", 1)) > 1
		or not GameState.progress.get("completed", {}).is_empty())
	if has_progress:
		Overlays.confirm(self, GameState.txt("Начать новую игру?", "Start a new game?"),
			GameState.txt("Текущий прогресс будет сброшен. Настройки сохранятся.",
				"Current progress will be reset. Settings are kept."),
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

func _cloud_puff_texture() -> ImageTexture:
	if _cloud_tex != null:
		return _cloud_tex
	# Pre-render the 5-circle cloud puff once into a small RGBA texture so each
	# cloud becomes a single textured quad instead of five antialiased circles.
	var w := 64
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var puffs := [
		Vector3(-0.62, 0.10, 0.34 * 0.72),
		Vector3(0.50, 0.14, 0.30 * 0.72),
		Vector3(-0.26, -0.10, 0.42 * 0.88),
		Vector3(0.24, -0.16, 0.48),
		Vector3(0.70, 0.04, 0.30 * 0.90),
	]
	for py in range(h):
		var ny := ((float(py) + 0.5) / float(h)) * 1.7 - 0.85
		for px in range(w):
			var nx := ((float(px) + 0.5) / float(w)) * 2.4 - 1.2
			var cov := 0.0
			for pf in puffs:
				var dx := nx - float(pf.x)
				var dy := ny - float(pf.y)
				var d := sqrt(dx * dx + dy * dy)
				var c := clampf((float(pf.z) - d) / 0.035, 0.0, 1.0) * (0.72 + 0.28 * float(pf.z))
				cov = cov + c * (1.0 - cov)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, clampf(cov, 0.0, 1.0)))
	_cloud_tex = ImageTexture.create_from_image(img)
	return _cloud_tex

func _draw_cloud_puff(c: Vector2, s: float, col: Color, a: float) -> void:
	draw_texture_rect(_cloud_puff_texture(),
		Rect2(c - Vector2(s * 1.2, s * 0.85), Vector2(s * 2.4, s * 1.7)),
		false, Color(col.r, col.g, col.b, a))

func _draw_drifting_clouds(vp: Vector2, th: Dictionary) -> void:
	if not GameState.fx_extra_enabled():
		return
	var col: Color = th["cloud"]
	var base_a: float = float(th["cloud_a"])
	var span := vp.x * 0.82
	var left := vp.x * 0.24
	# Two depth layers drift at different speeds with a subtle mouse parallax.
	for i in range(7):
		var depth := 0.55 + 0.45 * float(i % 3) / 2.0
		var speed := 7.5 + float(i % 4) * 3.3
		var drift := fposmod(float(i) * 0.163 * span + _t * speed, span)
		var cx := left + drift - _parallax.x * 34.0 * depth
		# wrap softly near the left edge of the cloud band
		if cx < left - 80.0:
			cx += span
		var cy := vp.y * (0.06 + float(i % 5) * 0.085) + sin(_t * 0.31 + float(i) * 1.4) * 7.0
		var cs := vp.y * (0.055 + float(i % 3) * 0.018) * depth
		_draw_cloud_puff(Vector2(cx, cy), cs, col, base_a * depth)

func _draw_birds_and_motes(vp: Vector2, th: Dictionary) -> void:
	if not GameState.fx_extra_enabled():
		return
	var q := GameState.quality_level()
	var bird_col: Color = th["bird"]
	var span := vp.x * 0.56
	var left := vp.x * 0.32
	var bird_count := 4 if q >= 2 else 2
	for i in range(bird_count):
		var bx := left + fposmod(float(i) * 131.0 + _t * (16.5 + float(i) * 4.8), span)
		var by := vp.y * (0.15 + float(i) * 0.045) + sin(_t * 0.90 + float(i) * 1.7) * 11.0
		var flap := sin(_t * 7.6 + float(i) * 1.3) * 0.62
		var s := 5.5 + float(i % 2) * 2.4
		draw_polyline(PackedVector2Array([
			Vector2(bx - s, by - s * 0.42 * flap), Vector2(bx, by + s * 0.12),
			Vector2(bx + s, by - s * 0.50 * flap)
		]), bird_col, 1.5, false)
	var pcol: Color = th["particle"]
	var mote_count := 18 if q >= 2 else 8
	for i in range(mote_count):
		var px := left + fposmod(float(i) * 73.1 + sin(_t * 0.58 + float(i)) * 26.0
			+ _t * (5.6 + float(i % 5) * 2.8), vp.x - left)
		var py := fposmod(float(i) * 59.7 - _t * (9.8 + float(i % 4) * 4.2), vp.y)
		var twinkle := 0.5 + 0.5 * sin(_t * 2.75 + float(i) * 2.1)
		var a := 0.16 + 0.30 * twinkle
		var r := 1.1 + float(i % 3) * 0.65
		draw_circle(Vector2(px, py), r * 2.8, Color(pcol.r, pcol.g, pcol.b, a * 0.16))
		draw_circle(Vector2(px, py), r, Color(pcol.r, pcol.g, pcol.b, a))

func _draw_robot_layer(tex: Texture2D, dx: float, dy: float, cover: float,
		pivot: Vector2, rot: float, offset: Vector2, modulate_col: Color) -> void:
	var origin_screen := Vector2(dx, dy) + (pivot + offset) * cover
	draw_set_transform(origin_screen, rot, Vector2(cover, cover))
	var local_pos := ROBOT_CROP.position - pivot
	draw_texture_rect(tex, Rect2(local_pos, ROBOT_CROP.size), false, modulate_col)

func _draw_robot_layers(dx: float, dy: float, cover: float, th: Dictionary) -> void:
	var tint: Color = th["robot_tint"]
	var breath := sin(_t * 2.2)
	var bob := Vector2(0.0, breath * 1.7)
	# Cape flutters from the shoulders; layers overlap slightly so no seams open.
	var cape_rot := sin(_t * 2.75) * 0.024 + sin(_t * 4.8 + 0.7) * 0.011
	var cape_off := bob + Vector2(sin(_t * 3.3) * 1.5, -sin(_t * 2.45) * 1.0)
	_draw_robot_layer(ROBOT_CAPE_TEX, dx, dy, cover, Vector2(1004.0, 396.0),
		cape_rot, cape_off, tint)
	# Torso breathes subtly around the hips.
	var body_rot := sin(_t * 1.3) * 0.004
	_draw_robot_layer(ROBOT_BODY_TEX, dx, dy, cover, Vector2(902.0, 686.0),
		body_rot, bob * 0.7, tint)
	# Head turns gently, follows pointer parallax, and glances toward the menu
	# buttons on hover/press (plus an occasional idle glance toward them).
	var head_rot := sin(_t * 1.65) * 0.026 + _parallax.x * 0.032
	var head_off := bob * 1.15 + Vector2(_parallax.x * 2.4, _parallax.y * 1.2)
	if _look > 0.001:
		head_rot += _look * (-0.125 + sin(_t * 3.4) * 0.012)
		head_off += Vector2(-4.2 * _look, 2.6 * _look)
	var head_tex: Texture2D = ROBOT_HEAD_BLINK_TEX if _blink_left > 0.0 else ROBOT_HEAD_TEX
	_draw_robot_layer(head_tex, dx, dy, cover, Vector2(996.0, 398.0),
		head_rot, head_off, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var th := _theme()
	var accent2: Color = th["accent2"]
	var veil: Color = th["veil"]
	var g := _column_geometry(vp)
	var col_x := float(g["x"])
	var col_w := float(g["w"])
	var logo_top := float(g["logo_top"])
	var logo_w := float(g["logo_w"])
	var logo_h := float(g["logo_h"])

	# --- 1. prepared reference background, cover-scaled with a light parallax ---
	var bg: Texture2D = BG_TEX[clampi(_world - 1, 0, BG_TEX.size() - 1)]
	var tex_w := maxf(1.0, float(bg.get_width()))
	var tex_h := maxf(1.0, float(bg.get_height()))
	var cover := maxf(vp.x / tex_w, vp.y / tex_h) * 1.045
	var dw := tex_w * cover
	var dh := tex_h * cover
	var dx := (vp.x - dw) * 0.5 - _parallax.x * 10.0
	var dy := (vp.y - dh) * 0.5 - _parallax.y * 7.0
	draw_texture_rect(bg, Rect2(dx, dy, dw, dh), false)
	_draw_drifting_clouds(vp, th)
	_draw_robot_layers(dx, dy, cover, th)
	_draw_birds_and_motes(vp, th)

	# --- 2. clean left readability gradient (deep reference navy, no blobs) ---
	var veil_w := minf(vp.x * 0.66, col_x + col_w + vp.x * 0.19)
	draw_texture_rect(_veil_texture(veil), Rect2(0.0, 0.0, veil_w, vp.y), false)
	# soft top-left corner wash behind the wordmark (smooth vertex gradient)
	var wash_w := minf(vp.x * 0.58, logo_w + col_x + 60.0)
	var wash_h := minf(vp.y * 0.32, logo_top + logo_h + 40.0)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(wash_w, 0),
			Vector2(wash_w, wash_h), Vector2(0, wash_h)]),
		PackedColorArray([
			Color(veil.r, veil.g, veil.b, 0.52), Color(veil.r, veil.g, veil.b, 0.0),
			Color(veil.r, veil.g, veil.b, 0.0), Color(veil.r, veil.g, veil.b, 0.0)
		]))

	# --- 3. reference wordmark (transparent crop of the real logo), gently pulsing ---
	var reveal_raw := clampf((_t - 0.02) / 0.34, 0.0, 1.0)
	var reveal := 1.0 - pow(1.0 - reveal_raw, 3.0)
	if reveal > 0.001:
		var logo_pulse := 0.5 + 0.5 * sin(_t * 2.3)
		var logo_pos := Vector2(col_x + 2.0, logo_top + (1.0 - reveal) * 10.0)
		var logo_center := logo_pos + Vector2(logo_w, logo_h) * 0.5
		var logo_s := 1.0 + 0.006 * logo_pulse
		draw_set_transform(logo_center + Vector2(0.0, 2.0), 0.0, Vector2(logo_s, logo_s))
		# soft accent halo behind the wordmark
		draw_texture_rect(LOGO_TEX, Rect2(Vector2(-logo_w, -logo_h) * 0.5 - Vector2(logo_w * 0.028, logo_h * 0.028),
			Vector2(logo_w * 1.056, logo_h * 1.056)), false,
			Color(accent2.r, accent2.g, accent2.b, (0.08 + 0.12 * logo_pulse) * reveal))
		draw_texture_rect(LOGO_TEX, Rect2(Vector2(-logo_w, -logo_h) * 0.5 + Vector2(2.0, 3.0),
			Vector2(logo_w, logo_h)), false, Color(0.0, 0.02, 0.08, 0.42 * reveal))
		draw_texture_rect(LOGO_TEX, Rect2(Vector2(-logo_w, -logo_h) * 0.5, Vector2(logo_w, logo_h)),
			false, Color(1.0, 1.0, 1.0, reveal))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- 4. small world accent rule under the logo (matches the reference line) ---
	var line_y := logo_top + logo_h + clampf(vp.y * 0.012, 4.0, 12.0)
	var line_a := 0.30 * reveal
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + logo_w - 8.0, line_y),
		Color(accent2.r, accent2.g, accent2.b, line_a), 1.0, false)
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + logo_w * 0.26, line_y),
		Color(accent2.r, accent2.g, accent2.b, 0.62 * reveal), 1.4, false)
	var dia := Vector2(col_x + logo_w - 6.0, line_y)
	draw_colored_polygon(PackedVector2Array([
		dia + Vector2(0, -3.5), dia + Vector2(3.5, 0),
		dia + Vector2(0, 3.5), dia + Vector2(-3.5, 0)
	]), Color(accent2.r, accent2.g, accent2.b, 0.85 * reveal))
