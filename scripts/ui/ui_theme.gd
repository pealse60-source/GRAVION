class_name UITheme
extends RefCounted
## Shared visual language for GRAVION.
## Light translucent menus (per MASTER_PROMPT) + neon sci-fi gameplay palettes from refs.

const BG_DARK := Color("#070a1c")
const PANEL_DARK := Color(0.07, 0.09, 0.21, 0.86)
const PANEL_LIGHT := Color(0.94, 0.96, 1.0, 0.88)
const PANEL_LIGHT_SOFT := Color(0.98, 0.99, 1.0, 0.72)
const BORDER_LIGHT := Color(0.55, 0.68, 0.98, 0.7)
const TEXT_LIGHT := Color("#1c2547")
const TEXT_MUTED := Color("#5a678f")
const TEXT_WHITE := Color("#eaf2ff")
const ACCENT_BLUE := Color("#3d7bff")
const ACCENT_VIOLET := Color("#7b5cff")
const ACCENT_CYAN := Color("#39d5ff")
const DANGER := Color("#ff4d7d")
const SUCCESS := Color("#4be3a2")
const GOLD := Color("#ffd166")

const WORLD_DEFAULT := {
	"bg": "#070a1c", "bg2": "#121a44", "wall": "#18244e", "wall_edge": "#39d5ff",
	"accent": "#7b5cff", "accent2": "#39d5ff", "glow": "#6a7dff",
	"hazard": "#ff4d7d", "text": "#eaf2ff", "panel": "#131a3acc"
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
	s.shadow_color = Color(0.05, 0.08, 0.25, 0.18)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	return s

static func light_panel_style() -> StyleBoxFlat:
	return style(PANEL_LIGHT, BORDER_LIGHT, 18, 2)

static func dark_panel_style(accent := ACCENT_VIOLET) -> StyleBoxFlat:
	return style(PANEL_DARK, Color(accent.r, accent.g, accent.b, 0.55), 14, 2)

static func button_style(primary := false) -> StyleBoxFlat:
	if primary:
		var s := style(Color(0.42, 0.36, 0.92, 0.92), Color(0.78, 0.72, 1.0, 0.95), 14, 2)
		return s
	return style(Color(1, 1, 1, 0.72), BORDER_LIGHT, 14, 1)

static func apply_button(btn: Button, primary := false, dark := false) -> void:
	btn.add_theme_stylebox_override("normal", button_style(primary))
	btn.add_theme_stylebox_override("hover", style(Color(0.55, 0.62, 0.98, 0.92), ACCENT_BLUE, 14, 2))
	btn.add_theme_stylebox_override("pressed", style(Color(0.32, 0.28, 0.78, 0.98), ACCENT_CYAN, 14, 2))
	btn.add_theme_stylebox_override("disabled", style(Color(0.8, 0.83, 0.9, 0.55), Color(0.7, 0.74, 0.85, 0.5), 14, 1))
	var fg := TEXT_WHITE if primary or dark else TEXT_LIGHT
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.5, 0.65, 0.8))
	btn.add_theme_font_size_override("font_size", 18)
	btn.focus_mode = Control.FOCUS_ALL

static func label(text: String, size := 18, color := TEXT_LIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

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
