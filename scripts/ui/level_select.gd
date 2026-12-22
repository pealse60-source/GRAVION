extends Control
## Level select: 5 worlds x 30 levels + 15 secret rooms + 10 trials.
## Dark glass sci-fi cards in the cold blue/violet/cyan palette.

var main: Node
var _world := 1
var _mode := "main"
var _grid: GridContainer
var _scroll: ScrollContainer
var _world_btns: Array[NeonButton] = []
var _mode_btns: Array[NeonButton] = []
var _title: Label
var _stats_lbl: Label
var _header: HBoxContainer
var _worlds_row: HBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_world = clampi(int((int(GameState.progress.get("unlocked_main", 1)) - 1) / 30.0) + 1, 1, 5)
	_build()
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	_rebuild()
	UITheme.fade_in(_header, 0.0, 0.24)
	UITheme.fade_in(_worlds_row, 0.05, 0.24)

func _build() -> void:
	var bg := UIBackdrop.new()
	bg.accent = UITheme.ACCENT_VIOLET
	bg.accent2 = UITheme.ACCENT_CYAN
	add_child(bg)

	_header = HBoxContainer.new()
	_header.position = Vector2(40, 22)
	_header.size = Vector2(1200, 58)
	_header.add_theme_constant_override("separation", 10)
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
	_title = UITheme.label(GameState.txt("Выбор уровней", "Level Select"), 34, UITheme.TEXT_WHITE)
	_title.custom_minimum_size = Vector2(240, 0)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(_title)
	_mode_btns.clear()
	for spec in [["main", "Основные", "Main"], ["secrets", "Секреты", "Secrets"], ["trials", "Испытания", "Trials"]]:
		var b := NeonButton.new()
		b.label_text = GameState.txt(str(spec[1]), str(spec[2]))
		b.variant = "glass"
		b.font_size = 17
		b.accent = UITheme.ACCENT_VIOLET
		b.accent2 = UITheme.ACCENT_CYAN
		b.custom_minimum_size = Vector2(142, 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("mode", str(spec[0]))
		b.pressed.connect(_set_mode.bind(str(spec[0])))
		_header.add_child(b)
		_mode_btns.append(b)

	_worlds_row = HBoxContainer.new()
	_worlds_row.position = Vector2(40, 90)
	_worlds_row.size = Vector2(1200, 46)
	_worlds_row.add_theme_constant_override("separation", 8)
	add_child(_worlds_row)
	_world_btns.clear()
	for w in range(1, 6):
		var wb := NeonButton.new()
		var nm := ""
		if GameState.world_data.size() >= w:
			nm = str(GameState.world_data[w - 1].get("name_ru" if str(GameState.settings.get("language", "ru")) == "ru" else "name_en", ""))
		wb.label_text = "%d. %s" % [w, nm]
		wb.variant = "glass"
		wb.font_size = 14
		wb.accent = UITheme.ACCENT_VIOLET
		wb.accent2 = UITheme.ACCENT_CYAN
		wb.custom_minimum_size = Vector2(158, 42)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wb.pressed.connect(_set_world.bind(w))
		_worlds_row.add_child(wb)
		_world_btns.append(wb)
	_stats_lbl = UITheme.label("", 15, Color(0.72, 0.90, 1.0, 0.92))
	_stats_lbl.custom_minimum_size = Vector2(230, 0)
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_worlds_row.add_child(_stats_lbl)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UITheme.glass_panel_style(UITheme.ACCENT_VIOLET, 22))
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	_scroll = ScrollContainer.new()
	UITheme.style_scroll(_scroll, UITheme.ACCENT_CYAN)
	margin.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	UITheme.fade_in(panel, 0.08, 0.28)

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	if _header != null:
		_header.position = Vector2(40, 22)
		_header.size = Vector2(vp.x - 80.0, 58.0)
	if _worlds_row != null:
		_worlds_row.position = Vector2(40, 90)
		_worlds_row.size = Vector2(vp.x - 80.0, 46.0)
	var panel := get_node_or_null("Panel")
	if panel != null:
		panel.position = Vector2(40, 148)
		panel.size = Vector2(vp.x - 80.0, vp.y - 172.0)

func _set_mode(m: String) -> void:
	_mode = m
	_rebuild()

func _set_world(w: int) -> void:
	_world = w
	_mode = "main"
	_rebuild()

func _rebuild() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for i in range(_world_btns.size()):
		var wb: NeonButton = _world_btns[i]
		var active_world := _mode == "main" and i + 1 == _world
		wb.set_variant("primary" if active_world else "glass")
		wb.disabled = _mode != "main"
		wb.queue_redraw()
	for i in range(_mode_btns.size()):
		var mode_value := ""
		if _mode_btns[i].has_meta("mode"):
			mode_value = str(_mode_btns[i].get_meta("mode"))
		var active := mode_value == _mode
		_mode_btns[i].set_variant("primary" if active else "glass")
		_mode_btns[i].queue_redraw()
	if _mode == "main":
		_fill_main()
	elif _mode == "secrets":
		_fill_secrets()
	else:
		_fill_trials()

func _make_card(tag: String, title: String, lines: Array, completed: bool, boss: bool, locked: bool) -> NeonCard:
	var card := NeonCard.new()
	card.tag = tag
	card.title = title
	card.lines = lines
	card.completed = completed
	card.boss = boss
	card.locked = locked
	card.disabled = locked
	card.accent = UITheme.ACCENT_VIOLET
	card.accent2 = UITheme.ACCENT_CYAN
	return card

func _fill_main() -> void:
	_grid.columns = 6
	var wdata := GameState.load_json("res://levels/world_%02d.json" % _world)
	var levels: Array = wdata.get("levels", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var done := 0
	var idx := 0
	for lvl in levels:
		var id := int(lvl.get("id", 0))
		var unlocked := GameState.is_level_unlocked(id)
		var prog := GameState.level_progress(id)
		var completed := bool(prog.get("completed", false))
		if completed:
			done += 1
		var total_cols: int = lvl.get("collectibles", []).size()
		var found_cols: int = prog.get("collectibles", []).size()
		var nm := str(lvl.get("name_ru" if is_ru else "name_en", ""))
		var is_boss := bool(lvl.has("boss"))
		var card: NeonCard
		if not unlocked:
			card = _make_card("%d" % id, GameState.txt("Закрыто", "Locked"), [GameState.txt("Пройдите предыдущий", "Clear previous")], false, is_boss, true)
		else:
			var status := GameState.txt("✓ Пройден", "✓ Complete") if completed else GameState.txt("Открыт", "Open")
			var lines: Array = [status]
			if total_cols > 0:
				lines.append("◆ %d / %d" % [found_cols, total_cols])
			var tag_txt := ("★ %d" % id) if is_boss else ("%d" % id)
			card = _make_card(tag_txt, nm, lines, completed, is_boss, false)
		card.custom_minimum_size = Vector2(178, 108)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: main.show_gameplay(id))
		_grid.add_child(card)
		UITheme.fade_in(card, 0.02 + float(idx) * 0.012, 0.22)
		idx += 1
	_stats_lbl.text = GameState.txt("Пройдено: %d / 30" % done, "Completed: %d / 30" % done)

func _fill_secrets() -> void:
	_grid.columns = 5
	var data: Array = GameState.load_json("res://levels/secrets.json").get("secrets", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var unlocked_count := 0
	var idx := 0
	for lvl in data:
		var sid := str(lvl.get("id", ""))
		var unlocked := GameState.is_level_unlocked(sid)
		if unlocked:
			unlocked_count += 1
		var completed := GameState.is_level_completed(sid)
		var card: NeonCard
		if unlocked:
			var nm := str(lvl.get("name_ru" if is_ru else "name_en", sid))
			var lines: Array = [sid.replace("secret_", "№")]
			lines.append(GameState.txt("✓ Пройдена", "✓ Complete") if completed else GameState.txt("Открыта", "Open"))
			card = _make_card("", nm, lines, completed, false, false)
		else:
			card = _make_card("", "???", [GameState.txt("Секрет не обнаружен", "Secret undiscovered")], false, false, true)
		card.custom_minimum_size = Vector2(218, 112)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: main.show_gameplay(sid))
		_grid.add_child(card)
		UITheme.fade_in(card, 0.02 + float(idx) * 0.02, 0.22)
		idx += 1
	_stats_lbl.text = GameState.txt("Секреты открыто: %d / 15" % unlocked_count, "Secrets unlocked: %d / 15" % unlocked_count)

func _fill_trials() -> void:
	_grid.columns = 5
	var data: Array = GameState.load_json("res://levels/trials.json").get("trials", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var unlocked_count := 0
	var idx := 0
	for lvl in data:
		var tid := str(lvl.get("id", ""))
		var unlocked := GameState.is_level_unlocked(tid)
		if unlocked:
			unlocked_count += 1
		var completed := GameState.is_level_completed(tid)
		var card: NeonCard
		if unlocked:
			var nm := str(lvl.get("name_ru" if is_ru else lvl.get("name_en", tid)))
			var trial = lvl.get("trial", {})
			var kind_txt := ""
			if trial is Dictionary:
				if str(trial.get("kind", "")) == "swipe_limit":
					kind_txt = GameState.txt("Лимит свайпов: %d" % int(trial.get("value", 0)), "Swipe limit: %d" % int(trial.get("value", 0)))
				else:
					kind_txt = GameState.txt("Лимит времени: %d c" % int(trial.get("value", 0)), "Time limit: %d s" % int(trial.get("value", 0)))
			var lines: Array = [kind_txt]
			lines.append(GameState.txt("✓ Пройдено", "✓ Complete") if completed else GameState.txt("Открыто", "Open"))
			card = _make_card("", nm, lines, completed, false, false)
		else:
			var req := str(lvl.get("unlocked_by", "")).replace("boss_", "")
			card = _make_card("", "???", [GameState.txt("Открывается после босса", "Unlocks after boss"), req], false, false, true)
		card.custom_minimum_size = Vector2(218, 124)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: main.show_gameplay(tid))
		_grid.add_child(card)
		UITheme.fade_in(card, 0.02 + float(idx) * 0.02, 0.22)
		idx += 1
	_stats_lbl.text = GameState.txt("Испытания открыто: %d / 10" % unlocked_count, "Trials unlocked: %d / 10" % unlocked_count)
