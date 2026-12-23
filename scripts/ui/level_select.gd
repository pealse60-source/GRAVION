extends Control
## Level select: 5 worlds x 30 levels + 15 secret rooms + 10 trials.
## World-accent gradient header with progress bar and richer status cards.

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
var _world_header: WorldHeader
var _panel: PanelContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_world = clampi(int((int(GameState.progress.get("unlocked_main", 1)) - 1) / 30.0) + 1, 1, 5)
	_build()
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	_rebuild()
	UITheme.fade_in(_header, 0.0, 0.24)
	UITheme.fade_in(_world_header, 0.03, 0.24)
	UITheme.fade_in(_worlds_row, 0.06, 0.24)

func _world_palette(w: int) -> Dictionary:
	var wd: Array = GameState.world_data
	if w >= 1 and w <= wd.size():
		var p = wd[w - 1].get("palette", {})
		if p is Dictionary:
			return p
	return UITheme.WORLD_DEFAULT

func _build() -> void:
	var bg := UIBackdrop.new()
	bg.accent = UITheme.ACCENT_VIOLET
	bg.accent2 = UITheme.ACCENT_CYAN
	add_child(bg)

	_header = HBoxContainer.new()
	_header.position = Vector2(36, 16)
	_header.size = Vector2(1208, 56)
	_header.add_theme_constant_override("separation", 10)
	add_child(_header)
	var back := NeonButton.new()
	back.label_text = GameState.txt("Назад", "Back")
	back.icon_kind = "back"
	back.variant = "glass"
	back.font_size = 17
	back.accent = UITheme.ACCENT_VIOLET
	back.accent2 = UITheme.ACCENT_CYAN
	back.custom_minimum_size = Vector2(132, 48)
	back.pressed.connect(func() -> void: main.show_menu())
	_header.add_child(back)
	_title = UITheme.label(GameState.txt("Выбор уровней", "Level Select"), 32, UITheme.TEXT_WHITE)
	_title.custom_minimum_size = Vector2(220, 0)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(_title)
	_mode_btns.clear()
	for spec in [["main", "Основные", "Main"], ["secrets", "Секреты", "Secrets"], ["trials", "Испытания", "Trials"]]:
		var b := NeonButton.new()
		b.label_text = GameState.txt(str(spec[1]), str(spec[2]))
		b.variant = "glass"
		b.font_size = 16
		b.accent = UITheme.ACCENT_VIOLET
		b.accent2 = UITheme.ACCENT_CYAN
		b.custom_minimum_size = Vector2(138, 44)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_meta("mode", str(spec[0]))
		b.pressed.connect(_set_mode.bind(str(spec[0])))
		_header.add_child(b)
		_mode_btns.append(b)

	_world_header = WorldHeader.new()
	_world_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world_header)

	_worlds_row = HBoxContainer.new()
	_worlds_row.position = Vector2(36, 158)
	_worlds_row.size = Vector2(1208, 40)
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
		wb.font_size = 13
		var wp := _world_palette(w)
		wb.accent = UITheme.col(wp, "accent")
		wb.accent2 = UITheme.col(wp, "accent2")
		wb.custom_minimum_size = Vector2(146, 38)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wb.pressed.connect(_set_world.bind(w))
		_worlds_row.add_child(wb)
		_world_btns.append(wb)
	_stats_lbl = UITheme.label("", 14, Color(0.76, 0.92, 1.0, 0.95))
	_stats_lbl.custom_minimum_size = Vector2(176, 0)
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_worlds_row.add_child(_stats_lbl)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.add_theme_stylebox_override("panel", UITheme.glass_panel_style(UITheme.ACCENT_VIOLET, 22))
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)
	_scroll = ScrollContainer.new()
	UITheme.style_scroll(_scroll, UITheme.ACCENT_CYAN)
	margin.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	UITheme.fade_in(_panel, 0.08, 0.28)

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	if _header != null:
		_header.position = Vector2(36, 16)
		_header.size = Vector2(vp.x - 72.0, 56.0)
	if _world_header != null:
		_world_header.position = Vector2(36, 80)
		_world_header.size = Vector2(vp.x - 72.0, 70.0)
	if _worlds_row != null:
		_worlds_row.position = Vector2(36, 158)
		_worlds_row.size = Vector2(vp.x - 72.0, 40.0)
	if _panel != null:
		_panel.position = Vector2(36, 206)
		_panel.size = Vector2(vp.x - 72.0, maxf(180.0, vp.y - 230.0))
	if _grid != null:
		if _mode == "main":
			_grid.columns = _main_columns(maxf(300.0, vp.x - 120.0))
		else:
			_grid.columns = 4 if vp.x >= 860.0 else 3

func _main_columns(avail_w: float) -> int:
	# 6 columns at 1280+, fewer columns on compact 16:9 devices so cards never clip.
	if avail_w >= 1120.0:
		return 6
	if avail_w >= 940.0:
		return 5
	if avail_w >= 720.0:
		return 4
	return 3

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
	if _mode == "main":
		_grid.columns = _main_columns(maxf(300.0, get_viewport_rect().size.x - 120.0))
	else:
		_grid.columns = 4 if get_viewport_rect().size.x >= 860.0 else 3
	for i in range(_world_btns.size()):
		var wb: NeonButton = _world_btns[i]
		var active_world := _mode == "main" and i + 1 == _world
		var wp := _world_palette(i + 1)
		wb.accent = UITheme.col(wp, "accent")
		wb.accent2 = UITheme.col(wp, "accent2")
		wb.set_variant("primary" if active_world else "glass")
		wb.disabled = _mode != "main"
		wb.queue_redraw()
	for i in range(_mode_btns.size()):
		var mode_value := ""
		if _mode_btns[i].has_meta("mode"):
			mode_value = str(_mode_btns[i].get_meta("mode"))
		var active := mode_value == _mode
		if mode_value == "secrets":
			_mode_btns[i].accent = UITheme.ACCENT_VIOLET
			_mode_btns[i].accent2 = UITheme.ACCENT_CYAN
		elif mode_value == "trials":
			_mode_btns[i].accent = Color("#ffb347")
			_mode_btns[i].accent2 = UITheme.GOLD
		_mode_btns[i].set_variant("primary" if active else "glass")
		_mode_btns[i].queue_redraw()
	if _mode == "main":
		_fill_main()
	elif _mode == "secrets":
		_fill_secrets()
	else:
		_fill_trials()

func _style_world_header(world_num: int, badge: String, title: String, subtitle: String, accent: Color, accent2: Color, done: int, total: int, label: String) -> void:
	if _world_header == null:
		return
	_world_header.world_num = world_num
	_world_header.badge = badge
	_world_header.title = title
	_world_header.subtitle = subtitle
	_world_header.accent = accent
	_world_header.accent2 = accent2
	_world_header.done = done
	_world_header.total = maxi(1, total)
	_world_header.progress_label = label
	_world_header.queue_redraw()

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

func _stars_for(prog: Dictionary, completed: bool) -> int:
	if not completed:
		return -1
	var deaths := int(prog.get("deaths", 0))
	if deaths <= 0:
		return 3
	if deaths <= 1:
		return 2
	return 1

func _card_title(full_name: String, prefixes: Array = []) -> String:
	# Level names in data carry redundant world/station/type markers; cards
	# already show the index and mode, so keep the short readable title.
	var out := full_name.strip_edges()
	for p in prefixes:
		var ps := str(p)
		if ps != "" and out.begins_with(ps):
			out = out.substr(ps.length()).strip_edges()
			break
	var par := out.rfind(" (")
	if par > 0 and out.ends_with(")"):
		out = out.substr(0, par).strip_edges()
	return out

func _fill_main() -> void:
	_grid.columns = _main_columns(maxf(300.0, get_viewport_rect().size.x - 120.0))
	var wdata := GameState.load_json("res://levels/world_%02d.json" % _world)
	var levels: Array = wdata.get("levels", [])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	var wp := _world_palette(_world)
	var w_acc := UITheme.col(wp, "accent")
	var w_acc2 := UITheme.col(wp, "accent2")
	var wd: Array = GameState.world_data
	var wname := ""
	var wdesc := ""
	if _world >= 1 and _world <= wd.size():
		var wobj: Dictionary = wd[_world - 1]
		wname = str(wobj.get("name_ru" if is_ru else "name_en", ""))
		wdesc = str(wobj.get("desc_ru" if is_ru else "desc_en", ""))
	var done := 0
	var idx := 0
	var current_id := clampi(int(GameState.progress.get("current_level", 1)), 1, 150)
	var unlocked_main := int(GameState.progress.get("unlocked_main", 1))
	for lvl in levels:
		var id := int(lvl.get("id", 0))
		var unlocked := GameState.is_level_unlocked(id)
		var prog := GameState.level_progress(id)
		var completed := bool(prog.get("completed", false))
		if completed:
			done += 1
		var total_cols: int = lvl.get("collectibles", []).size()
		var found_cols: int = prog.get("collectibles", []).size()
		var nm := _card_title(str(lvl.get("name_ru" if is_ru else "name_en", "")))
		var is_boss := bool(lvl.has("boss"))
		var is_current := unlocked and not completed and id == current_id
		var is_next := unlocked and not completed and id == unlocked_main and not is_current
		var status_txt := ""
		var card: NeonCard
		if not unlocked:
			status_txt = GameState.txt("ЗАКРЫТО", "LOCKED")
			card = _make_card("#%02d" % id, GameState.txt("Закрыто", "Locked"), [GameState.txt("Пройдите предыдущий", "Clear previous")], false, is_boss, true)
		else:
			if completed:
				status_txt = GameState.txt("ПРОЙДЕН", "CLEARED")
			elif is_current:
				status_txt = GameState.txt("ТЕКУЩИЙ", "NOW")
			elif is_next:
				status_txt = GameState.txt("СЛЕДУЮЩИЙ", "NEXT")
			else:
				status_txt = GameState.txt("ОТКРЫТ", "OPEN")
			var lines: Array = []
			if total_cols > 0:
				lines.append("◆ %d / %d" % [found_cols, total_cols])
			if is_boss:
				lines.append(GameState.txt("★ БОСС-УРОВЕНЬ", "★ BOSS LEVEL"))
			if lines.is_empty():
				lines.append(GameState.txt("Гравитационный сектор", "Gravity sector"))
			var tag_txt := ("★%02d" % id) if is_boss else ("#%02d" % id)
			card = _make_card(tag_txt, nm, lines, completed, is_boss, false)
			card.current = is_current
			card.next_level = is_next
			card.stars = _stars_for(prog, completed)
		card.status_text = status_txt
		card.accent = w_acc
		card.accent2 = w_acc2
		card.custom_minimum_size = Vector2(172, 136)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: main.show_gameplay(id))
		_grid.add_child(card)
		UITheme.fade_in(card, 0.02 + float(idx) * 0.012, 0.22)
		idx += 1
	_stats_lbl.text = GameState.txt("Пройдено: %d / 30" % done, "Completed: %d / 30" % done)
	var pct := int(round(100.0 * float(done) / 30.0))
	var wtitle := GameState.txt("МИР %d" % _world, "WORLD %d" % _world)
	if wname != "":
		wtitle += "  ·  " + wname
	_style_world_header(_world, "%02d" % _world, wtitle, wdesc, w_acc, w_acc2, done, 30,
		GameState.txt("Пройдено %d / 30  ·  %d%%" % [done, pct], "Completed %d / 30  ·  %d%%" % [done, pct]))

func _fill_secrets() -> void:
	_grid.columns = 4 if get_viewport_rect().size.x >= 860.0 else 3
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
			var nm := _card_title(str(lvl.get("name_ru" if is_ru else "name_en", sid)), ["Секрет: ", "Secret: "])
			var lines: Array = [sid.replace("secret_", "№")]
			lines.append(GameState.txt("✓ Пройдена", "✓ Complete") if completed else GameState.txt("Открыта", "Open"))
			card = _make_card("", nm, lines, completed, false, false)
			card.status_text = GameState.txt("ПРОЙДЕНА", "CLEARED") if completed else GameState.txt("ОТКРЫТА", "OPEN")
		else:
			card = _make_card("", "???", [GameState.txt("Секрет не обнаружен", "Secret undiscovered")], false, false, true)
			card.status_text = GameState.txt("ЗАКРЫТО", "LOCKED")
		card.accent = UITheme.ACCENT_VIOLET
		card.accent2 = UITheme.ACCENT_CYAN
		card.custom_minimum_size = Vector2(190, 132)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: main.show_gameplay(sid))
		_grid.add_child(card)
		UITheme.fade_in(card, 0.02 + float(idx) * 0.02, 0.22)
		idx += 1
	_stats_lbl.text = GameState.txt("Секреты открыто: %d / 15" % unlocked_count, "Secrets unlocked: %d / 15" % unlocked_count)
	var pct := int(round(100.0 * float(unlocked_count) / maxf(1.0, float(data.size()))))
	_style_world_header(0, "◆", GameState.txt("Секретные комнаты", "Secret Rooms"),
		GameState.txt("Скрытые протоколы и тайники станции", "Hidden station protocols and caches"),
		UITheme.ACCENT_VIOLET, UITheme.ACCENT_CYAN, unlocked_count, data.size(),
		GameState.txt("Открыто %d / %d  ·  %d%%" % [unlocked_count, data.size(), pct], "Unlocked %d / %d  ·  %d%%" % [unlocked_count, data.size(), pct]))

func _fill_trials() -> void:
	_grid.columns = 4 if get_viewport_rect().size.x >= 860.0 else 3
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
			var nm := _card_title(str(lvl.get("name_ru" if is_ru else lvl.get("name_en", tid))), ["Испытание: ", "Trial: "])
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
			card.status_text = GameState.txt("ПРОЙДЕНО", "CLEARED") if completed else GameState.txt("ОТКРЫТО", "OPEN")
		else:
			var req := str(lvl.get("unlocked_by", "")).replace("boss_", "")
			card = _make_card("", "???", [GameState.txt("Открывается после босса", "Unlocks after boss"), req], false, false, true)
			card.status_text = GameState.txt("ЗАКРЫТО", "LOCKED")
		card.accent = Color("#ffb347")
		card.accent2 = UITheme.GOLD
		card.custom_minimum_size = Vector2(190, 148)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: main.show_gameplay(tid))
		_grid.add_child(card)
		UITheme.fade_in(card, 0.02 + float(idx) * 0.02, 0.22)
		idx += 1
	_stats_lbl.text = GameState.txt("Испытания открыто: %d / 10" % unlocked_count, "Trials unlocked: %d / 10" % unlocked_count)
	var pct := int(round(100.0 * float(unlocked_count) / maxf(1.0, float(data.size()))))
	_style_world_header(0, "TR", GameState.txt("Испытания", "Trials"),
		GameState.txt("Особые режимы с лимитом свайпов и времени", "Special modes with swipe and time limits"),
		Color("#ffb347"), UITheme.GOLD, unlocked_count, data.size(),
		GameState.txt("Открыто %d / %d  ·  %d%%" % [unlocked_count, data.size(), pct], "Unlocked %d / %d  ·  %d%%" % [unlocked_count, data.size(), pct]))


class WorldHeader:
	extends Control
	var world_num := 1
	var badge := "01"
	var title := ""
	var subtitle := ""
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")
	var done := 0
	var total := 30
	var progress_label := ""

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 60.0 or h < 30.0:
			return
		var font := ThemeDB.fallback_font
		var r := Rect2(Vector2.ZERO, Vector2(w, h))
		# glass body + colored world gradient wash (kept inside the rounded corners)
		draw_style_box(UITheme.glass_card_style(accent, 18, true), r)
		var steps := 26
		var wash_x := 20.0
		var wash_w := maxf(10.0, w - 40.0)
		var sw := wash_w / float(steps)
		for i in range(steps):
			var k := float(i) / float(steps - 1)
			var c := accent.lerp(accent2, k * 0.72)
			var a := 0.20 * (1.0 - k * 0.86)
			draw_rect(Rect2(wash_x + float(i) * sw, 5.0, sw + 1.0, h - 10.0), Color(c.r, c.g, c.b, a), true)
		# accent frame line + glass sheen
		draw_line(Vector2(20.0, 2.5), Vector2(w - 20.0, 2.5), Color(1, 1, 1, 0.20), 1.6, false)
		draw_line(Vector2(2.5, 18.0), Vector2(2.5, h - 18.0), Color(accent.r, accent.g, accent.b, 0.80), 3.0, false)
		# left badge tile
		var badge_size := minf(46.0, h - 18.0)
		var badge_rect := Rect2(16.0, (h - badge_size) * 0.5, badge_size, badge_size)
		draw_style_box(UITheme.style(Color(accent.r, accent.g, accent.b, 0.26), Color(accent2.r, accent2.g, accent2.b, 0.88), 12, 2), badge_rect)
		var b_fs := 20 if badge.length() <= 2 else 16
		draw_string(font, Vector2(badge_rect.position.x, badge_rect.position.y + badge_size * 0.5 + float(b_fs) * 0.36), badge, HORIZONTAL_ALIGNMENT_CENTER, badge_size, b_fs, Color(0.96, 0.99, 1.0, 0.98))
		# title + subtitle
		var text_x := badge_rect.end.x + 14.0
		var prog_w := clampf(w * 0.30, 190.0, 320.0)
		var text_w := maxf(120.0, w - text_x - prog_w - 32.0)
		var t_fs := 23
		draw_string(font, Vector2(text_x, h * 0.46), _clip(title, text_w, float(t_fs)), HORIZONTAL_ALIGNMENT_LEFT, text_w, t_fs, Color(0.97, 0.985, 1.0, 0.99))
		if subtitle != "":
			var s_fs := 12 if w >= 900.0 else 11
			draw_string(font, Vector2(text_x, h * 0.72), _clip(subtitle, text_w, float(s_fs)), HORIZONTAL_ALIGNMENT_LEFT, text_w, s_fs, Color(0.76, 0.86, 1.0, 0.80))
		# progress block (right)
		var px := w - prog_w - 20.0
		var lbl := progress_label
		if lbl == "":
			lbl = "%d / %d" % [done, total]
		var p_fs := 13
		draw_string(font, Vector2(px, h * 0.43), _clip(lbl, prog_w, float(p_fs)), HORIZONTAL_ALIGNMENT_RIGHT, prog_w, p_fs, Color(0.92, 0.97, 1.0, 0.96))
		var bar_y := h * 0.54
		var bar_h := 10.0
		var bar_rect := Rect2(px, bar_y, prog_w, bar_h)
		draw_style_box(UITheme.style(Color(0.025, 0.035, 0.095, 0.86), Color(accent2.r, accent2.g, accent2.b, 0.38), 5, 1), bar_rect)
		var ratio := clampf(float(done) / float(maxi(1, total)), 0.0, 1.0)
		if ratio > 0.0:
			var fill_w := maxf(4.0, (prog_w - 4.0) * ratio)
			draw_style_box(UITheme.style(Color(accent.r, accent.g, accent.b, 0.92), Color(accent2.r, accent2.g, accent2.b, 0.90), 4, 1), Rect2(px + 2.0, bar_y + 2.0, fill_w, bar_h - 4.0))
			draw_line(Vector2(px + 6.0, bar_y + 2.5), Vector2(px + 2.0 + fill_w - 4.0, bar_y + 2.5), Color(1, 1, 1, 0.30), 1.0, false)
		# small step ticks along the bar
		for t in range(1, 5):
			var tx := px + prog_w * float(t) / 5.0
			draw_line(Vector2(tx, bar_y + 1.0), Vector2(tx, bar_y + bar_h - 1.0), Color(0.02, 0.03, 0.08, 0.50), 1.0, false)

	func _clip(txt: String, max_w: float, fs: float) -> String:
		if txt == "" or max_w <= 8.0:
			return ""
		var max_chars := maxi(1, int(max_w / maxf(4.0, fs * 0.56)))
		if txt.length() <= max_chars:
			return txt
		if max_chars <= 1:
			return "…"
		return txt.substr(0, max_chars - 1) + "…"
