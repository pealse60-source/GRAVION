class_name Overlays
extends RefCounted
## Modal overlays: pause, results, boss intro, story records, final ending, confirms.

static func _make_layer(parent: Node, dim := Color(0.02, 0.03, 0.10, 0.72)) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var dimmer := ColorRect.new()
	dimmer.color = dim
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dimmer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.light_panel_style())
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)
	return {"layer": layer, "vbox": vbox, "panel": panel}

static func _close(layer: CanvasLayer) -> void:
	if is_instance_valid(layer):
		layer.queue_free()

static func _close_and_call(layer: CanvasLayer, cb: Callable) -> void:
	_close(layer)
	if cb.is_valid():
		cb.call()

static func _title(vbox: VBoxContainer, text: String) -> Label:
	var l := UITheme.label(text, 30, UITheme.TEXT_LIGHT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(l)
	return l

static func _body(vbox: VBoxContainer, text: String, size := 18) -> Label:
	var l := UITheme.label(text, size, UITheme.TEXT_LIGHT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vbox.add_child(l)
	return l

static func _button_row(vbox: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)
	return row

static func _button(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 46)
	UITheme.apply_button(b, primary)
	return b

static func confirm(parent: Node, title: String, text: String, on_yes: Callable, yes_text := "", no_text := "") -> CanvasLayer:
	var ui := _make_layer(parent)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_title(vbox, title)
	_body(vbox, text)
	var row := _button_row(vbox)
	var yes := _button(yes_text if yes_text != "" else GameState.txt("Подтвердить", "Confirm"), true)
	var no := _button(no_text if no_text != "" else GameState.txt("Отмена", "Cancel"))
	row.add_child(no)
	row.add_child(yes)
	no.pressed.connect(_close.bind(layer))
	yes.pressed.connect(_close_and_call.bind(layer, on_yes))
	return layer

static func failure(parent: Node, text: String, on_retry: Callable, on_menu: Callable) -> CanvasLayer:
	var ui := _make_layer(parent)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_title(vbox, GameState.txt("Сбой системы", "System Failure"))
	_body(vbox, text)
	var row := _button_row(vbox)
	var retry := _button(GameState.txt("Перезапуск", "Retry"), true)
	var menu := _button(GameState.txt("В меню", "Menu"))
	row.add_child(menu)
	row.add_child(retry)
	retry.pressed.connect(_close_and_call.bind(layer, on_retry))
	menu.pressed.connect(_close_and_call.bind(layer, on_menu))
	return layer

static func pause_menu(parent: Node, on_resume: Callable, on_restart: Callable, on_menu: Callable) -> CanvasLayer:
	var ui := _make_layer(parent)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	_title(vbox, GameState.txt("Пауза", "Paused"))
	_body(vbox, GameState.txt("Гравитация ждёт. Выберите действие.", "Gravity waits. Choose an action."), 17)
	var resume := _button(GameState.txt("Продолжить", "Resume"), true)
	var restart := _button(GameState.txt("Заново", "Restart"))
	var menu := _button(GameState.txt("В меню", "Main Menu"))
	for b in [resume, restart, menu]:
		b.custom_minimum_size = Vector2(360, 48)
		vbox.add_child(b)
	resume.pressed.connect(_close_and_call.bind(layer, on_resume))
	restart.pressed.connect(_close_and_call.bind(layer, on_restart))
	menu.pressed.connect(_close_and_call.bind(layer, on_menu))
	return layer

static func results(parent: Node, level: Dictionary, stats: Dictionary, on_next: Callable, on_replay: Callable, on_menu: Callable) -> CanvasLayer:
	var ui := _make_layer(parent)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	_title(vbox, GameState.txt("Уровень пройден!", "Level Complete!"))
	var name_label := UITheme.label(str(level.get("name_ru" if is_ru else "name_en", "")), 20, UITheme.TEXT_MUTED)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_label)
	var deaths := int(stats.get("deaths", 0))
	var stars := 3 if deaths == 0 else (2 if deaths <= 1 else 1)
	var stars_label := UITheme.label("★ ★ ★".substr(0, stars * 2 - 1) if stars > 0 else "★", 32, UITheme.GOLD)
	stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(stars_label)
	var cols_found := int(stats.get("collectibles_found", 0))
	var cols_total := int(stats.get("collectibles_total", 0))
	var time_s := float(stats.get("time", 0.0))
	var mins := int(time_s) / 60
	var secs := int(time_s) % 60
	var info := "%s  %02d:%02d\n%s  %d / %d\n%s  %d" % [
		GameState.txt("Время:", "Time:"), mins, secs,
		GameState.txt("Находки:", "Collectibles:"), cols_found, cols_total,
		GameState.txt("Свайпов гравитации:", "Gravity swipes:"), int(stats.get("swipes", 0))
	]
	var body := _body(vbox, info, 19)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if bool(stats.get("secret_unlocked", false)):
		var secret_lbl := UITheme.label(GameState.txt("Открыта секретная комната!", "A secret room is unlocked!"), 18, UITheme.ACCENT_VIOLET)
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

static func boss_intro(parent: Node, level: Dictionary, on_start: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, Color(0.04, 0.02, 0.10, 0.86))
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var boss: Dictionary = level.get("boss", {})
	var rec := GameState.get_record("boss_%d" % int(level.get("id", 20)))
	_title(vbox, GameState.txt("БОСС", "BOSS"))
	var name_lbl := UITheme.label(str(boss.get("name_ru" if is_ru else "name_en", "")), 34, UITheme.TEXT_LIGHT)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_lbl)
	var desc := UITheme.label(str(rec.get("text_ru" if is_ru else "text_en", "")), 17, UITheme.TEXT_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(520, 0)
	vbox.add_child(desc)
	var hint := UITheme.label(GameState.txt(
		"Цель: коснитесь всех энергетических ядер босса, уклоняясь от атак, затем доберитесь до выхода.",
		"Goal: touch all boss energy cores while dodging attacks, then reach the exit."), 17, UITheme.TEXT_LIGHT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(520, 0)
	vbox.add_child(hint)
	var row := _button_row(vbox)
	var start := _button(GameState.txt("Начать бой", "Start Battle"), true)
	row.add_child(start)
	start.pressed.connect(_close_and_call.bind(layer, on_start))
	return layer

static func story_popup(parent: Node, record: Dictionary, on_close: Callable, already_viewed := false) -> CanvasLayer:
	var ui := _make_layer(parent)
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var kind_label := UITheme.label(GameState.txt("ЗАПИСЬ СТАНЦИИ", "STATION LOG"), 14, UITheme.TEXT_MUTED)
	kind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(kind_label)
	_title(vbox, str(record.get("title_ru" if is_ru else "title_en", "")))
	_body(vbox, str(record.get("text_ru" if is_ru else "text_en", "")), 18)
	var row := _button_row(vbox)
	var close := _button(GameState.txt("Закрыть", "Close"), true)
	row.add_child(close)
	if already_viewed:
		var skip := _button(GameState.txt("Пропустить", "Skip"))
		row.add_child(skip)
		skip.pressed.connect(_close_and_call.bind(layer, on_close))
	close.pressed.connect(_close_and_call.bind(layer, on_close))
	return layer

static func ending(parent: Node, on_close: Callable) -> CanvasLayer:
	var ui := _make_layer(parent, Color(0.0, 0.0, 0.0, 0.95))
	var layer: CanvasLayer = ui["layer"]
	var vbox: VBoxContainer = ui["vbox"]
	ui["panel"].add_theme_stylebox_override("panel", UITheme.style(Color(0.03, 0.04, 0.09, 0.96), Color(0.6, 0.55, 1.0, 0.5), 18, 2))
	var rec := GameState.get_record("final")
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	_title(vbox, str(rec.get("title_ru" if is_ru else "title_en", "Тишина ядра")))
	var l := UITheme.label(str(rec.get("text_ru" if is_ru else "text_en", "")), 18, UITheme.TEXT_WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	vbox.add_child(l)
	var row := _button_row(vbox)
	var close := _button(GameState.txt("В главное меню", "To Main Menu"), true)
	row.add_child(close)
	close.pressed.connect(_close_and_call.bind(layer, on_close))
	return layer
