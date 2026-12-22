extends Control
## Settings screen: all options required by MASTER_PROMPT, applied immediately and saved.

var main: Node
var _content: VBoxContainer
var _panel: PanelContainer
var _title: Label
var _back: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _build() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(40, 22)
	top.size = Vector2(1200, 56)
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	_back = Button.new()
	_back.text = "←"
	_back.custom_minimum_size = Vector2(58, 50)
	UITheme.apply_button(_back, false)
	_back.pressed.connect(func() -> void: main.show_menu())
	top.add_child(_back)
	_title = UITheme.label(GameState.txt("Настройки", "Settings"), 30, UITheme.TEXT_LIGHT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var reset_set := Button.new()
	reset_set.text = GameState.txt("Сброс настроек", "Reset settings")
	reset_set.custom_minimum_size = Vector2(200, 46)
	UITheme.apply_button(reset_set, false)
	reset_set.pressed.connect(_on_reset_settings)
	top.add_child(reset_set)
	var reset_prog := Button.new()
	reset_prog.text = GameState.txt("Сброс прогресса", "Reset progress")
	reset_prog.custom_minimum_size = Vector2(200, 46)
	UITheme.apply_button(reset_prog, true)
	reset_prog.pressed.connect(_on_reset_progress)
	top.add_child(reset_prog)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.light_panel_style())
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(1120, 0)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	scroll.add_child(_content)
	# --- sections ---
	_add_section(GameState.txt("Звук", "Audio"))
	_add_slider("Общая громкость", "Master volume", "master_volume", 0.0, 1.0, 0.05)
	_add_slider("Громкость музыки", "Music volume", "music_volume", 0.0, 1.0, 0.05)
	_add_slider("Громкость эффектов", "SFX volume", "sfx_volume", 0.0, 1.0, 0.05)
	_add_slider("Звуки робота", "Robot sounds", "robot_volume", 0.0, 1.0, 0.05)
	_add_toggle("Полное отключение звука", "Mute all", "mute")
	_add_section(GameState.txt("Интерфейс и управление", "Interface & Controls"))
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
	_add_section(GameState.txt("Графика", "Graphics"))
	_add_cycle("Качество графики", "Graphics quality", "quality", [
		[0, "Низкое", "Low"], [1, "Среднее", "Medium"], [2, "Высокое", "High"]
	])
	_add_toggle("Частицы", "Particles", "particles")
	_add_toggle("Свечение", "Glow", "glow")
	_add_cycle("Ограничение FPS", "FPS limit", "fps_limit", [
		[30, "30", "30"], [60, "60", "60"], [0, "Без ограничения", "Unlimited"]
	])
	_add_section(GameState.txt("Язык", "Language"))
	_add_cycle("Язык интерфейса", "Interface language", "language", [
		["ru", "Русский", "Русский"], ["en", "English", "English"]
	])

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	if _panel != null:
		_panel.position = Vector2(40, 92)
		_panel.size = Vector2(vp.x - 80, vp.y - 112)

func _add_section(title_text: String) -> void:
	var l := UITheme.label(title_text, 22, UITheme.ACCENT_VIOLET)
	_content.add_child(l)

func _make_row(label_ru: String, label_en: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var lbl := UITheme.label(GameState.txt(label_ru, label_en), 17, UITheme.TEXT_LIGHT)
	lbl.custom_minimum_size = Vector2(430, 34)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_content.add_child(row)

func _add_slider(label_ru: String, label_en: String, key: String, min_v: float, max_v: float, step: float, percent := true) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step
	sl.value = float(GameState.settings.get(key, min_v))
	sl.custom_minimum_size = Vector2(360, 32)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(sl)
	var val_lbl := UITheme.label(_fmt_value(sl.value, percent), 15, UITheme.TEXT_MUTED)
	val_lbl.custom_minimum_size = Vector2(70, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(val_lbl)
	sl.value_changed.connect(_on_slider_changed.bind(key, val_lbl, percent))
	_make_row(label_ru, label_en, box)

func _fmt_value(v: float, percent: bool) -> String:
	if percent:
		return "%d%%" % int(round(v * 100.0))
	return "%d" % int(round(v))

func _on_slider_changed(v: float, key: String, lbl: Label, percent: bool) -> void:
	GameState.set_setting(key, v)
	lbl.text = _fmt_value(v, percent)

func _add_toggle(label_ru: String, label_en: String, key: String) -> void:
	var cb := CheckButton.new()
	cb.button_pressed = bool(GameState.settings.get(key, false))
	cb.toggled.connect(func(on: bool) -> void: GameState.set_setting(key, on))
	_make_row(label_ru, label_en, cb)

func _add_cycle(label_ru: String, label_en: String, key: String, options: Array) -> void:
	var btn := Button.new()
	btn.set_meta("key", key)
	btn.set_meta("options", options)
	btn.custom_minimum_size = Vector2(220, 42)
	UITheme.apply_button(btn, false)
	_refresh_cycle(btn)
	btn.pressed.connect(_on_cycle_pressed.bind(btn))
	_make_row(label_ru, label_en, btn)

func _refresh_cycle(btn: Button) -> void:
	var key: String = btn.get_meta("key")
	var options: Array = btn.get_meta("options")
	var cur = GameState.settings.get(key, options[0][0])
	var text := str(cur)
	for opt in options:
		if opt[0] == cur or str(opt[0]) == str(cur):
			text = GameState.txt(str(opt[1]), str(opt[2]))
			break
	btn.text = text

func _on_cycle_pressed(btn: Button) -> void:
	var key: String = btn.get_meta("key")
	var options: Array = btn.get_meta("options")
	var cur = GameState.settings.get(key, options[0][0])
	var idx := 0
	for i in range(options.size()):
		if options[i][0] == cur or str(options[i][0]) == str(cur):
			idx = i
			break
	var nxt := options[(idx + 1) % options.size()][0]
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

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	for i in range(10):
		var k := float(i) / 9.0
		draw_rect(Rect2(0, vp.y * k, vp.x, vp.y / 9.0 + 1.0), Color("#f4f7ff").lerp(Color("#e6ecff"), k))
	draw_circle(Vector2(vp.x - 100, 80), 200.0, Color(0.48, 0.36, 1.0, 0.07))
