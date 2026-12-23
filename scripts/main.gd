extends Node
## Root scene: switches between menus, level select, archive, settings and gameplay.

var current_screen: Node = null
var _theme: Theme
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _monitor_layer: CanvasLayer
var _monitor_label: Label
var _monitor_acc := 0.0

func _ready() -> void:
	_theme = UITheme.make_theme()
	get_tree().root.theme = _theme
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 120
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color("#04071a")
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.anchor_right = 1.0
	_fade_rect.anchor_bottom = 1.0
	_fade_rect.modulate.a = 0.0
	_fade_layer.add_child(_fade_rect)
	_build_debug_monitor()
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	show_menu()

func _build_debug_monitor() -> void:
	_monitor_layer = CanvasLayer.new()
	_monitor_layer.layer = 130
	add_child(_monitor_layer)
	_monitor_label = Label.new()
	_monitor_label.position = Vector2(12, 10)
	_monitor_label.add_theme_font_size_override("font_size", 13)
	_monitor_label.add_theme_color_override("font_color", Color("#b8ffcf"))
	_monitor_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_monitor_label.add_theme_constant_override("outline_size", 3)
	_monitor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monitor_layer.add_child(_monitor_label)
	_monitor_layer.visible = bool(GameState.settings.get("debug_monitor", false))

func _on_settings_changed() -> void:
	if _monitor_layer != null:
		_monitor_layer.visible = bool(GameState.settings.get("debug_monitor", false))

func _process(delta: float) -> void:
	if _monitor_layer == null or not _monitor_layer.visible:
		return
	_monitor_acc += delta
	if _monitor_acc < 0.25:
		return
	_monitor_acc = 0.0
	var fps := Engine.get_frames_per_second()
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_monitor_label.text = "FPS: %d  (cap %d)\nDraw calls: %d\nNodes/objects: %d\nProcess: %.2f ms\nPhysics: %.2f ms" % [
		int(fps), Engine.max_fps, int(draw_calls), int(objects), proc_ms, phys_ms]

func _clear_screen() -> void:
	if current_screen != null and is_instance_valid(current_screen):
		if current_screen.get_parent() == self:
			remove_child(current_screen)
		current_screen.queue_free()
	current_screen = null

func _set_screen(node: Node) -> void:
	_clear_screen()
	current_screen = node
	add_child(node)
	# Smooth screen transitions: new screen eases in while a brief dark veil lifts.
	if node is CanvasItem:
		var ci: CanvasItem = node
		ci.modulate.a = 0.0
		var tw := ci.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(ci, "modulate:a", 1.0, 0.22)
	if _fade_rect != null and is_instance_valid(_fade_rect):
		_fade_rect.modulate.a = 0.40
		var ft := _fade_rect.create_tween()
		ft.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		ft.tween_property(_fade_rect, "modulate:a", 0.0, 0.26)

func show_menu() -> void:
	get_tree().paused = false
	Audio.set_music("menu")
	var s = preload("res://scripts/ui/main_menu.gd").new()
	s.main = self
	_set_screen(s)

func show_level_select() -> void:
	get_tree().paused = false
	var s = preload("res://scripts/ui/level_select.gd").new()
	s.main = self
	_set_screen(s)

func show_settings() -> void:
	get_tree().paused = false
	var s = preload("res://scripts/ui/settings.gd").new()
	s.main = self
	_set_screen(s)

func show_archive() -> void:
	get_tree().paused = false
	var s = preload("res://scripts/ui/archive.gd").new()
	s.main = self
	_set_screen(s)

func show_about() -> void:
	get_tree().paused = false
	var s = preload("res://scripts/ui/about.gd").new()
	s.main = self
	_set_screen(s)

func show_gameplay(level_id) -> void:
	get_tree().paused = false
	var lm := LevelManager.new()
	lm.setup(level_id, self)
	_set_screen(lm)
