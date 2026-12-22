extends Control
## Archive: collectible items and station records in the dark glass sci-fi style.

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
		_content.custom_minimum_size = Vector2(maxf(620.0, vp.x - 190.0), 0.0)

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
			UITheme.fade_in(node, 0.02 + float(i) * 0.022, 0.24)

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
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_grid)
	for item in items:
		var def_id := str(item.get("id", ""))
		var found: bool = found_defs.has(def_id)
		var rc := UITheme.rarity_color(str(item.get("rarity", "common")))
		var card := PanelContainer.new()
		var st := UITheme.glass_card_style(rc, 16, found)
		if not found:
			st.bg_color = Color(0.035, 0.052, 0.13, 0.50)
			st.border_color = Color(rc.r, rc.g, rc.b, 0.22)
		card.add_theme_stylebox_override("panel", st)
		card.custom_minimum_size = Vector2(260, 232)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		card.add_child(v)
		var icon := Label.new()
		icon.text = "◆" if str(item.get("shape", "")) != "gear" else "⚙"
		if str(item.get("shape", "")) == "core":
			icon.text = "●"
		elif str(item.get("shape", "")) == "cube":
			icon.text = "◈"
		elif str(item.get("shape", "")) == "shard":
			icon.text = "✦"
		icon.add_theme_font_size_override("font_size", 42)
		icon.add_theme_color_override("font_color", Color(str(item.get("color", "#7b5cff"))) if found else Color(0.55, 0.63, 0.82, 0.35))
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(icon)
		var nm := UITheme.label(GameState.item_name(item) if found else "???", 18, UITheme.TEXT_WHITE if found else UITheme.TEXT_MUTED)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nm)
		var rar := str(item.get("rarity", "common"))
		var rar_map := {"common": "Обычный", "rare": "Редкий", "epic": "Эпический", "legendary": "Легендарный"}
		var rarname := GameState.txt(str(rar_map.get(rar, rar)), rar.capitalize())
		var rl := UITheme.label(rarname + "  •  " + GameState.txt("Мир %d" % int(item.get("world", 1)), "World %d" % int(item.get("world", 1))), 13, rc if found else UITheme.TEXT_MUTED)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(rl)
		var desc_text := GameState.item_desc(item) if found else GameState.txt("Предмет ещё не найден. Исследуйте комнаты станции.", "Not found yet. Explore the station rooms.")
		var desc := UITheme.label(desc_text, 13, Color(0.68, 0.78, 0.95, 0.86))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(224, 0)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(desc)
		if found:
			var loc := UITheme.label(str(loc_by_def.get(def_id, GameState.txt("Место скрыто", "Location hidden"))), 13, UITheme.ACCENT_CYAN)
			loc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(loc)
		_grid.add_child(card)
		_fade_nodes.append(card)

func _fill_records() -> void:
	var records: Array = GameState.story_data.get("records", [])
	var found_count := 0
	for rec in records:
		if GameState.has_record(str(rec.get("id", ""))):
			found_count += 1
	_count_lbl.text = GameState.txt("Записи: %d / %d" % [found_count, records.size()], "Logs: %d / %d" % [found_count, records.size()])
	var is_ru := str(GameState.settings.get("language", "ru")) == "ru"
	for rec in records:
		var rid := str(rec.get("id", ""))
		var found := GameState.has_record(rid)
		var card := PanelContainer.new()
		var edge_col := UITheme.ACCENT_VIOLET if found else Color(0.42, 0.52, 0.78, 0.35)
		var st := UITheme.glass_card_style(edge_col, 15, found)
		if not found:
			st.bg_color = Color(0.035, 0.052, 0.13, 0.46)
			st.border_color = Color(0.42, 0.52, 0.78, 0.20)
		card.add_theme_stylebox_override("panel", st)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		card.add_child(v)
		if found:
			var kind := str(rec.get("kind", "record"))
			var kind_map := {"intro": "Пробуждение", "final": "Финал", "record": "Запись", "boss": "После босса", "secret": "Секрет"}
			var kind_txt := GameState.txt(str(kind_map.get(kind, kind)), kind.capitalize())
			var title_row := UITheme.label(str(rec.get("title_ru" if is_ru else "title_en", rid)), 18, UITheme.TEXT_WHITE)
			v.add_child(title_row)
			var kind_lbl := UITheme.label("[" + kind_txt + "]", 12, UITheme.ACCENT_CYAN)
			v.add_child(kind_lbl)
			var text := UITheme.label(GameState.record_text(rec), 15, Color(0.74, 0.83, 0.97, 0.90))
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.custom_minimum_size = Vector2(620, 0)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(text)
			if rid in GameState.progress.get("records_viewed", []):
				var viewed := UITheme.label(GameState.txt("✓ прочитано", "✓ viewed"), 12, UITheme.SUCCESS)
				v.add_child(viewed)
		else:
			var title_locked := UITheme.label("???  [" + GameState.txt("запись не найдена", "log not found") + "]", 17, UITheme.TEXT_MUTED)
			v.add_child(title_locked)
			var hint := UITheme.label(GameState.txt("Продолжайте исследовать станцию, чтобы найти этот фрагмент.", "Keep exploring the station to find this fragment."), 14, Color(0.60, 0.70, 0.90, 0.70))
			v.add_child(hint)
		_content.add_child(card)
		_fade_nodes.append(card)
