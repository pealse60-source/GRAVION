extends Node
## Root scene: switches between menus, level select, archive, settings and gameplay.

var current_screen: Node = null
var _theme: Theme
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect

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
	show_menu()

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
