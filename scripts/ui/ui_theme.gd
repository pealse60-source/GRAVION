class_name UITheme
extends RefCounted
## Shared visual language for GRAVION.
## Dark glass sci-fi UI (indigo/blue/violet/cyan from refs/*.png) used by every menu overlay.

const BG_DARK := Color("#050817")
const PANEL_DARK := Color(0.045, 0.065, 0.17, 0.80)
const PANEL_LIGHT := Color(0.045, 0.065, 0.17, 0.78)
const PANEL_LIGHT_SOFT := Color(0.07, 0.11, 0.26, 0.55)
const BORDER_LIGHT := Color(0.45, 0.62, 1.0, 0.45)
const TEXT_LIGHT := Color("#e6f0ff")
const TEXT_MUTED := Color("#93a9d6")
const TEXT_WHITE := Color("#f2f8ff")
const ACCENT_BLUE := Color("#3d7bff")
const ACCENT_VIOLET := Color("#7b5cff")
const ACCENT_CYAN := Color("#39d5ff")
const DANGER := Color("#ff4d7d")
const SUCCESS := Color("#4be3a2")
const GOLD := Color("#ffd166")

const GLASS_BG := Color(0.032, 0.052, 0.135, 0.82)
const GLASS_CARD := Color(0.050, 0.078, 0.195, 0.62)
const GLASS_CARD_HOVER := Color(0.085, 0.130, 0.310, 0.78)

const WORLD_DEFAULT := {
	"bg": "#a9d4ff", "bg2": "#e4f3ff", "wall": "#dcebfb", "wall_edge": "#2f7fe6",
	"accent": "#3d8bff", "accent2": "#66e0ff", "glow": "#ffffff",
	"hazard": "#ff4d7d", "text": "#0e2347", "panel": "#f1f8ffe0"
}

static func palette(world: int) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var gs = tree.root.get_node_or_null("GameState")
		if gs != null and world >= 1 and gs.world_data.size() >= world:
			return gs.world_data[world - 1].get("palette", WORLD_DEFAULT)
	return WORLD_DEFAULT

static func col(pal: Dictionary, key: String) -> Color:
	var v: String = str(pal.get(key, WORLD_DEFAULT.get(key, "#ffffff")))
	return Color(v)

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	return t

static func style(bg: Color, border: Color, radius := 14, border_w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0.0, 0.015, 0.08, 0.45)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	return s

static func glass_panel_style(accent := ACCENT_VIOLET, radius := 22) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.032, 0.052, 0.135, 0.84)
	s.border_color = Color(accent.r, accent.g, accent.b, 0.46)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	s.shadow_color = Color(0.0, 0.01, 0.06, 0.55)
	s.shadow_size = 22
	s.shadow_offset = Vector2(0, 10)
	s.anti_aliasing = true
	return s

static func glass_card_style(accent := ACCENT_VIOLET, radius := 16, strong := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.050, 0.078, 0.195, 0.64 if not strong else 0.72)
	s.border_color = Color(accent.r, accent.g, accent.b, 0.52 if strong else 0.26)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.shadow_color = Color(0.0, 0.015, 0.08, 0.34)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	return s

static func pill_style(accent := ACCENT_CYAN, radius := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.45, 0.66)
	s.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.anti_aliasing = true
	return s

static func light_panel_style() -> StyleBoxFlat:
	# Legacy alias: the old white panel is intentionally gone, always dark glass.
	return glass_panel_style(ACCENT_VIOLET, 20)

static func dark_panel_style(accent := ACCENT_VIOLET) -> StyleBoxFlat:
	return glass_panel_style(accent, 18)

static func button_style(primary := false) -> StyleBoxFlat:
	if primary:
		var sp := style(Color(0.20, 0.16, 0.58, 0.92), Color(0.66, 0.86, 1.0, 0.72), 14, 1)
		return sp
	return style(Color(0.06, 0.09, 0.22, 0.72), Color(0.48, 0.64, 1.0, 0.38), 14, 1)

static func apply_button(btn: Button, primary := false, dark := false) -> void:
	# Dark-only fallback for any legacy Button that is not a NeonButton.
	btn.add_theme_stylebox_override("normal", button_style(primary))
	btn.add_theme_stylebox_override("hover", style(Color(0.13, 0.18, 0.42, 0.92), ACCENT_CYAN, 14, 1))
	btn.add_theme_stylebox_override("pressed", style(Color(0.22, 0.18, 0.58, 0.96), ACCENT_CYAN, 14, 1))
	btn.add_theme_stylebox_override("disabled", style(Color(0.04, 0.055, 0.14, 0.55), Color(0.35, 0.45, 0.70, 0.25), 14, 1))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.55, 0.78, 0.55))
	btn.add_theme_font_size_override("font_size", 18)
	btn.focus_mode = Control.FOCUS_ALL

static func label(text: String, size := 18, color := TEXT_LIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func fade_in(node: CanvasItem, delay := 0.0, dur := 0.24) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.modulate.a = 0.0
	if not node.is_inside_tree():
		node.modulate.a = 1.0
		return
	var tw := node.create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(node, "modulate:a", 1.0, dur)

static func style_scroll(scroll: ScrollContainer, accent := ACCENT_CYAN) -> void:
	if scroll == null:
		return
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var vb: VScrollBar = scroll.get_v_scroll_bar()
	if vb == null:
		return
	vb.custom_minimum_size = Vector2(10, 0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.06, 0.09, 0.22, 0.45)
	track.set_corner_radius_all(5)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(accent.r, accent.g, accent.b, 0.72)
	grab.set_corner_radius_all(5)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	grab.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
	grab.shadow_size = 5
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(0.78, 0.90, 1.0, 0.92)
	var grab_pr := grab.duplicate() as StyleBoxFlat
	grab_pr.bg_color = Color(accent.r, accent.g, accent.b, 0.95)
	vb.add_theme_stylebox_override("scroll", track)
	vb.add_theme_stylebox_override("scroll_focus", track)
	vb.add_theme_stylebox_override("grabber", grab)
	vb.add_theme_stylebox_override("grabber_highlight", grab_hi)
	vb.add_theme_stylebox_override("grabber_pressed", grab_pr)

static func draw_glow_circle(ci: CanvasItem, pos: Vector2, r: float, color: Color, steps := 4) -> void:
	for i in range(steps, 0, -1):
		var k := float(i) / float(steps)
		ci.draw_circle(pos, r * (0.6 + k * 0.8), Color(color.r, color.g, color.b, 0.07 * (1.0 - k) + 0.03))

static func rarity_color(rarity: String) -> Color:
	match rarity:
		"common": return Color("#8fb3d9")
		"rare": return ACCENT_CYAN
		"epic": return ACCENT_VIOLET
		"legendary": return GOLD
	return TEXT_WHITE
