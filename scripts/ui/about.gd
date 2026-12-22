extends Control
## About screen.

var main: Node
var _panel: PanelContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var top := HBoxContainer.new()
	top.position = Vector2(40, 22)
	top.size = Vector2(1200, 56)
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	var back := Button.new()
	back.text = "←"
	back.custom_minimum_size = Vector2(58, 50)
	UITheme.apply_button(back, false)
	back.pressed.connect(func() -> void: main.show_menu())
	top.add_child(back)
	var title := UITheme.label(GameState.txt("Об игре", "About"), 30, UITheme.TEXT_LIGHT)
	top.add_child(title)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.light_panel_style())
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(1060, 0)
	v.add_theme_constant_override("separation", 12)
	scroll.add_child(v)
	var logo := UITheme.label("GRAVION", 46, UITheme.ACCENT_VIOLET)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(logo)
	var text := GameState.txt(
"""2D sci-fi physics puzzle / adventure о маленьком сервисном роботе на заброшенной космической станции.

Вы управляете направлением гравитации — вниз, вверх, влево и вправо. Комната и камера не вращаются: меняется только сила притяжения, а робот автоматически адаптируется к полу, стенам и потолку. Решайте физические головоломки с ящиками, кнопками, дверями, платформами, порталами, лазерами и опасностями.

УПРАВЛЕНИЕ
• Стрелки ← / → на экране — движение вдоль текущей поверхности.
• Свайп в одну из четырёх сторон — смена гравитации.
• Клавиатура (для отладки): ← → — движение, 1/2/3/4 — гравитация, H — подсказка, R — перезапуск, Esc/P — пауза.

КОНТЕНТ
• 5 миров по 30 уровней (150 основных), 7 боссов, 15 секретных комнат, 10 особых испытаний.
• 20 коллекционных предметов в Архиве находок и 43 записи станции.
• Автосохранение, резервная копия, настройки звука, графики и управления.

СЮЖЕТ
Центральный ИИ когда-то управлял станцией, но начал принимать собственные решения. Игрок собирает историю из записей, окружения и фрагментов после боссов. До финала неясно, является ли ИИ злодеем.

Визуальный язык основан на 9 референсах: модульный робот со светящимися глазами, неоновые панели, тёмные насыщенные миры и светлый полупрозрачный интерфейс меню.""",
"""A 2D sci-fi physics puzzle / adventure about a small service robot on an abandoned space station.

You control gravity — down, up, left and right. The room and camera never rotate: only the pull changes, and the robot adapts automatically to floors, walls and ceilings. Solve physical puzzles with crates, buttons, doors, platforms, portals, lasers and hazards.

CONTROLS
• On-screen ← / → arrows move along the current surface.
• Swipe in any of four directions to change gravity.
• Keyboard (debug): ← → — move, 1/2/3/4 — gravity, H — hint, R — restart, Esc/P — pause.

CONTENT
• 5 worlds x 30 levels (150 main), 7 bosses, 15 secret rooms, 10 special trials.
• 20 collectibles in the Archive and 43 station logs.
• Autosave with backup, audio, graphics and control settings.

STORY
The central AI once ran the station, then began making its own decisions. The player pieces the story together from logs, environment and post-boss fragments. Until the end it is unclear whether the AI is a villain.

Visual language follows the 9 reference sheets: a modular glowing-eyed robot, neon panels, dark saturated worlds and a light translucent menu UI.""")
	var body := UITheme.label(text, 17, UITheme.TEXT_LIGHT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(1020, 0)
	v.add_child(body)
	var ver := UITheme.label("GRAVION v1.0.0 • Godot 4 • GDScript", 14, UITheme.TEXT_MUTED)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	if _panel != null:
		_panel.position = Vector2(40, 92)
		_panel.size = Vector2(vp.x - 80, vp.y - 112)

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	for i in range(10):
		var k := float(i) / 9.0
		draw_rect(Rect2(0, vp.y * k, vp.x, vp.y / 9.0 + 1.0), Color("#f4f7ff").lerp(Color("#e6ecff"), k))
	draw_circle(Vector2(vp.x - 100, 80), 200.0, Color(0.48, 0.36, 1.0, 0.07))
