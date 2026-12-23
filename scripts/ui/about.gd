extends Control
## About screen: dark glass cards, structured sections, no plain white sheet.

var main: Node
var _panel: PanelContainer
var _header: HBoxContainer
var _content: VBoxContainer
var _cards: Array = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	call_deferred("_animate_in")

func _build() -> void:
	var bg := UIBackdrop.new()
	bg.accent = UITheme.ACCENT_VIOLET
	bg.accent2 = UITheme.ACCENT_CYAN
	add_child(bg)

	_header = HBoxContainer.new()
	_header.position = Vector2(40, 22)
	_header.size = Vector2(1200, 58)
	_header.add_theme_constant_override("separation", 12)
	add_child(_header)
	var back := NeonButton.new()
	back.label_text = GameState.txt("Назад", "Back")
	back.icon_kind = "back"
	back.variant = "glass"
	back.font_size = 17
	back.accent = UITheme.ACCENT_VIOLET
	back.accent2 = UITheme.ACCENT_CYAN
	back.custom_minimum_size = Vector2(132, 50)
	back.pressed.connect(func() -> void: main.show_menu())
	_header.add_child(back)
	var title := UITheme.label(GameState.txt("Об игре", "About"), 34, UITheme.TEXT_WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(title)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.glass_panel_style(UITheme.ACCENT_VIOLET, 22))
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)
	var scroll := ScrollContainer.new()
	UITheme.style_scroll(scroll, UITheme.ACCENT_CYAN)
	margin.add_child(scroll)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(760, 0)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	scroll.add_child(_content)

	# hero card
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UITheme.glass_card_style(UITheme.ACCENT_CYAN, 18, true))
	_content.add_child(hero)
	_cards.append(hero)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	hero.add_child(hv)
	var logo := UITheme.label("GRAVION", 44, Color(0.66, 0.92, 1.0, 0.98))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(logo)
	var tagline := UITheme.label(GameState.txt("ГРАВИТАЦИОННЫЕ ГОЛОВОЛОМКИ • SCI-FI ADVENTURE", "GRAVITY PUZZLE ADVENTURE • SCI-FI"), 13, Color(0.68, 0.84, 1.0, 0.80))
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(tagline)
	var intro := UITheme.label(GameState.txt(
		"2D sci-fi physics puzzle / adventure о маленьком сервисном роботе на заброшенной космической станции. Вы управляете направлением гравитации — вниз, вверх, влево и вправо. Комната и камера не вращаются: меняется только сила притяжения, а робот автоматически адаптируется к полу, стенам и потолку.",
		"A 2D sci-fi physics puzzle / adventure about a small service robot on an abandoned space station. You control gravity — down, up, left and right. The room and camera never rotate: only the pull changes, and the robot adapts automatically to floors, walls and ceilings."), 16, Color(0.80, 0.88, 1.0, 0.94))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(640, 0)
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(intro)

	_add_card(GameState.txt("Управление", "Controls"), GameState.txt(
		"• Стрелки ← / → на экране — движение вдоль текущей поверхности: на полу и потолке влево/вправо по экрану, на боковых стенах — вдоль стены без инверсии.\n• Свайп в одну из четырёх сторон — смена гравитации.\n• Клавиатура (для отладки): ← → — движение, 1/2/3/4 — гравитация, H — подсказка, R — перезапуск, Esc/P — пауза.",
		"• On-screen ← / → arrows move along the current surface: screen-left/right on floors and ceilings, fixed along side walls without inversion.\n• Swipe in any of four directions to change gravity.\n• Keyboard (debug): ← → — move, 1/2/3/4 — gravity, H — hint, R — restart, Esc/P — pause."), UITheme.ACCENT_CYAN)
	_add_card(GameState.txt("Контент", "Content"), GameState.txt(
		"• 5 миров по 30 уровней (150 основных), 7 боссов, 15 секретных комнат, 10 особых испытаний.\n• 20 коллекционных предметов в Архиве находок и 43 записи станции.\n• Автосохранение с резервной копией, настройки звука, графики, управления и языка.",
		"• 5 worlds x 30 levels (150 main), 7 bosses, 15 secret rooms, 10 special trials.\n• 20 collectibles in the Archive and 43 station logs.\n• Autosave with backup, audio, graphics, control and language settings."), UITheme.ACCENT_VIOLET)
	_add_card(GameState.txt("Сюжет", "Story"), GameState.txt(
		"Центральный ИИ когда-то управлял станцией, но начал принимать собственные решения. Игрок собирает историю из записей, окружения и фрагментов после боссов. До финала неясно, является ли ИИ злодеем.",
		"The central AI once ran the station, then began making its own decisions. The player pieces the story together from logs, environment and post-boss fragments. Until the end it is unclear whether the AI is a villain."), UITheme.ACCENT_VIOLET)
	_add_card(GameState.txt("Визуальный язык", "Visual Language"), GameState.txt(
		"Основан на 9 референсах: модульный робот со светящимися глазами, неоновые панели, тёмные насыщенные миры и тёмный стеклянный sci-fi интерфейс с голубыми, бирюзовыми и фиолетовыми акцентами.",
		"Based on the 9 reference sheets: a modular glowing-eyed robot, neon panels, dark saturated worlds and a dark glass sci-fi interface with blue, teal and violet accents."), UITheme.ACCENT_CYAN)
	var ver := UITheme.label("GRAVION v1.0.0 • Godot 4 • GDScript", 13, UITheme.TEXT_MUTED)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(ver)

func _add_card(title_text: String, body_text: String, accent: Color) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.glass_card_style(accent, 18, false))
	_content.add_child(card)
	_cards.append(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(4, 20)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(bar)
	var t := UITheme.label(title_text, 20, Color(0.92, 0.97, 1.0, 0.98))
	head.add_child(t)
	v.add_child(head)
	var body := UITheme.label(body_text, 15, Color(0.76, 0.85, 0.98, 0.92))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(620, 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(body)

func _animate_in() -> void:
	if _header != null:
		UITheme.fade_in(_header, 0.0, 0.24)
	if _panel != null:
		UITheme.fade_in(_panel, 0.04, 0.28)
	for i in range(_cards.size()):
		var c: CanvasItem = _cards[i]
		if is_instance_valid(c):
			UITheme.fade_in(c, 0.08 + float(i) * 0.055, 0.26)

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	if _header != null:
		_header.position = Vector2(40, 22)
		_header.size = Vector2(vp.x - 80.0, 58.0)
	if _panel != null:
		_panel.position = Vector2(40, 100)
		_panel.size = Vector2(vp.x - 80.0, vp.y - 124.0)
	if _content != null:
		_content.custom_minimum_size = Vector2(maxf(620.0, vp.x - 190.0), 0.0)
