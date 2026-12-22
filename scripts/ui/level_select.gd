extends Control
## Level select: 5 worlds x 30 levels + 15 secret rooms + 10 trials.

var main: Node
var _world := 1
var _mode := "main"
var _grid: GridContainer
var _scroll: ScrollContainer
var _world_btns: Array[Button] = []
var _mode_btns: Array[Button] = []
var _title: Label
var _stats_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_world = clampi(((int(GameState.progress.get("unlocked_main", 1)) - 1) / 30) + 1, 1, 5)
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_rebuild()

func _build() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(40, 22)
	top.size = Vector2(1200, 58)
	top.add_theme_constant_override("separation", 10)
	add_child(top)
	var back := Button.new()
	back.text = "←"
	back.custom_minimum_size = Vector2(58, 50)
	UITheme.apply_button(back, false)
	back.pressed.connect(func() -> void: main.show_menu())
	top.add_child(back)
	_title = UITheme.label(GameState.txt("Выбор уровней", "Level Select"), 30, UITheme.TEXT_LIGHT)
	_title.custom_minimum_size = Vector2(260, 0)
	top.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_mode_btns.clear()
	for spec in [["main", "Основные", "Main"], ["secrets", "Секреты", "Secrets"], ["trials", "Испытания", "Trials"]]:
		var b := Button.new()
		b.text = GameState.txt(str(spec[1]), str(spec[2]))
		b.custom_minimum_size = Vector2(130, 46)
		UITheme.apply_button(b, false)
		b.set_meta("mode", str(spec[0]))
		b.pressed.connect(_set_mode.bind(str(spec[0])))
		top.add_child(b)
		_mode_btns.append(b)
	var worlds_row := HBoxContainer.new()
	worlds_row.position = Vector2(40, 88)
	worlds_row.size = Vector2(1200, 46)
	worlds_row.add_theme_constant_override("separation", 8)
	add_child(worlds_row)
	_world_btns.clear()
	for w in range(1, 6):
		var wb := Button.new()
		var nm := ""
		if GameState.world_data.size() >= w:
			nm = str(GameState.world_data[w - 1].get("name_ru" if str(GameState.settings.get("language", "ru")) == "ru" else "name_en", ""))
		wb.text = "%d. %s" % [w, nm]
		wb.custom_minimum_size = Vector2(170, 42)
		UITheme.apply_button(wb, false)
		wb.add_theme_font_size_override("font_size", 13)
		wb.pressed.connect(_set_world.bind(w))
		worlds_row.add_child(wb)
		_world_btns.append(wb)
	_stats_lbl = UITheme.label("", 16, UITheme.TEXT_MUTED)
	worlds_row.add_child(_stats_lbl)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UITheme.light_panel_style())
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	var panel := get_node_or_null("Panel")
	if panel != null:
		panel.position = Vector2(40, 146)
		panel.size = Vector2(vp.x - 80, vp.y - 170)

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
		c.queue_free()
	for i in range(_world_btns.size()):
		_world_btns[i].modulate = Color(1, 1, 1, 1) if (_mode == "main" and i + 1 == _world) else Color(0.85, 0.88, 0.96, 0.85)
		_world_btns[i].disabled = _mode != "main"
	for i in range(_mode_btns.size()):
		var mode_value := ""
		if _mode_btns[i].has_meta("mode"):
			mode_value = str(_mode_btns[i].get_meta("mode"))
		var active := mode_value == _mode
		UITheme.apply_button(_mode_btns[i], active)
	if _mode == "main":
		_fill_main()
	elif _mode == "secrets":
		_fill_secrets()
	else:
		_fill_trials()

func _fill_main() -> void:
	_grid.columns = 6
	var wdata := GameState.load_json("res://levels/world_%02d.json" % _world)
	var levels: Array = wdata.get("levels", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var done := 0
	for lvl in levels:
		var id := int(lvl.get("id", 0))
		var unlocked := GameState.is_level_unlocked(id)
		var prog := GameState.level_progress(id)
		var completed := bool(prog.get("completed", false))
		if completed:
			done += 1
		var total_cols: int = lvl.get("collectibles", []).size()
		var found_cols: int = prog.get("collectibles", []).size()
		var b := Button.new()
		b.custom_minimum_size = Vector2(178, 88)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := str(lvl.get("name_ru" if is_ru else "name_en", ""))
		if not unlocked:
			b.text = "%d\n— %s —" % [id, GameState.txt("закрыто", "locked")]
		else:
			var tag := ""
			if lvl.has("boss"):
				tag = "  ★BOSS★"
			var status := GameState.txt("✓ Пройден", "✓ Complete") if completed else GameState.txt("Открыт", "Open")
			var col_txt := "  ◆%d/%d" % [found_cols, total_cols] if total_cols > 0 else ""
			b.text = "%d%s\n%s\n%s%s" % [id, tag, nm, status, col_txt]
			b.add_theme_font_size_override("font_size", 13)
		UITheme.apply_button(b, completed)
		b.disabled = not unlocked
		b.pressed.connect(func() -> void: main.show_gameplay(id))
		_grid.add_child(b)
	_stats_lbl.text = GameState.txt("Пройдено: %d / 30" % done, "Completed: %d / 30" % done)

func _fill_secrets() -> void:
	_grid.columns = 5
	var data: Array = GameState.load_json("res://levels/secrets.json").get("secrets", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var unlocked_count := 0
	for lvl in data:
		var sid := str(lvl.get("id", ""))
		var unlocked := GameState.is_level_unlocked(sid)
		if unlocked:
			unlocked_count += 1
		var completed := GameState.is_level_completed(sid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(218, 96)
		if unlocked:
			var nm := str(lvl.get("name_ru" if is_ru else "name_en", sid))
			b.text = "%s\n%s%s" % [sid.replace("secret_", "№"), nm, GameState.txt("\n✓ Пройдена", "\n✓ Complete") if completed else ""]
		else:
			b.text = "???\n%s" % GameState.txt("Секрет не обнаружен", "Secret undiscovered")
		UITheme.apply_button(b, completed)
		b.disabled = not unlocked
		b.pressed.connect(func() -> void: main.show_gameplay(sid))
		_grid.add_child(b)
	_stats_lbl.text = GameState.txt("Секреты открыто: %d / 15" % unlocked_count, "Secrets unlocked: %d / 15" % unlocked_count)

func _fill_trials() -> void:
	_grid.columns = 5
	var data: Array = GameState.load_json("res://levels/trials.json").get("trials", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var unlocked_count := 0
	for lvl in data:
		var tid := str(lvl.get("id", ""))
		var unlocked := GameState.is_level_unlocked(tid)
		if unlocked:
			unlocked_count += 1
		var completed := GameState.is_level_completed(tid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(218, 110)
		if unlocked:
			var nm := str(lvl.get("name_ru" if is_ru else lvl.get("name_en", tid)))
			var trial = lvl.get("trial", {})
			var kind_txt := ""
			if trial is Dictionary:
				if str(trial.get("kind", "")) == "swipe_limit":
					kind_txt = GameState.txt("Лимит свайпов: %d" % int(trial.get("value", 0)), "Swipe limit: %d" % int(trial.get("value", 0)))
				else:
					kind_txt = GameState.txt("Лимит времени: %d c" % int(trial.get("value", 0)), "Time limit: %d s" % int(trial.get("value", 0)))
			b.text = "%s\n%s\n%s" % [nm, kind_txt, GameState.txt("✓ Пройдено", "✓ Complete") if completed else GameState.txt("Открыто", "Open")]
		else:
			var req := str(lvl.get("unlocked_by", "")).replace("boss_", "")
			b.text = "???\n%s %s" % [GameState.txt("Открывается после босса", "Unlocks after boss"), req]
		UITheme.apply_button(b, completed)
		b.disabled = not unlocked
		b.pressed.connect(func() -> void: main.show_gameplay(tid))
		_grid.add_child(b)
	_stats_lbl.text = GameState.txt("Испытания открыто: %d / 10" % unlocked_count, "Trials unlocked: %d / 10" % unlocked_count)

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	for i in range(10):
		var k := float(i) / 9.0
		var c := Color("#f4f7ff").lerp(Color("#e3e9ff"), k)
		draw_rect(Rect2(0, vp.y * k, vp.x, vp.y / 9.0 + 1.0), c)
	var pal: Dictionary = UITheme.WORLD_DEFAULT
	if GameState.world_data.size() >= _world:
		pal = GameState.world_data[_world - 1].get("palette", UITheme.WORLD_DEFAULT)
	var accent := UITheme.col(pal, "accent")
	draw_circle(Vector2(vp.x - 120, 60), 220.0, Color(accent.r, accent.g, accent.b, 0.08))
	draw_circle(Vector2(80, vp.y - 40), 180.0, Color(0.22, 0.48, 1.0, 0.06))
