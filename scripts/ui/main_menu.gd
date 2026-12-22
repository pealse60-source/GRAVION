extends Control
## Main menu: light translucent panels over a layered world-themed cosmic backdrop.
## The large robot on the right scans the room, looks up/down/at camera, changes pose,
## blinks, and reacts to button hover/press. All visuals are procedural.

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
var _panel: PanelContainer
var _buttons: Array[Button] = []
var _world := 1
var _parallax := Vector2.ZERO
var _parallax_target := Vector2.ZERO
var _mouse_seen := false
var _button_hover := -1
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

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL_LIGHT_SOFT, UITheme.BORDER_LIGHT, 24, 2))
	_panel.custom_minimum_size = Vector2(410, 0)
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)
	var title := UITheme.label("GRAVION", 52, UITheme.TEXT_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sub := UITheme.label(GameState.txt("ГРАВИТАЦИОННЫЕ ГОЛОВОЛОМКИ", "GRAVITY PUZZLE ADVENTURE"), 13, UITheme.TEXT_MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	vbox.add_child(spacer)
	var specs := [
		["continue", GameState.txt("Продолжить", "Continue"), true],
		["new", GameState.txt("Новая игра", "New Game"), false],
		["levels", GameState.txt("Выбор уровней", "Level Select"), false],
		["archive", GameState.txt("Архив находок", "Archive"), false],
		["settings", GameState.txt("Настройки", "Settings"), false],
		["about", GameState.txt("Об игре", "About"), false],
	]
	_buttons.clear()
	for i in range(specs.size()):
		var spec: Array = specs[i]
		var b := Button.new()
		b.text = str(spec[1])
		b.custom_minimum_size = Vector2(330, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_button(b, bool(spec[2]))
		var action_id := str(spec[0])
		b.pressed.connect(_on_action.bind(action_id))
		b.mouse_entered.connect(_on_button_hover.bind(i))
		b.mouse_exited.connect(_on_button_unhover.bind(i))
		b.button_down.connect(_on_button_down.bind(i))
		b.button_up.connect(_on_button_up.bind(i))
		vbox.add_child(b)
		_buttons.append(b)
	if bool(GameState.progress.get("new_game", true)):
		_buttons[0].disabled = true
		_buttons[0].text = GameState.txt("Продолжить (нет сохранения)", "Continue (no save)")
	var footer := UITheme.label("v1.0.0  •  " + GameState.txt("Мир %d / 5" % _world, "World %d / 5" % _world), 13, UITheme.TEXT_MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(footer)

func _rebuild_labels() -> void:
	if main == null or not is_inside_tree():
		return
	main.show_menu()

func _layout() -> void:
	if _panel == null:
		return
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	_panel.reset_size()
	var min_size := _panel.get_combined_minimum_size()
	var panel_h: float = maxf(480.0, min_size.y)
	_panel.size = Vector2(410, panel_h)
	_panel.position = Vector2(56, maxf(16.0, (vp.y - panel_h) * 0.5))
	for b in _buttons:
		b.pivot_offset = b.size * 0.5

func _input(event: InputEvent) -> void:
	# _input (rather than _gui_input) keeps parallax alive even while the pointer
	# is over the panel or a button, which consume GUI mouse events.
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var vp := size
		if vp.x < 10.0:
			vp = get_viewport_rect().size
		var nx := clampf((mm.position.x / maxf(1.0, vp.x)) - 0.5, -0.5, 0.5) * 2.0
		var ny := clampf((mm.position.y / maxf(1.0, vp.y)) - 0.5, -0.5, 0.5) * 2.0
		_parallax_target = Vector2(nx, ny)
		_mouse_seen = true

func _play_intro() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.modulate = Color(1, 1, 1, 0)
		var twp := _panel.create_tween()
		twp.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		twp.tween_property(_panel, "modulate:a", 1.0, 0.35)
	for i in range(_buttons.size()):
		var b := _buttons[i]
		if not is_instance_valid(b):
			continue
		b.modulate = Color(1, 1, 1, 0)
		b.scale = Vector2(0.96, 0.96)
		var tw := b.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_interval(0.06 + float(i) * 0.045)
		tw.tween_property(b, "modulate:a", 1.0, 0.22)
		tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.22)

func _tween_button(b: Button, target: Vector2, dur := 0.12) -> void:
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
	var b: Button = _buttons[i]
	if b.disabled:
		return
	_button_hover = i
	_react = maxf(_react, 0.45)
	_look_target_h = -0.62
	_look_target_v = 0.22
	_tween_button(b, Vector2(1.035, 1.035), 0.12)
	Audio.play_sfx("sfx_robot", 1.28)

func _on_button_unhover(i: int) -> void:
	if i >= 0 and i < _buttons.size():
		var b: Button = _buttons[i]
		if is_instance_valid(b):
			_tween_button(b, Vector2.ONE, 0.14)
	if _button_hover == i:
		_button_hover = -1

func _on_button_down(i: int) -> void:
	if i < 0 or i >= _buttons.size():
		return
	var b: Button = _buttons[i]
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
	var b: Button = _buttons[i]
	if not is_instance_valid(b):
		return
	var target := Vector2(1.035, 1.035) if _button_hover == i and not b.disabled else Vector2.ONE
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
	# autonomous look schedule: room -> up -> down -> camera -> right -> centre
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
# Layered backdrop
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

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var pal: Dictionary = UITheme.WORLD_DEFAULT
	if GameState.world_data.size() >= _world:
		pal = GameState.world_data[_world - 1].get("palette", UITheme.WORLD_DEFAULT)
	var bg := UITheme.col(pal, "bg")
	var bg2 := UITheme.col(pal, "bg2")
	var accent := UITheme.col(pal, "accent")
	var accent2 := UITheme.col(pal, "accent2")
	var wall := UITheme.col(pal, "wall")
	var edge := UITheme.col(pal, "wall_edge")
	var glow_on := bool(GameState.settings.get("glow", true))
	var px := _parallax.x
	var py := _parallax.y

	# --- backdrop gradient ---
	for i in range(16):
		var k := float(i) / 15.0
		var c := bg.lerp(bg2, k * 0.78)
		draw_rect(Rect2(0, vp.y * k, vp.x, vp.y / 15.0 + 1.0), c)
	# diagonal volumetric light shaft from planet
	draw_colored_polygon(PackedVector2Array([
		Vector2(vp.x * 0.64, 0), Vector2(vp.x * 0.86, 0),
		Vector2(vp.x * 0.54, vp.y), Vector2(vp.x * 0.26, vp.y),
	]), Color(accent2.r, accent2.g, accent2.b, 0.035))
	# nebula glows
	if glow_on:
		draw_circle(Vector2(vp.x * 0.76 - px * 18.0, vp.y * 0.24 - py * 10.0), 360.0, Color(accent.r, accent.g, accent.b, 0.10))
		draw_circle(Vector2(vp.x * 0.68 - px * 14.0, vp.y * 0.36 - py * 8.0), 250.0, Color(accent2.r, accent2.g, accent2.b, 0.07))
		draw_circle(Vector2(vp.x * 0.48 - px * 10.0, vp.y * 0.72 - py * 6.0), 300.0, Color(accent.r, accent.g, accent.b, 0.06))

	# --- far starfield (parallax layer 1) ---
	for i in range(85):
		var st := _star(i, 1.0)
		var depth := 0.35 + float(i % 3) * 0.25
		var sx := fposmod(st.x - px * 0.012 * depth, 1.0) * vp.x
		var sy := fposmod(st.y - py * 0.008 * depth, 1.0) * vp.y
		var tw := 0.28 + 0.22 * sin(_t * 1.15 + float(i) * 1.7)
		var sr := 0.8 + float(i % 4) * 0.35
		draw_circle(Vector2(sx, sy), sr, Color(0.86, 0.9, 1.0, tw))
		if i % 17 == 0 and glow_on:
			draw_circle(Vector2(sx, sy), sr * 3.0, Color(accent2.r, accent2.g, accent2.b, 0.12))
	# shooting star
	var comet_phase := fposmod(_t, 9.5)
	if comet_phase < 1.1:
		var ck := comet_phase / 1.1
		var cpos := Vector2(vp.x * 0.08, vp.y * 0.07) + Vector2(vp.x * 0.38, vp.y * 0.22) * ck
		var ctail := Vector2(68.0, 42.0) * (1.0 - ck * 0.35)
		draw_line(cpos, cpos - ctail, Color(0.8, 0.88, 1.0, (1.0 - ck) * 0.55), 2.2, true)
		draw_circle(cpos, 2.4, Color(1, 1, 1, (1.0 - ck) * 0.9))

	# --- planet with atmospheric rim and bands ---
	var planet_c := Vector2(vp.x * 0.80 - px * 16.0, vp.y * 0.40 - py * 8.0)
	var planet_r := minf(vp.y * 0.37, 280.0)
	if glow_on:
		draw_circle(planet_c, planet_r * 1.28, Color(edge.r, edge.g, edge.b, 0.045))
		draw_circle(planet_c, planet_r * 1.12, Color(accent2.r, accent2.g, accent2.b, 0.07))
	draw_circle(planet_c, planet_r, Color(bg2.r, bg2.g, bg2.b, 0.97))
	# planet terminator shade
	draw_circle(planet_c + Vector2(-planet_r * 0.34, planet_r * 0.18), planet_r * 0.94, Color(bg.r, bg.g, bg.b, 0.55))
	# surface bands clipped roughly to disc with arcs
	for i in range(4):
		var by := planet_c.y - planet_r * 0.55 + float(i) * planet_r * 0.34
		draw_arc(Vector2(planet_c.x, by + planet_r), planet_r * 0.86, -PI * 0.86, -PI * 0.14, 36, Color(accent.r, accent.g, accent.b, 0.10 + 0.03 * float(i)), 14.0, true)
	# lit crescent / rim
	draw_arc(planet_c, planet_r - 2.0, -PI * 0.72, PI * 0.15, 48, Color(accent2.r, accent2.g, accent2.b, 0.55), 4.0, true)
	draw_arc(planet_c, planet_r + 4.0, -PI * 0.7, PI * 0.12, 48, Color(accent.r, accent.g, accent.b, 0.22), 10.0, true)

	# --- energy rings around planet / orbital station ---
	var ring_center := Vector2(vp.x * 0.73 - px * 12.0, vp.y * 0.47 - py * 6.0)
	if glow_on:
		draw_arc(ring_center, planet_r * 1.38, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.12), 10.0, true)
		draw_arc(ring_center, planet_r * 1.40, 0.2, PI * 0.85, 48, Color(accent2.r, accent2.g, accent2.b, 0.34), 3.0, true)
	# rotating dashed energy ring segments
	for i in range(8):
		var a0 := _t * 0.24 + TAU * float(i) / 8.0
		draw_arc(ring_center, planet_r * 1.40, a0, a0 + 0.36, 12, Color(accent2.r, accent2.g, accent2.b, 0.62), 2.2, true)
	var inner_ring := planet_r * 1.08
	for i in range(4):
		var a1 := -_t * 0.38 + TAU * float(i) / 4.0
		draw_arc(planet_c, inner_ring, a1, a1 + 0.5, 14, Color(accent.r, accent.g, accent.b, 0.30), 1.6, true)

	# --- far station ring structure (parallax layer 2) ---
	var far_off := Vector2(-px * 10.0, -py * 5.0)
	var sil_dark := wall.darkened(0.32)
	var sil_mid := wall.darkened(0.12)
	var ring_c2 := Vector2(vp.x * 0.66, vp.y * 0.44) + far_off
	draw_arc(ring_c2, 235.0, PI * 0.08, PI * 0.95, 48, Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.85), 12.0, true)
	draw_arc(ring_c2 + Vector2(0, 10), 250.0, PI * 0.12, PI * 0.9, 48, Color(edge.r, edge.g, edge.b, 0.16), 2.0, true)
	for i in range(5):
		var ta := PI * 0.3 + float(i) * PI * 0.13
		var tp := ring_c2 + Vector2(cos(ta), -sin(ta)) * 240.0
		draw_rect(Rect2(tp + Vector2(-3, 0), Vector2(6, 20)), Color(sil_dark.r, sil_dark.g, sil_dark.b, 0.8))

	# --- mid station towers / silhouettes (parallax layer 3) ---
	var mid_off := Vector2(-px * 20.0, -py * 9.0)
	var ground_y := vp.y - 96.0
	for i in range(10):
		var bx := vp.x * (0.30 + float(i) * 0.085) + mid_off.x
		while bx < -80.0:
			bx += vp.x
		if bx > vp.x + 80.0:
			continue
		var bh := 54.0 + float((i * 47 + 23) % 150)
		var bw := 24.0 + float((i * 3) % 3) * 9.0
		draw_rect(Rect2(bx, ground_y - bh + mid_off.y, bw, bh + 96.0), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.85))
		# bright edge and tiny windows/lights
		draw_rect(Rect2(bx, ground_y - bh + mid_off.y, 2.0, bh), Color(edge.r, edge.g, edge.b, 0.28))
		for j in range(int(bh / 24.0)):
			var wy := ground_y - bh + 12.0 + float(j) * 22.0 + mid_off.y
			var lit := (i * 7 + j * 5) % 4 == 0
			var wc := Color(accent2.r, accent2.g, accent2.b, 0.55) if lit else Color(accent.r, accent.g, accent.b, 0.16)
			draw_rect(Rect2(bx + 7.0, wy, bw - 14.0, 3.0), wc)
		# antenna spire
		if i % 3 == 0:
			var ax := bx + bw * 0.5
			var atop := ground_y - bh - 26.0 + mid_off.y
			draw_line(Vector2(ax, ground_y - bh + mid_off.y), Vector2(ax, atop), Color(sil_mid.r, sil_mid.g, sil_mid.b, 0.9), 2.0)
			var blink := 0.5 + 0.5 * sin(_t * 2.4 + float(i))
			draw_circle(Vector2(ax, atop), 2.2, Color(accent2.r, accent2.g, accent2.b, 0.55 + 0.4 * blink))

	# --- floating energy motes (parallax layer 3.5) ---
	if bool(GameState.settings.get("particles", true)):
		for i in range(34):
			var mp := _star(i + 200, 4.0)
			var drift := fposmod(_t * (0.006 + float(i % 5) * 0.002), 1.0)
			var mx := fposmod(mp.x - px * 0.03 + sin(_t * 0.3 + float(i)) * 0.01, 1.0) * vp.x
			var my := fposmod(mp.y - drift - py * 0.02, 1.0) * vp.y
			var ma := 0.16 + 0.24 * sin(_t * 1.7 + float(i) * 2.1)
			var mc := accent2 if i % 3 == 0 else accent
			draw_circle(Vector2(mx, my), 1.1 + float(i % 3) * 0.6, Color(mc.r, mc.g, mc.b, maxf(0.0, ma)))

	# --- near ground / platform where robot stands ---
	var floor_top := vp.y - 108.0
	draw_rect(Rect2(0, floor_top, vp.x, 108), wall.darkened(0.55))
	draw_rect(Rect2(0, floor_top, vp.x, 3), Color(edge.r, edge.g, edge.b, 0.35))
	# ground panel seams and vents
	for i in range(9):
		var gx := float(i) * (vp.x / 8.0)
		draw_line(Vector2(gx, floor_top + 8), Vector2(gx - 26.0, vp.y), Color(0, 0, 0, 0.22), 2.0)
	draw_line(Vector2(0, floor_top + 30), Vector2(vp.x, floor_top + 30), Color(1, 1, 1, 0.045), 1.0)
	draw_line(Vector2(0, floor_top + 62), Vector2(vp.x, floor_top + 62), Color(0, 0, 0, 0.22), 1.0)
	for i in range(7):
		var vx := vp.x * 0.58 + float(i) * 58.0
		draw_rect(Rect2(vx, floor_top + 14, 22, 4), Color(0, 0, 0, 0.28))
		draw_rect(Rect2(vx + 2, floor_top + 15, 7, 2), Color(accent2.r, accent2.g, accent2.b, 0.25))
	# menu robot platform
	var plat_x := vp.x - 520.0
	var plat_y := ground_y - 6.0
	var plat := Rect2(plat_x, plat_y, 460.0, 26.0)
	draw_rect(Rect2(plat.position + Vector2(0, 5), plat.size), Color(0, 0, 0, 0.35), true)
	draw_rect(plat, wall)
	draw_rect(Rect2(plat.position, Vector2(plat.size.x, 3)), Color(edge.r, edge.g, edge.b, 0.65))
	draw_rect(Rect2(plat.position + Vector2(0, 22), Vector2(plat.size.x, 4)), Color(0, 0, 0, 0.35))
	for i in range(9):
		var rx := plat.position.x + 14.0 + float(i) * 52.0
		draw_rect(Rect2(rx, plat.position.y + 8, 30, 10), Color(0.0, 0.0, 0.0, 0.20))
		draw_circle(Vector2(rx + 4, plat.position.y + 12), 1.6, Color(edge.r, edge.g, edge.b, 0.45))
		if i % 3 == 1 and glow_on:
			draw_rect(Rect2(rx + 14, plat.position.y + 11, 14, 3), Color(accent2.r, accent2.g, accent2.b, 0.55))
	draw_line(Vector2(plat.position.x, plat.position.y + 18), Vector2(plat.position.x + plat.size.x, plat.position.y + 18), Color(1, 1, 1, 0.10), 1.0)
	# platform underside supports
	for i in range(3):
		var sx := plat.position.x + 40.0 + float(i) * 180.0
		draw_rect(Rect2(sx, plat.end.y, 26.0, 46.0), sil_mid)
		draw_line(Vector2(sx + 4, plat.end.y + 4), Vector2(sx + 4, plat.end.y + 44), Color(edge.r, edge.g, edge.b, 0.18), 1.5)

	# --- large detailed robot on the right ---
	var robot_pos := Vector2(vp.x - 300.0, plat_y - 2.0)
	_draw_menu_robot(robot_pos, accent, accent2, edge, glow_on)

	# subtle left decorative light bar
	draw_line(Vector2(56, vp.y * 0.5 - 250), Vector2(56, vp.y * 0.5 + 250), Color(accent2.r, accent2.g, accent2.b, 0.32), 2.0)
	draw_line(Vector2(52, vp.y * 0.5 - 180), Vector2(52, vp.y * 0.5 + 180), Color(accent.r, accent.g, accent.b, 0.22), 1.0)

func _draw_menu_robot(pos: Vector2, accent: Color, accent2: Color, edge: Color, glow_on: bool) -> void:
	var t := _t
	var k := 2.35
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
	var metal_dark := Color(0.13, 0.12, 0.30)
	var metal_mid := Color(0.30, 0.28, 0.55)
	var metal_light := Color(0.47, 0.44, 0.78)
	var metal_hi := Color(0.68, 0.65, 0.95)
	var outline := Color(0.84, 0.81, 1.0, 0.94)
	var visor := Color(0.045, 0.04, 0.12)
	var joint := Color(0.20, 0.19, 0.42)
	var eye_col := accent2.lerp(Color("#f6ecff"), 0.58)
	if _react > 0.35:
		eye_col = eye_col.lerp(Color(1, 1, 1), 0.35)
	var look_at_camera := absf(_look_h) < 0.2 and absf(_look_v) < 0.2

	# soft ground/back glow
	if glow_on:
		draw_circle(pos + Vector2(0, -150.0), 245.0, Color(accent.r, accent.g, accent.b, 0.10))
		draw_circle(pos + Vector2(0, -150.0), 140.0, Color(accent2.r, accent2.g, accent2.b, 0.055))
	# shadow ellipse on platform
	_draw_ellipse(pos + Vector2(0, 2.0), Vector2(108.0, 12.0), Color(0, 0, 0, 0.38))
	if glow_on:
		_draw_ellipse(pos + Vector2(0, 0.0), Vector2(92.0, 8.0), Color(accent2.r, accent2.g, accent2.b, 0.12))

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
		# upper/lower leg with dark contour
		draw_line(hip, knee, outline, 15.0, true)
		draw_line(knee, ankle, outline, 14.0, true)
		draw_line(hip, knee, metal_dark, 11.0, true)
		draw_line(knee, ankle, metal_dark, 10.0, true)
		# inner highlight
		draw_line(hip + Vector2(sf * -2.0, 4), knee + Vector2(sf * -2.0, -2), Color(1, 1, 1, 0.12), 3.0, true)
		# knee joint
		draw_circle(knee, 6.6, outline)
		draw_circle(knee, 5.0, metal_light)
		draw_circle(knee, 2.6, accent2 if sf > 0.0 else joint)
		# boot
		var boot_c := base + Vector2(sf * 19.0, -5.0)
		_draw_chamfer_rect(boot_c, Vector2(27.0, 12.0), 3.0, metal_light, outline, 2.0)
		draw_rect(Rect2(boot_c + Vector2(-10.0, -4.6), Vector2(20.0, 2.2)), Color(1, 1, 1, 0.25), true)
		draw_rect(Rect2(boot_c + Vector2(sf * 4.0 - 2.0, 0.0), Vector2(4.0, 5.0)), Color(accent2.r, accent2.g, accent2.b, 0.75), true)
		# hip joint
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
			# wave / greeting on the panel side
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
		# elbow joint
		draw_circle(elbow, 6.4, outline)
		draw_circle(elbow, 4.8, metal_light)
		draw_circle(elbow, 2.0, accent2)
		# shoulder pad
		_draw_chamfer_rect(shoulder + Vector2(sf2 * 1.0, -2.0), Vector2(20.0, 22.0), 4.0, metal_light, outline, 1.8)
		draw_circle(shoulder + Vector2(sf2 * 1.0, -2.0), 3.0, accent2 if sf2 > 0.0 else joint)
		# hand / pincer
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
	# bevel light top/side
	draw_line(base + Vector2(-22, -85), base + Vector2(20, -85), Color(1, 1, 1, 0.30), 2.4, true)
	draw_line(base + Vector2(-28, -80), base + Vector2(-28, -44), Color(1, 1, 1, 0.12), 2.0, true)
	draw_line(base + Vector2(28, -78), base + Vector2(28, -48), Color(0, 0, 0, 0.18), 2.0, true)
	# chest inset panel
	_draw_chamfer_rect(base + Vector2(0, -62.0), Vector2(46.0, 34.0), 5.0, metal_dark, Color(accent.r, accent.g, accent.b, 0.45), 1.8)
	# seams and vents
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
	# antenna (behind head shell)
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
	# top/side bevel highlights
	draw_line(head_center + Vector2(-24, -21), head_center + Vector2(22, -21), Color(1, 1, 1, 0.34), 2.4, true)
	draw_line(head_center + Vector2(-34, -14), head_center + Vector2(-34, 12), Color(1, 1, 1, 0.14), 2.0, true)
	draw_line(head_center + Vector2(34, -10), head_center + Vector2(34, 14), Color(0, 0, 0, 0.20), 2.0, true)
	# top vents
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
	# tiny cheek indicator light
	draw_circle(head_center + Vector2(25.0, 16.0), 2.0, accent2)
	# reset transform for any further drawing
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# hovering scan arc (outside scaled transform, screen space)
	if _button_hover >= 0 or _react > 0.0:
		var a := 0.35 + 0.25 * sin(t * 6.0)
		draw_arc(head_local * k + pos, 128.0, -PI * 0.85, -PI * 0.15, 24, Color(accent2.r, accent2.g, accent2.b, a), 2.0, true)

func color(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
