extends Control
## Archive: collectible items and station records.

var main: Node
var _mode := "items"
var _content: VBoxContainer
var _grid: GridContainer
var _panel: PanelContainer
var _items_btn: Button
var _records_btn: Button
var _count_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_rebuild()

func _build() -> void:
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
	var title := UITheme.label(GameState.txt("Архив находок", "Archive"), 30, UITheme.TEXT_LIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_items_btn = Button.new()
	_items_btn.text = GameState.txt("Находки", "Collectibles")
	_items_btn.custom_minimum_size = Vector2(150, 46)
	UITheme.apply_button(_items_btn, true)
	_items_btn.pressed.connect(_set_mode.bind("items"))
	top.add_child(_items_btn)
	_records_btn = Button.new()
	_records_btn.text = GameState.txt("Записи станции", "Station Logs")
	_records_btn.custom_minimum_size = Vector2(180, 46)
	UITheme.apply_button(_records_btn, false)
	_records_btn.pressed.connect(_set_mode.bind("records"))
	top.add_child(_records_btn)
	_count_lbl = UITheme.label("", 16, UITheme.TEXT_MUTED)
	top.add_child(_count_lbl)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.light_panel_style())
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(1100, 0)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)

func _layout() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	if _panel != null:
		_panel.position = Vector2(40, 92)
		_panel.size = Vector2(vp.x - 80, vp.y - 112)

func _set_mode(m: String) -> void:
	_mode = m
	_rebuild()

func _rebuild() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		c.queue_free()
	_grid = null
	UITheme.apply_button(_items_btn, _mode == "items")
	UITheme.apply_button(_records_btn, _mode == "records")
	if _mode == "items":
		_fill_items()
	else:
		_fill_records()

func _derive_location(uid: String) -> String:
	if uid.begins_with("l"):
		var num := uid.substr(1, 3)
		if num.is_valid_int():
			return GameState.txt("Уровень %d" % int(num), "Level %d" % int(num))
		return uid
	if uid.begins_with("secret_"):
		return GameState.txt("Секретная комната", "Secret room") + " " + uid.replace("secret_", "№")
	if uid.begins_with("trial_"):
		return GameState.txt("Испытание", "Trial") + " " + uid.replace("trial_", "№")
	return ""

func _fill_items() -> void:
	var items: Array = GameState.collectibles_data.get("collectibles", [])
	var found_defs := GameState.collected_defs()
	var loc_by_def := {}
	for uid in GameState.progress.get("collectibles", {}).keys():
		loc_by_def[str(GameState.progress["collectibles"][uid])] = _derive_location(str(uid))
	_count_lbl.text = GameState.txt("Найдено: %d / %d" % [found_defs.size(), items.size()], "Found: %d / %d" % [found_defs.size(), items.size()])
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_grid)
	for item in items:
		var def_id := str(item.get("id", ""))
		var found: bool = found_defs.has(def_id)
		var card := PanelContainer.new()
		var rc := UITheme.rarity_color(str(item.get("rarity", "common")))
		card.add_theme_stylebox_override("panel", UITheme.style(Color(1, 1, 1, 0.78), Color(rc.r, rc.g, rc.b, 0.8 if found else 0.25), 14, 2))
		card.custom_minimum_size = Vector2(270, 224)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var icon := Label.new()
		icon.text = "◆" if str(item.get("shape", "")) != "gear" else "⚙"
		if str(item.get("shape", "")) == "core":
			icon.text = "●"
		elif str(item.get("shape", "")) == "cube":
			icon.text = "◈"
		elif str(item.get("shape", "")) == "shard":
			icon.text = "✦"
		icon.add_theme_font_size_override("font_size", 40)
		icon.add_theme_color_override("font_color", Color(str(item.get("color", "#7b5cff"))) if found else Color(0.6, 0.65, 0.8, 0.35))
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(icon)
		var nm := UITheme.label(GameState.item_name(item) if found else "???", 18, UITheme.TEXT_LIGHT)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nm)
		var rar := str(item.get("rarity", "common"))
		var rarname := GameState.txt({"common": "Обычный", "rare": "Редкий", "epic": "Эпический", "legendary": "Легендарный"}.get(rar, rar), rar.capitalize())
		var rl := UITheme.label(rarname + "  •  " + GameState.txt("Мир %d" % int(item.get("world", 1)), "World %d" % int(item.get("world", 1))), 13, rc if found else UITheme.TEXT_MUTED)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(rl)
		var desc_text := GameState.item_desc(item) if found else GameState.txt("Предмет ещё не найден. Исследуйте комнаты станции.", "Not found yet. Explore the station rooms.")
		var desc := UITheme.label(desc_text, 13, UITheme.TEXT_MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(240, 0)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(desc)
		if found:
			var loc := UITheme.label(str(loc_by_def.get(def_id, GameState.txt("Место скрыто", "Location hidden"))), 13, UITheme.ACCENT_VIOLET)
			loc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(loc)
		_grid.add_child(card)

func _fill_records() -> void:
	var records: Array = GameState.story_data.get("records", [])
	var found_count := 0
	for rec in records:
		if GameState.has_record(str(rec.get("id", ""))):
			found_count += 1
	_count_lbl.text = GameState.txt("Записей: %d / %d" % [found_count, records.size()], "Logs: %d / %d" % [found_count, records.size()])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	for rec in records:
		var rid := str(rec.get("id", ""))
		var found := GameState.has_record(rid)
		var card := PanelContainer.new()
		var edge := UITheme.ACCENT_VIOLET if found else Color(0.7, 0.74, 0.85, 0.4)
		card.add_theme_stylebox_override("panel", UITheme.style(Color(1, 1, 1, 0.72), edge, 12, 1 if not found else 2))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		if found:
			var kind := str(rec.get("kind", "record"))
			var kind_txt := GameState.txt({"intro": "Пробуждение", "final": "Финал", "record": "Запись", "boss": "После босса", "secret": "Секрет"}.get(kind, kind), kind.capitalize())
			var title_row := UITheme.label(str(rec.get("title_ru" if is_ru else "title_en", rid)) + "   [" + kind_txt + "]", 18, UITheme.TEXT_LIGHT)
			v.add_child(title_row)
			var text := UITheme.label(GameState.record_text(rec), 15, UITheme.TEXT_MUTED)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.custom_minimum_size = Vector2(1000, 0)
			v.add_child(text)
			if rid in GameState.progress.get("records_viewed", []):
				var viewed := UITheme.label(GameState.txt("✓ прочитано", "✓ viewed"), 12, UITheme.SUCCESS)
				v.add_child(viewed)
		else:
			var title_locked := UITheme.label("???  [" + GameState.txt("запись не найдена", "log not found") + "]", 17, UITheme.TEXT_MUTED)
			v.add_child(title_locked)
			var hint := UITheme.label(GameState.txt("Продолжайте исследовать станцию, чтобы найти этот фрагмент.", "Keep exploring the station to find this fragment."), 14, UITheme.TEXT_MUTED)
			v.add_child(hint)
		_content.add_child(card)

func _draw() -> void:
	var vp := size
	if vp.x < 10.0:
		vp = get_viewport_rect().size
	for i in range(10):
		var k := float(i) / 9.0
		draw_rect(Rect2(0, vp.y * k, vp.x, vp.y / 9.0 + 1.0), Color("#f4f7ff").lerp(Color("#e6ecff"), k))
	draw_circle(Vector2(vp.x - 100, 80), 200.0, Color(0.48, 0.36, 1.0, 0.07))
