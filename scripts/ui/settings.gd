extends Control
## Settings screen: dark glass sci-fi UI with custom sliders, toggles and cycle buttons.
## All options required by MASTER_PROMPT, applied immediately and saved.

var main: Node
var _content: VBoxContainer
var _panel: PanelContainer
var _header: HBoxContainer
var _title: Label
var _back: NeonButton
var _section_box: VBoxContainer
var _section_accent := UITheme.ACCENT_CYAN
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
	_header.position = Vector2(40, 24)
	_header.size = Vector2(1200, 58)
	_header.add_theme_constant_override("separation", 12)
	add_child(_header)
	_back = NeonButton.new()
	_back.label_text = GameState.txt("Назад", "Back")
	_back.icon_kind = "back"
	_back.variant = "glass"
	_back.accent = UITheme.ACCENT_VIOLET
	_back.accent2 = UITheme.ACCENT_CYAN
	_back.font_size = 17
	_back.custom_minimum_size = Vector2(132, 50)
	_back.pressed.connect(func() -> void: main.show_menu())
	_header.add_child(_back)
	_title = UITheme.label(GameState.txt("Настройки", "Settings"), 34, UITheme.TEXT_WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_header.add_child(_title)
	var reset_set := NeonButton.new()
	reset_set.label_text = GameState.txt("Сброс настроек", "Reset settings")
	reset_set.variant = "glass"
	reset_set.icon_kind = "reset"
	reset_set.font_size = 16
	reset_set.accent = UITheme.ACCENT_VIOLET
	reset_set.accent2 = UITheme.ACCENT_CYAN
	reset_set.custom_minimum_size = Vector2(208, 48)
	reset_set.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_set.pressed.connect(_on_reset_settings)
	_header.add_child(reset_set)
	var reset_prog := NeonButton.new()
	reset_prog.label_text = GameState.txt("Сброс прогресса", "Reset progress")
	reset_prog.variant = "danger"
	reset_prog.icon_kind = "reset"
	reset_prog.font_size = 16
	reset_prog.accent = UITheme.DANGER
	reset_prog.accent2 = UITheme.DANGER
	reset_prog.custom_minimum_size = Vector2(208, 48)
	reset_prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_prog.pressed.connect(_on_reset_progress)
	_header.add_child(reset_prog)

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
	_content.add_theme_constant_override("separation", 16)
	scroll.add_child(_content)

	# --- sections ---
	_add_section(GameState.txt("Звук", "Audio"), UITheme.ACCENT_CYAN, "♪")
	_add_slider("Общая громкость", "Master volume", "master_volume", 0.0, 1.0, 0.05)
	_add_slider("Громкость музыки", "Music volume", "music_volume", 0.0, 1.0, 0.05)
	_add_slider("Громкость эффектов", "SFX volume", "sfx_volume", 0.0, 1.0, 0.05)
	_add_slider("Звуки робота", "Robot sounds", "robot_volume", 0.0, 1.0, 0.05)
	_add_toggle("Полное отключение звука", "Mute all", "mute")

	_add_section(GameState.txt("Интерфейс и управление", "Interface & Controls"), UITheme.ACCENT_VIOLET, "◆")
	_add_slider("Масштаб HUD", "HUD scale", "hud_scale", 0.75, 1.5, 0.05)
	_add_slider("Размер кнопок", "Button size", "button_size", 0.75, 1.5, 0.05)
	_add_slider("Прозрачность кнопок", "Button opacity", "button_opacity", 0.3, 1.0, 0.05)
	_add_slider("Размер стрелок", "Arrow size", "arrows_size", 0.75, 1.5, 0.05)
	_add_slider("Смещение кнопок X", "Button offset X", "button_offset_x", -120.0, 120.0, 5.0, false)
	_add_slider("Смещение кнопок Y", "Button offset Y", "button_offset_y", -120.0, 120.0, 5.0, false)
	_add_cycle("Положение стрелок", "Arrows position", "arrows_position", [
		[0, "Слева", "Left"], [1, "Справа", "Right"], [2, "По краям", "Split"]
	])
	_add_toggle("Скрыть необязательные элементы", "Hide optional HUD", "hide_optional")
	_add_slider("Чувствительность свайпов", "Swipe sensitivity", "swipe_sensitivity", 0.5, 2.0, 0.05)
	_add_slider("Минимальная длина свайпа", "Swipe min length", "swipe_min_length", 20.0, 120.0, 2.0, false)
	_add_slider("Область распознавания свайпов", "Swipe area", "swipe_area", 0.4, 1.0, 0.05)
	_add_toggle("Вибрация", "Vibration", "vibration")

	_add_section(GameState.txt("Графика и свайпы", "Graphics & Swipes"), UITheme.ACCENT_CYAN, "◈")
	_add_cycle("Качество графики", "Graphics quality", "quality", [
		[0, "Низкое", "Low"], [1, "Среднее", "Medium"], [2, "Высокое", "High"]
	])
	_add_toggle("Частицы", "Particles", "particles")
	_add_toggle("Свечение", "Glow", "glow")
	_add_cycle("Ограничение FPS", "FPS limit", "fps_limit", [
		[30, "30", "30"], [60, "60", "60"], [0, "Без ограничения", "Unlimited"]
	])
	_add_toggle("Вертикальная синхронизация (VSync)", "VSync", "vsync")
	_add_toggle("Монитор производительности", "Performance monitor", "debug_monitor")

	_add_section(GameState.txt("Язык", "Language"), UITheme.ACCENT_VIOLET, "A")
	_add_cycle("Язык интерфейса", "Interface language", "language", [
		["ru", "Русский", "Русский"], ["en", "English", "English"]
	])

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
		_header.position = Vector2(40, 24)
		_header.size = Vector2(vp.x - 80.0, 58.0)
	if _panel != null:
		_panel.position = Vector2(40, 100)
		_panel.size = Vector2(vp.x - 80.0, vp.y - 124.0)
	if _content != null:
		_content.custom_minimum_size = Vector2(maxf(520.0, vp.x - 190.0), 0.0)

func _add_section(title_text: String, accent: Color, icon_text := "◆") -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.glass_card_style(accent, 18, true))
	_content.add_child(card)
	_cards.append(card)
	_section_accent = accent
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	# accent icon tile
	var icon_box := PanelContainer.new()
	var ist := UITheme.style(Color(accent.r, accent.g, accent.b, 0.20), Color(accent.r, accent.g, accent.b, 0.68), 9, 1)
	ist.content_margin_left = 0
	ist.content_margin_right = 0
	ist.content_margin_top = 0
	ist.content_margin_bottom = 0
	ist.shadow_size = 0
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(32, 32)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon_lbl := UITheme.label(icon_text, 15, Color(minf(1.0, accent.r + 0.25), minf(1.0, accent.g + 0.25), minf(1.0, accent.b + 0.25), 0.98))
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_box.add_child(icon_lbl)
	head.add_child(icon_box)
	var l := UITheme.label(title_text, 21, Color(0.93, 0.97, 1.0, 0.98))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(l)
	v.add_child(head)
	var sep := ColorRect.new()
	sep.color = Color(accent.r, accent.g, accent.b, 0.24)
	sep.custom_minimum_size = Vector2(0, 1)
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sep)
	_section_box = v

func _make_row_style() -> StyleBoxFlat:
	var st := UITheme.style(Color(0.026, 0.040, 0.102, 0.50), Color(_section_accent.r, _section_accent.g, _section_accent.b, 0.14), 10, 1)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	st.shadow_size = 0
	return st

func _make_row(label_ru: String, label_en: String, control: Control, expand_control := true) -> void:
	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", _make_row_style())
	_section_box.add_child(row_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size = Vector2(0, 36)
	row_panel.add_child(row)
	var lbl := UITheme.label(GameState.txt(label_ru, label_en), 16, Color(0.82, 0.89, 1.0, 0.95))
	lbl.custom_minimum_size = Vector2(250, 28)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	row.add_child(lbl)
	if expand_control:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		control.size_flags_horizontal = Control.SIZE_SHRINK_END
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)

func _add_slider(label_ru: String, label_en: String, key: String, min_v: float, max_v: float, step: float, percent := true) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sl := NeonSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step
	sl.set_value_silent(float(GameState.settings.get(key, min_v)))
	sl.accent = UITheme.ACCENT_VIOLET
	sl.accent2 = UITheme.ACCENT_CYAN
	sl.custom_minimum_size = Vector2(280, 38)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(sl)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UITheme.pill_style(UITheme.ACCENT_CYAN, 15))
	pill.custom_minimum_size = Vector2(78, 30)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var val_lbl := UITheme.label(_fmt_value(sl.value, percent), 14, Color(0.84, 0.96, 1.0, 0.97))
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.custom_minimum_size = Vector2(54, 0)
	pill.add_child(val_lbl)
	box.add_child(pill)
	sl.value_changed.connect(_on_slider_changed.bind(key, val_lbl, percent))
	_make_row(label_ru, label_en, box)

func _fmt_value(v: float, percent: bool) -> String:
	if percent:
		return "%d%%" % int(round(v * 100.0))
	return "%d px" % int(round(v))

func _on_slider_changed(v: float, key: String, lbl: Label, percent: bool) -> void:
	GameState.set_setting(key, v)
	lbl.text = _fmt_value(v, percent)

func _add_toggle(label_ru: String, label_en: String, key: String) -> void:
	var tg := NeonToggle.new()
	tg.button_pressed = bool(GameState.settings.get(key, false))
	tg.set_pressed_silent(tg.button_pressed)
	tg.accent = UITheme.ACCENT_VIOLET
	tg.accent2 = UITheme.ACCENT_CYAN
	tg.toggled.connect(func(on: bool) -> void: GameState.set_setting(key, on))
	_make_row(label_ru, label_en, tg, false)

func _add_cycle(label_ru: String, label_en: String, key: String, options: Array) -> void:
	var btn := NeonButton.new()
	btn.set_meta("key", key)
	btn.set_meta("options", options)
	btn.variant = "glass"
	btn.show_chevron = true
	btn.align_left = true
	btn.font_size = 16
	btn.accent = UITheme.ACCENT_VIOLET
	btn.accent2 = UITheme.ACCENT_CYAN
	btn.custom_minimum_size = Vector2(250, 44)
	_refresh_cycle(btn)
	btn.pressed.connect(_on_cycle_pressed.bind(btn))
	_make_row(label_ru, label_en, btn, false)

func _refresh_cycle(btn: NeonButton) -> void:
	var key: String = btn.get_meta("key")
	var options: Array = btn.get_meta("options")
	var cur = GameState.settings.get(key, options[0][0])
	var text := str(cur)
	for opt in options:
		if opt[0] == cur or str(opt[0]) == str(cur):
			text = GameState.txt(str(opt[1]), str(opt[2]))
			break
	btn.label_text = text
	btn.queue_redraw()

func _on_cycle_pressed(btn: NeonButton) -> void:
	var key: String = btn.get_meta("key")
	var options: Array = btn.get_meta("options")
	var cur = GameState.settings.get(key, options[0][0])
	var idx := 0
	for i in range(options.size()):
		if options[i][0] == cur or str(options[i][0]) == str(cur):
			idx = i
			break
	var nxt = options[(idx + 1) % options.size()][0]
	GameState.set_setting(key, nxt)
	_refresh_cycle(btn)
	if key == "language":
		main.show_settings()

func _on_reset_settings() -> void:
	Overlays.confirm(self, GameState.txt("Сбросить настройки?", "Reset settings?"),
		GameState.txt("Все параметры звука, управления и графики вернутся к значениям по умолчанию. Прогресс не изменится.", "All audio, controls and graphics options return to defaults. Progress is untouched."),
		_do_reset_settings,
		GameState.txt("Сбросить настройки", "Reset settings"), GameState.txt("Отмена", "Cancel"))

func _do_reset_settings() -> void:
	GameState.reset_settings()
	if main != null:
		main.show_settings()

func _on_reset_progress() -> void:
	Overlays.confirm(self, GameState.txt("Сбросить весь прогресс?", "Reset all progress?"),
		GameState.txt("Будут удалены открытые уровни, коллекции, записи и прогресс прохождения (настройки сохранятся). Это действие нельзя отменить.", "Unlocked levels, collectibles, records and completion progress will be erased (settings are kept). This cannot be undone."),
		_do_reset_progress,
		GameState.txt("Да, сбросить прогресс", "Yes, reset progress"), GameState.txt("Отмена", "Cancel"))

func _do_reset_progress() -> void:
	GameState.reset_progress()
	GameState.save_game()
	if main != null:
		main.show_menu()
