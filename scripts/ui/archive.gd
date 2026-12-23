extends Control
## Archive: collectible items and station records in the dark glass sci-fi style.
## Collectibles use procedural hardware icons with rarity frames, locked
## silhouettes and scanlines; logs use sci-fi datapad terminals with metadata
## headers, audio-viz strips and clear found/locked separation.

var main: Node
var _mode := "items"
var _content: VBoxContainer
var _grid: GridContainer
var _panel: PanelContainer
var _header: HBoxContainer
var _items_btn: NeonButton
var _records_btn: NeonButton
var _count_lbl: Label
var _count_pill: PanelContainer
var _fade_nodes: Array = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	_rebuild()
	UITheme.fade_in(_header, 0.0, 0.24)
	UITheme.fade_in(_panel, 0.06, 0.28)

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
	var title := UITheme.label(GameState.txt("Архив находок", "Archive"), 34, UITheme.TEXT_WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.clip_text = true
	_header.add_child(title)
	_items_btn = NeonButton.new()
	_items_btn.label_text = GameState.txt("Находки", "Collectibles")
	_items_btn.variant = "primary"
	_items_btn.font_size = 17
	_items_btn.accent = UITheme.ACCENT_VIOLET
	_items_btn.accent2 = UITheme.ACCENT_CYAN
	_items_btn.custom_minimum_size = Vector2(156, 46)
	_items_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_items_btn.pressed.connect(_set_mode.bind("items"))
	_header.add_child(_items_btn)
	_records_btn = NeonButton.new()
	_records_btn.label_text = GameState.txt("Записи станции", "Station Logs")
	_records_btn.variant = "glass"
	_records_btn.font_size = 17
	_records_btn.accent = UITheme.ACCENT_VIOLET
	_records_btn.accent2 = UITheme.ACCENT_CYAN
	_records_btn.custom_minimum_size = Vector2(190, 46)
	_records_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_records_btn.pressed.connect(_set_mode.bind("records"))
	_header.add_child(_records_btn)
	_count_pill = PanelContainer.new()
	_count_pill.add_theme_stylebox_override("panel", UITheme.pill_style(UITheme.ACCENT_CYAN, 16))
	_count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count_pill.custom_minimum_size = Vector2(150, 34)
	_count_lbl = UITheme.label("", 14, Color(0.84, 0.96, 1.0, 0.96))
	_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_pill.add_child(_count_lbl)
	_header.add_child(_count_pill)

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
		_content.custom_minimum_size = Vector2(maxf(420.0, vp.x - 190.0), 0.0)
	if _grid != null:
		var cols := _columns_for(vp.x)
		if _grid.columns != cols:
			_grid.columns = cols

func _columns_for(vp_x: float) -> int:
	if vp_x >= 1100.0:
		return 4
	if vp_x >= 840.0:
		return 3
	return 2

func _set_mode(m: String) -> void:
	_mode = m
	_rebuild()

func _rebuild() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_fade_nodes.clear()
	_grid = null
	_items_btn.set_variant("primary" if _mode == "items" else "glass")
	_records_btn.set_variant("primary" if _mode == "records" else "glass")
	_items_btn.queue_redraw()
	_records_btn.queue_redraw()
	if _mode == "items":
		_fill_items()
	else:
		_fill_records()
	for i in range(_fade_nodes.size()):
		var node: CanvasItem = _fade_nodes[i]
		if is_instance_valid(node):
			UITheme.fade_in(node, minf(0.02 + float(i) * 0.015, 0.35), 0.24)

func _derive_location(uid: String) -> String:
	var key := uid
	if key.begins_with("l") and key.length() > 1 and not key.substr(1, 1).is_valid_int():
		key = key.substr(1)
	if key.begins_with("secret_"):
		var parts := key.split("_")
		var s_num := str(parts[1]) if parts.size() > 1 else ""
		return GameState.txt("Секретная комната", "Secret room") + (" №" + s_num if s_num != "" else "")
	if key.begins_with("trial_"):
		var parts2 := key.split("_")
		var t_num := str(parts2[1]) if parts2.size() > 1 else ""
		return GameState.txt("Испытание", "Trial") + (" №" + t_num if t_num != "" else "")
	if key.begins_with("l"):
		var num := key.substr(1, 3)
		if num.is_valid_int():
			return GameState.txt("Уровень %d" % int(num), "Level %d" % int(num))
	return uid

func _add_progress(found: int, total: int, title: String, accent: Color, accent2: Color) -> void:
	var bar := ArchiveProgress.new()
	bar.title = title
	bar.found = found
	bar.total = maxi(1, total)
	bar.accent = accent
	bar.accent2 = accent2
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(bar)
	_fade_nodes.append(bar)

func _fill_items() -> void:
	var items: Array = GameState.collectibles_data.get("collectibles", [])
	var found_defs := GameState.collected_defs()
	var loc_by_def := {}
	for uid in GameState.progress.get("collectibles", {}).keys():
		loc_by_def[str(GameState.progress["collectibles"][uid])] = _derive_location(str(uid))
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	_count_lbl.text = GameState.txt("Найдено: %d / %d" % [found_defs.size(), items.size()], "Found: %d / %d" % [found_defs.size(), items.size()])
	_add_progress(found_defs.size(), items.size(),
		GameState.txt("ПРОГРЕСС КОЛЛЕКЦИИ", "COLLECTION PROGRESS"),
		UITheme.ACCENT_VIOLET, UITheme.ACCENT_CYAN)
	_grid = GridContainer.new()
	_grid.columns = _columns_for(get_viewport_rect().size.x)
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_grid)
	for item in items:
		var def_id := str(item.get("id", ""))
		var found: bool = found_defs.has(def_id)
		var card := ArchiveItemCard.new()
		card.item = item
		card.found = found
		card.is_ru = is_ru
		card.location = str(loc_by_def.get(def_id, ""))
		card.accent = UITheme.ACCENT_VIOLET
		card.accent2 = UITheme.ACCENT_CYAN
		card.custom_minimum_size = Vector2(224, 264)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(card)
		_fade_nodes.append(card)

func _kind_label(kind: String, is_ru: bool) -> String:
	var ru := {"intro": "Пробуждение", "final": "Финал", "record": "Запись", "boss": "После босса", "secret": "Секрет"}
	var en := {"intro": "Awakening", "final": "Finale", "record": "Log", "boss": "Post-boss", "secret": "Secret"}
	if is_ru:
		return str(ru.get(kind, kind))
	return str(en.get(kind, kind.capitalize()))

func _record_sector(rid: String, idx: int) -> String:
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
		world = (idx % 5) + 1
	if world > 0:
		return GameState.txt("СЕКТОР %02d" % world, "SECTOR %02d" % world)
	return GameState.txt("ЯДРО СТАНЦИИ", "STATION CORE")

func _record_date(idx: int) -> String:
	var day := 3 + (idx * 7) % 25
	var month := 1 + (idx * 5) % 12
	return "%02d.%02d.2087" % [day, month]

func _record_author(kind: String, is_ru: bool) -> String:
	var ru := {"intro": "СИСТЕМА GRAVION", "final": "ЯДРО СТАНЦИИ", "record": "АРХИВ СТАНЦИИ", "boss": "ПОЛЕВОЙ ОТЧЁТ", "secret": "НЕИЗВЕСТНЫЙ КАНАЛ"}
	var en := {"intro": "GRAVION SYSTEM", "final": "STATION CORE", "record": "STATION ARCHIVE", "boss": "FIELD REPORT", "secret": "UNKNOWN CHANNEL"}
	if is_ru:
		return str(ru.get(kind, "АРХИВ СТАНЦИИ"))
	return str(en.get(kind, "STATION ARCHIVE"))

func _fill_records() -> void:
	var records: Array = GameState.story_data.get("records", [])
	var found_count := 0
	for rec in records:
		if GameState.has_record(str(rec.get("id", ""))):
			found_count += 1
	_count_lbl.text = GameState.txt("Записи: %d / %d" % [found_count, records.size()], "Logs: %d / %d" % [found_count, records.size()])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	_add_progress(found_count, records.size(),
		GameState.txt("ПРОГРЕСС АРХИВА ЗАПИСЕЙ", "LOG ARCHIVE PROGRESS"),
		UITheme.ACCENT_VIOLET, UITheme.ACCENT_CYAN)
	var found_list: Array = []
	var locked_list: Array = []
	for i in range(records.size()):
		var rec: Dictionary = records[i]
		var rid := str(rec.get("id", ""))
		var entry := {"rec": rec, "idx": i, "found": GameState.has_record(rid), "viewed": rid in GameState.progress.get("records_viewed", [])}
		if bool(entry["found"]):
			found_list.append(entry)
		else:
			locked_list.append(entry)
	if not found_list.is_empty():
		var sec_f := ArchiveSection.new()
		sec_f.title = GameState.txt("НАЙДЕННЫЕ ЗАПИСИ", "RECOVERED LOGS")
		sec_f.count_text = str(found_list.size())
		sec_f.accent = UITheme.ACCENT_CYAN
		_content.add_child(sec_f)
		_fade_nodes.append(sec_f)
		for e in found_list:
			_add_record_pad(e, is_ru, true)
	if not locked_list.is_empty():
		var sec_l := ArchiveSection.new()
		sec_l.title = GameState.txt("ЗАБЛОКИРОВАННЫЕ ЗАПИСИ", "ENCRYPTED / LOCKED LOGS")
		sec_l.count_text = str(locked_list.size())
		sec_l.accent = Color(0.46, 0.55, 0.82)
		_content.add_child(sec_l)
		_fade_nodes.append(sec_l)
		for e in locked_list:
			_add_record_pad(e, is_ru, false)

func _add_record_pad(e: Dictionary, is_ru: bool, found: bool) -> void:
	var rec: Dictionary = e["rec"]
	var rid := str(rec.get("id", ""))
	var kind := str(rec.get("kind", "record"))
	var pad := ArchiveRecordPad.new()
	pad.found = found
	pad.viewed = bool(e["viewed"])
	pad.is_ru = is_ru
	pad.rid = rid
	pad.kind = _kind_label(kind, is_ru)
	pad.sector = _record_sector(rid, int(e["idx"])) if found else GameState.txt("СЕКТОР ??", "SECTOR ??")
	pad.date = _record_date(int(e["idx"])) if found else GameState.txt("ДАТА СКРЫТА", "DATE REDACTED")
	pad.author = _record_author(kind, is_ru) if found else GameState.txt("ИСТОЧНИК НЕИЗВЕСТЕН", "SOURCE UNKNOWN")
	pad.title = str(rec.get("title_ru" if is_ru else "title_en", rid)) if found else "???"
	if found:
		pad.body = GameState.record_text(rec)
	else:
		pad.body = GameState.txt("Продолжайте исследовать станцию, чтобы найти этот фрагмент.", "Keep exploring the station to find this fragment.")
	pad.accent = UITheme.ACCENT_VIOLET
	pad.accent2 = UITheme.ACCENT_CYAN
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(pad)
	_fade_nodes.append(pad)

class ArchiveProgress:
	extends Control
	var title := ""
	var found := 0
	var total := 1
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")

	func _ready() -> void:
		custom_minimum_size = Vector2(0.0, 66.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _round_pts(r: Rect2, rad: float) -> PackedVector2Array:
		var rr := maxf(0.0, minf(rad, minf(r.size.x, r.size.y) * 0.5))
		var pts := PackedVector2Array()
		var cs: Array[Vector2] = [
			Vector2(r.end.x - rr, r.position.y + rr),
			Vector2(r.end.x - rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.position.y + rr),
		]
		var a0s: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for ci in range(4):
			var cc: Vector2 = cs[ci]
			var a0: float = a0s[ci]
			for k in range(5):
				var ang: float = a0 + PI * 0.5 * float(k) / 4.0
				pts.append(cc + Vector2(cos(ang), sin(ang)) * rr)
		return pts

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 80.0 or h < 24.0:
			return
		var font := ThemeDB.fallback_font
		var box := Rect2(Vector2.ZERO, Vector2(w, h))
		# glass strip with world/archive accent wash
		draw_colored_polygon(_round_pts(box, 14.0), Color(0.036, 0.054, 0.140, 0.86))
		draw_colored_polygon(_round_pts(Rect2(2.0, 2.0, w - 4.0, h * 0.48), 12.0), Color(accent.r, accent.g, accent.b, 0.08))
		var out := _round_pts(box, 14.0)
		out.append(out[0])
		draw_polyline(out, Color(accent2.r, accent2.g, accent2.b, 0.34), 1.4, false)
		draw_line(Vector2(16.0, 2.0), Vector2(w - 16.0, 2.0), Color(1, 1, 1, 0.16), 1.2, false)
		# left emblem
		var ec := Vector2(26.0, 22.0)
		draw_circle(ec, 11.0, Color(accent2.r, accent2.g, accent2.b, 0.14))
		draw_arc(ec, 9.0, 0.0, TAU, 22, Color(accent2.r, accent2.g, accent2.b, 0.72), 1.6, false)
		draw_arc(ec, 4.6, -PI * 0.4, PI * 1.05, 14, Color(accent2.r, accent2.g, accent2.b, 0.92), 1.8, false)
		draw_circle(ec, 2.0, Color(0.96, 0.99, 1.0, 0.96))
		# labels
		draw_string(font, Vector2(46.0, 20.0), title, HORIZONTAL_ALIGNMENT_LEFT, w - 220.0, 12, Color(0.80, 0.90, 1.0, 0.92))
		var ratio := clampf(float(found) / float(maxi(1, total)), 0.0, 1.0)
		var pct := int(round(ratio * 100.0))
		var count_txt := "%d / %d" % [found, total]
		var pct_txt := "%d%%" % pct
		draw_string(font, Vector2(w - 172.0, 22.0), count_txt, HORIZONTAL_ALIGNMENT_RIGHT, 90.0, 18, Color(0.96, 0.99, 1.0, 0.98))
		draw_string(font, Vector2(w - 74.0, 22.0), pct_txt, HORIZONTAL_ALIGNMENT_RIGHT, 58.0, 15, Color(accent2.r, accent2.g, accent2.b, 0.96))
		# neon progress bar
		var bar_x := 22.0
		var bar_w := maxf(40.0, w - 44.0)
		var bar_y := h - 26.0
		var bar_h := 10.0
		var track := Rect2(bar_x, bar_y, bar_w, bar_h)
		draw_colored_polygon(_round_pts(track, 5.0), Color(0.022, 0.032, 0.088, 0.92))
		var tr_out := _round_pts(track, 5.0)
		tr_out.append(tr_out[0])
		draw_polyline(tr_out, Color(accent2.r, accent2.g, accent2.b, 0.30), 1.0, false)
		var fill_w := maxf(0.0, (bar_w - 2.0) * ratio)
		if fill_w > 2.0:
			var fr := Rect2(bar_x + 1.0, bar_y + 1.0, fill_w, bar_h - 2.0)
			draw_colored_polygon(_round_pts(fr, 4.0), Color(accent.r, accent.g, accent.b, 0.92))
			draw_colored_polygon(_round_pts(Rect2(fr.position.x, fr.position.y, minf(fr.size.x, 14.0), fr.size.y), 4.0), Color(accent2.r, accent2.g, accent2.b, 0.80))
			draw_line(Vector2(fr.position.x + 4.0, fr.position.y + 1.5), Vector2(fr.position.x + maxf(4.0, fr.size.x - 4.0), fr.position.y + 1.5), Color(1, 1, 1, 0.30), 1.2, false)
			if fr.size.x > 8.0:
				draw_circle(Vector2(fr.end.x - 4.0, bar_y + bar_h * 0.5), 2.4, Color(1, 1, 1, 0.82))
		# quarter ticks
		for t in range(1, 4):
			var tx := bar_x + bar_w * float(t) / 4.0
			draw_line(Vector2(tx, bar_y + 1.0), Vector2(tx, bar_y + bar_h - 1.0), Color(0.02, 0.03, 0.08, 0.62), 1.0, false)


class ArchiveSection:
	extends Control
	var title := ""
	var count_text := ""
	var accent := Color("#39d5ff")

	func _ready() -> void:
		custom_minimum_size = Vector2(0.0, 32.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		if w < 60.0:
			return
		var font := ThemeDB.fallback_font
		var cy := size.y * 0.5 + 1.0
		# diamond marker + pill title
		var d := Vector2(14.0, cy)
		draw_colored_polygon(PackedVector2Array([
			d + Vector2(0.0, -6.0), d + Vector2(6.0, 0.0), d + Vector2(0.0, 6.0), d + Vector2(-6.0, 0.0)
		]), Color(accent.r, accent.g, accent.b, 0.82))
		draw_circle(d, 2.0, Color(0.04, 0.06, 0.15, 0.92))
		var fs := 12
		var tw := float(title.length()) * float(fs) * 0.64 + 26.0
		var pill := Rect2(28.0, cy - 12.0, tw, 24.0)
		draw_colored_polygon(_rrect(pill, 12.0), Color(accent.r * 0.30, accent.g * 0.30, accent.b * 0.36, 0.72))
		var pout := _rrect(pill, 12.0)
		pout.append(pout[0])
		draw_polyline(pout, Color(accent.r, accent.g, accent.b, 0.62), 1.2, false)
		draw_string(font, Vector2(pill.position.x, cy + 4.2), title, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, Color(0.92, 0.97, 1.0, 0.97))
		var line_x0 := pill.end.x + 12.0
		var line_x1 := maxf(line_x0, w - 52.0)
		if line_x1 > line_x0 + 4.0:
			draw_line(Vector2(line_x0, cy), Vector2(line_x1, cy), Color(accent.r, accent.g, accent.b, 0.26), 1.2, false)
			draw_line(Vector2(w - 46.0, cy), Vector2(w - 6.0, cy), Color(accent.r, accent.g, accent.b, 0.14), 1.0, false)
		if count_text != "":
			draw_string(font, Vector2(w - 48.0, cy + 4.5), count_text, HORIZONTAL_ALIGNMENT_CENTER, 42.0, 12, Color(0.78, 0.88, 1.0, 0.80))

	func _rrect(r: Rect2, rad: float) -> PackedVector2Array:
		var rr := maxf(0.0, minf(rad, minf(r.size.x, r.size.y) * 0.5))
		var pts := PackedVector2Array()
		var cs: Array[Vector2] = [
			Vector2(r.end.x - rr, r.position.y + rr),
			Vector2(r.end.x - rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.position.y + rr),
		]
		var a0s: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for ci in range(4):
			var cc: Vector2 = cs[ci]
			var a0: float = a0s[ci]
			for k in range(4):
				var ang: float = a0 + PI * 0.5 * float(k) / 3.0
				pts.append(cc + Vector2(cos(ang), sin(ang)) * rr)
		return pts

class ArchiveItemCard:
	extends Control
	var item: Dictionary = {}
	var found := false
	var location := ""
	var is_ru := true
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")
	var _hover := 0.0
	var _hovered := false
	var _timer: Timer = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)
		resized.connect(queue_redraw)
		_timer = Timer.new()
		_timer.wait_time = 0.083
		_timer.one_shot = false
		_timer.timeout.connect(_on_tick)
		add_child(_timer)

	func _on_enter() -> void:
		_hovered = true
		if found:
			Audio.play_sfx("sfx_ui_hover", 0.95)
		_start_anim()

	func _on_exit() -> void:
		_hovered = false
		_start_anim()

	func _start_anim() -> void:
		var target := 1.0 if _hovered else 0.0
		if absf(_hover - target) > 0.0004 and _timer != null and _timer.is_stopped():
			_timer.start()

	func _on_tick() -> void:
		if _timer == null:
			return
		var target := 1.0 if _hovered else 0.0
		_hover = move_toward(_hover, target, _timer.wait_time * 10.0)
		queue_redraw()
		if absf(_hover - target) <= 0.0004 and _timer != null:
			_timer.stop()

	func _round_pts(r: Rect2, rad: float) -> PackedVector2Array:
		var rr := maxf(0.0, minf(rad, minf(r.size.x, r.size.y) * 0.5))
		var pts := PackedVector2Array()
		var cs: Array[Vector2] = [
			Vector2(r.end.x - rr, r.position.y + rr),
			Vector2(r.end.x - rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.position.y + rr),
		]
		var a0s: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for ci in range(4):
			var cc: Vector2 = cs[ci]
			var a0: float = a0s[ci]
			for k in range(5):
				var ang: float = a0 + PI * 0.5 * float(k) / 4.0
				pts.append(cc + Vector2(cos(ang), sin(ang)) * rr)
		return pts

	func _fit_size(txt: String, base_fs: int, min_fs: int, max_w: float) -> int:
		var fs := base_fs
		while fs > min_fs and float(txt.length()) * float(fs) * 0.57 > max_w:
			fs -= 1
		return fs

	func _clip_text(txt: String, width: float, fs: float) -> String:
		if txt == "" or width <= 8.0:
			return ""
		var max_chars := maxi(1, int(width / maxf(4.0, fs * 0.55)))
		if txt.length() <= max_chars:
			return txt
		if max_chars <= 1:
			return "…"
		return txt.substr(0, max_chars - 1) + "…"

	func _wrap_lines(txt: String, fs: float, max_w: float, max_lines: int) -> Array:
		var out: Array = []
		if txt == "" or max_w <= 12.0:
			return out
		var font := ThemeDB.fallback_font
		var words := txt.split(" ", false)
		var cur := ""
		for w0 in words:
			var wd := str(w0)
			var trial := wd if cur == "" else cur + " " + wd
			if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x <= max_w:
				cur = trial
			else:
				if cur != "":
					out.append(cur)
					cur = ""
				if out.size() >= max_lines:
					break
				cur = wd
				while font.get_string_size(cur, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x > max_w and cur.length() > 1:
					var cut := cur.length() - 1
					while cut > 1 and font.get_string_size(cur.substr(0, cut), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x > max_w:
						cut -= 1
					out.append(cur.substr(0, cut))
					cur = cur.substr(cut)
					if out.size() >= max_lines:
						break
				if out.size() >= max_lines:
					break
		if cur != "" and out.size() < max_lines:
			out.append(cur)
		if out.size() > max_lines:
			out.resize(max_lines)
		return out

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 80.0 or h < 100.0:
			return
		var font := ThemeDB.fallback_font
		var hv := _hover
		var lift := -2.0 * hv
		var box := Rect2(0.0, lift, w, h)
		var rad := 14.0
		var shape := str(item.get("shape", "chip"))
		var rarity := str(item.get("rarity", "common"))
		var rc := UITheme.rarity_color(rarity)
		var tint := Color(str(item.get("color", "#7b5cff"))) if found else Color(0.32, 0.40, 0.62)
		var edge := rc if found else Color(0.40, 0.49, 0.72)

		# outer rarity glow
		if found or hv > 0.02:
			var ga := 0.05 + 0.07 * hv
			if found:
				ga += 0.05
			for gi in range(2, -1, -1):
				var grow := 1.5 + float(gi) * 2.4
				draw_colored_polygon(_round_pts(Rect2(box.position - Vector2(grow, grow), box.size + Vector2(grow, grow) * 2.0), rad + grow), Color(rc.r, rc.g, rc.b, ga * (0.42 - float(gi) * 0.13)))

		# card body
		var fill := Color(0.040, 0.060, 0.155, 0.88) if found else Color(0.026, 0.038, 0.098, 0.72)
		if found:
			fill = fill.lerp(Color(rc.r, rc.g, rc.b, 0.92), 0.05 + 0.10 * hv)
		else:
			fill = fill.lerp(Color(0.11, 0.15, 0.33, 0.85), hv * 0.5)
		draw_colored_polygon(_round_pts(box, rad), fill)
		draw_colored_polygon(_round_pts(Rect2(box.position + Vector2(2.0, 2.0), Vector2(w - 4.0, 42.0)), rad - 2.0), Color(rc.r, rc.g, rc.b, 0.08 if found else 0.03))
		draw_polyline(PackedVector2Array([box.position + Vector2(rad, 2.0), box.position + Vector2(w - rad, 2.0)]), Color(1, 1, 1, 0.18 + 0.10 * hv), 1.6, false)
		# top rarity strip
		draw_line(Vector2(box.position.x + 16.0, box.position.y + 4.5), Vector2(box.end.x - 16.0, box.position.y + 4.5), Color(rc.r, rc.g, rc.b, 0.72 if found else 0.26), 2.2, false)
		var outline := _round_pts(box, rad)
		outline.append(outline[0])
		var border_a := 0.58 if found else 0.20
		border_a = minf(0.98, border_a + hv * 0.36)
		draw_polyline(outline, Color(edge.r, edge.g, edge.b, border_a), 1.6, false)

		# rarity badge (top-left) and status icon (top-right)
		var rar_ru := {"common": "ОБЫЧНЫЙ", "rare": "РЕДКИЙ", "epic": "ЭПИЧЕСКИЙ", "legendary": "ЛЕГЕНДАРНЫЙ"}
		var rar_en := {"common": "COMMON", "rare": "RARE", "epic": "EPIC", "legendary": "LEGENDARY"}
		var rar_txt: String = str(rar_ru.get(rarity, rarity.to_upper()) if is_ru else rar_en.get(rarity, rarity.to_upper()))
		var b_fs := 9
		var b_w := minf(w - 82.0, float(rar_txt.length()) * float(b_fs) * 0.68 + 20.0)
		var b_rect := Rect2(box.position.x + 14.0, box.position.y + 13.0, maxf(48.0, b_w), 19.0)
		draw_colored_polygon(_round_pts(b_rect, 9.0), Color(rc.r, rc.g, rc.b, 0.22 if found else 0.09))
		var bout := _round_pts(b_rect, 9.0)
		bout.append(bout[0])
		draw_polyline(bout, Color(rc.r, rc.g, rc.b, 0.72 if found else 0.28), 1.1, false)
		draw_string(font, Vector2(b_rect.position.x, b_rect.position.y + 13.2), rar_txt, HORIZONTAL_ALIGNMENT_CENTER, b_rect.size.x, b_fs, Color(0.95, 0.98, 1.0, 0.96 if found else 0.48))
		var sc := Vector2(box.end.x - 25.0, box.position.y + 22.5)
		if found:
			draw_circle(sc, 10.0, Color(accent2.r, accent2.g, accent2.b, 0.16))
			draw_arc(sc, 9.2, 0.0, TAU, 22, Color(accent2.r, accent2.g, accent2.b, 0.78), 1.6, false)
			draw_polyline(PackedVector2Array([sc + Vector2(-4.2, 0.4), sc + Vector2(-1.2, 3.4), sc + Vector2(4.6, -3.0)]), Color(0.92, 1.0, 1.0, 0.98), 2.2, false)
		else:
			_draw_lock(sc, 7.0, Color(0.60, 0.69, 0.88, 0.76))

		# icon panel
		var panel := Rect2(box.position.x + 14.0, box.position.y + 42.0, w - 28.0, 82.0)
		draw_colored_polygon(_round_pts(panel, 10.0), Color(0.022, 0.032, 0.086, 0.86))
		var grid_c := Color(rc.r, rc.g, rc.b, 0.07 if found else 0.035)
		for gx in range(1, 5):
			var lx := panel.position.x + panel.size.x * float(gx) / 5.0
			draw_line(Vector2(lx, panel.position.y + 4.0), Vector2(lx, panel.end.y - 4.0), grid_c, 1.0, false)
		for gy in range(1, 3):
			var ly2 := panel.position.y + panel.size.y * float(gy) / 3.0
			draw_line(Vector2(panel.position.x + 5.0, ly2), Vector2(panel.end.x - 5.0, ly2), grid_c, 1.0, false)
		var pout := _round_pts(panel, 10.0)
		pout.append(pout[0])
		draw_polyline(pout, Color(rc.r, rc.g, rc.b, 0.34 if found else 0.14), 1.2, false)
		var ic := panel.position + panel.size * 0.5
		var ir := minf(27.0, panel.size.y * 0.32)
		if found:
			_draw_icon(shape, ic, ir, tint, false)
		else:
			_draw_icon(shape, ic, ir, Color(0.20, 0.27, 0.48, 0.55), true)
			draw_colored_polygon(_round_pts(Rect2(panel.position + Vector2(1.5, 1.5), panel.size - Vector2(3.0, 3.0)), 9.0), Color(0.018, 0.026, 0.070, 0.52))
			var sy := panel.position.y + 5.0
			while sy < panel.end.y - 3.0:
				draw_line(Vector2(panel.position.x + 6.0, sy), Vector2(panel.end.x - 6.0, sy), Color(0.48, 0.62, 0.92, 0.10), 1.0, false)
				sy += 4.0
			draw_circle(ic, 16.0, Color(0.035, 0.052, 0.125, 0.92))
			draw_arc(ic, 15.0, 0.0, TAU, 24, Color(0.60, 0.72, 0.96, 0.40), 1.4, false)
			draw_string(font, Vector2(ic.x - 20.0, ic.y + 9.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 24, Color(0.72, 0.83, 1.0, 0.86))

		# title
		var nm := GameState.item_name(item) if found else "? ? ?"
		var t_fs := _fit_size(nm, 17, 12, w - 32.0)
		nm = _clip_text(nm, w - 32.0, float(t_fs))
		var ty := box.position.y + 146.0
		draw_string(font, Vector2(box.position.x + 17.0, ty + 1.3), nm, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, t_fs, Color(0.0, 0.0, 0.03, 0.5))
		draw_string(font, Vector2(box.position.x + 16.0, ty), nm, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, t_fs, Color(0.95, 0.98, 1.0, 0.99) if found else Color(0.59, 0.68, 0.86, 0.62))
		# meta line
		var world_n := int(item.get("world", 1))
		var wtxt := GameState.txt("МИР %d" % world_n, "WORLD %d" % world_n)
		var stxt := GameState.txt("НАЙДЕНО", "FOUND") if found else GameState.txt("НЕ НАЙДЕНО", "UNDISCOVERED")
		draw_string(font, Vector2(box.position.x + 16.0, box.position.y + 164.0), _clip_text(wtxt + "  ·  " + stxt, w - 32.0, 11.0), HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, 11, Color(rc.r, rc.g, rc.b, 0.92) if found else Color(0.50, 0.59, 0.80, 0.62))
		draw_line(Vector2(box.position.x + 16.0, box.position.y + 174.0), Vector2(box.end.x - 16.0, box.position.y + 174.0), Color(1, 1, 1, 0.09), 1.0, false)

		# description
		var desc := GameState.item_desc(item) if found else GameState.txt("Предмет ещё не найден. Исследуйте комнаты станции.", "Not found yet. Explore the station rooms.")
		var lines := _wrap_lines(desc, 12.0, w - 34.0, 4)
		for i in range(lines.size()):
			draw_string(font, Vector2(box.position.x + 16.0, box.position.y + 190.0 + float(i) * 14.4), str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, 12, Color(0.72, 0.82, 0.97, 0.88) if found else Color(0.52, 0.61, 0.82, 0.60))

		# location / source line
		var foot := ""
		if found:
			foot = GameState.txt("Место: ", "Location: ") + (location if location != "" else GameState.txt("скрыто", "hidden"))
		else:
			foot = GameState.txt("Источник не определён", "Source unknown")
		draw_string(font, Vector2(box.position.x + 16.0, box.position.y + 250.0), _clip_text(foot, w - 32.0, 11.0), HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, 11, Color(accent2.r, accent2.g, accent2.b, 0.90) if found else Color(0.48, 0.57, 0.78, 0.55))

		if hv > 0.02:
			var ly3 := box.end.y - 5.0
			var lw := (w - 32.0) * hv
			draw_line(Vector2(box.position.x + 16.0, ly3), Vector2(box.position.x + 16.0 + lw, ly3), Color(rc.r, rc.g, rc.b, 0.35 + 0.5 * hv), 1.6, false)

	func _draw_lock(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r + 3.0, Color(col.r, col.g, col.b, 0.14))
		draw_arc(c + Vector2(0.0, -r * 0.14), r * 0.42, PI, TAU, 12, col, 1.8, false)
		draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.10), Vector2(r * 1.10, r * 0.82)), col, true)
		draw_circle(c + Vector2(0.0, r * 0.26), r * 0.14, Color(0.04, 0.05, 0.12, 0.92))
		draw_line(c + Vector2(0.0, r * 0.26), c + Vector2(0.0, r * 0.50), Color(0.04, 0.05, 0.12, 0.92), 1.6, false)

	func _draw_icon(shape: String, c: Vector2, r: float, tint: Color, sil: bool) -> void:
		if not sil:
			draw_circle(c, r * 1.32, Color(tint.r, tint.g, tint.b, 0.08))
			draw_circle(c, r * 0.96, Color(tint.r, tint.g, tint.b, 0.13))
		match shape:
			"gear": _draw_gear(c, r, tint, sil)
			"cube": _draw_cube(c, r, tint, sil)
			"core": _draw_core(c, r, tint, sil)
			"shard": _draw_shard(c, r, tint, sil)
			_: _draw_chip(c, r, tint, sil)

	func _draw_chip(c: Vector2, r: float, tint: Color, sil: bool) -> void:
		var half := r * 0.64
		var pw := maxf(2.0, r * 0.10)
		var pl := maxf(3.0, r * 0.20)
		var pin_col := Color(0.66, 0.75, 0.92, 0.90 if not sil else 0.40)
		for i in range(4):
			var off := (float(i) - 1.5) * half * 0.42
			for sgn in [-1.0, 1.0]:
				var s: float = float(sgn)
				var py := c.y + s * half + (pl if s < 0.0 else 0.0)
				draw_rect(Rect2(c.x + off - pw * 0.5, py, pw, pl), pin_col, true)
				var px := c.x + s * half + (pl if s < 0.0 else 0.0)
				draw_rect(Rect2(px, c.y + off - pw * 0.5, pl, pw), pin_col, true)
		var body := Rect2(c - Vector2(half, half), Vector2(half * 2.0, half * 2.0))
		var metal := Color(0.18, 0.23, 0.38, 0.98).lerp(tint, 0.25 if not sil else 0.10)
		draw_colored_polygon(_round_pts(body, 3.0), metal)
		var bout := _round_pts(body, 3.0)
		bout.append(bout[0])
		draw_polyline(bout, Color(tint.r, tint.g, tint.b, 0.80 if not sil else 0.42), 1.6, false)
		# inner die + glowing core
		var die := Rect2(c - Vector2(half * 0.64, half * 0.64), Vector2(half * 1.28, half * 1.28))
		draw_colored_polygon(_round_pts(die, 2.0), Color(0.05, 0.07, 0.15, 0.96).lerp(tint, 0.25 if not sil else 0.08))
		var core := Rect2(c - Vector2(half * 0.34, half * 0.34), Vector2(half * 0.68, half * 0.68))
		draw_colored_polygon(_round_pts(core, 2.0), Color(tint.r, tint.g, tint.b, 0.88 if not sil else 0.35))
		# circuit traces
		var trace := Color(tint.r, tint.g, tint.b, 0.75 if not sil else 0.32)
		for k in range(4):
			var d := Vector2(1.0, 0.0).rotated(PI * 0.5 * float(k) + PI * 0.25)
			draw_line(c + d * half * 0.34, c + d * half * 0.78, trace, 1.2, false)
			draw_circle(c + d * half * 0.80, 1.5, trace)
		# bevel glint + corner notch
		if not sil:
			draw_line(body.position + Vector2(4.0, 3.0), body.position + Vector2(half * 1.05, 3.0), Color(1, 1, 1, 0.34), 1.4, false)
			draw_circle(body.position + Vector2(half * 2.0 - 5.0, 5.0), 1.7, Color(0.02, 0.03, 0.08, 0.85))

	func _draw_gear(c: Vector2, r: float, tint: Color, sil: bool) -> void:
		var pts := PackedVector2Array()
		var teeth := 10
		var ro := r * 1.04
		var ri := r * 0.80
		for k in range(teeth):
			var base := TAU * float(k) / float(teeth)
			pts.append(c + Vector2(cos(base - 0.18), sin(base - 0.18)) * ri)
			pts.append(c + Vector2(cos(base - 0.10), sin(base - 0.10)) * ro)
			pts.append(c + Vector2(cos(base + 0.10), sin(base + 0.10)) * ro)
			pts.append(c + Vector2(cos(base + 0.18), sin(base + 0.18)) * ri)
			var mid_a := base + PI / float(teeth)
			pts.append(c + Vector2(cos(mid_a), sin(mid_a)) * ri * 0.98)
		var fill := Color(0.18, 0.23, 0.38, 0.98).lerp(tint, 0.28 if not sil else 0.10)
		draw_colored_polygon(pts, fill)
		var outline := PackedVector2Array(pts)
		outline.append(pts[0])
		draw_polyline(outline, Color(tint.r, tint.g, tint.b, 0.80 if not sil else 0.42), 1.6, false)
		draw_circle(c, r * 0.62, Color(0.07, 0.10, 0.19, 0.96).lerp(tint, 0.14 if not sil else 0.04))
		draw_arc(c, r * 0.62, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.74 if not sil else 0.36), 2.0, false)
		if not sil:
			draw_arc(c, r * 0.47, -PI * 0.9, -PI * 0.15, 14, Color(1, 1, 1, 0.34), 1.6, false)
		draw_circle(c, r * 0.30, Color(0.022, 0.032, 0.078, 0.98))
		draw_arc(c, r * 0.30, 0.0, TAU, 22, Color(tint.r, tint.g, tint.b, 0.90 if not sil else 0.42), 1.8, false)
		for k in range(4):
			var a := PI * 0.25 + TAU * float(k) / 4.0
			var bp := c + Vector2(cos(a), sin(a)) * r * 0.40
			draw_circle(bp, maxf(1.4, r * 0.062), Color(tint.r, tint.g, tint.b, 0.80 if not sil else 0.26))

	func _draw_cube(c: Vector2, r: float, tint: Color, sil: bool) -> void:
		var top := c + Vector2(0.0, -r * 0.96)
		var tr := c + Vector2(r * 0.86, -r * 0.42)
		var br := c + Vector2(r * 0.86, r * 0.44)
		var bot := c + Vector2(0.0, r * 0.96)
		var bl := c + Vector2(-r * 0.86, r * 0.44)
		var tl := c + Vector2(-r * 0.86, -r * 0.42)
		var base_c := Color(0.18, 0.23, 0.38, 0.98) if not sil else Color(0.10, 0.14, 0.26, 0.92)
		draw_colored_polygon(PackedVector2Array([top, tr, c, tl]), base_c.lerp(tint, 0.38 if not sil else 0.12))
		draw_colored_polygon(PackedVector2Array([tr, br, bot, c]), base_c.lerp(tint, 0.18 if not sil else 0.06).darkened(0.08))
		draw_colored_polygon(PackedVector2Array([tl, c, bot, bl]), base_c.darkened(0.22).lerp(tint, 0.06))
		var edge := Color(tint.r, tint.g, tint.b, 0.82 if not sil else 0.42)
		draw_polyline(PackedVector2Array([top, tr, br, bot, bl, tl, top]), edge, 1.6, false)
		draw_line(c, tr, Color(edge.r, edge.g, edge.b, 0.60), 1.3, false)
		draw_line(c, tl, Color(edge.r, edge.g, edge.b, 0.60), 1.3, false)
		draw_line(c, bot, Color(edge.r, edge.g, edge.b, 0.72), 1.3, false)
		# glowing gravity circuit on the top face
		var tmid := (top + c) * 0.5
		var lmid := (tl + c) * 0.5
		var rmid := (tr + c) * 0.5
		var glow_c := Color(tint.r, tint.g, tint.b, 0.92 if not sil else 0.35)
		draw_polyline(PackedVector2Array([tmid, rmid, c, lmid, tmid]), glow_c, 1.5, false)
		draw_circle(c, maxf(2.2, r * 0.10), glow_c)
		if not sil:
			draw_line(top + Vector2(-r * 0.20, r * 0.34), c + Vector2(-r * 0.20, 0.0), Color(1, 1, 1, 0.30), 1.2, false)
			draw_circle(tmid, 1.8, Color(1, 1, 1, 0.82))

	func _draw_core(c: Vector2, r: float, tint: Color, sil: bool) -> void:
		var ring := Color(tint.r, tint.g, tint.b, 0.78 if not sil else 0.40)
		draw_arc(c, r * 0.95, 0.0, TAU, 38, ring, 3.4, false)
		draw_arc(c, r * 0.78, 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, 0.52 if not sil else 0.28), 2.0, false)
		draw_circle(c, r * 0.48, tint.darkened(0.20) if not sil else tint)
		if not sil:
			draw_circle(c, r * 0.36, tint.lightened(0.18))
			draw_circle(c, r * 0.22, tint.lightened(0.55))
			draw_circle(c + Vector2(-r * 0.12, -r * 0.12), r * 0.12, Color(1, 1, 1, 0.78))
			draw_arc(c, r * 0.87, -0.7, 1.5, 20, Color(1, 1, 1, 0.42), 1.8, false)
		draw_arc(c, r * 0.87, 2.2, 4.4, 20, Color(tint.r, tint.g, tint.b, 0.85 if not sil else 0.4), 2.0, false)
		for k in range(4):
			var a := PI * 0.25 + PI * 0.5 * float(k)
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * r * 0.50, c + d * r * 0.72, Color(tint.r, tint.g, tint.b, 0.75 if not sil else 0.34), 1.6, false)
			draw_circle(c + d * r * 0.76, maxf(1.5, r * 0.062), Color(tint.r, tint.g, tint.b, 0.9 if not sil else 0.4))

	func _draw_shard(c: Vector2, r: float, tint: Color, sil: bool) -> void:
		var top := c + Vector2(0.0, -r * 1.10)
		var tr := c + Vector2(r * 0.60, -r * 0.30)
		var br := c + Vector2(r * 0.46, r * 0.84)
		var bot := c + Vector2(0.0, r * 1.06)
		var bl := c + Vector2(-r * 0.46, r * 0.84)
		var tl := c + Vector2(-r * 0.60, -r * 0.30)
		var base_c := Color(0.20, 0.25, 0.42, 0.96).lerp(tint, 0.32 if not sil else 0.10)
		draw_colored_polygon(PackedVector2Array([top, tr, br, bot, bl, tl]), base_c)
		draw_colored_polygon(PackedVector2Array([top, tl, bl, bot]), Color(tint.r, tint.g, tint.b, 0.26 if not sil else 0.10))
		draw_colored_polygon(PackedVector2Array([top, tr, c, tl]), Color(1, 1, 1, 0.13 if not sil else 0.04))
		draw_line(top, bot, Color(tint.r, tint.g, tint.b, 0.62 if not sil else 0.30), 1.3, false)
		draw_line(tr, c + Vector2(-r * 0.10, r * 0.28), Color(tint.r, tint.g, tint.b, 0.50 if not sil else 0.24), 1.2, false)
		draw_line(bl, c + Vector2(r * 0.12, -r * 0.12), Color(tint.r, tint.g, tint.b, 0.50 if not sil else 0.24), 1.2, false)
		var outline := PackedVector2Array([top, tr, br, bot, bl, tl, top])
		draw_polyline(outline, Color(tint.r, tint.g, tint.b, 0.86 if not sil else 0.44), 1.7, false)
		if not sil:
			draw_line(top + Vector2(-r * 0.22, r * 0.30), tl + Vector2(r * 0.10, -r * 0.08), Color(1, 1, 1, 0.52), 1.6, false)
			# sparkle
			var sp := c + Vector2(r * 0.34, -r * 0.62)
			draw_line(sp + Vector2(-4.0, 0.0), sp + Vector2(4.0, 0.0), Color(1, 1, 1, 0.82), 1.4, false)
			draw_line(sp + Vector2(0.0, -4.0), sp + Vector2(0.0, 4.0), Color(1, 1, 1, 0.82), 1.4, false)
			draw_circle(sp, 1.4, Color(1, 1, 1, 0.92))

class ArchiveRecordPad:
	extends Control
	var found := false
	var viewed := false
	var is_ru := true
	var rid := ""
	var kind := ""
	var sector := ""
	var date := ""
	var author := ""
	var title := ""
	var body := ""
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")
	var _hover := 0.0
	var _hovered := false
	var _timer: Timer = null
	var _lines: Array = []
	var _last_w := -1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)
		resized.connect(_relayout)
		_timer = Timer.new()
		_timer.wait_time = 0.083
		_timer.one_shot = false
		_timer.timeout.connect(_on_tick)
		add_child(_timer)
		custom_minimum_size = Vector2(220.0, 182.0)
		_relayout()

	func _on_enter() -> void:
		_hovered = true
		if found:
			Audio.play_sfx("sfx_ui_hover", 0.90)
		_start_anim()

	func _on_exit() -> void:
		_hovered = false
		_start_anim()

	func _start_anim() -> void:
		var target := 1.0 if _hovered else 0.0
		if absf(_hover - target) > 0.0004 and _timer != null and _timer.is_stopped():
			_timer.start()

	func _on_tick() -> void:
		if _timer == null:
			return
		var target := 1.0 if _hovered else 0.0
		_hover = move_toward(_hover, target, _timer.wait_time * 10.0)
		queue_redraw()
		if absf(_hover - target) <= 0.0004:
			_timer.stop()

	func _relayout() -> void:
		if not is_inside_tree():
			return
		var w := size.x
		if w < 60.0 or absf(w - _last_w) < 0.5:
			return
		_last_w = w
		_lines = _wrap_lines(body, 15.0, maxf(120.0, w - 78.0), 80)
		var n := maxi(1, _lines.size())
		var h := 154.0 + float(n) * 20.5
		if absf(custom_minimum_size.y - h) > 0.5:
			custom_minimum_size = Vector2(200.0, h)
		queue_redraw()

	func _round_pts(r: Rect2, rad: float) -> PackedVector2Array:
		var rr := maxf(0.0, minf(rad, minf(r.size.x, r.size.y) * 0.5))
		var pts := PackedVector2Array()
		var cs: Array[Vector2] = [
			Vector2(r.end.x - rr, r.position.y + rr),
			Vector2(r.end.x - rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.end.y - rr),
			Vector2(r.position.x + rr, r.position.y + rr),
		]
		var a0s: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for ci in range(4):
			var cc: Vector2 = cs[ci]
			var a0: float = a0s[ci]
			for k in range(5):
				var ang: float = a0 + PI * 0.5 * float(k) / 4.0
				pts.append(cc + Vector2(cos(ang), sin(ang)) * rr)
		return pts

	func _fit_size(txt: String, base_fs: int, min_fs: int, max_w: float) -> int:
		var fs := base_fs
		while fs > min_fs and float(txt.length()) * float(fs) * 0.57 > max_w:
			fs -= 1
		return fs

	func _clip_text(txt: String, width: float, fs: float) -> String:
		if txt == "" or width <= 8.0:
			return ""
		var max_chars := maxi(1, int(width / maxf(4.0, fs * 0.55)))
		if txt.length() <= max_chars:
			return txt
		if max_chars <= 1:
			return "…"
		return txt.substr(0, max_chars - 1) + "…"

	func _wrap_lines(txt: String, fs: float, max_w: float, max_lines: int) -> Array:
		var out: Array = []
		if txt == "" or max_w <= 12.0:
			return out
		var font := ThemeDB.fallback_font
		var words := txt.split(" ", false)
		var cur := ""
		for w0 in words:
			var wd := str(w0)
			var trial := wd if cur == "" else cur + " " + wd
			if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x <= max_w:
				cur = trial
			else:
				if cur != "":
					out.append(cur)
					cur = ""
				if out.size() >= max_lines:
					break
				cur = wd
				while font.get_string_size(cur, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x > max_w and cur.length() > 1:
					var cut := cur.length() - 1
					while cut > 1 and font.get_string_size(cur.substr(0, cut), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x > max_w:
						cut -= 1
					out.append(cur.substr(0, cut))
					cur = cur.substr(cut)
					if out.size() >= max_lines:
						break
				if out.size() >= max_lines:
					break
		if cur != "" and out.size() < max_lines:
			out.append(cur)
		if out.size() > max_lines:
			out.resize(max_lines)
		return out

	func _mini_lock(c: Vector2, r: float, col: Color) -> void:
		draw_arc(c + Vector2(0.0, -r * 0.18), r * 0.42, PI, TAU, 10, col, 1.5, false)
		draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.12), Vector2(r * 1.10, r * 0.80)), col, true)
		draw_circle(c + Vector2(0.0, r * 0.24), r * 0.14, Color(0.04, 0.05, 0.12, 0.92))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 80.0 or h < 80.0:
			return
		if absf(w - _last_w) >= 0.5:
			_relayout()
		if _lines.is_empty():
			_lines = _wrap_lines(body, 15.0, maxf(120.0, w - 78.0), 80)
		var font := ThemeDB.fallback_font
		var hv := _hover
		var rad := 14.0
		var box := Rect2(Vector2.ZERO, Vector2(w, h))
		var edge := accent2 if found else Color(0.44, 0.53, 0.78)

		if found and (GameState.fx_glow_enabled() or hv > 0.02):
			for gi in range(2, -1, -1):
				var grow := 1.5 + float(gi) * 2.2
				draw_colored_polygon(_round_pts(Rect2(box.position - Vector2(grow, grow), box.size + Vector2(grow, grow) * 2.0), rad + grow), Color(accent2.r, accent2.g, accent2.b, (0.025 + 0.035 * hv) * (0.5 - float(gi) * 0.15)))

		var fill := Color(0.032, 0.046, 0.108, 0.92) if found else Color(0.022, 0.030, 0.072, 0.76)
		if found:
			fill = fill.lerp(Color(accent.r, accent.g, accent.b, 0.88), 0.05 + 0.06 * hv)
		else:
			fill = fill.lerp(Color(0.09, 0.12, 0.27, 0.88), hv * 0.35)
		draw_colored_polygon(_round_pts(box, rad), fill)
		# soft top sheen and screen area
		draw_colored_polygon(_round_pts(Rect2(2.0, 2.0, w - 4.0, 34.0), rad - 2.0), Color(accent2.r, accent2.g, accent2.b, 0.045 if found else 0.012))
		var screen := Rect2(22.0, 70.0, w - 44.0, h - 80.0)
		if screen.size.y > 20.0:
			draw_colored_polygon(_round_pts(screen, 8.0), Color(0.015, 0.022, 0.060, 0.54) if found else Color(0.012, 0.018, 0.048, 0.55))
			draw_rect(Rect2(screen.position.x + 4.0, screen.position.y + 2.0, screen.size.x - 8.0, minf(26.0, screen.size.y * 0.36)), Color(accent2.r, accent2.g, accent2.b, 0.030 if found else 0.008), true)
			# scanlines (stronger on encrypted pads)
			var scan_col := Color(0.55, 0.70, 0.95, 0.032 if found else 0.055)
			var sy := screen.position.y + 4.0
			while sy < screen.end.y - 3.0:
				draw_line(Vector2(screen.position.x + 5.0, sy), Vector2(screen.end.x - 5.0, sy), scan_col, 1.0, false)
				sy += 4.0
			if not found:
				var hx := screen.position.x - screen.size.y
				while hx < screen.end.x:
					var x0 := maxf(screen.position.x + 3.0, hx)
					var x1 := minf(screen.end.x - 3.0, hx + screen.size.y * 0.55)
					var y_hi := screen.position.y + 4.0 + (x1 - hx) * 0.8
					if x1 > x0 and y_hi < screen.end.y - 3.0:
						draw_line(Vector2(x0, screen.position.y + 4.0 + (x0 - hx) * 0.8), Vector2(x1, y_hi), Color(0.48, 0.60, 0.88, 0.035), 1.0, false)
					hx += 22.0
			var sout := _round_pts(screen, 8.0)
			sout.append(sout[0])
			draw_polyline(sout, Color(edge.r, edge.g, edge.b, 0.16 if found else 0.10), 1.0, false)

		# border + left terminal rail
		var outline := _round_pts(box, rad)
		outline.append(outline[0])
		var border_a := (0.34 if found else 0.18) + hv * (0.38 if found else 0.18)
		draw_polyline(outline, Color(edge.r, edge.g, edge.b, minf(0.95, border_a)), 1.5, false)
		draw_line(Vector2(11.0, 16.0), Vector2(11.0, h - 16.0), Color(edge.r, edge.g, edge.b, 0.72 if found else 0.24), 2.6, false)
		draw_circle(Vector2(11.0, 11.0), 2.0, Color(edge.r, edge.g, edge.b, 0.60 if found else 0.22))
		draw_circle(Vector2(11.0, h - 11.0), 2.0, Color(edge.r, edge.g, edge.b, 0.60 if found else 0.22))
		# corner bolts
		for bp in [Vector2(22.0, 10.0), Vector2(w - 16.0, 10.0), Vector2(22.0, h - 10.0), Vector2(w - 16.0, h - 10.0)]:
			var p: Vector2 = bp
			draw_circle(p, 1.8, Color(0.50, 0.60, 0.84, 0.20 if found else 0.10))

		# header bar
		var hdr := Rect2(24.0, 12.0, w - 48.0, 30.0)
		draw_colored_polygon(_round_pts(hdr, 8.0), Color(0.055, 0.080, 0.200, 0.90) if found else Color(0.042, 0.058, 0.140, 0.80))
		var hout := _round_pts(hdr, 8.0)
		hout.append(hout[0])
		draw_polyline(hout, Color(edge.r, edge.g, edge.b, 0.30 if found else 0.14), 1.1, false)
		# terminal prompt glyph
		var tx := hdr.position.x + 12.0
		var ty := hdr.position.y + 10.0
		var gc := Color(accent2.r, accent2.g, accent2.b, 0.86 if found else 0.42)
		draw_rect(Rect2(tx, ty, 13.0, 10.0), gc, false, 1.3)
		draw_polyline(PackedVector2Array([Vector2(tx + 3.0, ty + 3.0), Vector2(tx + 6.0, ty + 5.0), Vector2(tx + 3.0, ty + 7.0)]), gc, 1.3, false)
		draw_line(Vector2(tx + 7.2, ty + 7.0), Vector2(tx + 10.2, ty + 7.0), gc, 1.3, false)
		var kind_txt := kind.to_upper()
		var hdr_lbl := (GameState.txt("ДАТАПАД  //  ", "DATAPAD // ") + kind_txt) if found else GameState.txt("ТЕРМИНАЛ  //  АРХИВ", "TERMINAL // ARCHIVE")
		# status label + right-side audio/wave strip
		var st_txt := ""
		var st_col := Color(0.72, 0.82, 1.0, 0.80)
		if found:
			if viewed:
				st_txt = GameState.txt("✓ ПРОЧИТАНО", "✓ VIEWED")
				st_col = Color(0.50, 0.95, 0.76, 0.96)
			else:
				st_txt = GameState.txt("◈ В АРХИВЕ", "◈ ARCHIVED")
				st_col = Color(accent2.r, accent2.g, accent2.b, 0.94)
		else:
			st_txt = GameState.txt("ЗАШИФРОВАНО", "ENCRYPTED")
			st_col = Color(0.56, 0.65, 0.86, 0.76)
		var st_fs := 10
		var st_w := float(st_txt.length()) * float(st_fs) * 0.66 + 12.0
		if not found:
			st_w += 14.0
		var st_x := hdr.end.x - st_w - 8.0
		draw_string(font, Vector2(st_x, hdr.position.y + 19.4), st_txt, HORIZONTAL_ALIGNMENT_RIGHT, st_w, st_fs, st_col)
		if not found:
			_mini_lock(Vector2(st_x + 5.0, hdr.position.y + 15.0), 4.2, st_col)
			hdr_lbl = GameState.txt("ТЕРМИНАЛ  //  АРХИВ", "TERMINAL // ARCHIVE")
		var hdr_right := st_x - 10.0
		if found:
			# decorative audio playback strip + waveform bars
			var bar_c := Color(accent2.r, accent2.g, accent2.b, 0.80)
			var wf_n := 9
			var wf_x := hdr_right - 22.0 - float(wf_n) * 4.2
			var pc := Vector2(wf_x - 12.0, hdr.position.y + 15.0)
			draw_circle(pc, 7.4, Color(accent2.r, accent2.g, accent2.b, 0.18))
			draw_arc(pc, 6.8, 0.0, TAU, 18, Color(accent2.r, accent2.g, accent2.b, 0.78), 1.4, false)
			draw_colored_polygon(PackedVector2Array([pc + Vector2(-2.2, -3.6), pc + Vector2(-2.2, 3.6), pc + Vector2(3.8, 0.0)]), Color(0.92, 0.99, 1.0, 0.96))
			var hs := [4.0, 9.0, 6.0, 12.0, 8.0, 11.0, 5.0, 8.0, 4.0]
			for bi in range(wf_n):
				var bh: float = float(hs[bi])
				var bx := wf_x + float(bi) * 4.2
				draw_line(Vector2(bx, hdr.position.y + 15.0 - bh * 0.5), Vector2(bx, hdr.position.y + 15.0 + bh * 0.5), bar_c, 2.0, false)
			hdr_right = wf_x - 26.0
		var hdr_text_w := maxf(40.0, hdr_right - (hdr.position.x + 32.0))
		draw_string(font, Vector2(hdr.position.x + 32.0, hdr.position.y + 19.4), _clip_text(hdr_lbl, hdr_text_w, 11.0), HORIZONTAL_ALIGNMENT_LEFT, hdr_text_w, 11, Color(0.86, 0.94, 1.0, 0.94) if found else Color(0.62, 0.71, 0.88, 0.72))

		# metadata row: sector · date · author
		var meta := sector + "  ·  " + date + "  ·  " + author
		draw_string(font, Vector2(38.0, 59.0), _clip_text(meta, w - 76.0, 11.0), HORIZONTAL_ALIGNMENT_LEFT, w - 76.0, 11, Color(accent2.r, accent2.g, accent2.b, 0.86) if found else Color(0.48, 0.57, 0.80, 0.46))
		draw_line(Vector2(38.0, 67.0), Vector2(w - 38.0, 67.0), Color(1, 1, 1, 0.09 if found else 0.06), 1.0, false)

		# title
		var max_text_w := maxf(80.0, w - 76.0)
		if found:
			var tfs := _fit_size(title, 19, 14, max_text_w)
			var title_draw := _clip_text(title, max_text_w, float(tfs))
			draw_string(font, Vector2(39.0, 97.0), title_draw, HORIZONTAL_ALIGNMENT_LEFT, max_text_w, tfs, Color(0.0, 0.0, 0.04, 0.55))
			draw_string(font, Vector2(38.0, 96.0), title_draw, HORIZONTAL_ALIGNMENT_LEFT, max_text_w, tfs, Color(0.96, 0.985, 1.0, 0.99))
			for i in range(_lines.size()):
				draw_string(font, Vector2(38.0, 124.0 + float(i) * 20.5), str(_lines[i]), HORIZONTAL_ALIGNMENT_LEFT, max_text_w, 15, Color(0.80, 0.88, 0.99, 0.94))
			var foot := GameState.txt("✓ ПРОЧИТАНО  ·  СОХРАНЕНО В АРХИВЕ", "✓ VIEWED  ·  STORED IN ARCHIVE") if viewed else GameState.txt("◈ ЗАПИСЬ ДОСТУПНА ДЛЯ ЧТЕНИЯ", "◈ LOG AVAILABLE FOR READING")
			draw_string(font, Vector2(38.0, h - 13.0), foot, HORIZONTAL_ALIGNMENT_LEFT, w - 150.0, 10, Color(0.50, 0.95, 0.76, 0.90) if viewed else Color(accent2.r, accent2.g, accent2.b, 0.82))
		else:
			var lk_c := Vector2(w - 52.0, 91.0)
			draw_circle(lk_c, 13.0, Color(0.05, 0.07, 0.16, 0.82))
			draw_arc(lk_c, 12.0, 0.0, TAU, 20, Color(0.50, 0.60, 0.84, 0.32), 1.2, false)
			_mini_lock(lk_c, 8.0, Color(0.62, 0.72, 0.92, 0.72))
			draw_string(font, Vector2(38.0, 99.0), "? ? ?", HORIZONTAL_ALIGNMENT_LEFT, max_text_w - 40.0, 23, Color(0.66, 0.75, 0.93, 0.72))
			for i in range(_lines.size()):
				draw_string(font, Vector2(38.0, 124.0 + float(i) * 20.5), str(_lines[i]), HORIZONTAL_ALIGNMENT_LEFT, max_text_w, 15, Color(0.55, 0.64, 0.84, 0.66))
			draw_string(font, Vector2(38.0, h - 13.0), GameState.txt("◈ ИСТОЧНИК НЕ ОБНАРУЖЕН", "◈ SOURCE NOT DETECTED"), HORIZONTAL_ALIGNMENT_LEFT, w - 150.0, 10, Color(0.48, 0.57, 0.80, 0.58))
		draw_string(font, Vector2(w - 140.0, h - 13.0), "ID: " + rid, HORIZONTAL_ALIGNMENT_RIGHT, 102.0, 10, Color(0.50, 0.60, 0.82, 0.44 if found else 0.30))
