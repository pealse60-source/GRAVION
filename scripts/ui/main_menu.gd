extends Control
## Main menu: light translucent panels over a world-themed cosmic backdrop with an animated robot.

var main: Node
var _t := 0.0
var _pose := 0
var _pose_timer := 0.0
var _look := 0.0
var _blink_timer := 2.4
var _react_timer := 3.2
var _react := 0.0
var _panel: PanelContainer
var _buttons: Array[Button] = []
var _world := 1

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var unlocked := int(GameState.progress.get("unlocked_main", 1))
	_world = clampi(((unlocked - 1) / 30) + 1, 1, 5)
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	GameState.language_changed.connect(_rebuild_labels)

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL_LIGHT_SOFT, UITheme.BORDER_LIGHT, 24, 2))
	_panel.custom_minimum_size = Vector2(390, 0)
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
	for spec in specs:
		var b := Button.new()
		b.text = str(spec[1])
		b.custom_minimum_size = Vector2(330, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_button(b, bool(spec[2]))
		b.pressed.connect(_on_action.bind(str(spec[0])))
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
	var panel_h := maxf(480.0, _panel.get_combined_minimum_size().y)
	_panel.size = Vector2(390, panel_h)
	_panel.position = Vector2(56, maxf(16.0, (vp.y - panel_h) * 0.5))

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
	_pose_timer += delta
	if _pose_timer > 5.0:
		_pose_timer = 0.0
		_pose = (_pose + 1) % 4
	_look = sin(_t * 0.7) * 0.5 + sin(_t * 0.23) * 0.3
	_blink_timer -= delta
	if _blink_timer < -0.14:
		_blink_timer = randf_range(2.0, 4.8)
	_react_timer -= delta
	if _react_timer <= 0.0:
		_react_timer = randf_range(4.0, 8.0)
		_react = 1.0
	if _react > 0.0:
		_react = maxf(0.0, _react - delta * 1.8)
	queue_redraw()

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
	# backdrop gradient
	for i in range(12):
		var k := float(i) / 11.0
		var c := bg.lerp(bg2, k * 0.7)
		draw_rect(Rect2(0, vp.y * k, vp.x, vp.y / 11.0 + 1.0), c)
	# nebula glows
	draw_circle(Vector2(vp.x * 0.78, vp.y * 0.28), 320.0, Color(accent.r, accent.g, accent.b, 0.12))
	draw_circle(Vector2(vp.x * 0.62, vp.y * 0.62), 240.0, Color(accent2.r, accent2.g, accent2.b, 0.06))
	# stars deterministic
	for i in range(110):
		var sx := fposmod(sin(float(i) * 127.1) * 43758.5, 1.0) * vp.x
		var sy := fposmod(sin(float(i) * 269.5) * 23421.3, 1.0) * vp.y
		var tw := 0.35 + 0.25 * sin(_t * 1.2 + i)
		draw_circle(Vector2(sx, sy), 1.0 + float(i % 3) * 0.4, Color(0.85, 0.9, 1.0, tw))
	# planet
	var planet_c := Vector2(vp.x * 0.82, vp.y * 0.42)
	draw_circle(planet_c, 250.0, Color(edge.r, edge.g, edge.b, 0.10))
	draw_circle(planet_c, 210.0, Color(bg2.r, bg2.g, bg2.b, 0.95))
	draw_circle(planet_c + Vector2(70, -50), 170.0, Color(accent.r, accent.g, accent.b, 0.25))
	draw_arc(planet_c, 212.0, 0.4, PI * 1.3, 48, Color(accent2.r, accent2.g, accent2.b, 0.4), 3.0)
	draw_arc(planet_c, 286.0, -0.4, PI * 0.9, 48, Color(accent.r, accent.g, accent.b, 0.3), 4.0)
	# orbital ring
	draw_arc(Vector2(vp.x * 0.66, vp.y * 0.5), 340.0, PI * 0.1, PI * 0.85, 64, Color(accent.r, accent.g, accent.b, 0.22), 6.0)
	draw_arc(Vector2(vp.x * 0.66, vp.y * 0.5), 340.0, PI * 0.12, PI * 0.84, 64, Color(accent2.r, accent2.g, accent2.b, 0.22), 2.0)
	# distant station silhouettes
	var ground_y := vp.y - 108.0
	draw_rect(Rect2(0, ground_y, vp.x, 108), wall.darkened(0.25))
	for i in range(7):
		var bx := vp.x * (0.34 + float(i) * 0.11)
		var bh := 40.0 + float((i * 37) % 90)
		if i % 2 == 0:
			draw_rect(Rect2(bx, ground_y - bh, 26.0 + float(i % 3) * 8.0, bh), wall.darkened(0.12))
			draw_rect(Rect2(bx + 5, ground_y - bh + 8, 6, bh - 16), Color(edge.r, edge.g, edge.b, 0.25))
	# platform for menu robot
	var plat := Rect2(vp.x - 470, ground_y - 6, 420, 24)
	draw_rect(plat, wall)
	draw_rect(Rect2(plat.position, Vector2(plat.size.x, 3)), Color(edge.r, edge.g, edge.b, 0.6))
	draw_rect(Rect2(plat.position + Vector2(0, 21), Vector2(plat.size.x, 3)), Color(0, 0, 0, 0.3))
	# menu robot
	_draw_robot(Vector2(vp.x - 270, ground_y - 8), accent, accent2, edge)
	# left decorative light panel already as Control child, add subtle decor line
	draw_line(Vector2(56, vp.y * 0.5 - 250), Vector2(56, vp.y * 0.5 + 250), Color(accent2.r, accent2.g, accent2.b, 0.35), 2.0)

func _draw_robot(pos: Vector2, accent: Color, accent2: Color, edge: Color) -> void:
	var bob := sin(_t * 1.8) * 0.05
	if _pose == 1:
		bob += 0.06
	elif _pose == 2:
		bob += sin(_t * 3.0) * 0.03
	# pos is the foot point on the platform; local coords are feet-at-origin, Y up negative
	if bool(GameState.settings.get("glow", true)):
		draw_circle(pos + Vector2(0, -100), 180.0, Color(accent.r, accent.g, accent.b, 0.10))
		draw_circle(pos + Vector2(0, -100), 110.0, Color(accent2.r, accent2.g, accent2.b, 0.06))
	var body_col := Color(0.36, 0.33, 0.66)
	var head_col := Color(0.42, 0.39, 0.76)
	var dark_col := Color(0.14, 0.13, 0.34)
	var metal := Color(0.76, 0.74, 0.98)
	var k := 1.85
	draw_set_transform(pos, 0.0, Vector2(k, k))
	var base := Vector2(0, bob)
	# legs
	var leg_swing := sin(_t * 2.2) * 2.0 if _pose == 3 else 0.0
	for side in [-1.0, 1.0]:
		var lx: float = side * 15.0 + leg_swing * side
		draw_rect(Rect2(lx - 8.0, base.y - 24.0, 16.0, 20.0), Color(0.24, 0.22, 0.5), true)
		draw_rect(Rect2(lx - 11.0, base.y - 7.0, 22.0, 7.0), dark_col, true)
	# arms
	var wave := sin(_t * 1.5) * 0.12 + (_react * 0.55 if _react > 0.0 else 0.0)
	for side in [-1.0, 1.0]:
		var arm_top := base + Vector2(side * 30.0, -64.0)
		var arm_bot := arm_top + Vector2(side * 10.0, 30.0 - (wave * 26.0 if side > 0.0 else 0.0))
		draw_line(arm_top, arm_bot, body_col, 11.0, true)
		draw_circle(arm_bot, 6.5, metal.lightened(0.1))
		draw_circle(arm_bot, 2.8, accent2)
	# torso
	draw_rect(Rect2(base.x - 24.0, base.y - 80.0, 48.0, 42.0), body_col, true)
	draw_rect(Rect2(base.x - 24.0, base.y - 80.0, 48.0, 42.0), metal, false, 1.8)
	draw_rect(Rect2(base.x - 8.0, base.y - 63.0, 16.0, 10.0), Color(accent.r, accent.g, accent.b, 0.85), true)
	# backpack + antenna
	draw_rect(Rect2(base.x - 34.0, base.y - 74.0, 9.0, 27.0), dark_col, true)
	draw_line(base + Vector2(10.0, -92.0), base + Vector2(15.0, -105.0), Color(edge.r, edge.g, edge.b, 0.9), 2.4, true)
	draw_circle(base + Vector2(15.0, -105.0), 3.2 + _react * 1.4, accent2)
	# head with look rotation
	var head_offset := Vector2(_look * 10.0, sin(_t * 0.9) * 2.0 - 2.0)
	if _pose == 2:
		head_offset.y -= 5.0
	var hc := base + Vector2(0.0, -106.0) + head_offset
	draw_circle(hc + Vector2(-40.0, 2.0), 8.0, dark_col)
	draw_circle(hc + Vector2(40.0, 2.0), 8.0, dark_col)
	draw_circle(hc + Vector2(-40.0, 2.0), 3.6, accent2)
	draw_circle(hc + Vector2(40.0, 2.0), 3.6, accent2)
	var hrot := _look * 0.12 + (-0.16 if _pose == 2 else 0.0)
	draw_set_transform(pos + hc * k, hrot, Vector2(k, k))
	draw_rect(Rect2(-30.0, -24.0, 60.0, 46.0), head_col, true)
	draw_rect(Rect2(-30.0, -24.0, 60.0, 46.0), metal, false, 2.0)
	draw_rect(Rect2(-23.0, -16.0, 46.0, 30.0), dark_col, true)
	var eye_h := 10.0
	if _blink_timer < 0.0:
		eye_h = 2.0
	var look_x := _look * 5.0 + (1.2 if _react > 0.0 else 0.0)
	var eye_col := Color("#c8a2ff") if _react <= 0.0 else Color("#ffffff")
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(-12.0 + look_x + side * 9.0 - 3.5, -5.0 - eye_h * 0.5, 7.0, eye_h), eye_col, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func color(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
