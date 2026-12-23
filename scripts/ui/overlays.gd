class_name Overlays
extends RefCounted
## Modal overlays: pause, results, boss intro, story records, final ending, confirms.
## Unified dark glass sci-fi style (indigo/violet/cyan glass, custom neon buttons).

static func _make_layer(parent: Node, dim := 0.80, accent := UITheme.ACCENT_VIOLET, width := 580.0) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var bg := UIBackdrop.new()
	bg.overlay_mode = true
	bg.dim_alpha = dim
	bg.accent = accent
	bg.accent2 = UITheme.ACCENT_CYAN
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.glass_panel_style(accent, 22))
	panel.custom_minimum_size = Vector2(width, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)
	_animate_panel(panel)
	return {"layer": layer, "vbox": vbox, "panel": panel}

static func _animate_panel(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.965, 0.965)
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
	if panel.size.x > 0.0:
		panel.pivot_offset = panel.size * 0.5
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(panel, "modulate:a", 1.0, 0.20)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.24)

static func _close(layer: CanvasLayer) -> void:
	if is_instance_valid(layer):
		layer.queue_free()

static func _close_and_call(layer: CanvasLayer, cb: Callable) -> void:
	_close(layer)
	if cb.is_valid():
		cb.call()

static func _tag(vbox: VBoxContainer, text: String, tint := UITheme.ACCENT_CYAN) -> Label:
	# compact centered glass pill above the title
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UITheme.pill_style(tint, 12))
	row.add_child(pill)
	var l := UITheme.label(text, 11, Color(minf(1.0, tint.r + 0.22), minf(1.0, tint.g + 0.22), minf(1.0, tint.b + 0.22), 0.96))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.add_child(l)
	return l

static func _soft_card_style(accent: Color, radius := 13) -> StyleBoxFlat:
	var st := UITheme.style(Color(0.042, 0.062, 0.152, 0.68), Color(accent.r, accent.g, accent.b, 0.30), radius, 1)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 9
	st.content_margin_bottom = 9
	st.shadow_size = 8
	return st

static func _accent_line(vbox: VBoxContainer, accent: Color) -> void:
	var line := ColorRect.new()
	line.color = Color(accent.r, accent.g, accent.b, 0.42)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(line)

static func _title(vbox: VBoxContainer, text: String, accent := UITheme.ACCENT_CYAN, tint := UITheme.TEXT_WHITE) -> Label:
	var l := UITheme.label(text, 30, tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(l)
	_accent_line(vbox, accent)
	return l

static func _body(vbox: VBoxContainer, text: String, size := 18, tint := UITheme.TEXT_LIGHT, width := 500.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UITheme.label(text, size, tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = align
	vbox.add_child(l)
	return l

static func _button_row(vbox: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)
	return row

static func _button(text: String, primary := false, variant := "", icon := "") -> NeonButton:
	var b := NeonButton.new()
	b.label_text = text
	b.variant = variant if variant != "" else ("primary" if primary else "glass")
	b.icon_kind = icon
	b.font_size = 17
	b.accent = UITheme.ACCENT_VIOLET
	b.accent2 = UITheme.ACCENT_CYAN
	b.custom_minimum_size = Vector2(160, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b

static func confirm(parent: Node, title: String, text: String, on_yes: Callable, yes_text := "", no_text := "") -> CanvasLayer:
	var ui := _make_layer(parent, 0.80, UITheme.ACCENT_VIOLET, 560.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_tag(vbox, "GRAVION // ПОДТВЕРЖДЕНИЕ", UITheme.ACCENT_CYAN)
	_title(vbox, title, UITheme.ACCENT_VIOLET)
	_body(vbox, text, 17, Color(0.80, 0.88, 1.0, 0.92), 456.0)
	var row := _button_row(vbox)
	var yes := _button(yes_text if yes_text != "" else GameState.txt("Подтвердить", "Confirm"), true)
	var no := _button(no_text if no_text != "" else GameState.txt("Отмена", "Cancel"))
	row.add_child(no)
	row.add_child(yes)
	no.pressed.connect(_close.bind(layer))
	yes.pressed.connect(_close_and_call.bind(layer, on_yes))
	return layer

static func failure(parent: Node, text: String, on_retry: Callable, on_menu: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, 0.82, UITheme.DANGER, 560.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_tag(vbox, "GRAVION // СИСТЕМНЫЙ СБОЙ", UITheme.DANGER)
	_title(vbox, GameState.txt("Сбой системы", "System Failure"), UITheme.DANGER, Color(1.0, 0.86, 0.92, 0.98))
	_body(vbox, text, 17, Color(0.84, 0.88, 1.0, 0.92), 456.0)
	var row := _button_row(vbox)
	var retry := _button(GameState.txt("Перезапуск", "Retry"), true)
	var menu := _button(GameState.txt("В меню", "Menu"))
	row.add_child(menu)
	row.add_child(retry)
	retry.pressed.connect(_close_and_call.bind(layer, on_retry))
	menu.pressed.connect(_close_and_call.bind(layer, on_menu))
	return layer

static func pause_menu(parent: Node, on_resume: Callable, on_restart: Callable, on_menu: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, 0.78, UITheme.ACCENT_VIOLET, 560.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_tag(vbox, "GRAVION // ПАУЗА", UITheme.ACCENT_CYAN)
	_title(vbox, GameState.txt("Пауза", "Paused"), UITheme.ACCENT_VIOLET)
	var sub := _body(vbox, GameState.txt("Гравитация ждёт. Выберите действие.", "Gravity waits. Choose an action."), 16, Color(0.72, 0.82, 0.98, 0.86), 456.0, HORIZONTAL_ALIGNMENT_CENTER)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var resume := _button(GameState.txt("Продолжить", "Resume"), true, "", "play")
	var restart := _button(GameState.txt("Заново", "Restart"), false, "glass", "reset")
	var menu := _button(GameState.txt("В меню", "Main Menu"), false, "glass")
	for b in [resume, restart, menu]:
		var nb: NeonButton = b
		nb.custom_minimum_size = Vector2(420, 54)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if nb.icon_kind != "":
			nb.align_left = true
		vbox.add_child(nb)
	resume.pressed.connect(_close_and_call.bind(layer, on_resume))
	restart.pressed.connect(_close_and_call.bind(layer, on_restart))
	menu.pressed.connect(_close_and_call.bind(layer, on_menu))
	var hint := UITheme.label("Esc / P — " + GameState.txt("продолжить", "resume"), 13, Color(0.58, 0.70, 0.92, 0.70))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)
	return layer

static func _hud_slider_row(vbox: VBoxContainer, label_ru: String, label_en: String, key: String, min_v: float, max_v: float, step: float, percent: bool, accent: Color, accent2: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := UITheme.label(GameState.txt(label_ru, label_en), 16, Color(0.84, 0.91, 1.0, 0.94))
	lbl.custom_minimum_size = Vector2(190, 30)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var sl := NeonSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step
	sl.set_value_silent(float(GameState.settings.get(key, min_v)))
	sl.accent = accent
	sl.accent2 = accent2
	sl.custom_minimum_size = Vector2(240, 38)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)
	var val_lbl := UITheme.label("", 14, Color(0.84, 0.96, 1.0, 0.97))
	val_lbl.custom_minimum_size = Vector2(64, 30)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(val_lbl)
	val_lbl.text = _hud_fmt_value(sl.value, percent)
	sl.value_changed.connect(_on_hud_slider_changed.bind(key, val_lbl, percent))
	vbox.add_child(row)

static func _hud_fmt_value(v: float, percent: bool) -> String:
	if percent:
		return "%d%%" % int(round(v * 100.0))
	return "%d px" % int(round(v))

static func _on_hud_slider_changed(v: float, key: String, lbl: Label, percent: bool) -> void:
	GameState.set_setting(key, v)
	lbl.text = _hud_fmt_value(v, percent)

static func _hud_toggle_row(vbox: VBoxContainer, label_ru: String, label_en: String, key: String, accent: Color, accent2: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := UITheme.label(GameState.txt(label_ru, label_en), 16, Color(0.84, 0.91, 1.0, 0.94))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var tg := NeonToggle.new()
	tg.button_pressed = bool(GameState.settings.get(key, false))
	tg.set_pressed_silent(tg.button_pressed)
	tg.accent = accent
	tg.accent2 = accent2
	tg.toggled.connect(func(on: bool) -> void: GameState.set_setting(key, on))
	row.add_child(tg)
	vbox.add_child(row)

static func hud_settings(parent: Node, palette: Dictionary, on_close: Callable) -> CanvasLayer:
	var accent := UITheme.col(palette, "accent") if not palette.is_empty() else UITheme.ACCENT_VIOLET
	var accent2 := UITheme.col(palette, "accent2") if not palette.is_empty() else UITheme.ACCENT_CYAN
	var ui := _make_layer(parent, 0.76, accent, 580.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	vbox.add_theme_constant_override("separation", 10)
	_tag(vbox, "GRAVION // HUD", accent2)
	_title(vbox, GameState.txt("Настройки интерфейса", "Interface Settings"), accent)
	_body(vbox, GameState.txt("Изменения применяются сразу.", "Changes apply immediately."), 15, Color(0.76, 0.86, 1.0, 0.88), 500.0, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_slider_row(vbox, "Масштаб HUD", "HUD scale", "hud_scale", 0.75, 1.5, 0.05, true, accent, accent2)
	_hud_slider_row(vbox, "Размер кнопок", "Button size", "button_size", 0.75, 1.5, 0.05, true, accent, accent2)
	_hud_slider_row(vbox, "Прозрачность кнопок", "Button opacity", "button_opacity", 0.3, 1.0, 0.05, true, accent, accent2)
	_hud_slider_row(vbox, "Смещение кнопок X", "Button offset X", "button_offset_x", -120.0, 120.0, 5.0, false, accent, accent2)
	_hud_slider_row(vbox, "Смещение кнопок Y", "Button offset Y", "button_offset_y", -120.0, 120.0, 5.0, false, accent, accent2)
	_hud_toggle_row(vbox, "Скрыть необязательные элементы", "Hide optional HUD", "hide_optional", accent, accent2)
	var row := _button_row(vbox)
	var close := _button(GameState.txt("Продолжить", "Resume"), true, "", "check")
	close.accent = accent
	close.accent2 = accent2
	row.add_child(close)
	close.pressed.connect(_close_and_call.bind(layer, on_close))
	return layer

static func _add_stat(grid: GridContainer, caption: String, value: String, accent: Color) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := UITheme.style(Color(0.024, 0.038, 0.098, 0.72), Color(accent.r, accent.g, accent.b, 0.24), 10, 1)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 7
	st.content_margin_bottom = 7
	st.shadow_size = 0
	card.add_theme_stylebox_override("panel", st)
	grid.add_child(card)
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	card.add_child(cell)
	var val := UITheme.label(value, 24, accent)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(val)
	var cap := UITheme.label(caption, 11, Color(0.70, 0.80, 0.96, 0.82))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size = Vector2(96, 0)
	cell.add_child(cap)

static func results(parent: Node, level: Dictionary, stats: Dictionary, on_next: Callable, on_replay: Callable, on_menu: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, 0.80, UITheme.ACCENT_CYAN, 620.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	vbox.add_theme_constant_override("separation", 10)
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var is_boss := bool(level.get("type") == "boss" or level.has("boss"))
	_tag(vbox, "GRAVION // БОСС ПОВЕРЖЕН" if is_boss else "GRAVION // РЕЗУЛЬТАТ", UITheme.GOLD if is_boss else UITheme.ACCENT_CYAN)
	_title(vbox, GameState.txt("Босс повержен!", "Boss Defeated!") if is_boss else GameState.txt("Уровень пройден!", "Level Complete!"), UITheme.GOLD if is_boss else UITheme.ACCENT_CYAN)
	var name_label := UITheme.label(str(level.get("name_ru" if is_ru else "name_en", "")), 19, UITheme.TEXT_MUTED)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_label)
	if is_boss:
		var bdata: Dictionary = level.get("boss", {})
		var victory_text := str(bdata.get("victory_ru" if is_ru else "victory_en", ""))
		if victory_text != "":
			var victory_card := PanelContainer.new()
			victory_card.add_theme_stylebox_override("panel", UITheme.glass_card_style(UITheme.GOLD, 14, false))
			vbox.add_child(victory_card)
			var victory_lbl := UITheme.label(victory_text, 15, Color(1.0, 0.93, 0.74, 0.96))
			victory_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			victory_lbl.custom_minimum_size = Vector2(520, 0)
			victory_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			victory_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			victory_card.add_child(victory_lbl)
	var deaths := int(stats.get("deaths", 0))
	var stars := 3 if deaths == 0 else (2 if deaths <= 1 else 1)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 14)
	for si in range(3):
		var star_lbl := UITheme.label("★" if (3 - si) <= stars else "☆", 34, UITheme.GOLD if (3 - si) <= stars else Color(0.46, 0.55, 0.78, 0.55))
		star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star_row.add_child(star_lbl)
	vbox.add_child(star_row)
	var cols_found := int(stats.get("collectibles_found", 0))
	var cols_total := int(stats.get("collectibles_total", 0))
	var time_s := float(stats.get("time", 0.0))
	var mins := int(time_s / 60.0)
	var secs := int(time_s) % 60
	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", UITheme.glass_card_style(UITheme.ACCENT_VIOLET, 16, true))
	vbox.add_child(stats_card)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	stats_card.add_child(grid)
	_add_stat(grid, GameState.txt("Время", "Time"), "%02d:%02d" % [mins, secs], UITheme.TEXT_WHITE)
	_add_stat(grid, GameState.txt("Находки", "Collectibles"), "%d / %d" % [cols_found, cols_total], UITheme.ACCENT_CYAN)
	_add_stat(grid, GameState.txt("Свайпов гравитации", "Gravity swipes"), "%d" % int(stats.get("swipes", 0)), Color(0.80, 0.68, 1.0, 0.98))
	if bool(stats.get("secret_unlocked", false)):
		var secret_lbl := UITheme.label(GameState.txt("Открыта секретная комната!", "A secret room is unlocked!"), 17, UITheme.ACCENT_CYAN)
		secret_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(secret_lbl)
	var row := _button_row(vbox)
	var replay := _button(GameState.txt("Повторить", "Replay"))
	row.add_child(replay)
	replay.pressed.connect(_close_and_call.bind(layer, on_replay))
	if bool(stats.get("has_next", false)):
		var next := _button(GameState.txt("Далее", "Next"), true)
		row.add_child(next)
		next.pressed.connect(_close_and_call.bind(layer, on_next))
	var menu := _button(GameState.txt("В меню", "Menu"))
	row.add_child(menu)
	menu.pressed.connect(_close_and_call.bind(layer, on_menu))
	return layer

static func _boss_phase_strip(vbox: VBoxContainer, names: Array, max_phases: int, accent: Color) -> void:
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 6)
	vbox.add_child(strip)
	var total := clampi(max_phases, 1, 4)
	var cell_w := 120.0 if total >= 4 else 156.0
	for i in range(total):
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(cell_w, 0)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_current := i == 0
		var chip_bg := Color(0.20, 0.10, 0.24, 0.88) if is_current else Color(0.05, 0.07, 0.16, 0.66)
		var chip_border := Color(accent.r, accent.g, accent.b, 0.92) if is_current else Color(0.42, 0.50, 0.74, 0.32)
		var cst := UITheme.style(chip_bg, chip_border, 10, 1)
		cst.content_margin_left = 6
		cst.content_margin_right = 6
		cst.content_margin_top = 4
		cst.content_margin_bottom = 5
		cst.shadow_size = 0
		chip.add_theme_stylebox_override("panel", cst)
		var chip_box := VBoxContainer.new()
		chip_box.add_theme_constant_override("separation", 0)
		chip.add_child(chip_box)
		var num := UITheme.label("%d" % (i + 1), 11, Color(1.0, 0.80, 0.58, 0.96) if is_current else Color(0.58, 0.68, 0.88, 0.72))
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_box.add_child(num)
		var pname := ""
		if i < names.size():
			pname = str(names[i])
		var pl := UITheme.label(pname, 11, Color(0.96, 0.95, 1.0, 0.96) if is_current else Color(0.70, 0.78, 0.94, 0.80))
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pl.custom_minimum_size = Vector2(cell_w - 10.0, 0)
		chip_box.add_child(pl)
		strip.add_child(chip)

static func boss_intro(parent: Node, level: Dictionary, on_start: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, 0.86, UITheme.ACCENT_VIOLET, 620.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	vbox.add_theme_constant_override("separation", 7)
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var boss: Dictionary = level.get("boss", {})
	var rec := GameState.get_record("boss_%d" % int(level.get("id", 20)))
	_tag(vbox, "GRAVION // БОСС", UITheme.DANGER)
	var name_lbl := UITheme.label(str(boss.get("name_ru" if is_ru else "name_en", "")), 28, Color(0.96, 0.93, 1.0, 0.99))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_lbl)
	var arena_text := str(boss.get("arena_ru" if is_ru else "arena_en", ""))
	if arena_text != "":
		var arena_lbl := UITheme.label(GameState.txt("Арена: ", "Arena: ") + arena_text, 12, Color(0.68, 0.82, 0.98, 0.84))
		arena_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arena_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(arena_lbl)
	_accent_line(vbox, UITheme.ACCENT_VIOLET)
	var desc_text := str(rec.get("text_ru" if is_ru else "text_en", ""))
	if desc_text != "":
		var desc_card := PanelContainer.new()
		desc_card.add_theme_stylebox_override("panel", _soft_card_style(UITheme.ACCENT_VIOLET, 12))
		vbox.add_child(desc_card)
		var desc_lbl := UITheme.label(desc_text, 13, Color(0.80, 0.88, 1.0, 0.93))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.custom_minimum_size = Vector2(480, 0)
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_card.add_child(desc_lbl)
	var max_phases := int(boss.get("phases", 3))
	_boss_phase_strip(vbox, boss.get("phase_names_ru" if is_ru else "phase_names_en", []), max_phases, UITheme.ACCENT_VIOLET)
	var mech_card := PanelContainer.new()
	mech_card.add_theme_stylebox_override("panel", _soft_card_style(UITheme.ACCENT_VIOLET, 12))
	vbox.add_child(mech_card)
	var mech_box := VBoxContainer.new()
	mech_box.add_theme_constant_override("separation", 4)
	mech_card.add_child(mech_box)
	var mech_text := str(boss.get("mechanic_ru" if is_ru else "mechanic_en", ""))
	if mech_text != "":
		var mech_lbl := UITheme.label(GameState.txt("Механика: ", "Mechanic: ") + mech_text, 13, Color(0.88, 0.92, 1.0, 0.96))
		mech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mech_lbl.custom_minimum_size = Vector2(480, 0)
		mech_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mech_box.add_child(mech_lbl)
	var goal_text := str(boss.get("goal_ru" if is_ru else "goal_en", ""))
	if goal_text != "":
		var goal_lbl := UITheme.label(GameState.txt("Цель: ", "Goal: ") + goal_text, 13, Color(1.0, 0.88, 0.64, 0.96))
		goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		goal_lbl.custom_minimum_size = Vector2(480, 0)
		goal_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mech_box.add_child(goal_lbl)
	var hint_card := PanelContainer.new()
	hint_card.add_theme_stylebox_override("panel", _soft_card_style(UITheme.ACCENT_CYAN, 12))
	vbox.add_child(hint_card)
	var tactic_text := str(boss.get("tactic_ru" if is_ru else "tactic_en", ""))
	if tactic_text == "":
		tactic_text = GameState.txt(
			"Цель: коснитесь всех энергетических ядер босса, уклоняясь от атак, затем доберитесь до выхода.",
			"Goal: touch all boss energy cores while dodging attacks, then reach the exit.")
	var hint := UITheme.label(GameState.txt("Тактика: ", "Tactic: ") + tactic_text, 13, Color(0.86, 0.94, 1.0, 0.95))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(480, 0)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_card.add_child(hint)
	var row := _button_row(vbox)
	var start := _button(GameState.txt("Начать бой", "Start Battle"), true, "", "play")
	row.add_child(start)
	start.pressed.connect(_close_and_call.bind(layer, on_start))
	return layer

static func _record_meta(record: Dictionary, is_ru: bool) -> String:
	var rid := str(record.get("id", ""))
	var kind := str(record.get("kind", "record"))
	var world := 0
	if rid.begins_with("world_"):
		var parts := rid.split("_")
		if parts.size() >= 2 and str(parts[1]).is_valid_int():
			world = int(parts[1])
	elif rid.begins_with("boss_"):
		var bnum := rid.replace("boss_", "")
		if bnum.is_valid_int():
			world = clampi(int((int(bnum) - 1) / 30) + 1, 1, 5)
	elif rid.begins_with("secret_"):
		var snum := rid.replace("secret_", "")
		if snum.is_valid_int():
			world = clampi(int((int(snum) - 1) / 3) + 1, 1, 5)
	elif rid.begins_with("rec_"):
		var rnum := rid.replace("rec_", "")
		if rnum.is_valid_int():
			world = (int(rnum) % 5) + 1
	var sector := GameState.txt("ЯДРО СТАНЦИИ", "STATION CORE")
	if world > 0:
		sector = GameState.txt("СЕКТОР %02d" % world, "SECTOR %02d" % world)
	var hv := absi(rid.hash())
	var day := 3 + hv % 25
	var month := 1 + int(hv / 7) % 12
	var date := "%02d.%02d.2087" % [day, month]
	var auth_ru := {"intro": "СИСТЕМА GRAVION", "final": "ЯДРО СТАНЦИИ", "record": "АРХИВ СТАНЦИИ", "boss": "ПОЛЕВОЙ ОТЧЁТ", "secret": "НЕИЗВЕСТНЫЙ КАНАЛ"}
	var auth_en := {"intro": "GRAVION SYSTEM", "final": "STATION CORE", "record": "STATION ARCHIVE", "boss": "FIELD REPORT", "secret": "UNKNOWN CHANNEL"}
	var author: String = str(auth_ru.get(kind, "АРХИВ СТАНЦИИ")) if is_ru else str(auth_en.get(kind, "STATION ARCHIVE"))
	return sector + "  ·  " + date + "  ·  " + author

static func story_popup(parent: Node, record: Dictionary, on_close: Callable, already_viewed := false) -> CanvasLayer:
	var ui := _make_layer(parent, 0.78, UITheme.ACCENT_VIOLET, 600.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	vbox.add_theme_constant_override("separation", 10)
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	_tag(vbox, GameState.txt("ДАТАПАД // ЗАПИСЬ СТАНЦИИ", "DATAPAD // STATION LOG"), UITheme.ACCENT_CYAN)
	_title(vbox, str(record.get("title_ru" if is_ru else "title_en", "")), UITheme.ACCENT_VIOLET)
	# metadata + audio-visualization strip
	var meta_card := PanelContainer.new()
	meta_card.add_theme_stylebox_override("panel", _soft_card_style(UITheme.ACCENT_CYAN, 11))
	vbox.add_child(meta_card)
	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 4)
	meta_card.add_child(mbox)
	var meta_lbl := UITheme.label(_record_meta(record, is_ru), 11, Color(0.82, 0.94, 1.0, 0.86))
	meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	meta_lbl.clip_text = true
	mbox.add_child(meta_lbl)
	var wave := WaveStrip.new()
	wave.accent = UITheme.ACCENT_VIOLET
	wave.accent2 = UITheme.ACCENT_CYAN
	wave.custom_minimum_size = Vector2(0, 26)
	wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mbox.add_child(wave)
	# terminal screen body
	var screen := PanelContainer.new()
	var sst := _soft_card_style(Color(0.32, 0.44, 0.74), 12)
	sst.bg_color = Color(0.016, 0.024, 0.062, 0.78)
	sst.content_margin_left = 18
	sst.content_margin_right = 18
	sst.content_margin_top = 13
	sst.content_margin_bottom = 13
	screen.add_theme_stylebox_override("panel", sst)
	vbox.add_child(screen)
	var body_lbl := UITheme.label(str(record.get("text_ru" if is_ru else "text_en", "")), 17, Color(0.88, 0.93, 1.0, 0.95))
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.custom_minimum_size = Vector2(472, 0)
	body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.add_child(body_lbl)
	# footer status row
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 8)
	vbox.add_child(info_row)
	var kind := str(record.get("kind", "record"))
	var kind_ru := {"intro": "Пробуждение", "final": "Финал", "record": "Запись", "boss": "После босса", "secret": "Секрет"}
	var kind_en := {"intro": "Awakening", "final": "Finale", "record": "Log", "boss": "Post-boss", "secret": "Secret"}
	var kind_txt: String = str(kind_ru.get(kind, kind)) if is_ru else str(kind_en.get(kind, kind.capitalize()))
	var kind_lbl := UITheme.label("◈ " + kind_txt.to_upper(), 10, Color(0.80, 0.94, 1.0, 0.82))
	kind_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(kind_lbl)
	var status_txt := ("✓ " + GameState.txt("ПРОЧИТАНО", "VIEWED")) if already_viewed else ("◈ " + GameState.txt("НОВАЯ ЗАПИСЬ", "NEW LOG"))
	var status_lbl := UITheme.label(status_txt, 10, Color(0.52, 0.95, 0.78, 0.94) if already_viewed else Color(0.82, 0.94, 1.0, 0.90))
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_row.add_child(status_lbl)
	var row := _button_row(vbox)
	var close := _button(GameState.txt("Закрыть", "Close"), true)
	row.add_child(close)
	if already_viewed:
		var skip := _button(GameState.txt("Пропустить", "Skip"))
		row.add_child(skip)
		skip.pressed.connect(_close_and_call.bind(layer, on_close))
	close.pressed.connect(_close_and_call.bind(layer, on_close))
	return layer

static func final_choice(parent: Node, on_choice: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, 0.90, UITheme.ACCENT_VIOLET, 620.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_tag(vbox, "GRAVION // ФИНАЛЬНЫЙ ВЫБОР", UITheme.GOLD)
	_title(vbox, GameState.txt("Ядро ИИ в ваших руках", "The AI Core Is Yours"), UITheme.ACCENT_VIOLET)
	_body(vbox, GameState.txt(
		"Центральный ИИ отключён от систем станции. Последний импульс ещё теплится в ядре: можно погасить его навсегда или сохранить — и услышать, что скажет станция.",
		"The central AI is cut off from the station systems. A last pulse still glows in the core: you can extinguish it forever or preserve it - and hear what the station has to say."),
		16, Color(0.84, 0.92, 1.0, 0.94), 544.0)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.glass_card_style(UITheme.ACCENT_CYAN, 14, false))
	vbox.add_child(card)
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 10)
	card.add_child(options)
	var disable := _button(GameState.txt("Отключить ИИ навсегда", "Shut the AI down forever"), true)
	var preserve := _button(GameState.txt("Сохранить ядро ИИ", "Preserve the AI core"))
	options.add_child(disable)
	options.add_child(preserve)
	disable.pressed.connect(func() -> void: _close_and_call(layer, func() -> void: on_choice.call("disable")))
	preserve.pressed.connect(func() -> void: _close_and_call(layer, func() -> void: on_choice.call("preserve")))
	return layer

static func ending(parent: Node, on_close: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, 0.94, UITheme.ACCENT_VIOLET, 620.0)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	var rec := GameState.get_record("final")
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	_tag(vbox, "GRAVION // ФИНАЛ", UITheme.ACCENT_CYAN)
	_title(vbox, str(rec.get("title_ru" if is_ru else "title_en", "Тишина ядра")), UITheme.ACCENT_VIOLET)
	_body(vbox, str(rec.get("text_ru" if is_ru else "text_en", "")), 16, Color(0.90, 0.95, 1.0, 0.96), 544.0)
	var choice := str(GameState.progress.get("final_choice", "disable"))
	var choice_key := "choice_preserve_ru" if (choice == "preserve" and is_ru) else ("choice_preserve_en" if choice == "preserve" else ("choice_disable_ru" if is_ru else "choice_disable_en"))
	var choice_text := str(rec.get(choice_key, ""))
	if choice_text != "":
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.glass_card_style(UITheme.GOLD, 14, false))
		vbox.add_child(card)
		var cl := UITheme.label(choice_text, 15, Color(1.0, 0.93, 0.74, 0.96))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.custom_minimum_size = Vector2(520, 0)
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(cl)
	var hook := str(rec.get("hook_ru" if is_ru else "hook_en", ""))
	if hook != "":
		var hook_lbl := UITheme.label(hook, 13, Color(0.86, 0.72, 1.0, 0.90))
		hook_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hook_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(hook_lbl)
	var row := _button_row(vbox)
	var close := _button(GameState.txt("В главное меню", "To Main Menu"), true)
	row.add_child(close)
	close.pressed.connect(_close_and_call.bind(layer, on_close))
	return layer


class WaveStrip:
	extends Control
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, 26.0)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 60.0 or h < 12.0:
			return
		var font := ThemeDB.fallback_font
		var cy := h * 0.5
		var pc := Vector2(13.0, cy)
		draw_circle(pc, 10.0, Color(accent2.r, accent2.g, accent2.b, 0.16))
		draw_arc(pc, 9.2, 0.0, TAU, 22, Color(accent2.r, accent2.g, accent2.b, 0.78), 1.5, false)
		draw_colored_polygon(PackedVector2Array([
			pc + Vector2(-3.0, -4.6), pc + Vector2(-3.0, 4.6), pc + Vector2(5.0, 0.0)
		]), Color(0.93, 0.99, 1.0, 0.96))
		var hs := [5.0, 11.0, 7.0, 15.0, 9.0, 13.0, 6.0, 12.0, 8.0, 14.0, 6.0, 9.0, 5.0]
		var n := 18
		var bx := 32.0
		var gap := clampf((w - 190.0) / float(n), 4.2, 7.0)
		for i in range(n):
			if bx + 2.0 >= w - 138.0:
				break
			var bh: float = float(hs[i % hs.size()])
			var t := float(i) / float(n - 1)
			var col := accent.lerp(accent2, t)
			draw_line(Vector2(bx, cy - bh * 0.5), Vector2(bx, cy + bh * 0.5), Color(col.r, col.g, col.b, 0.78), 2.2, false)
			bx += gap
		draw_string(font, Vector2(maxf(w - 132.0, bx + 8.0), cy + 4.0), GameState.txt("АУДИОАРХИВ", "AUDIO ARCHIVE"), HORIZONTAL_ALIGNMENT_RIGHT, 124.0, 9, Color(0.62, 0.76, 0.96, 0.62))
