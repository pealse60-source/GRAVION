extends Control
## Main menu: dark abandoned sci-fi station title screen.
## Deep space, nebula, planet limb, broken orbital ring, parallax, particles,
## a custom animated vector GRAVION emblem with a gravity vortex "O",
## holographic glass buttons with icons and a large reactive robot on the right.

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
		focus_mode = Control.FOCUS_NONE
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
		hover = move_toward(hover, 1.0 if (_hovered and not disabled) else 0.0, delta * 6.5)
		pivot_offset = size * 0.5
		queue_redraw()

	func _chamfer_poly(r: Rect2, cut: float) -> PackedVector2Array:
		var cc := minf(cut, minf(r.size.x, r.size.y) * 0.42)
		var x0 := r.position.x
		var y0 := r.position.y
		var x1 := r.end.x
		var y1 := r.end.y
		return PackedVector2Array([
			Vector2(x0 + cc, y0), Vector2(x1 - cc, y0),
			Vector2(x1, y0 + cc), Vector2(x1, y1 - cc),
			Vector2(x1 - cc, y1), Vector2(x0 + cc, y1),
			Vector2(x0, y1 - cc), Vector2(x0, y0 + cc),
		])

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 16.0 or h < 12.0:
			return
		var font := ThemeDB.fallback_font
		var hv := hover
		var pulse := 0.5 + 0.5 * sin(t * 2.2)
		var live := 1.0 if not disabled else 0.42
		var slide := lerpf(0.0, 9.0, hv) - (5.0 if held else 0.0)
		var box := Rect2(slide, 0.0, w - 10.0, h)
		var cut := minf(h * 0.28, 15.0)
		var border_col := Color(accent.r, accent.g, accent.b, 0.55 + 0.4 * hv)
		if primary and not disabled:
			var pc := accent2.lerp(Color(1, 1, 1, 1), 0.2 + 0.25 * pulse)
			border_col = Color(pc.r, pc.g, pc.b, (0.75 + 0.2 * pulse) * live)
		else:
			border_col.a *= live
		# outer holographic halo
		if (hv > 0.02 or primary) and not disabled:
			var halo := _chamfer_poly(box.grow(7.0), cut + 3.0)
			draw_colored_polygon(halo, Color(accent2.r, accent2.g, accent2.b, 0.035 + 0.07 * hv + (0.03 * pulse if primary else 0.0)))
			var halo_line := PackedVector2Array(halo)
			halo_line.append(halo[0])
			draw_polyline(halo_line, Color(accent2.r, accent2.g, accent2.b, 0.10 + 0.16 * hv), 1.2, true)
		# glass body
		var fill := Color(0.075 + 0.045 * hv, 0.095 + 0.055 * hv, 0.24 + 0.08 * hv, 0.74 + 0.14 * hv)
		if primary and not disabled:
			fill = Color(0.12 + 0.05 * hv, 0.11 + 0.05 * hv, 0.36 + 0.08 * hv, 0.82 + 0.1 * hv)
		fill.a *= (0.72 if disabled else 1.0)
		var body := _chamfer_poly(box, cut)
		draw_colored_polygon(body, fill)
		# glass top sheen
		var sheen := Rect2(box.position.x + 2.0, box.position.y + 2.0, box.size.x - 4.0, h * 0.44)
		var sp := _chamfer_poly(sheen, cut * 0.6)
		draw_colored_polygon(sp, Color(1, 1, 1, 0.055 + 0.055 * hv))
		# lower inner shade
		var low := Rect2(box.position.x + 2.0, box.position.y + h * 0.52, box.size.x - 4.0, h * 0.46)
		draw_colored_polygon(_chamfer_poly(low, cut * 0.55), Color(0.02, 0.025, 0.10, 0.34))
		# bevel highlight and corner brackets
		draw_line(Vector2(box.position.x + cut + 5.0, box.position.y + 2.2), Vector2(box.end.x - cut - 5.0, box.position.y + 2.2), Color(1, 1, 1, 0.16 + 0.16 * hv), 1.4, true)
		draw_line(Vector2(box.position.x + 2.0, box.position.y + cut), Vector2(box.position.x + 2.0, box.end.y - cut * 1.4), Color(accent2.r, accent2.g, accent2.b, 0.42 + 0.45 * hv), 2.4, true)
		# animated holo sweep on hover
		if hv > 0.02:
			var sweep := box.position.x + fposmod(t * 190.0, maxf(1.0, box.size.x))
			draw_line(Vector2(sweep, box.position.y + 4.0), Vector2(sweep - h * 0.35, box.end.y - 4.0), Color(accent2.r, accent2.g, accent2.b, 0.15 * hv), 2.2, true)
			draw_line(Vector2(sweep + 4.0, box.position.y + 4.0), Vector2(sweep - h * 0.35 + 4.0, box.end.y - 4.0), Color(1, 1, 1, 0.08 * hv), 1.2, true)
		# border
		var outline := body
		outline.append(body[0])
		var bw := 1.5 + hv * 1.5 + (0.5 * pulse if primary and not disabled else 0.0)
		draw_polyline(outline, border_col, bw, true)
		# animated energy dash along top-right edge on hover/primary
		if hv > 0.05 or primary:
			var seg_a := fposmod(t * 0.55, 1.0)
			var p_a := box.position.lerp(Vector2(box.end.x - cut, box.end.y), seg_a)
			var p_b := box.position.lerp(Vector2(box.end.x - cut, box.end.y), minf(1.0, seg_a + 0.12))
			if not disabled:
				draw_line(p_a, p_b, Color(1, 1, 1, 0.55 + 0.3 * hv), 2.4, true)
		# icon plate
		var ic_c := Vector2(box.position.x + h * 0.60, box.position.y + h * 0.5)
		var ir := h * 0.29
		var plate := _chamfer_poly(Rect2(ic_c - Vector2(1.0, 1.0) * ir * 1.42, Vector2(1.0, 1.0) * ir * 2.84), ir * 0.62)
		draw_colored_polygon(plate, Color(accent.r, accent.g, accent.b, (0.22 + 0.16 * hv) * live))
		var plate_line := PackedVector2Array(plate)
		plate_line.append(plate[0])
		draw_polyline(plate_line, Color(accent2.r, accent2.g, accent2.b, (0.5 + 0.4 * hv) * live), 1.5, true)
		if (hv > 0.05 or primary) and not disabled:
			draw_circle(ic_c, ir * (2.0 + 0.15 * pulse), Color(accent2.r, accent2.g, accent2.b, 0.10))
		_draw_icon(ic_c, ir, Color(0.9, 0.96, 1.0, (0.9 + 0.1 * hv) * live), Color(accent2.r, accent2.g, accent2.b, live))
		# text
		var fs := int(clampf(h * 0.32, 14.0, 21.0))
		var txt := label_text
		var max_tw := box.size.x - h * 1.45
		var est := float(txt.length()) * float(fs) * 0.58
		if est > max_tw and max_tw > 20.0:
			fs = maxi(11, int(float(fs) * max_tw / est))
		var tx := box.position.x + h * 1.04 + hv * 2.0
		var ty := box.position.y + h * 0.5 + float(fs) * 0.36
		var tc := Color(0.80, 0.87, 1.0, 0.90) if not disabled else Color(0.5, 0.56, 0.76, 0.48)
		if hv > 0.01 and not disabled:
			tc = Color(1, 1, 1, 0.99)
		if primary and not disabled:
			tc = Color(0.95, 0.98, 1.0, 0.99)
		if not disabled:
			draw_string(font, Vector2(tx + 1.6, ty + 2.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.0, 0.0, 0.06, 0.55))
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
		# right affordance: arrow or lock
		var ax := box.position.x + box.size.x - h * 0.50 + hv * 4.0
		var ay := box.position.y + h * 0.5
		if disabled:
			var lc := Color(0.55, 0.6, 0.78, 0.40)
			draw_arc(Vector2(ax, ay - 2.0), 4.2, PI, TAU, 12, lc, 1.8, true)
			draw_rect(Rect2(ax - 5.8, ay - 2.0, 11.6, 9.0), lc, false, 1.8)
			draw_circle(Vector2(ax, ay + 2.4), 1.3, lc)
		else:
			var ac := Color(accent2.r, accent2.g, accent2.b, 0.34 + 0.58 * hv)
			draw_polyline(PackedVector2Array([Vector2(ax - 5.0, ay - 6.0), Vector2(ax + 2.5, ay), Vector2(ax - 5.0, ay + 6.0)]), ac, 2.0, true)
			if hv > 0.05:
				draw_polyline(PackedVector2Array([Vector2(ax - 10.0, ay - 4.0), Vector2(ax - 4.5, ay), Vector2(ax - 10.0, ay + 4.0)]), Color(accent2.r, accent2.g, accent2.b, 0.35 * hv), 1.6, true)

	func _draw_icon(c: Vector2, r: float, fg: Color, neon: Color) -> void:
		match icon_kind:
			"play":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.72), c + Vector2(r * 0.78, 0.0), c + Vector2(-r * 0.48, r * 0.72)]), fg)
				if glow_ring(c, r, neon):
					pass
			"new":
				draw_line(c + Vector2(-r * 0.68, 0.0), c + Vector2(r * 0.68, 0.0), fg, maxf(2.4, r * 0.2), true)
				draw_line(c + Vector2(0.0, -r * 0.68), c + Vector2(0.0, r * 0.68), fg, maxf(2.4, r * 0.2), true)
				draw_arc(c, r * 0.92, -0.6, 0.6, 10, neon, 1.8, true)
				draw_arc(c, r * 0.92, PI - 0.6, PI + 0.6, 10, neon, 1.8, true)
			"levels":
				for gx in range(2):
					for gy in range(2):
						var q := c + Vector2((float(gx) - 0.5) * r * 0.98, (float(gy) - 0.5) * r * 0.98)
						var rr := Rect2(q - Vector2(r * 0.32, r * 0.32), Vector2(r * 0.64, r * 0.64))
						var lit := gx == 1 and gy == 0
						draw_rect(rr, fg if lit else Color(fg.r, fg.g, fg.b, 0.55), lit)
						draw_rect(rr, neon if lit else Color(neon.r, neon.g, neon.b, 0.6), false, 1.4)
			"archive":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(0.0, -r * 0.86), c + Vector2(r * 0.68, -r * 0.2),
					c + Vector2(r * 0.38, r * 0.78), c + Vector2(-r * 0.38, r * 0.78),
					c + Vector2(-r * 0.68, -r * 0.2),
				]), Color(fg.r, fg.g, fg.b, 0.82))
				draw_line(c + Vector2(0.0, -r * 0.86), c + Vector2(0.0, r * 0.78), Color(0.05, 0.07, 0.2, 0.55), 1.6, true)
				draw_line(c + Vector2(-r * 0.68, -r * 0.2), c + Vector2(r * 0.68, -r * 0.2), Color(0.05, 0.07, 0.2, 0.55), 1.6, true)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.22), c + Vector2(0.0, -r * 0.84), c + Vector2(r * 0.62, -r * 0.22)]), neon, 1.6, true)
			"settings":
				draw_arc(c, r * 0.42, 0.0, TAU, 18, fg, maxf(2.2, r * 0.18), true)
				draw_circle(c, r * 0.16, fg)
				for i in range(6):
					var a := TAU * float(i) / 6.0 + 0.35
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.52, c + Vector2(cos(a), sin(a)) * r * 0.88, fg, maxf(2.2, r * 0.18), true)
				draw_arc(c, r * 0.88, 0.2, 1.5, 8, neon, 1.6, true)
			"about":
				draw_arc(c, r * 0.82, 0.0, TAU, 22, fg, maxf(2.0, r * 0.16), true)
				draw_circle(c + Vector2(0.0, -r * 0.38), r * 0.13, fg)
				draw_line(c + Vector2(0.0, -r * 0.08), c + Vector2(0.0, r * 0.44), fg, maxf(2.2, r * 0.18), true)
				draw_arc(c, r * 1.05, -0.5, 0.5, 10, neon, 1.5, true)
			_:
				draw_circle(c, r * 0.5, fg)

	func glow_ring(c: Vector2, r: float, neon: Color) -> bool:
		draw_arc(c, r * 1.04, -PI * 0.85, -PI * 0.15, 10, Color(neon.r, neon.g, neon.b, 0.55), 1.6, true)
		return true

var main: Node
var _t := 0.0
var _pose := 0
var _pose_timer := 0.0
var _look_h := 0.0
var _look_v := 0.0
var _look_target_h := 0.0
var _look_target_v := 0.0
var _look_timer := 1.6
var _look_step := 0
var _blink_timer := 2.4
var _blink_left := 0.0
var _react := 0.0
var _react_timer := 3.8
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
	var unlocked := int(GameState.progress.get("unlocked_main", 1))
	_world = clampi(((unlocked - 1) / 30) + 1, 1, 5)
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	call_deferred("_layout")
	GameState.language_changed.connect(_rebuild_labels)
	call_deferred("_play_intro")

func _menu_palette() -> Dictionary:
	if GameState.world_data.size() >= _world:
		var pal: Dictionary = GameState.world_data[_world - 1].get("palette", UITheme.WORLD_DEFAULT)
		return pal
	return UITheme.WORLD_DEFAULT

func _build_ui() -> void:
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 10)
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
		b.custom_minimum_size = Vector2(360, 56)
		var action_id := str(spec[0])
		b.pressed.connect(_on_action.bind(action_id))
		b.mouse_entered.connect(_on_button_hover.bind(i))
		b.mouse_exited.connect(_on_button_unhover.bind(i))
		b.button_down.connect(_on_button_down.bind(i))
		b.button_up.connect(_on_button_up.bind(i))
		_panel.add_child(b)
		_buttons.append(b)
	if bool(GameState.progress.get("new_game", true)):
		var cb: GravionMenuButton = _buttons[0]
		cb.disabled = true
	_footer = UITheme.label("v1.0.0  •  " + GameState.txt("Мир %d / 5" % _world, "World %d / 5" % _world), 13, Color(0.66, 0.74, 0.96, 0.72))
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_footer)

func _rebuild_labels() -> void:
	if main == null or not is_inside_tree():
		return
	main.show_menu()

func _column_geometry(vp: Vector2) -> Dictionary:
	var x := clampf(vp.x * 0.058, 26.0, 92.0)
	var col_w := clampf(vp.x * 0.35, 300.0, 440.0)
	var logo_top := clampf(vp.y * 0.045, 10.0, 40.0)
	# Emblem scales with width but also respects screen height so short windows
	# still leave room for six comfortable buttons and the footer.
	var unit := minf(col_w / 32.0, vp.y * 0.0191)
	var logo_h := unit * 14.2
	var buttons_y := logo_top + logo_h + clampf(vp.y * 0.018, 8.0, 18.0)
	var footer_h := 26.0
	var bottom_pad := clampf(vp.y * 0.035, 8.0, 26.0)
	var gap := clampf(vp.y * 0.016, 5.0, 11.0)
	var avail := vp.y - buttons_y - footer_h - bottom_pad - gap * 5.0
	var btn_h := clampf(avail / 6.0, 30.0, 62.0)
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
	# _input (rather than _gui_input) keeps parallax alive even while the pointer
	# is over a button, which consumes GUI mouse events.
	var p := Vector2(-1, -1)
	if event is InputEventMouseMotion:
		p = (event as InputEventMouseMotion).position
	elif event is InputEventScreenDrag:
		p = (event as InputEventScreenDrag).position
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
		tw.tween_interval(0.08 + float(i) * 0.055)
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
	if b.disabled:
		return
	_button_hover = i
	_react = maxf(_react, 0.45)
	_look_target_h = -0.62
	_look_target_v = 0.22
	_tween_button(b, Vector2(1.03, 1.03), 0.12)
	Audio.play_sfx("sfx_robot", 1.28)

func _on_button_unhover(i: int) -> void:
	if i >= 0 and i < _buttons.size():
		var b: GravionMenuButton = _buttons[i]
		if is_instance_valid(b):
			_tween_button(b, Vector2.ONE, 0.14)
	if _button_hover == i:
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
	_tween_button(b, Vector2(0.965, 0.965), 0.07)
	Audio.play_sfx("sfx_button", 1.1)

func _on_button_up(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: GravionMenuButton = _buttons[i]
	if not is_instance_valid(b):
		return
	var target := Vector2(1.03, 1.03) if _button_hover == i and not b.disabled else Vector2.ONE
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
	if _pose_timer > 4.6:
		_pose_timer = 0.0
		_pose = (_pose + 1) % 4
	# autonomous look schedule: menu -> up -> down -> camera -> right -> centre
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(1.8, 3.4)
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
	_look_h = lerpf(_look_h, _look_target_h, clampf(delta * 4.5, 0.0, 1.0))
	_look_v = lerpf(_look_v, _look_target_v, clampf(delta * 4.5, 0.0, 1.0))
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

# ---------------------------------------------------------------------------
# Backdrop helpers
# ---------------------------------------------------------------------------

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

# ---------------------------------------------------------------------------
# Custom animated GRAVION emblem: segmented vector glyphs + gravity vortex "O"
# ---------------------------------------------------------------------------

func _draw_logo(origin: Vector2, u: float, accent: Color, accent2: Color, edge: Color, glow_on: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.9)
	var glitch_phase := fposmod(_t, 5.6)
	var glitch := (1.0 - clampf(glitch_phase / 0.11, 0.0, 1.0)) if glitch_phase < 0.11 else 0.0
	var logo_c := origin + Vector2(u * 15.0, u * 3.0)
	# orbital energy rings around the whole word
	for ring_i in range(2):
		var rr_x := u * (16.9 if ring_i == 0 else 15.2)
		var rr_y := u * (5.5 if ring_i == 0 else 4.3)
		var rot := -0.16 if ring_i == 0 else 0.21
		var ring_col := accent2 if ring_i == 0 else accent
		var pts := _orbit_points(logo_c, rr_x, rr_y, rot, 0.0, TAU, 64)
		draw_polyline(pts, Color(ring_col.r, ring_col.g, ring_col.b, 0.20 + 0.08 * pulse), 1.6 if ring_i == 0 else 1.1, true)
		if glow_on:
			draw_polyline(pts, Color(ring_col.r, ring_col.g, ring_col.b, 0.055), 8.0, true)
		if ring_i == 0:
			# moving satellites / energy nodes along the orbit
			for s in range(3):
				var ang := _t * 0.65 + TAU * float(s) / 3.0
				var sp := _orbit_point(logo_c, rr_x, rr_y, rot, ang)
				draw_circle(sp, u * 0.62, Color(ring_col.r, ring_col.g, ring_col.b, 0.14))
				draw_circle(sp, u * 0.26, Color(0.92, 0.98, 1.0, 0.92))
	# glyph polylines in a 4x6 unit cell
	var glyphs := {
		"G": [[Vector2(4, 0.7), Vector2(3.1, 0), Vector2(0.9, 0), Vector2(0, 0.9), Vector2(0, 5.1), Vector2(0.9, 6), Vector2(3.1, 6), Vector2(4, 5.2), Vector2(4, 3.2), Vector2(2.2, 3.2)]],
		"R": [[Vector2(0, 6), Vector2(0, 0), Vector2(3.3, 0), Vector2(4, 0.8), Vector2(4, 2.1), Vector2(3.3, 2.9), Vector2(0, 2.9)], [Vector2(2.1, 2.9), Vector2(4, 6)]],
		"A": [[Vector2(0, 6), Vector2(2, 0), Vector2(4, 6)], [Vector2(0.7, 4.0), Vector2(3.3, 4.0)]],
		"V": [[Vector2(0, 0), Vector2(2, 6), Vector2(4, 0)]],
		"I": [[Vector2(2, 0), Vector2(2, 6)], [Vector2(1.0, 0), Vector2(3.0, 0)], [Vector2(1.0, 6), Vector2(3.0, 6)]],
		"N": [[Vector2(0, 6), Vector2(0, 0), Vector2(4, 6), Vector2(4, 0)]],
	}
	var layout := [["G", 0.0], ["R", 5.0], ["A", 10.0], ["V", 15.0], ["N", 25.4]]
	var core_col := Color(0.92, 0.97, 1.0, 0.97)
	for li in range(layout.size()):
		var ch: String = str(layout[li][0])
		var xoff: float = float(layout[li][1]) * u
		var slices: Array = glyphs.get(ch, [])
		var gshift := Vector2.ZERO
		if glitch > 0.0 and li % 2 == 0:
			gshift.x = u * 0.42 * glitch
		# ghost echo during glitch pulses
		if glitch > 0.05:
			for stroke in slices:
				var sg := PackedVector2Array()
				for p in stroke:
					sg.append(origin + Vector2(xoff + (p as Vector2).x * u, (p as Vector2).y * u) + gshift + Vector2(u * 0.55, -u * 0.12))
				draw_polyline(sg, Color(accent2.r, accent2.g, accent2.b, 0.36 * glitch), u * 1.1, true)
		for stroke in slices:
			var pts2 := PackedVector2Array()
			for p in stroke:
				pts2.append(origin + Vector2(xoff + (p as Vector2).x * u, (p as Vector2).y * u) + gshift)
			if glow_on:
				draw_polyline(pts2, Color(accent.r, accent.g, accent.b, 0.10 + 0.05 * pulse), u * 5.2, true)
				draw_polyline(pts2, Color(accent2.r, accent2.g, accent2.b, 0.15 + 0.07 * pulse), u * 3.0, true)
			draw_polyline(pts2, Color(accent.r, accent.g, accent.b, 0.55), u * 2.1, true)
			draw_polyline(pts2, core_col, u * 1.05, true)
		# fracture slash through each letter -> segmented, cracked sci-fi lettering
		if ch != "O":
			var fa := origin + Vector2(xoff - u * 0.25, u * (2.35 + float(li % 2) * 0.55)) + gshift
			var fb := origin + Vector2(xoff + u * 4.25, u * (3.35 + float(li % 2) * 0.35)) + gshift
			draw_line(fa, fb, Color(0.025, 0.025, 0.10, 0.92), u * 0.95, true)
			draw_line(fa + Vector2(0, -u * 0.38), fb + Vector2(0, -u * 0.38), Color(1, 1, 1, 0.18), u * 0.14, true)
	# --- O as a gravity vortex / distortion portal ---
	var oc := origin + Vector2(22.0 * u, 3.0 * u)
	var o_r := u * 2.55
	if glow_on:
		draw_circle(oc, o_r * 2.2, Color(accent.r, accent.g, accent.b, 0.10 + 0.04 * pulse))
		draw_circle(oc, o_r * 1.5, Color(accent2.r, accent2.g, accent2.b, 0.10))
	draw_arc(oc, o_r, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.55), u * 1.9, true)
	draw_arc(oc, o_r, 0.0, TAU, 40, core_col, u * 1.0, true)
	# segmented outer shell (broken arcs)
	for i in range(4):
		var a0 := _t * 0.9 + TAU * float(i) / 4.0
		draw_arc(oc, o_r * 1.24, a0, a0 + 0.62, 14, Color(accent2.r, accent2.g, accent2.b, 0.72), u * 0.42, true)
	# funnel spiral arms pulled into the singularity
	for arm in range(2):
		var sp := PackedVector2Array()
		for k in range(23):
			var kk := float(k) / 22.0
			var rr := o_r * lerpf(0.98, 0.16, kk)
			var ang2 := float(arm) * PI + _t * 1.7 + kk * 4.6
			sp.append(oc + Vector2(cos(ang2), sin(ang2)) * rr)
		draw_polyline(sp, Color(accent2.r, accent2.g, accent2.b, 0.85), u * 0.52, true)
		draw_polyline(sp, Color(1, 1, 1, 0.58), u * 0.18, true)
	# accretion ring and bright singularity core
	draw_arc(oc, o_r * 0.62, -PI * 0.5 + _t * 2.2, -PI * 0.5 + _t * 2.2 + PI * 1.35, 22, Color(1, 1, 1, 0.78), u * 0.32, true)
	var core_r := u * (0.44 + 0.05 * sin(_t * 3.4))
	draw_circle(oc, core_r * 2.6, Color(accent2.r, accent2.g, accent2.b, 0.22))
	draw_circle(oc, core_r * 1.6, Color(accent2.r, accent2.g, accent2.b, 0.55))
	draw_circle(oc, core_r, Color(1, 1, 1, 0.98))
	# gravitational field ripples beneath the word
	if glow_on:
		for i in range(3):
			var ph := fposmod(_t * 0.24 + float(i) * 0.33, 1.0)
			var ry := u * (0.7 + ph * 2.4)
			var rx := u * (11.0 + ph * 6.5)
			var pts3 := _orbit_points(Vector2(oc.x, origin.y + u * 7.4), rx, ry * 0.5, 0.0, 0.15, PI - 0.15, 24)
			draw_polyline(pts3, Color(accent2.r, accent2.g, accent2.b, (1.0 - ph) * 0.24), 1.5, true)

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
	var logo_origin := Vector2(col_x + 4.0, logo_top + u * 2.6)
	var font := ThemeDB.fallback_font
	var t := _t

	# --- deep space gradient ---
	var deep_a := Color("#030416")
	var vmin := minf(vp.x, vp.y)
	var deep_b := Color("#0e0a30").lerp(UITheme.col(pal, "bg2"), 0.22).darkened(0.30)
	for i in range(22):
		var k := float(i) / 21.0
		var c := deep_a.lerp(deep_b, pow(k, 0.82))
		draw_rect(Rect2(0.0, vp.y * k, vp.x, vp.y / 21.0 + 1.0), c)
	# diagonal volumetric light shaft
	draw_colored_polygon(PackedVector2Array([
		Vector2(vp.x * 0.56, 0.0), Vector2(vp.x * 0.82, 0.0),
		Vector2(vp.x * 0.62, vp.y), Vector2(vp.x * 0.20, vp.y),
	]), Color(accent2.r, accent2.g, accent2.b, 0.030))
	# nebula clouds
	if glow_on:
		_soft_blob(Vector2(vp.x * 0.74 - px * 20.0, vp.y * 0.26 - py * 10.0), vmin * 0.64, Color(accent.r, accent.g, accent.b, 0.36))
		_soft_blob(Vector2(vp.x * 0.58 - px * 14.0, vp.y * 0.56 - py * 7.0), vmin * 0.42, Color(accent2.r, accent2.g, accent2.b, 0.18))
		_soft_blob(Vector2(vp.x * 0.40 - px * 9.0, vp.y * 0.82 - py * 5.0), vmin * 0.48, Color(accent.r, accent.g, accent.b, 0.20))
		_soft_blob(Vector2(vp.x * 0.90 - px * 24.0, vp.y * 0.74 - py * 12.0), vmin * 0.38, Color(0.82, 0.24, 0.86, 0.10))

	# --- far starfield (parallax layer 1) ---
	for i in range(110):
		var st := _star(i, 1.0)
		var depth := 0.35 + float(i % 3) * 0.25
		var sx := fposmod(st.x - px * 0.012 * depth, 1.0) * vp.x
		var sy := fposmod(st.y - py * 0.008 * depth, 1.0) * vp.y
		var tw := 0.26 + 0.22 * sin(t * 1.15 + float(i) * 1.7)
		var sr := 0.7 + float(i % 4) * 0.34
		var sc := Color(0.86, 0.90, 1.0, tw)
		if i % 9 == 0:
			sc = Color(accent2.r, accent2.g, accent2.b, tw + 0.1)
		draw_circle(Vector2(sx, sy), sr, sc)
		if i % 19 == 0 and glow_on:
			draw_circle(Vector2(sx, sy), sr * 3.4, Color(accent2.r, accent2.g, accent2.b, 0.11))
			draw_line(Vector2(sx - 5.0, sy), Vector2(sx + 5.0, sy), Color(1, 1, 1, 0.20), 0.8)
			draw_line(Vector2(sx, sy - 5.0), Vector2(sx, sy + 5.0), Color(1, 1, 1, 0.20), 0.8)
	# near drifting star dust
	for i in range(26):
		var ns := _star(i + 400, 3.0)
		var nx := fposmod(ns.x - px * 0.03, 1.0) * vp.x
		var ny := fposmod(ns.y - py * 0.02 - t * 0.004 * float(i % 3 + 1), 1.0) * vp.y
		draw_circle(Vector2(nx, ny), 1.2 + float(i % 3) * 0.4, Color(0.78, 0.86, 1.0, 0.30 + 0.16 * sin(t + float(i))))
	# shooting star
	var comet_phase := fposmod(t, 8.8)
	if comet_phase < 1.0:
		var ck := comet_phase / 1.0
		var cpos := Vector2(vp.x * 0.46, vp.y * 0.06) + Vector2(vp.x * 0.34, vp.y * 0.22) * ck
		var ctail := Vector2(78.0, 46.0) * (1.0 - ck * 0.35)
		draw_line(cpos, cpos - ctail, Color(0.82, 0.90, 1.0, (1.0 - ck) * 0.6), 2.2, true)
		draw_circle(cpos, 2.4, Color(1, 1, 1, (1.0 - ck) * 0.95))

	# --- huge planet with atmospheric limb ---
	var planet_c := Vector2(vp.x * 0.80 - px * 16.0, vp.y * 0.37 - py * 8.0)
	var planet_r := minf(vp.y * 0.44, 320.0)
	if glow_on:
		draw_circle(planet_c, planet_r * 1.30, Color(accent2.r, accent2.g, accent2.b, 0.032))
		draw_circle(planet_c, planet_r * 1.12, Color(accent2.r, accent2.g, accent2.b, 0.055))
	draw_circle(planet_c, planet_r, Color(0.050, 0.060, 0.19, 0.98))
	draw_circle(planet_c + Vector2(-planet_r * 0.30, planet_r * 0.22), planet_r * 0.93, Color(deep_a.r, deep_a.g, deep_a.b, 0.58))
	for i in range(5):
		var by := planet_c.y - planet_r * 0.54 + float(i) * planet_r * 0.28
		draw_arc(Vector2(planet_c.x, by + planet_r * 0.95), planet_r * 0.80, -PI * 0.86, -PI * 0.14, 32, Color(accent.r, accent.g, accent.b, 0.075 + 0.024 * float(i)), 10.0, true)
	# tiny city lights on the lit hemisphere
	for i in range(22):
		var ls := _star(i + 80, 7.0)
		var la := PI + (ls.x - 0.5) * 1.9
		var lr := sqrt(ls.y) * planet_r * 0.88
		var lp := planet_c + Vector2(cos(la), sin(la)) * lr
		if lp.x < planet_c.x + planet_r * 0.18:
			var lt := 0.35 + 0.35 * sin(t * 1.4 + float(i) * 2.3)
			draw_circle(lp, 1.1 + float(i % 3) * 0.45, Color(accent2.r, accent2.g, accent2.b, lt))
	# atmospheric rim and outer haze
	draw_arc(planet_c, planet_r - 2.0, PI * 0.42, PI * 1.50, 46, Color(accent2.r, accent2.g, accent2.b, 0.62), 4.0, true)
	draw_arc(planet_c, planet_r + 4.0, PI * 0.40, PI * 1.52, 46, Color(accent2.r, accent2.g, accent2.b, 0.12), 13.0, true)
	draw_arc(planet_c, planet_r - 2.0, -PI * 0.92, -PI * 0.22, 28, Color(accent.r, accent.g, accent.b, 0.36), 2.0, true)

	# --- tilted energy rings around the planet ---
	var ring_rot := -0.24
	var ring_rx := planet_r * 1.64
	var ring_ry := planet_r * 0.45
	var ring_pts := _orbit_points(planet_c, ring_rx, ring_ry, ring_rot, 0.0, TAU, 76)
	if glow_on:
		draw_polyline(ring_pts, Color(accent.r, accent.g, accent.b, 0.055), 12.0, true)
	draw_polyline(ring_pts, Color(edge.r, edge.g, edge.b, 0.26), 2.0, true)
	for i in range(9):
		var ra := t * 0.26 + TAU * float(i) / 9.0
		var rseg := _orbit_points(planet_c, ring_rx, ring_ry, ring_rot, ra, ra + 0.28, 8)
		draw_polyline(rseg, Color(accent2.r, accent2.g, accent2.b, 0.66), 2.4, true)

	# --- broken orbital station ring (parallax layer 2) ---
	var off2 := Vector2(-px * 11.0, -py * 5.0)
	var sil_dark := wall.darkened(0.46)
	var sil_mid := wall.darkened(0.20)
	var st_c := Vector2(vp.x * 0.65, vp.y * 0.34) + off2
	var st_r := minf(vp.x, vp.y) * 0.41
	draw_arc(st_c, st_r, -PI * 0.94, -PI * 0.06, 48, Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.94), 11.0, true)
	draw_arc(st_c, st_r + 4.0, -PI * 0.92, -PI * 0.10, 48, Color(edge.r, edge.g, edge.b, 0.24), 1.6, true)
	draw_arc(st_c, st_r * 1.24, -PI * 0.72, -PI * 0.38, 22, Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.82), 6.0, true)
	draw_arc(st_c, st_r * 1.24, -PI * 0.20, -PI * 0.08, 12, Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.74), 4.5, true)
	for i in range(7):
		if i == 4:
			continue
		var ma := -PI * 0.90 + float(i) * PI * 0.125
		var mp := st_c + Vector2(cos(ma), sin(ma)) * st_r
		_draw_rot_rect(mp, Vector2(24.0, 13.0), ma + PI * 0.5, Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.96), Color(edge.r, edge.g, edge.b, 0.30), 1.0)
		var blink := 0.5 + 0.5 * sin(t * 2.2 + float(i) * 1.7)
		draw_circle(mp, 2.1, Color(accent2.r, accent2.g, accent2.b, 0.40 + 0.5 * blink))
		if i % 3 == 0:
			var tip := mp + Vector2(0.0, -24.0)
			draw_line(mp, tip, Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.9), 1.8, true)
			draw_circle(tip, 2.0, Color(0.95, 0.45, 0.42, 0.45 + 0.45 * blink))
	# broken debris drifting off the gap
	for i in range(6):
		var da := -PI * 0.36 + float(i) * 0.05
		var dp := st_c + Vector2(cos(da), sin(da)) * (st_r * (1.04 + float(i) * 0.035))
		dp += Vector2(sin(t * 0.4 + float(i)) * 4.0, cos(t * 0.33 + float(i)) * 3.0)
		_draw_rot_rect(dp, Vector2(13.0 - float(i), 6.0), da + t * 0.12 * (1.0 if i % 2 == 0 else -1.0), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.85), Color(edge.r, edge.g, edge.b, 0.18), 1.0)
	# hanging cables from the station
	for i in range(3):
		var cx0 := vp.x * (0.66 + float(i) * 0.05) + off2.x
		var cable := PackedVector2Array()
		for s in range(13):
			var sk := float(s) / 12.0
			cable.append(Vector2(cx0 + sk * 48.0 + sin(sk * PI) * 10.0, vp.y * 0.06 + off2.y + sk * (vp.y * 0.24 + float(i) * 34.0)))
		draw_polyline(cable, Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.85), 1.8, true)

	# --- mid station towers / silhouettes (parallax layer 3) ---
	var off3 := Vector2(-px * 21.0, -py * 9.0)
	var ground_y := vp.y - clampf(vp.y * 0.13, 62.0, 96.0)
	for i in range(11):
		var bx := vp.x * (0.30 + float(i) * 0.082) + off3.x
		while bx < -90.0:
			bx += vp.x
		if bx > vp.x + 90.0:
			continue
		var bh := (46.0 + float((i * 47 + 23) % 140)) * clampf(vp.y / 720.0, 0.7, 1.15)
		var bw := 22.0 + float((i * 3) % 3) * 9.0
		draw_rect(Rect2(bx, ground_y - bh + off3.y, bw, bh + 110.0), Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.90))
		draw_rect(Rect2(bx, ground_y - bh + off3.y, 2.0, bh), Color(edge.r, edge.g, edge.b, 0.30))
		var rows := int(bh / 24.0)
		for j in range(rows):
			var wy := ground_y - bh + 12.0 + float(j) * 22.0 + off3.y
			var lit := (i * 7 + j * 5) % 4 == 0
			var wc := Color(accent2.r, accent2.g, accent2.b, 0.5) if lit else Color(accent.r, accent.g, accent.b, 0.14)
			draw_rect(Rect2(bx + 7.0, wy, bw - 14.0, 3.0), wc)
		if i % 3 == 0:
			var ax := bx + bw * 0.5
			var atop := ground_y - bh - 28.0 + off3.y
			draw_line(Vector2(ax, ground_y - bh + off3.y), Vector2(ax, atop), Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.92), 2.0)
			var blink2 := 0.5 + 0.5 * sin(t * 2.4 + float(i))
			draw_circle(Vector2(ax, atop), 2.2, Color(accent2.r, accent2.g, accent2.b, 0.5 + 0.45 * blink2))

	# --- floating energy motes (parallax layer 3.5) ---
	if particles_on:
		for i in range(38):
			var mp := _star(i + 200, 4.0)
			var drift := fposmod(t * (0.006 + float(i % 5) * 0.002), 1.0)
			var mx := fposmod(mp.x - px * 0.03 + sin(t * 0.3 + float(i)) * 0.01, 1.0) * vp.x
			var my := fposmod(mp.y - drift - py * 0.02, 1.0) * vp.y
			var ma := 0.14 + 0.26 * sin(t * 1.7 + float(i) * 2.1)
			var mc := accent2 if i % 3 == 0 else accent
			draw_circle(Vector2(mx, my), 1.0 + float(i % 3) * 0.6, Color(mc.r, mc.g, mc.b, maxf(0.0, ma)))

	# --- left column readability veil + holo frame ---
	for i in range(10):
		var vk := float(i) / 9.0
		var vw := (col_x + col_w + 90.0) * (1.0 - vk * 0.62)
		draw_rect(Rect2(0.0, 0.0, vw, vp.y), Color(0.010, 0.014, 0.055, 0.038))
	var bottom_line_y := vp.y - float(g["bottom_pad"]) - 12.0
	if glow_on:
		draw_line(Vector2(col_x + 1.0, logo_top + u * 2.0), Vector2(col_x + 1.0, bottom_line_y), Color(accent2.r, accent2.g, accent2.b, 0.28), 1.4)
		draw_line(Vector2(col_x - 3.0, logo_top + u * 3.2), Vector2(col_x - 3.0, logo_top + u * 7.8), Color(1, 1, 1, 0.35), 2.0)
		var scan_y := fposmod(t * 34.0, maxf(1.0, vp.y - 60.0)) + 30.0
		draw_line(Vector2(col_x + 1.0, scan_y), Vector2(col_x + 1.0, scan_y + 26.0), Color(accent2.r, accent2.g, accent2.b, 0.55), 2.0, true)

	# --- custom GRAVION emblem + subtitle ---
	_draw_logo(logo_origin, u, accent, accent2, edge, glow_on)
	var sub := GameState.txt("ГРАВИТАЦИОННЫЕ ГОЛОВОЛОМКИ", "GRAVITY PUZZLE ADVENTURE")
	var sfs := int(clampf(u * 0.95, 9.0, 14.0))
	var sub_pos := Vector2(logo_origin.x + 2.0, logo_origin.y + u * 9.15)
	draw_string(font, sub_pos + Vector2(1.2, 1.6), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.0, 0.0, 0.03, 0.6))
	draw_string(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.74, 0.84, 1.0, 0.88))
	var line_y := logo_origin.y + u * 10.0
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + col_w - 38.0, line_y), Color(accent2.r, accent2.g, accent2.b, 0.42), 1.4, true)
	draw_line(Vector2(col_x + 4.0, line_y), Vector2(col_x + col_w * 0.34, line_y), Color(1, 1, 1, 0.42), 1.8, true)
	var dia := Vector2(col_x + col_w - 22.0, line_y)
	draw_colored_polygon(PackedVector2Array([dia + Vector2(0, -5), dia + Vector2(5, 0), dia + Vector2(0, 5), dia + Vector2(-5, 0)]), accent2)
	var tele := "SECTOR 0%d  //  GRAVITY CORE %s" % [_world, ("STABLE" if fposmod(t, 4.0) > 0.25 else "PULSE")]
	draw_string(font, Vector2(col_x + 6.0, logo_origin.y + u * 11.15), tele, HORIZONTAL_ALIGNMENT_LEFT, -1, int(clampf(u * 0.62, 8.0, 11.0)), Color(0.58, 0.70, 0.95, 0.55))

	# --- near floor / catwalk ---
	var floor_top := vp.y - clampf(vp.y * 0.15, 72.0, 112.0)
	draw_rect(Rect2(0.0, floor_top, vp.x, vp.y - floor_top), wall.darkened(0.62))
	draw_rect(Rect2(0.0, floor_top, vp.x, 3.0), Color(edge.r, edge.g, edge.b, 0.36))
	# hazard stripe
	for i in range(int(vp.x / 46.0) + 2):
		var hx := float(i) * 46.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx, floor_top + 4.0), Vector2(hx + 16.0, floor_top + 4.0),
			Vector2(hx + 4.0, floor_top + 14.0), Vector2(hx - 12.0, floor_top + 14.0),
		]), Color(accent.r, accent.g, accent.b, 0.10))
	for i in range(9):
		var gx := float(i) * (vp.x / 8.0)
		draw_line(Vector2(gx, floor_top + 14.0), Vector2(gx - 30.0, vp.y), Color(0.0, 0.0, 0.0, 0.28), 2.0)
	draw_line(Vector2(0.0, floor_top + 34.0), Vector2(vp.x, floor_top + 34.0), Color(1, 1, 1, 0.045), 1.0)
	draw_line(Vector2(0.0, floor_top + 68.0), Vector2(vp.x, floor_top + 68.0), Color(0.0, 0.0, 0.0, 0.24), 1.0)
	for i in range(7):
		var vx := vp.x * 0.56 + float(i) * 58.0
		draw_rect(Rect2(vx, floor_top + 18.0, 24.0, 4.0), Color(0.0, 0.0, 0.0, 0.30))
		draw_rect(Rect2(vx + 2.0, floor_top + 19.0, 8.0, 2.0), Color(accent2.r, accent2.g, accent2.b, 0.28))
	# pipes along the foreground floor
	draw_line(Vector2(0.0, floor_top + 46.0), Vector2(vp.x * 0.52, floor_top + 46.0), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.55), 5.0)
	draw_line(Vector2(0.0, floor_top + 47.0), Vector2(vp.x * 0.52, floor_top + 47.0), Color(1, 1, 1, 0.08), 1.2)

	# --- large detailed robot on its platform ---
	var k := clampf(vp.y / 720.0 * 2.35, 1.42, 2.45)
	var ps := k / 2.35
	var plat_w := 470.0 * ps
	var plat_h := 26.0 * maxf(0.72, ps)
	var plat_x := vp.x - plat_w - clampf(vp.x * 0.055, 14.0, 88.0)
	var plat_y := floor_top - 6.0 * ps
	var plat := Rect2(plat_x, plat_y, plat_w, plat_h)
	draw_rect(Rect2(plat.position + Vector2(0.0, 6.0 * ps), plat.size), Color(0.0, 0.0, 0.0, 0.38), true)
	draw_rect(plat, wall.darkened(0.10))
	draw_rect(Rect2(plat.position, Vector2(plat.size.x, 3.0)), Color(edge.r, edge.g, edge.b, 0.65))
	draw_rect(Rect2(plat.position + Vector2(0.0, plat_h - 4.0), Vector2(plat.size.x, 4.0)), Color(0.0, 0.0, 0.0, 0.38))
	var lamp_n := 9
	for i in range(lamp_n):
		var rx := plat.position.x + (14.0 + float(i) * 52.0) * ps
		draw_rect(Rect2(rx, plat.position.y + 8.0 * ps, 30.0 * ps, 10.0 * ps), Color(0.0, 0.0, 0.0, 0.22))
		draw_circle(Vector2(rx + 4.0 * ps, plat.position.y + 12.0 * ps), 1.6 * ps, Color(edge.r, edge.g, edge.b, 0.48))
		if i % 3 == 1 and glow_on:
			draw_rect(Rect2(rx + 14.0 * ps, plat.position.y + 11.0 * ps, 14.0 * ps, 3.0 * ps), Color(accent2.r, accent2.g, accent2.b, 0.55))
	draw_line(Vector2(plat.position.x, plat.position.y + 18.0 * ps), Vector2(plat.position.x + plat.size.x, plat.position.y + 18.0 * ps), Color(1, 1, 1, 0.10), 1.0)
	for i in range(3):
		var sx := plat.position.x + (40.0 + float(i) * 180.0) * ps
		draw_rect(Rect2(sx, plat.end.y, 26.0 * ps, 46.0 * ps), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.94))
		draw_line(Vector2(sx + 4.0, plat.end.y + 4.0), Vector2(sx + 4.0, plat.end.y + 44.0 * ps), Color(edge.r, edge.g, edge.b, 0.18), 1.5)
	var robot_pos := Vector2(plat.position.x + plat.size.x * 0.52, plat_y - 2.0)
	_draw_menu_robot(robot_pos, accent, accent2, edge, glow_on, k)

func _draw_menu_robot(pos: Vector2, accent: Color, accent2: Color, edge: Color, glow_on: bool, k: float) -> void:
	var t := _t
	var bob := sin(t * 1.8) * 0.55
	var crouch := 0.0
	if _pose == 2:
		crouch = 5.0 + sin(t * 2.4) * 0.8
		bob = 0.0
	elif _pose == 1:
		bob -= 1.5
	# reaction jump/bounce
	var react_bounce := 0.0
	if _react > 0.0:
		react_bounce = -absf(sin(_react * PI * 2.0)) * 3.0 * _react
	var lift := bob + react_bounce
	var metal_dark := Color(0.11, 0.10, 0.28)
	var metal_mid := Color(0.28, 0.26, 0.54)
	var metal_light := Color(0.46, 0.43, 0.79)
	var metal_hi := Color(0.68, 0.65, 0.96)
	var outline := Color(0.84, 0.81, 1.0, 0.94)
	var visor := Color(0.035, 0.032, 0.11)
	var joint := Color(0.20, 0.19, 0.42)
	var eye_col := accent2.lerp(Color("#f6ecff"), 0.58)
	if _react > 0.35:
		eye_col = eye_col.lerp(Color(1, 1, 1), 0.35)
	var look_at_camera := absf(_look_h) < 0.2 and absf(_look_v) < 0.2

	# soft ground/back glow
	if glow_on:
		draw_circle(pos + Vector2(0, -150.0) * (k / 2.35), 245.0 * (k / 2.35), Color(accent.r, accent.g, accent.b, 0.10))
		draw_circle(pos + Vector2(0, -150.0) * (k / 2.35), 140.0 * (k / 2.35), Color(accent2.r, accent2.g, accent2.b, 0.055))
	# shadow ellipse on platform
	_draw_ellipse(pos + Vector2(0, 2.0), Vector2(108.0, 12.0) * (k / 2.35), Color(0, 0, 0, 0.38))
	if glow_on:
		_draw_ellipse(pos + Vector2(0, 0.0), Vector2(92.0, 8.0) * (k / 2.35), Color(accent2.r, accent2.g, accent2.b, 0.12))

	# --- base body transform (feet at local origin, y up is negative) ---
	draw_set_transform(pos, 0.0, Vector2(k, k))
	var base := Vector2(0, lift)

	# back tanks / silhouette behind torso
	_draw_chamfer_rect(base + Vector2(-35, -66), Vector2(14, 34), 4.0, metal_dark, outline.darkened(0.25), 1.2)
	_draw_chamfer_rect(base + Vector2(35, -66), Vector2(14, 34), 4.0, metal_dark, outline.darkened(0.25), 1.2)
	draw_line(base + Vector2(-39, -78), base + Vector2(-39, -54), Color(accent.r, accent.g, accent.b, 0.65), 2.2, true)
	draw_line(base + Vector2(39, -78), base + Vector2(39, -54), Color(accent.r, accent.g, accent.b, 0.65), 2.2, true)

	# --- legs ---
	var crouch_amt := crouch
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		var hip := base + Vector2(sf * 17.0, -36.0)
		var knee := base + Vector2(sf * (21.0 + crouch_amt * 0.7), -20.0 - crouch_amt * 0.5)
		var ankle := base + Vector2(sf * (18.0 + crouch_amt * 0.5), -7.0)
		draw_line(hip, knee, outline, 15.0, true)
		draw_line(knee, ankle, outline, 14.0, true)
		draw_line(hip, knee, metal_dark, 11.0, true)
		draw_line(knee, ankle, metal_dark, 10.0, true)
		draw_line(hip + Vector2(sf * -2.0, 4), knee + Vector2(sf * -2.0, -2), Color(1, 1, 1, 0.12), 3.0, true)
		draw_circle(knee, 6.6, outline)
		draw_circle(knee, 5.0, metal_light)
		draw_circle(knee, 2.6, accent2 if sf > 0.0 else joint)
		var boot_c := base + Vector2(sf * 19.0, -5.0)
		_draw_chamfer_rect(boot_c, Vector2(27.0, 12.0), 3.0, metal_light, outline, 2.0)
		draw_rect(Rect2(boot_c + Vector2(-10.0, -4.6), Vector2(20.0, 2.2)), Color(1, 1, 1, 0.25), true)
		draw_rect(Rect2(boot_c + Vector2(sf * 4.0 - 2.0, 0.0), Vector2(4.0, 5.0)), Color(accent2.r, accent2.g, accent2.b, 0.75), true)
		draw_circle(hip, 7.0, outline)
		draw_circle(hip, 5.4, metal_mid)
		draw_circle(hip, 2.2, joint)

	# --- pelvis / belt ---
	_draw_chamfer_rect(base + Vector2(0, -39.0), Vector2(46.0, 17.0), 4.0, metal_dark, outline, 1.8)
	draw_rect(Rect2(base + Vector2(-18.0, -41.0), Vector2(36.0, 4.0)), Color(accent.r, accent.g, accent.b, 0.55), true)
	draw_circle(base + Vector2(0, -36.5), 3.2, accent2)

	# --- arms ---
	for side in [-1.0, 1.0]:
		var sf2: float = float(side)
		var shoulder := base + Vector2(sf2 * 34.0, -76.0)
		var elbow := base + Vector2(sf2 * 47.0, -52.0)
		var hand := base + Vector2(sf2 * 48.0, -28.0)
		var claw := 0.0
		if sf2 > 0.0 and _react > 0.0:
			# wave / greeting on the menu side
			var wave := sin(t * 9.0) * 4.0
			elbow = base + Vector2(sf2 * 50.0, -83.0 + wave * 0.4)
			hand = base + Vector2(sf2 * (46.0 + wave * 1.4), -112.0 + wave)
			claw = 4.0
		elif _pose == 3 and sf2 < 0.0:
			# hand on hip pose
			elbow = base + Vector2(sf2 * 49.0, -58.0)
			hand = base + Vector2(sf2 * 34.0, -42.0)
		elif _button_hover >= 0 and sf2 < 0.0:
			# pointing toward menu
			elbow = base + Vector2(sf2 * 48.0, -60.0)
			hand = base + Vector2(sf2 * 62.0, -70.0)
			claw = 2.5
		draw_line(shoulder, elbow, outline, 16.0, true)
		draw_line(elbow, hand, outline, 14.0, true)
		draw_line(shoulder, elbow, metal_mid, 11.6, true)
		draw_line(elbow, hand, metal_mid, 10.0, true)
		draw_line(shoulder + Vector2(sf2 * -2, 5), elbow + Vector2(0, -4), Color(1, 1, 1, 0.12), 2.6, true)
		draw_circle(elbow, 6.4, outline)
		draw_circle(elbow, 4.8, metal_light)
		draw_circle(elbow, 2.0, accent2)
		_draw_chamfer_rect(shoulder + Vector2(sf2 * 1.0, -2.0), Vector2(20.0, 22.0), 4.0, metal_light, outline, 1.8)
		draw_circle(shoulder + Vector2(sf2 * 1.0, -2.0), 3.0, accent2 if sf2 > 0.0 else joint)
		draw_circle(hand, 7.0, outline)
		draw_circle(hand, 5.4, metal_light)
		draw_circle(hand, 2.4, accent2)
		var hdir := (hand - elbow).normalized()
		var hside := Vector2(-hdir.y, hdir.x)
		var prong_len := 7.0 + claw
		draw_line(hand, hand + hdir * prong_len + hside * 4.0, outline, 3.4, true)
		draw_line(hand, hand + hdir * prong_len - hside * 4.0, outline, 3.4, true)
		draw_line(hand, hand + hdir * prong_len + hside * 4.0, metal_hi, 1.8, true)
		draw_line(hand, hand + hdir * prong_len - hside * 4.0, metal_hi, 1.8, true)

	# --- torso ---
	_draw_chamfer_rect(base + Vector2(0, -63.0), Vector2(62.0, 48.0), 7.0, metal_mid, outline, 2.4)
	draw_line(base + Vector2(-22, -85), base + Vector2(20, -85), Color(1, 1, 1, 0.30), 2.4, true)
	draw_line(base + Vector2(-28, -80), base + Vector2(-28, -44), Color(1, 1, 1, 0.12), 2.0, true)
	draw_line(base + Vector2(28, -78), base + Vector2(28, -48), Color(0, 0, 0, 0.18), 2.0, true)
	_draw_chamfer_rect(base + Vector2(0, -62.0), Vector2(46.0, 34.0), 5.0, metal_dark, Color(accent.r, accent.g, accent.b, 0.45), 1.8)
	draw_line(base + Vector2(-20, -74), base + Vector2(-20, -46), Color(0, 0, 0, 0.35), 1.6, true)
	draw_line(base + Vector2(20, -74), base + Vector2(20, -46), Color(0, 0, 0, 0.35), 1.6, true)
	for i in range(3):
		draw_line(base + Vector2(-30, -56 + float(i) * 4.0), base + Vector2(-25, -56 + float(i) * 4.0), Color(0, 0, 0, 0.35), 1.4, true)
		draw_line(base + Vector2(25, -56 + float(i) * 4.0), base + Vector2(30, -56 + float(i) * 4.0), Color(0, 0, 0, 0.35), 1.4, true)
	# chest core diamond
	var core_c := base + Vector2(0, -62.0)
	var core_pulse := 0.78 + 0.22 * sin(t * 3.6) + _hover_boost * 0.15
	if glow_on:
		draw_circle(core_c, 16.0, Color(accent.r, accent.g, accent.b, 0.20))
		draw_circle(core_c, 10.0, Color(accent2.r, accent2.g, accent2.b, 0.16))
	var cd_pts := PackedVector2Array([
		core_c + Vector2(0, -11.0), core_c + Vector2(9.0, 0),
		core_c + Vector2(0, 11.0), core_c + Vector2(-9.0, 0),
	])
	draw_colored_polygon(cd_pts, Color(accent.r, accent.g, accent.b, clampf(core_pulse, 0.0, 1.0)))
	draw_polyline(PackedVector2Array([cd_pts[0], cd_pts[1], cd_pts[2], cd_pts[3], cd_pts[0]]), outline, 1.6, true)
	var ci_pts := PackedVector2Array([
		core_c + Vector2(0, -5.4), core_c + Vector2(4.2, 0),
		core_c + Vector2(0, 5.4), core_c + Vector2(-4.2, 0),
	])
	draw_colored_polygon(ci_pts, Color(1, 1, 1, 0.82 * core_pulse))
	# collar / neck
	draw_rect(Rect2(base + Vector2(-12, -90), Vector2(24, 8)), metal_dark, true)
	draw_line(base + Vector2(-11, -86), base + Vector2(11, -86), Color(accent2.r, accent2.g, accent2.b, 0.55), 2.0, true)

	# --- head (rotates / looks independently) ---
	var head_local := base + Vector2(_look_h * 13.0, -116.0 + _look_v * 5.0 - crouch * 0.4)
	var head_rot := _look_h * 0.15 - _look_v * 0.10
	draw_set_transform(pos + head_local * k, head_rot, Vector2(k, k))
	var head_center := Vector2.ZERO
	var ant_sway := sin(t * 4.4) * 1.6 + _react * 2.0
	var ant_base := head_center + Vector2(23.0, -22.0)
	var ant_tip := head_center + Vector2(28.0 + ant_sway * 0.4, -37.0)
	draw_line(ant_base, ant_tip, outline.darkened(0.2), 4.4, true)
	draw_line(ant_base, ant_tip, metal_hi, 2.4, true)
	if glow_on:
		draw_circle(ant_tip, 9.0, Color(accent2.r, accent2.g, accent2.b, 0.20 + _react * 0.12))
	draw_circle(ant_tip, 4.2, accent2)
	draw_circle(ant_tip, 1.8, Color(1, 1, 1, 0.85))
	# ear sensors
	for side in [-1.0, 1.0]:
		var esf: float = float(side)
		var ear := head_center + Vector2(esf * 43.0, 2.0)
		draw_circle(ear, 12.5, outline.darkened(0.15))
		draw_circle(ear, 10.4, metal_dark)
		draw_arc(ear, 8.0, 0.0, TAU, 22, Color(accent2.r, accent2.g, accent2.b, 0.75), 2.2, true)
		if glow_on:
			draw_circle(ear, 4.8, Color(accent2.r, accent2.g, accent2.b, 0.55))
		var ear_lit := Color(1, 1, 1, 0.9) if _react > 0.5 else accent2
		draw_circle(ear, 3.0, ear_lit)
	# head shell
	_draw_chamfer_rect(head_center, Vector2(74.0, 50.0), 10.0, metal_light, outline, 2.8)
	draw_line(head_center + Vector2(-24, -21), head_center + Vector2(22, -21), Color(1, 1, 1, 0.34), 2.4, true)
	draw_line(head_center + Vector2(-34, -14), head_center + Vector2(-34, 12), Color(1, 1, 1, 0.14), 2.0, true)
	draw_line(head_center + Vector2(34, -10), head_center + Vector2(34, 14), Color(0, 0, 0, 0.20), 2.0, true)
	draw_rect(Rect2(head_center + Vector2(-12, -26.0), Vector2(20, 5)), metal_dark, true)
	draw_line(head_center + Vector2(-8, -24), head_center + Vector2(4, -24), Color(accent.r, accent.g, accent.b, 0.6), 1.6, true)
	# visor
	_draw_chamfer_rect(head_center + Vector2(0, 1.0), Vector2(58.0, 35.0), 7.0, visor, Color(accent.r, accent.g, accent.b, 0.5), 1.8)
	draw_line(head_center + Vector2(-23, 14.0), head_center + Vector2(23, 14.0), Color(accent.r, accent.g, accent.b, 0.15), 1.2, true)
	# eyes
	var blink_k := 0.14 if _blink_left > 0.0 else 1.0
	var eye_h := 21.0 * blink_k
	var eye_w := 9.5 if not look_at_camera else 10.5
	var eye_y := -9.5 + (21.0 - eye_h) * 0.5 + _look_v * 2.4
	var eye_x_off := _look_h * 5.2
	for side in [-1.0, 1.0]:
		var esf2: float = float(side)
		var ex := esf2 * 13.0 + eye_x_off - eye_w * 0.5
		var er := Rect2(head_center + Vector2(ex, eye_y), Vector2(eye_w, eye_h))
		if glow_on:
			draw_circle(er.position + er.size * 0.5, 15.0, Color(accent2.r, accent2.g, accent2.b, 0.17 + _react * 0.05))
			draw_circle(er.position + er.size * 0.5, 24.0, Color(accent2.r, accent2.g, accent2.b, 0.07))
		draw_rect(er, eye_col, true)
		if eye_h > 6.0:
			draw_rect(Rect2(er.position + Vector2(2.0, 1.5), Vector2(3.4, eye_h - 3.0)), Color(1, 1, 1, 0.88), true)
	draw_circle(head_center + Vector2(25.0, 16.0), 2.0, accent2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# hovering scan arc (screen space)
	if _button_hover >= 0 or _react > 0.0:
		var a := 0.35 + 0.25 * sin(t * 6.0)
		draw_arc(head_local * k + pos, 128.0 * (k / 2.35), -PI * 0.85, -PI * 0.15, 24, Color(accent2.r, accent2.g, accent2.b, a), 2.0, true)

func color(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
