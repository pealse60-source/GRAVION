extends Node
## Root scene: switches between menus, level select, archive, settings and gameplay.

var current_screen: Node = null
var _theme: Theme

func _ready() -> void:
	_theme = UITheme.make_theme()
	get_tree().root.theme = _theme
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
