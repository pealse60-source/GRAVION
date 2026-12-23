class_name Room
extends Node2D
## Builds a data-driven puzzle room from JSON grid (32x18, 36px tiles).

signal doors_opened
signal exit_reached
signal story_found(record_id)
signal collectible_taken(uid, def_id)

const Objects = preload("res://scripts/gameplay/objects.gd")
const TILE := 36.0
const COLS := 32
const ROWS := 18
const DIR_VECTORS := {
	"down": Vector2(0, 1), "up": Vector2(0, -1),
	"left": Vector2(-1, 0), "right": Vector2(1, 0),
}
const DIR_INDICES := {"down": 0, "up": 1, "left": 2, "right": 3}
const MAX_LIVE_PARTICLES := 40
const MAX_ACTIVE_BURSTS := 4
const MAX_GRAVITY_FX := 4

## Static room artwork (background + detailed wall tiles) lives on its own canvas item,
## so animated objects/bursts don't force re-recording hundreds of tile primitives each frame.
class RoomArt:
	extends Node2D
	var art_palette: Dictionary = {}
	var art_grid: Array = []
	var stars: Array = []
	var world := 1
	var _last_view := Rect2()
	var _has_view := false
	const TILE := 36.0
	const COLS := 32
	const ROWS := 18
	const CULL_MARGIN_TILES := 2

	func _ready() -> void:
		if not GameState.settings_changed.is_connected(_on_settings_changed):
			GameState.settings_changed.connect(_on_settings_changed)

	func _on_settings_changed() -> void:
		queue_redraw()

	func _view_rect_local() -> Rect2:
		var vp := get_viewport()
		if vp == null:
			return Rect2(0.0, 0.0, COLS * TILE, ROWS * TILE)
		var inv := get_global_transform_with_canvas().affine_inverse()
		var vr := vp.get_visible_rect()
		var p0: Vector2 = inv * vr.position
		var p1: Vector2 = inv * vr.end
		return Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)),
			Vector2(absf(p1.x - p0.x), absf(p1.y - p0.y)))

	func _process(_delta: float) -> void:
		# Only re-record artwork when the camera view actually moves (culled tiles).
		var vr := _view_rect_local()
		if not _has_view or vr.position.distance_to(_last_view.position) > 0.75 \
				or absf(vr.size.x - _last_view.size.x) > 0.75 \
				or absf(vr.size.y - _last_view.size.y) > 0.75:
			_last_view = vr
			_has_view = true
			queue_redraw()

	func _cell(cx: int, cy: int) -> String:
		if cy < 0 or cy >= art_grid.size():
			return "#"
		var row: String = art_grid[cy]
		if cx < 0 or cx >= row.length():
			return "#"
		return row[cx]

	func _draw() -> void:
		if art_palette.is_empty():
			art_palette = UITheme.WORLD_DEFAULT
		var bg := UITheme.col(art_palette, "bg")
		var bg2 := UITheme.col(art_palette, "bg2")
		var wall := UITheme.col(art_palette, "wall")
		var edge_col := UITheme.col(art_palette, "wall_edge")
		var accent := UITheme.col(art_palette, "accent")
		var accent2 := UITheme.col(art_palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var room_size := Vector2(COLS * TILE, ROWS * TILE)

		_draw_backdrop(room_size, bg, bg2, wall, edge_col, accent, accent2, glow_on)

		var view := _view_rect_local()
		if not _has_view:
			_last_view = view
			_has_view = true
		var margin := CULL_MARGIN_TILES * TILE
		var vx0 := view.position.x - margin
		var vy0 := view.position.y - margin
		var vx1 := view.end.x + margin
		var vy1 := view.end.y + margin
		var tx0 := clampi(int(floor(vx0 / TILE)), 0, COLS - 1)
		var tx1 := clampi(int(floor(vx1 / TILE)), 0, COLS - 1)
		var ty0 := clampi(int(floor(vy0 / TILE)), 0, ROWS - 1)
		var ty1 := clampi(int(floor(vy1 / TILE)), 0, ROWS - 1)

		# --- subtle world art_grid over the backdrop, under the walls ---
		for x in range(0, COLS + 1, 4):
			if x * TILE < vx0 or x * TILE > vx1:
				continue
			draw_line(Vector2(x * TILE, maxf(0.0, vy0)), Vector2(x * TILE, minf(room_size.y, vy1)), Color(edge_col.r, edge_col.g, edge_col.b, 0.040), 1.0, false)
		for y in range(0, ROWS + 1, 4):
			if y * TILE < vy0 or y * TILE > vy1:
				continue
			draw_line(Vector2(maxf(0.0, vx0), y * TILE), Vector2(minf(room_size.x, vx1), y * TILE), Color(edge_col.r, edge_col.g, edge_col.b, 0.040), 1.0, false)
		for x in range(maxi(1, tx0), mini(COLS, tx1 + 1)):
			draw_line(Vector2(x * TILE, maxf(0.0, vy0)), Vector2(x * TILE, minf(room_size.y, vy1)), Color(edge_col.r, edge_col.g, edge_col.b, 0.016), 1.0, false)
		for y in range(maxi(1, ty0), mini(ROWS, ty1 + 1)):
			draw_line(Vector2(maxf(0.0, vx0), y * TILE), Vector2(minf(room_size.x, vx1), y * TILE), Color(edge_col.r, edge_col.g, edge_col.b, 0.016), 1.0, false)

		# --- detailed wall panels (only tiles intersecting the camera view + 2 tiles) ---
		var max_y: int = mini(art_grid.size() - 1, ty1)
		for y in range(ty0, max_y + 1):
			var row: String = art_grid[y]
			var max_x: int = mini(row.length() - 1, tx1)
			for x in range(tx0, max_x + 1):
				if row[x] != "#":
					continue
				_draw_wall_tile(x, y, x * TILE, y * TILE, wall, edge_col, accent, accent2, glow_on)

	func _soft_glow(c: Vector2, r: float, col: Color, steps := 5) -> void:
		for i in range(steps, 0, -1):
			var k := float(i) / float(steps)
			draw_circle(c, r * (0.35 + 0.65 * k), Color(col.r, col.g, col.b, col.a / float(steps)))

	func _room_cloud(c: Vector2, s: float, col: Color, shade: Color, a: float) -> void:
		draw_circle(c + Vector2(-s * 0.55, s * 0.10), s * 0.34, Color(shade.r, shade.g, shade.b, a * 0.85))
		draw_circle(c + Vector2(s * 0.45, s * 0.10), s * 0.28, Color(shade.r, shade.g, shade.b, a * 0.85))
		draw_circle(c + Vector2(-s * 0.25, -s * 0.12), s * 0.42, Color(col.r, col.g, col.b, a))
		draw_circle(c + Vector2(s * 0.22, -s * 0.18), s * 0.48, Color(col.r, col.g, col.b, a))
		draw_circle(c + Vector2(s * 0.65, s * 0.02), s * 0.30, Color(col.r, col.g, col.b, a * 0.96))

	func _draw_backdrop(room_size: Vector2, bg: Color, bg2: Color, wall: Color, edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		# vertical sky/atmosphere gradient
		for i in range(18):
			var k := float(i) / 17.0
			var c := bg.lerp(bg2, smoothstep(0.0, 1.0, k))
			draw_rect(Rect2(0.0, room_size.y * k, room_size.x, room_size.y / 17.0 + 1.0), c)
		match world:
			1:
				_draw_backdrop_w1(room_size, bg, bg2, wall, edge_col, accent, accent2, glow_on)
			3:
				_draw_backdrop_w3(room_size, bg, bg2, wall, edge_col, accent, accent2, glow_on)
			2:
				_draw_backdrop_w2(room_size, bg, bg2, wall, edge_col, accent, accent2, glow_on)
			4:
				_draw_backdrop_w4(room_size, bg, bg2, wall, edge_col, accent, accent2, glow_on)
			_:
				_draw_backdrop_w5(room_size, bg, bg2, wall, edge_col, accent, accent2, glow_on)

	func _draw_backdrop_w1(room_size: Vector2, _bg: Color, _bg2: Color, wall: Color, edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		# Dark indigo abandoned station: cold nebula haze, distant ruined spans and
		# tiny lit windows. No white sky / white clouds (those belong to the menu).
		var far := wall.darkened(0.30)
		var steel := wall.lightened(0.05)
		if glow_on:
			_soft_glow(Vector2(room_size.x * 0.72, room_size.y * 0.20), 290.0, Color(accent.r, accent.g, accent.b, 0.16), 6)
			_soft_glow(Vector2(room_size.x * 0.20, room_size.y * 0.72), 250.0, Color(accent2.r, accent2.g, accent2.b, 0.10), 5)
		# faint distant starfield
		for st in stars:
			var sp: Vector2 = st["p"]
			var sr: float = float(st["r"])
			var sa: float = float(st["a"])
			draw_circle(sp, sr * 0.85, Color(accent2.r, accent2.g, accent2.b, sa * 0.55))
		# huge broken station ring / gravity arch in the deep background
		var arch_c := Vector2(room_size.x * 0.58, room_size.y * 0.52)
		var arch_r := 178.0
		draw_arc(arch_c, arch_r, PI * 0.94, PI * 1.86, 44, Color(edge_col.r, edge_col.g, edge_col.b, 0.13), 18.0, false)
		draw_arc(arch_c, arch_r - 12.0, PI * 0.98, PI * 1.82, 40, Color(edge_col.r, edge_col.g, edge_col.b, 0.34), 2.0, false)
		draw_arc(arch_c, arch_r - 28.0, PI * 1.02, PI * 1.78, 36, Color(accent.r, accent.g, accent.b, 0.24), 2.2, false)
		for k in range(7):
			var ka := PI * (1.02 + float(k) * 0.125)
			var kp := arch_c + Vector2(cos(ka), sin(ka)) * (arch_r - 20.0)
			draw_circle(kp, 2.2, Color(accent2.r, accent2.g, accent2.b, 0.42))
		# ruined station towers / gantries with neon rims
		for i in range(7):
			var bx := room_size.x * (0.03 + float(i) * 0.145)
			var bw := 36.0 + float((i * 11) % 4) * 13.0
			var bh := 86.0 + float((i * 43) % 5) * 34.0
			var by := room_size.y - bh
			var body := PackedVector2Array([
				Vector2(bx, room_size.y + 2.0), Vector2(bx + 5.0, by),
				Vector2(bx + bw - 6.0, by + 10.0), Vector2(bx + bw, room_size.y + 2.0),
			])
			draw_colored_polygon(body, Color(far.r, far.g, far.b, 0.62))
			draw_polyline(PackedVector2Array([
				Vector2(bx + 5.0, by), Vector2(bx + bw - 6.0, by + 10.0)
			]), Color(edge_col.r, edge_col.g, edge_col.b, 0.36), 1.8, false)
			# antenna mast + lit windows
			draw_line(Vector2(bx + bw * 0.5, by + 4.0), Vector2(bx + bw * 0.5, by - 22.0),
				Color(steel.r, steel.g, steel.b, 0.55), 1.6, false)
			draw_circle(Vector2(bx + bw * 0.5, by - 23.0), 1.5,
				Color(accent2.r, accent2.g, accent2.b, 0.72))
			for j in range(3):
				var wy := by + 28.0 + float(j) * 20.0
				draw_rect(Rect2(bx + 10.0, wy, 5.0, 3.0),
					Color(accent2.r, accent2.g, accent2.b, 0.30 + 0.10 * float((i + j) % 3)))
				draw_rect(Rect2(bx + bw - 15.0, wy, 5.0, 3.0),
					Color(accent.r, accent.g, accent.b, 0.34))
		# suspended cable lines and horizon haze
		for i in range(3):
			var ly := room_size.y * (0.34 + float(i) * 0.16)
			draw_line(Vector2(0.0, ly), Vector2(room_size.x, ly), Color(edge_col.r, edge_col.g, edge_col.b, 0.05), 2.0, false)
		draw_rect(Rect2(0.0, room_size.y * 0.88, room_size.x, room_size.y * 0.12),
			Color(accent.r, accent.g, accent.b, 0.045), true)

	func _draw_backdrop_w2(room_size: Vector2, _bg: Color, _bg2: Color, wall: Color, _edge: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		var far := wall.darkened(0.42)
		var steel := wall.darkened(0.18)
		if glow_on:
			_soft_glow(Vector2(room_size.x * 0.62, room_size.y * 0.82), 300.0, Color(accent.r, accent.g, accent.b, 0.26), 6)
			_soft_glow(Vector2(room_size.x * 0.14, room_size.y * 0.30), 190.0, Color(accent2.r, accent2.g, accent2.b, 0.12), 4)
		# gantry beams and steel supports
		draw_rect(Rect2(0.0, room_size.y * 0.24, room_size.x, 10.0), Color(steel.r, steel.g, steel.b, 0.72))
		draw_rect(Rect2(0.0, room_size.y * 0.24, room_size.x, 2.0), Color(accent2.r, accent2.g, accent2.b, 0.35))
		for i in range(6):
			var gx := room_size.x * (0.08 + float(i) * 0.17)
			draw_line(Vector2(gx, room_size.y * 0.24), Vector2(gx, room_size.y), Color(steel.r, steel.g, steel.b, 0.55), 5.0, false)
			draw_line(Vector2(gx - 11.0, room_size.y * 0.24 + 10.0), Vector2(gx, room_size.y * 0.24 + 48.0), Color(steel.r, steel.g, steel.b, 0.45), 2.4, false)
			draw_line(Vector2(gx + 11.0, room_size.y * 0.24 + 10.0), Vector2(gx, room_size.y * 0.24 + 48.0), Color(steel.r, steel.g, steel.b, 0.45), 2.4, false)
		# smokestacks and machinery silhouettes
		for i in range(6):
			var sx := room_size.x * (0.06 + float(i) * 0.16)
			var sh := 120.0 + float((i * 53) % 5) * 32.0
			var sw := 34.0 + float(i % 3) * 8.0
			var sy := room_size.y - sh
			draw_rect(Rect2(sx, sy, sw, sh), Color(far.r, far.g, far.b, 0.74))
			draw_rect(Rect2(sx - 5.0, sy - 7.0, sw + 10.0, 9.0), Color(steel.r, steel.g, steel.b, 0.82))
			for j in range(3):
				var py := sy + 24.0 + float(j) * 38.0
				draw_rect(Rect2(sx + 7.0, py, sw - 14.0, 4.0), Color(accent.r, accent.g, accent.b, 0.34))
		# slow industrial gear silhouette
		var gc := Vector2(room_size.x * 0.84, room_size.y * 0.62)
		var gr := 82.0
		draw_arc(gc, gr, 0.0, TAU, 30, Color(accent.r, accent.g, accent.b, 0.20), 10.0, false)
		for i in range(12):
			var ang := TAU * float(i) / 12.0 + 0.22
			draw_line(gc + Vector2(cos(ang), sin(ang)) * gr, gc + Vector2(cos(ang), sin(ang)) * (gr + 16.0), Color(accent.r, accent.g, accent.b, 0.18), 7.0, false)
		draw_circle(gc, 20.0, Color(far.r, far.g, far.b, 0.55))
		# pipes
		for i in range(3):
			var py2 := room_size.y * (0.40 + float(i) * 0.17)
			draw_line(Vector2(0.0, py2), Vector2(room_size.x, py2), Color(steel.r, steel.g, steel.b, 0.25), 4.0, false)
		for st in stars:
			var p: Vector2 = st["p"]
			var rr: float = float(st["r"])
			var aa: float = float(st["a"])
			draw_circle(p, rr * 1.15, Color(accent2.r, accent2.g, accent2.b, aa * 0.75))

	func _draw_backdrop_w3(room_size: Vector2, _bg: Color, _bg2: Color, wall: Color, edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		# Dark blue-green science complex: cold teal containment rings, glass servers
		# and thin scan lines. No white clouds/lab-white backdrop.
		var far := wall.darkened(0.32)
		var steel := wall.lightened(0.06)
		if glow_on:
			_soft_glow(Vector2(room_size.x * 0.28, room_size.y * 0.26), 290.0, Color(accent2.r, accent2.g, accent2.b, 0.11), 6)
			_soft_glow(Vector2(room_size.x * 0.80, room_size.y * 0.72), 250.0, Color(accent.r, accent.g, accent.b, 0.14), 5)
		for st in stars:
			var sp: Vector2 = st["p"]
			var sr: float = float(st["r"])
			var sa: float = float(st["a"])
			draw_circle(sp, sr * 0.8, Color(accent2.r, accent2.g, accent2.b, sa * 0.42))
		# glass server/lab towers with thin teal strips
		for i in range(7):
			var bx := room_size.x * (0.04 + float(i) * 0.145)
			var bw := 34.0 + float((i * 7) % 3) * 12.0
			var bh := 84.0 + float((i * 31) % 5) * 30.0
			var by := room_size.y - bh
			draw_rect(Rect2(bx, by, bw, bh), Color(far.r, far.g, far.b, 0.64), true)
			draw_rect(Rect2(bx, by, bw, 3.0), Color(accent2.r, accent2.g, accent2.b, 0.34), true)
			draw_line(Vector2(bx, by), Vector2(bx, by + bh), Color(edge_col.r, edge_col.g, edge_col.b, 0.28), 1.4, false)
			for j in range(3):
				draw_rect(Rect2(bx + 8.0, by + 18.0 + float(j) * 22.0, bw - 16.0, 3.0),
					Color(accent.r, accent.g, accent.b, 0.34))
		# holographic containment rings / portal apparatus
		var lc := Vector2(room_size.x * 0.58, room_size.y * 0.48)
		draw_arc(lc, 178.0, 0.0, TAU, 54, Color(edge_col.r, edge_col.g, edge_col.b, 0.11), 2.4, false)
		draw_arc(lc, 144.0, -0.55, PI + 0.95, 44, Color(accent.r, accent.g, accent.b, 0.26), 3.0, false)
		draw_arc(lc, 110.0, 0.40, PI * 1.62, 40, Color(accent2.r, accent2.g, accent2.b, 0.26), 2.2, false)
		draw_arc(lc, 76.0, -0.2, PI * 1.4, 32, Color(edge_col.r, edge_col.g, edge_col.b, 0.20), 1.8, false)
		for i in range(12):
			var ang := TAU * float(i) / 12.0
			var p0 := lc + Vector2(cos(ang), sin(ang)) * 176.0
			var p1 := lc + Vector2(cos(ang), sin(ang)) * 166.0
			draw_line(p0, p1, Color(edge_col.r, edge_col.g, edge_col.b, 0.30), 1.6, false)
			if i % 3 == 0:
				draw_circle(p0, 2.4, Color(accent2.r, accent2.g, accent2.b, 0.46))
		# scan lines & horizon
		for i in range(5):
			var ly := room_size.y * (0.20 + float(i) * 0.15)
			draw_line(Vector2(0.0, ly), Vector2(room_size.x, ly), Color(accent.r, accent.g, accent.b, 0.045), 1.4, false)
		draw_line(Vector2(0.0, room_size.y * 0.88), Vector2(room_size.x, room_size.y * 0.88),
			Color(edge_col.r, edge_col.g, edge_col.b, 0.16), 2.0, false)

	func _draw_backdrop_w4(room_size: Vector2, _bg: Color, _bg2: Color, wall: Color, edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		var far := wall.darkened(0.46)
		if glow_on:
			_soft_glow(Vector2(room_size.x * 0.30, room_size.y * 0.64), 290.0, Color(accent.r, accent.g, accent.b, 0.13), 6)
			_soft_glow(Vector2(room_size.x * 0.80, room_size.y * 0.30), 250.0, Color(accent2.r, accent2.g, accent2.b, 0.14), 5)
			_soft_glow(Vector2(room_size.x * 0.52, room_size.y * 0.44), 330.0, Color(0.55, 0.18, 0.95, 0.14), 6)
		# corrupted twisted spires
		for i in range(7):
			var sx := room_size.x * (0.04 + float(i) * 0.15)
			var sh := 150.0 + float((i * 61) % 6) * 32.0
			var pts := PackedVector2Array([
				Vector2(sx - 22.0, room_size.y + 12.0), Vector2(sx - 11.0, room_size.y - sh * 0.52),
				Vector2(sx - 26.0, room_size.y - sh), Vector2(sx + 10.0, room_size.y - sh * 0.74),
				Vector2(sx + 18.0, room_size.y - sh * 0.38), Vector2(sx + 25.0, room_size.y + 12.0)
			])
			draw_colored_polygon(pts, Color(far.r, far.g, far.b, 0.74))
			draw_line(Vector2(sx, room_size.y - sh * 0.7), Vector2(sx + 16.0, room_size.y - sh * 0.92), Color(edge_col.r, edge_col.g, edge_col.b, 0.34), 2.0, false)
		# acid-green veins + crimson warning nodes
		for i in range(6):
			var y0 := room_size.y * (0.22 + float(i) * 0.12)
			var pts2 := PackedVector2Array()
			for j in range(7):
				var x := room_size.x * float(j) / 6.0
				pts2.append(Vector2(x, y0 + sin(float(j) * 1.7 + float(i) * 2.1) * 26.0))
			draw_polyline(pts2, Color(accent.r, accent.g, accent.b, 0.13), 1.6, false)
		for i in range(5):
			var nx := room_size.x * (0.14 + float(i) * 0.18)
			var ny := room_size.y * (0.30 + float((i * 41) % 5) * 0.12)
			if glow_on:
				draw_circle(Vector2(nx, ny), 12.0, Color(accent2.r, accent2.g, accent2.b, 0.10))
			draw_circle(Vector2(nx, ny), 2.4, Color(accent2.r, accent2.g, accent2.b, 0.62))
		for st in stars:
			var p: Vector2 = st["p"]
			var rr: float = float(st["r"])
			var aa: float = float(st["a"])
			draw_circle(p, rr, Color(0.82, 1.0, 0.55, aa * 0.72))

	func _draw_backdrop_w5(room_size: Vector2, _bg: Color, _bg2: Color, wall: Color, edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		var far := wall.darkened(0.38)
		var cc := Vector2(room_size.x * 0.52, room_size.y * 0.48)
		if glow_on:
			_soft_glow(cc, 320.0, Color(accent.r, accent.g, accent.b, 0.22), 6)
			_soft_glow(cc, 170.0, Color(accent2.r, accent2.g, accent2.b, 0.18), 5)
		# concentric core rings
		for i in range(4):
			var rr := 78.0 + float(i) * 56.0
			draw_arc(cc, rr, 0.0, TAU, 54, Color(accent2.r, accent2.g, accent2.b, 0.10 + 0.07 * (3 - i) * 0.4), 2.2 + float(3 - i) * 0.5, false)
			draw_arc(cc, rr, -0.9 + float(i) * 0.5, 0.5 + float(i) * 0.5, 26, Color(accent.r, accent.g, accent.b, 0.30), 2.6, false)
		draw_circle(cc, 18.0, Color(1.0, 1.0, 1.0, 0.72))
		if glow_on:
			draw_circle(cc, 40.0, Color(1.0, 1.0, 1.0, 0.14))
		# crystalline spires
		for i in range(6):
			var sx := room_size.x * (0.04 + float(i) * 0.19)
			var sh := 120.0 + float((i * 59) % 5) * 34.0
			var cp := PackedVector2Array([
				Vector2(sx, room_size.y - sh), Vector2(sx + 24.0, room_size.y + 10.0),
				Vector2(sx - 24.0, room_size.y + 10.0)
			])
			draw_colored_polygon(cp, Color(far.r, far.g, far.b, 0.72))
			draw_polyline(PackedVector2Array([cp[0], cp[1], cp[2], cp[0]]), Color(edge_col.r, edge_col.g, edge_col.b, 0.40), 2.0, false)
			draw_line(Vector2(sx, room_size.y - sh), Vector2(sx, room_size.y - sh - 44.0), Color(1.0, 1.0, 1.0, 0.46), 2.0, false)
		for st in stars:
			var p: Vector2 = st["p"]
			var rr: float = float(st["r"])
			var aa: float = float(st["a"])
			draw_circle(p, rr, Color(0.95, 0.94, 1.0, aa * 0.90))

	func _draw_wall_tile(x: int, y: int, px: float, py: float, wall: Color, edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		var hsh := absi(x * 73 + y * 151 + x * y * 7)
		var variant := hsh % 6
		var base := wall
		match variant:
			0:
				base = wall.lightened(0.055)
			1:
				base = wall.darkened(0.07)
			2:
				base = wall.lerp(edge_col, 0.06)
			3:
				base = wall.lerp(accent, 0.05)
			_:
				base = wall
		var r := Rect2(px, py, TILE, TILE)
		# dark metal panel with top-lit / bottom-shaded gradient bands
		draw_rect(r, base, true)
		draw_rect(Rect2(px, py, TILE, TILE * 0.46), Color(1, 1, 1, 0.045), true)
		draw_rect(Rect2(px, py + TILE * 0.68, TILE, TILE * 0.32), Color(0, 0, 0, 0.12), true)
		# outer bevel frame (light top/left, shadow bottom/right)
		draw_rect(Rect2(px, py, TILE, 2.0), Color(1, 1, 1, 0.14), true)
		draw_rect(Rect2(px, py, 2.0, TILE), Color(1, 1, 1, 0.085), true)
		draw_rect(Rect2(px, py + TILE - 2.0, TILE, 2.0), Color(0, 0, 0, 0.38), true)
		draw_rect(Rect2(px + TILE - 2.0, py, 2.0, TILE), Color(0, 0, 0, 0.28), true)
		# inner recessed panel + seam highlight
		var inset := Rect2(px + 4.5, py + 4.5, TILE - 9.0, TILE - 9.0)
		draw_rect(inset, Color(0, 0, 0, 0.12), true)
		draw_rect(inset, Color(edge_col.r, edge_col.g, edge_col.b, 0.20), false, 1.0, false)
		draw_line(Vector2(px + 6.0, py + TILE - 5.5), Vector2(px + TILE - 6.0, py + TILE - 5.5),
			Color(1, 1, 1, 0.06), 1.0, false)
		# corner rivets / bolts
		for corner in [Vector2(px + 6.5, py + 6.5), Vector2(px + TILE - 6.5, py + 6.5),
				Vector2(px + 6.5, py + TILE - 6.5), Vector2(px + TILE - 6.5, py + TILE - 6.5)]:
			var cp: Vector2 = corner
			draw_circle(cp, 1.15, Color(0, 0, 0, 0.36))
			draw_circle(cp + Vector2(-0.3, -0.3), 0.65, Color(1, 1, 1, 0.22))
		# technical details vary per tile: vent, hatch, conduit, hazard ticks
		match hsh % 4:
			0:
				# vent grille
				draw_rect(Rect2(px + 10.0, py + 11.0, 16.0, 13.0), Color(0, 0, 0, 0.36), true)
				draw_rect(Rect2(px + 10.0, py + 11.0, 16.0, 13.0),
					Color(edge_col.r, edge_col.g, edge_col.b, 0.24), false, 1.0, false)
				for i in range(3):
					draw_line(Vector2(px + 12.0, py + 14.0 + float(i) * 3.6),
						Vector2(px + 24.0, py + 14.0 + float(i) * 3.6),
						Color(edge_col.r, edge_col.g, edge_col.b, 0.30), 1.2, false)
			1:
				# service hatch with neon status strip
				draw_rect(Rect2(px + 9.0, py + 9.0, 18.0, 18.0), Color(0, 0, 0, 0.22), true)
				draw_rect(Rect2(px + 9.0, py + 9.0, 18.0, 18.0),
					Color(1, 1, 1, 0.10), false, 1.0, false)
				draw_rect(Rect2(px + 12.0, py + 12.0, 12.0, 2.2),
					Color(accent.r, accent.g, accent.b, 0.46), true)
				draw_circle(Vector2(px + 24.0, py + 23.0), 1.1, Color(accent2.r, accent2.g, accent2.b, 0.62))
			2:
				# elbow conduit with joint collars
				var cpts := PackedVector2Array([
					Vector2(px + 6.0, py + 24.0), Vector2(px + 12.0, py + 24.0),
					Vector2(px + 17.0, py + 17.0), Vector2(px + 30.0, py + 17.0),
				])
				draw_polyline(cpts, Color(0, 0, 0, 0.34), 4.2, false)
				draw_polyline(cpts, Color(edge_col.r, edge_col.g, edge_col.b, 0.24), 1.8, false)
				draw_circle(Vector2(px + 12.0, py + 24.0), 2.2, Color(0, 0, 0, 0.4))
				draw_circle(Vector2(px + 30.0, py + 17.0), 1.8, Color(accent2.r, accent2.g, accent2.b, 0.55))
			3:
				# hazard / data tick marks
				for i in range(3):
					draw_line(Vector2(px + 12.0 + float(i) * 5.0, py + 25.0),
						Vector2(px + 15.5 + float(i) * 5.0, py + 20.0),
						Color(accent.r, accent.g, accent.b, 0.34), 1.6, false)
				draw_rect(Rect2(px + 10.0, py + 11.0, 14.0, 5.0), Color(0, 0, 0, 0.26), true)
		# occasional glowing status node
		if hsh % 17 == 0:
			var np := Vector2(px + TILE - 9.0, py + 9.0)
			if glow_on:
				draw_circle(np, 4.6, Color(accent2.r, accent2.g, accent2.b, 0.16))
			draw_circle(np, 1.8, Color(accent2.r, accent2.g, accent2.b, 0.88))
		# exposed edges facing walkable cells: neon trim + corner brackets
		var open_up := _cell(x, y - 1) != "#"
		var open_down := _cell(x, y + 1) != "#"
		var open_left := _cell(x - 1, y) != "#"
		var open_right := _cell(x + 1, y) != "#"
		if open_up:
			draw_rect(Rect2(px + 2.0, py + 1.0, TILE - 4.0, 2.4), Color(0, 0, 0, 0.34), true)
			if glow_on:
				draw_line(Vector2(px + 3.0, py + 2.0), Vector2(px + TILE - 3.0, py + 2.0),
					Color(edge_col.r, edge_col.g, edge_col.b, 0.18), 6.0, false)
			draw_line(Vector2(px + 3.0, py + 2.0), Vector2(px + TILE - 3.0, py + 2.0),
				Color(edge_col.r, edge_col.g, edge_col.b, 0.92), 2.0, false)
		if open_down:
			if glow_on:
				draw_line(Vector2(px + 4.0, py + TILE - 2.0), Vector2(px + TILE - 4.0, py + TILE - 2.0),
					Color(edge_col.r, edge_col.g, edge_col.b, 0.09), 4.0, false)
			draw_line(Vector2(px + 4.0, py + TILE - 2.0), Vector2(px + TILE - 4.0, py + TILE - 2.0),
				Color(edge_col.r, edge_col.g, edge_col.b, 0.48), 1.6, false)
		if open_left:
			if glow_on:
				draw_line(Vector2(px + 2.0, py + 4.0), Vector2(px + 2.0, py + TILE - 4.0),
					Color(edge_col.r, edge_col.g, edge_col.b, 0.09), 4.0, false)
			draw_line(Vector2(px + 2.0, py + 4.0), Vector2(px + 2.0, py + TILE - 4.0),
				Color(edge_col.r, edge_col.g, edge_col.b, 0.48), 1.6, false)
		if open_right:
			if glow_on:
				draw_line(Vector2(px + TILE - 2.0, py + 4.0), Vector2(px + TILE - 2.0, py + TILE - 4.0),
					Color(edge_col.r, edge_col.g, edge_col.b, 0.09), 4.0, false)
			draw_line(Vector2(px + TILE - 2.0, py + 4.0), Vector2(px + TILE - 2.0, py + TILE - 4.0),
				Color(edge_col.r, edge_col.g, edge_col.b, 0.48), 1.6, false)
		if open_up and open_left:
			draw_polyline(PackedVector2Array([Vector2(px + 2.0, py + 9.0), Vector2(px + 2.0, py + 2.0),
				Vector2(px + 9.0, py + 2.0)]), Color(accent2.r, accent2.g, accent2.b, 0.88), 1.8, false)
		if open_up and open_right:
			draw_polyline(PackedVector2Array([Vector2(px + TILE - 9.0, py + 2.0),
				Vector2(px + TILE - 2.0, py + 2.0), Vector2(px + TILE - 2.0, py + 9.0)]),
				Color(accent2.r, accent2.g, accent2.b, 0.88), 1.8, false)
		if open_down and open_left:
			draw_polyline(PackedVector2Array([Vector2(px + 2.0, py + TILE - 9.0),
				Vector2(px + 2.0, py + TILE - 2.0), Vector2(px + 9.0, py + TILE - 2.0)]),
				Color(accent2.r, accent2.g, accent2.b, 0.60), 1.6, false)
		if open_down and open_right:
			draw_polyline(PackedVector2Array([Vector2(px + TILE - 9.0, py + TILE - 2.0),
				Vector2(px + TILE - 2.0, py + TILE - 2.0), Vector2(px + TILE - 2.0, py + TILE - 9.0)]),
				Color(accent2.r, accent2.g, accent2.b, 0.60), 1.6, false)

var level: Dictionary = {}
var palette: Dictionary = {}
var gravity: GravityController
var robot: Robot
var grid: Array = []
var doors_open := false
var doors: Array = []
var barriers: Array = []
var bridges: Array = []
var fragiles: Array = []
var flow_tiles: Array = []
var platforms: Array = []
var buttons: Array = []
var portals: Dictionary = {}
var collectibles_by_uid: Dictionary = {}
var magnet_points: Array = []
var magnet_pos := Vector2.ZERO
var has_magnet := false
var exit_node = null
var bursts: Array = []
var gravity_fx: Array = []
var _particle_pool: Array = []
var _burst_pool: Array = []
var _redraw_accum := 0.0
var _gravity_surfaces: Array = []
var _shift_flash := 0.0
var _time := 0.0
var _stars: Array = []
var _art: Node2D = null
var channel_requirements: Dictionary = {}
var channel_progress: Dictionary = {}
var channel_active: Dictionary = {}
var channel_buttons: Dictionary = {}
var channel_doors: Dictionary = {}
var channel_bridges: Dictionary = {}
var channel_platforms: Dictionary = {}
var channel_portals: Dictionary = {}
var gravity_zone_cells: Dictionary = {}
var magnetic_push: Dictionary = {}
var push_crate = null
var plate_nodes: Dictionary = {}
var cell_doors: Dictionary = {}
var cell_barriers: Dictionary = {}
var cell_bridges: Dictionary = {}
var cell_fragiles: Dictionary = {}
var walls: Array = []
var emitters: Array = []
var mirrors: Dictionary = {}
var receivers: Dictionary = {}
var turrets: Array = []
var beam_hazards: Array = []
var beam_hazards_by_cell: Dictionary = {}
var channel_receivers: Dictionary = {}
var channel_turrets: Dictionary = {}
var channel_walls: Dictionary = {}
var cell_walls: Dictionary = {}
var magnet_channels: Dictionary = {}
var magnet_tiles: Dictionary = {}
var channel_modes: Dictionary = {}
var _static_beam_channels: Dictionary = {}
var _magnet_sfx_cd := 0.0
var _doors_opened_emitted := false

func build(p_level: Dictionary, p_gravity: GravityController) -> void:
	level = p_level
	gravity = p_gravity
	if gravity != null and not gravity.direction_changed.is_connected(_on_gravity_direction_changed):
		gravity.direction_changed.connect(_on_gravity_direction_changed)
	var w := int(level.get("world", 1))
	var worlds: Array = GameState.world_data
	palette = UITheme.WORLD_DEFAULT
	if w >= 1 and w <= worlds.size():
		palette = worlds[w - 1].get("palette", UITheme.WORLD_DEFAULT)
	grid = level.get("grid", [])
	doors_open = false
	_clear()
	_make_stars()
	_build_art()
	_parse_special_fields()
	_build_walls_and_cells()
	_build_extras()
	_build_beams()
	_rebuild_gravity_surfaces()
	var start_cell := _cell_of_local(player_start_local())
	if push_crate != null and push_crate.cell.x >= 0:
		_settle_push_crate_from(push_crate.cell, Vector2(0, 1), start_cell)
	queue_redraw()

func _clear() -> void:
	for c in get_children():
		c.queue_free()
	doors.clear()
	barriers.clear()
	bridges.clear()
	fragiles.clear()
	flow_tiles.clear()
	platforms.clear()
	buttons.clear()
	portals.clear()
	collectibles_by_uid.clear()
	magnet_points.clear()
	bursts.clear()
	gravity_fx.clear()
	_gravity_surfaces.clear()
	_shift_flash = 0.0
	has_magnet = false
	exit_node = null
	channel_requirements.clear()
	channel_progress.clear()
	channel_active.clear()
	push_crate = null
	plate_nodes.clear()
	cell_doors.clear()
	cell_barriers.clear()
	cell_bridges.clear()
	cell_fragiles.clear()
	walls.clear()
	emitters.clear()
	mirrors.clear()
	receivers.clear()
	turrets.clear()
	beam_hazards.clear()
	beam_hazards_by_cell.clear()
	channel_receivers.clear()
	channel_turrets.clear()
	channel_walls.clear()
	cell_walls.clear()
	magnet_channels.clear()
	magnet_tiles.clear()
	channel_modes.clear()
	_static_beam_channels.clear()
	_magnet_sfx_cd = 0.0
	channel_buttons.clear()
	channel_doors.clear()
	channel_bridges.clear()
	channel_platforms.clear()
	channel_portals.clear()
	gravity_zone_cells.clear()
	magnetic_push.clear()
	_doors_opened_emitted = false

func _build_art() -> void:
	var art := RoomArt.new()
	art.name = "RoomArt"
	art.art_palette = palette
	art.art_grid = grid
	art.stars = _stars
	art.world = clampi(int(level.get("world", 1)), 1, 5)
	art.z_index = -1
	add_child(art)
	_art = art

func _make_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	if typeof(level.get("id", 1)) == TYPE_INT:
		rng.seed = int(level.get("id", 1)) * 977 + 13
	else:
		rng.seed = 4242
	for i in range(70):
		_stars.append({"p": Vector2(rng.randf() * COLS * TILE, rng.randf() * ROWS * TILE), "r": rng.randf_range(0.5, 1.8), "a": rng.randf_range(0.15, 0.55)})

func cell_to_local(cx: int, cy: int) -> Vector2:
	return Vector2((cx + 0.5) * TILE, (cy + 0.5) * TILE)

func cell_to_world(cx: int, cy: int) -> Vector2:
	return global_position + cell_to_local(cx, cy)

func get_cell(cx: int, cy: int) -> String:
	if cy < 0 or cy >= grid.size():
		return "#"
	var row: String = grid[cy]
	if cx < 0 or cx >= row.length():
		return "#"
	return row[cx]

func flow_vector_for_local(p: Vector2) -> Vector2:
	## Tangential conveyor / magnetic field push for a robot local position.
	var cx := int(floor(p.x / TILE))
	var cy := int(floor(p.y / TILE))
	var ch := get_cell(cx, cy)
	var v := Vector2.ZERO
	match ch:
		"l": v = Vector2.LEFT
		"r": v = Vector2.RIGHT
		"u": v = Vector2.UP
		"d": v = Vector2.DOWN
		"M", "N":
			var mcell := Vector2i(cx, cy)
			v = magnetic_push.get(mcell, Vector2.ZERO)
			if magnet_channels.has(mcell):
				var mcid := int(magnet_channels[mcell])
				if bool(channel_active.get(mcid, false)):
					v = -v
		"v":
			return Vector2.ZERO
		_: return Vector2.ZERO
	if v == Vector2.ZERO:
		return Vector2.ZERO
	if gravity != null:
		var g := gravity.gravity_vector()
		if absf(v.dot(g)) > 0.5:
			return Vector2.ZERO
	return v

func is_slide_cell_local(p: Vector2) -> bool:
	var cx := int(floor(p.x / TILE))
	var cy := int(floor(p.y / TILE))
	return get_cell(cx, cy) == "S"

func is_viscous_cell_local(p: Vector2) -> bool:
	var cx := int(floor(p.x / TILE))
	var cy := int(floor(p.y / TILE))
	return get_cell(cx, cy) == "v"

func player_start_local() -> Vector2:
	var ps: Dictionary = level.get("player_start", {})
	if ps.has("x") and ps.has("y"):
		return cell_to_local(int(ps["x"]), int(ps["y"]))
	for y in range(ROWS):
		for x in range(COLS):
			if get_cell(x, y) == "P":
				return cell_to_local(x, y)
	return cell_to_local(2, 16)

func exit_local() -> Vector2:
	var ex: Dictionary = level.get("exit", {})
	if ex.has("x") and ex.has("y"):
		return cell_to_local(int(ex["x"]), int(ex["y"]))
	for y in range(ROWS):
		for x in range(COLS):
			if get_cell(x, y) == "E":
				return cell_to_local(x, y)
	return cell_to_local(COLS - 3, 2)

func _channel_at(mapping: Dictionary, x: int, y: int) -> int:
	var key := "%d,%d" % [x, y]
	if mapping.has(key):
		return int(mapping[key])
	return -1

func _channel_req(cid: int) -> int:
	var base := 1
	if channel_requirements.has(cid):
		base = maxi(1, int(channel_requirements[cid]))
	var mode := str(channel_modes.get(cid, ""))
	if mode == "or":
		return 1
	if mode == "and":
		return maxi(2, base)
	return base

func _register_channel(bucket: Dictionary, cid: int, node) -> void:
	if not bucket.has(cid):
		bucket[cid] = []
	var arr: Array = bucket[cid]
	arr.append(node)
	bucket[cid] = arr

func _parse_special_fields() -> void:
	gravity_zone_cells.clear()
	magnetic_push.clear()
	var gz_raw = level.get("gravity_zones", {})
	if gz_raw is Dictionary:
		for k in gz_raw.keys():
			var parts := str(k).split(",")
			if parts.size() != 2:
				continue
			var dir_name := str(gz_raw[k])
			if not DIR_INDICES.has(dir_name):
				continue
			gravity_zone_cells[Vector2i(int(parts[0]), int(parts[1]))] = int(DIR_INDICES[dir_name])
	var mf_axes: Dictionary = {}
	var mf_raw = level.get("magnetic_fields", {})
	if mf_raw is Dictionary:
		for k in mf_raw.keys():
			var parts2 := str(k).split(",")
			if parts2.size() != 2:
				continue
			var dir_name2 := str(mf_raw[k])
			if not DIR_VECTORS.has(dir_name2):
				continue
			mf_axes[Vector2i(int(parts2[0]), int(parts2[1]))] = dir_name2
	for y in range(grid.size()):
		var row: String = grid[y]
		for x in range(row.length()):
			var ch := row[x]
			if ch != "M" and ch != "N":
				continue
			var cell := Vector2i(x, y)
			if not mf_axes.has(cell):
				continue
			var v: Vector2 = DIR_VECTORS[str(mf_axes[cell])]
			if ch == "N":
				v = -v
			magnetic_push[cell] = v
	magnet_channels.clear()
	var mc_raw = level.get("magnet_channels", {})
	if mc_raw is Dictionary:
		for mk in mc_raw.keys():
			var mparts := str(mk).split(",")
			if mparts.size() != 2:
				continue
			magnet_channels[Vector2i(int(mparts[0]), int(mparts[1]))] = int(mc_raw[mk])

func _cell_of_local(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / TILE)), int(floor(p.y / TILE)))

func _robot_cell() -> Vector2i:
	if robot != null and is_instance_valid(robot):
		return _cell_of_local(robot.position)
	return Vector2i(-99999, -99999)

func _plate_at(cx: int, cy: int) -> void:
	var node = plate_nodes.get(Vector2i(cx, cy))
	if node == null or not is_instance_valid(node):
		return
	if node.has_method("press_from_crate"):
		node.press_from_crate()
	elif node.has_method("pull_from_crate"):
		node.pull_from_crate()

func _cell_blocked_for_grid(cx: int, cy: int, robot_cell = null) -> bool:
	if cx < 0 or cy < 0 or cx >= COLS or cy >= ROWS:
		return true
	if robot_cell != null and Vector2i(cx, cy) == robot_cell:
		return true
	var cell := Vector2i(cx, cy)
	for p in platforms:
		if not is_instance_valid(p):
			continue
		var active := bool(p.active)
		var sc := _cell_of_local(p.start_pos)
		var tc := _cell_of_local(p.target_pos)
		if not active and cell == sc:
			return true
		if active and cell == tc:
			return true
	var ch := get_cell(cx, cy)
	if ch == "#" or "^LVAW".find(ch) >= 0 or "OemQJ".find(ch) >= 0:
		return true
	if ch == "I":
		var wnode = cell_walls.get(cell)
		return wnode == null or not wnode.opened
	if beam_hazards_by_cell.has(cell):
		for bh in beam_hazards_by_cell[cell]:
			if bh != null and is_instance_valid(bh) and bool(bh.enabled):
				return true
	if ch == "D":
		var dnode = cell_doors.get(cell)
		return dnode == null or not dnode.opened
	if ch == "Y":
		var bnode = cell_barriers.get(cell)
		return bnode == null or not bnode.opened
	if ch == "H":
		var brnode = cell_bridges.get(cell)
		return brnode == null or not brnode.active
	if ch == "F":
		var fnode = cell_fragiles.get(cell)
		return fnode != null and not fnode.broken
	return false

func _settle_push_crate_from(start_cell: Vector2i, gvec: Vector2, robot_cell = null) -> void:
	if push_crate == null or not is_instance_valid(push_crate):
		return
	var d := Vector2.ZERO
	if absf(gvec.x) >= absf(gvec.y):
		d = Vector2(signf(gvec.x), 0.0)
	else:
		d = Vector2(0.0, signf(gvec.y) if absf(gvec.y) > 0.001 else 1.0)
	var step := Vector2i(int(round(d.x)), int(round(d.y)))
	var cell := start_cell
	_plate_at(cell.x, cell.y)
	var steps := 0
	while steps < 80:
		var nxt := cell + step
		if _cell_blocked_for_grid(nxt.x, nxt.y, robot_cell):
			break
		cell = nxt
		steps += 1
		_plate_at(cell.x, cell.y)
	var moved: bool = cell != push_crate.cell
	push_crate.snap_to_cell(cell, cell_to_local(cell.x, cell.y))
	if moved and steps > 0:
		spawn_burst(cell_to_local(cell.x, cell.y), Color("#ffc56e"), 4)

func try_push_crate(robot_node, push_dir: Vector2, gvec: Vector2) -> bool:
	if push_crate == null or not is_instance_valid(push_crate) or robot_node == null:
		return false
	if push_dir.length() < 0.1:
		return false
	var step := Vector2i(int(round(signf(push_dir.x))), int(round(signf(push_dir.y))))
	if absf(push_dir.x) >= absf(push_dir.y):
		step = Vector2i(int(signf(push_dir.x)), 0)
	else:
		step = Vector2i(0, int(signf(push_dir.y)))
	if step == Vector2i.ZERO:
		return false
	var rc := _cell_of_local(robot_node.position)
	var target := rc + step
	if push_crate.cell != target:
		return false
	var beyond := target + step
	if _cell_blocked_for_grid(beyond.x, beyond.y, target):
		return false
	if _cell_blocked_for_grid(target.x, target.y, null):
		return false
	Audio.play_sfx("sfx_push", 0.95 + randf() * 0.08)
	_settle_push_crate_from(beyond, gvec, target)
	return true

func _physics_process(delta: float) -> void:
	if _magnet_sfx_cd > 0.0:
		_magnet_sfx_cd = maxf(0.0, _magnet_sfx_cd - delta)
	if robot == null or not is_instance_valid(robot):
		return
	var cell := _cell_of_local(robot.position)
	# Gravity zones enforce their direction while the robot occupies the cell,
	# including re-entry after a swipe (matching the solver's settle into G).
	if gravity != null and gravity_zone_cells.has(cell):
		var gi := int(gravity_zone_cells[cell])
		if gravity.direction != gi:
			gravity.set_direction(gi, true)
	var flow := flow_vector_for_local(robot.position)
	if flow != Vector2.ZERO and _magnet_sfx_cd <= 0.0:
		var fch := get_cell(cell.x, cell.y)
		if fch == "M" or fch == "N":
			_magnet_sfx_cd = 1.5
			Audio.play_sfx("sfx_magnet", 0.72)
		elif fch == "l" or fch == "r" or fch == "u" or fch == "d":
			_magnet_sfx_cd = 1.1
			Audio.play_sfx("sfx_flow", 0.9)

func _build_walls_and_cells() -> void:
	var button_channels: Dictionary = {}
	var door_channels: Dictionary = {}
	var barrier_channels: Dictionary = {}
	var bridge_channels: Dictionary = {}
	var portal_channels: Dictionary = {}
	var wall_ch_cells: Dictionary = {}
	var turret_ch_cells: Dictionary = {}
	var recv_ch_cells: Dictionary = {}
	var ch_raw = level.get("channels", {})
	if ch_raw is Dictionary:
		var b_raw = ch_raw.get("buttons", {})
		if b_raw is Dictionary:
			for k in b_raw.keys():
				button_channels[str(k)] = int(b_raw[k])
		var d_raw = ch_raw.get("doors", {})
		if d_raw is Dictionary:
			for k in d_raw.keys():
				door_channels[str(k)] = int(d_raw[k])
		var y_raw = ch_raw.get("barriers", {})
		if y_raw is Dictionary:
			for k in y_raw.keys():
				barrier_channels[str(k)] = int(y_raw[k])
		var h_raw = ch_raw.get("bridges", {})
		if h_raw is Dictionary:
			for k in h_raw.keys():
				bridge_channels[str(k)] = int(h_raw[k])
		var p_raw = ch_raw.get("portals", {})
		if p_raw is Dictionary:
			for k in p_raw.keys():
				portal_channels[str(k)] = int(p_raw[k])
		var w_raw = ch_raw.get("walls", {})
		if w_raw is Dictionary:
			for k in w_raw.keys():
				wall_ch_cells[str(k)] = int(w_raw[k])
		var t_raw = ch_raw.get("turrets", {})
		if t_raw is Dictionary:
			for k in t_raw.keys():
				turret_ch_cells[str(k)] = int(t_raw[k])
		var q_raw = ch_raw.get("receivers", {})
		if q_raw is Dictionary:
			for k in q_raw.keys():
				recv_ch_cells[str(k)] = int(q_raw[k])
		var md_raw = ch_raw.get("modes", {})
		if md_raw is Dictionary:
			for k in md_raw.keys():
				channel_modes[int(k)] = str(md_raw[k]).to_lower()
		var r_raw = ch_raw.get("requirements", {})
		if r_raw is Dictionary:
			for k in r_raw.keys():
				channel_requirements[int(k)] = maxi(1, int(r_raw[k]))
	var wall_body := StaticBody2D.new()
	wall_body.name = "Walls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	add_child(wall_body)
	# merge horizontal wall runs into colliders
	for y in range(grid.size()):
		var row: String = grid[y]
		var x := 0
		while x < row.length():
			if row[x] == "#":
				var start_x := x
				while x < row.length() and row[x] == "#":
					x += 1
				var run := x - start_x
				var cs := CollisionShape2D.new()
				var rect := RectangleShape2D.new()
				rect.size = Vector2(run * TILE, TILE)
				cs.shape = rect
				cs.position = Vector2((start_x + float(run) * 0.5) * TILE, (y + 0.5) * TILE)
				wall_body.add_child(cs)
			else:
				x += 1
	# New solid gadget cells also block robot movement like walls.
	for y in range(grid.size()):
		var row2: String = grid[y]
		for x2 in range(row2.length()):
			if "OemQJ".find(row2[x2]) < 0:
				continue
			var cs2 := CollisionShape2D.new()
			var rect2 := RectangleShape2D.new()
			rect2.size = Vector2(TILE, TILE)
			cs2.shape = rect2
			cs2.position = Vector2((x2 + 0.5) * TILE, (y + 0.5) * TILE)
			wall_body.add_child(cs2)
	var laser_dirs = level.get("laser_emitters", {})
	if not (laser_dirs is Dictionary):
		laser_dirs = {}
	var orb_dirs = level.get("orb_emitters", {})
	if not (orb_dirs is Dictionary):
		orb_dirs = {}
	var mirror_map = level.get("mirrors", {})
	if not (mirror_map is Dictionary):
		mirror_map = {}
	var turret_dirs = level.get("turrets", {})
	if not (turret_dirs is Dictionary):
		turret_dirs = {}
	var portal_cells := {}
	for y in range(grid.size()):
		var row: String = grid[y]
		for x in range(row.length()):
			var ch := row[x]
			var pos := cell_to_local(x, y)
			match ch:
				"D":
					var door_ch := _channel_at(door_channels, x, y)
					var d = Objects.Door.new()
					d.palette = palette
					d.channel = door_ch
					d.channel_requirement = _channel_req(door_ch)
					d.channel_progress = int(channel_progress.get(door_ch, 0))
					d.position = pos
					add_child(d)
					doors.append(d)
					cell_doors[Vector2i(x, y)] = d
					_register_channel(channel_doors, door_ch, d)
				"Y":
					var bar_ch := _channel_at(barrier_channels, x, y)
					var bar = Objects.Door.new()
					bar.palette = palette
					bar.style = "barrier"
					bar.channel = bar_ch
					bar.channel_requirement = _channel_req(bar_ch)
					bar.channel_progress = int(channel_progress.get(bar_ch, 0))
					bar.position = pos
					add_child(bar)
					barriers.append(bar)
					cell_barriers[Vector2i(x, y)] = bar
					_register_channel(channel_doors, bar_ch, bar)
				"H":
					var br_ch := _channel_at(bridge_channels, x, y)
					var br = Objects.Bridge.new()
					br.palette = palette
					br.channel = br_ch
					br.position = pos
					add_child(br)
					bridges.append(br)
					cell_bridges[Vector2i(x, y)] = br
					_register_channel(channel_bridges, br_ch, br)
				"F":
					var ft = Objects.FragileTile.new()
					ft.palette = palette
					ft.room = self
					ft.cell = Vector2i(x, y)
					ft.position = pos
					add_child(ft)
					fragiles.append(ft)
					cell_fragiles[Vector2i(x, y)] = ft
				"l", "r", "u", "d":
					var fl = Objects.FlowTile.new()
					fl.palette = palette
					fl.position = pos
					match ch:
						"l": fl.dir = Vector2.LEFT
						"r": fl.dir = Vector2.RIGHT
						"u": fl.dir = Vector2.UP
						"d": fl.dir = Vector2.DOWN
					add_child(fl)
					flow_tiles.append(fl)
				"X":
					var b = Objects.Breakable.new()
					b.palette = palette
					b.position = pos
					add_child(b)
				"B":
					var btn_ch := _channel_at(button_channels, x, y)
					var btn = Objects.PressureButton.new()
					btn.palette = palette
					btn.position = pos
					btn.channel = btn_ch
					btn.channel_requirement = _channel_req(btn_ch)
					btn.channel_progress = 0
					btn.activated.connect(_on_channel_activated)
					add_child(btn)
					buttons.append(btn)
					plate_nodes[Vector2i(x, y)] = btn
					_register_channel(channel_buttons, btn_ch, btn)
				"R":
					var lev_ch := _channel_at(button_channels, x, y)
					var lev = Objects.Lever.new()
					lev.palette = palette
					lev.position = pos
					lev.channel = lev_ch
					lev.channel_requirement = _channel_req(lev_ch)
					lev.channel_progress = 0
					lev.activated.connect(_on_channel_activated)
					add_child(lev)
					buttons.append(lev)
					plate_nodes[Vector2i(x, y)] = lev
					_register_channel(channel_buttons, lev_ch, lev)
				"K":
					var k_ch := _channel_at(button_channels, x, y)
					var kp = Objects.CratePlate.new()
					kp.palette = palette
					kp.position = pos
					kp.channel = k_ch
					kp.activated.connect(_on_channel_activated)
					add_child(kp)
					plate_nodes[Vector2i(x, y)] = kp
					queue_redraw()
				"c":
					var pc = Objects.PushCrate.new()
					pc.palette = palette
					pc.kind = str(level.get("push_crate_kind", "normal"))
					pc.cell = Vector2i(x, y)
					pc.position = pos
					add_child(pc)
					push_crate = pc
				"G":
					var gz = Objects.ZoneTile.new()
					gz.kind = "gravity"
					gz.palette = palette
					gz.position = pos
					var gcell := Vector2i(x, y)
					if gravity_zone_cells.has(gcell):
						var gidx := int(gravity_zone_cells[gcell])
						match gidx:
							1: gz.dir = Vector2.UP
							2: gz.dir = Vector2.LEFT
							3: gz.dir = Vector2.RIGHT
							_: gz.dir = Vector2.DOWN
					add_child(gz)
				"S":
					var sz = Objects.ZoneTile.new()
					sz.kind = "slide"
					sz.palette = palette
					sz.position = pos
					add_child(sz)
				"M", "N":
					var mz = Objects.ZoneTile.new()
					mz.kind = "magnet"
					mz.polarity = 1 if ch == "M" else -1
					mz.palette = palette
					mz.position = pos
					mz.dir = magnetic_push.get(Vector2i(x, y), Vector2.RIGHT)
					add_child(mz)
					magnet_tiles[Vector2i(x, y)] = mz
				"^":
					var hz = Objects.Hazard.new()
					hz.kind = "spikes"
					hz.palette = palette
					hz.position = pos
					add_child(hz)
				"L":
					var hz2 = Objects.Hazard.new()
					hz2.kind = "laser"
					hz2.palette = palette
					hz2.position = pos
					add_child(hz2)
				"V":
					var hz3 = Objects.Hazard.new()
					hz3.kind = "field"
					hz3.palette = palette
					hz3.position = pos
					add_child(hz3)
				"A":
					var hz4 = Objects.Hazard.new()
					hz4.kind = "acid"
					hz4.palette = palette
					hz4.position = pos
					add_child(hz4)
				"W":
					var hz5 = Objects.Hazard.new()
					hz5.kind = "swing"
					hz5.palette = palette
					hz5.position = pos
					add_child(hz5)
				"O", "e":
					var em_dir_name := str(laser_dirs.get("%d,%d" % [x, y], "right") if ch == "O" else orb_dirs.get("%d,%d" % [x, y], "right"))
					var em_dir: Vector2 = DIR_VECTORS.get(em_dir_name, Vector2.RIGHT)
					var em = Objects.LaserEmitter.new()
					em.kind = "orb" if ch == "e" else "laser"
					em.dir = em_dir
					em.palette = palette
					em.position = pos
					add_child(em)
					emitters.append({"cell": Vector2i(x, y), "dir": em_dir, "kind": em.kind, "node": em})
				"m":
					var mo := str(mirror_map.get("%d,%d" % [x, y], "/"))
					if mo != "/" and mo != "\\":
						mo = "/"
					var mir = Objects.MirrorTile.new()
					mir.orient = mo
					mir.palette = palette
					mir.position = pos
					add_child(mir)
					mirrors[Vector2i(x, y)] = mir
				"Q":
					var rec_ch := _channel_at(recv_ch_cells, x, y)
					var rec = Objects.ReceiverNode.new()
					rec.channel = rec_ch
					rec.palette = palette
					rec.position = pos
					add_child(rec)
					receivers[Vector2i(x, y)] = rec
					_register_channel(channel_receivers, rec_ch, rec)
				"J":
					var tj_dir_name := str(turret_dirs.get("%d,%d" % [x, y], "right"))
					var tj_dir: Vector2 = DIR_VECTORS.get(tj_dir_name, Vector2.RIGHT)
					var tj_ch := _channel_at(turret_ch_cells, x, y)
					var tur = Objects.Turret.new()
					tur.cell = Vector2i(x, y)
					tur.dir = tj_dir
					tur.channel = tj_ch
					tur.palette = palette
					tur.position = pos
					add_child(tur)
					turrets.append(tur)
					_register_channel(channel_turrets, tj_ch, tur)
				"I":
					var w_ch := _channel_at(wall_ch_cells, x, y)
					var wseg = Objects.WallSegment.new()
					wseg.channel = w_ch
					wseg.palette = palette
					wseg.position = pos
					add_child(wseg)
					walls.append(wseg)
					cell_walls[Vector2i(x, y)] = wseg
					_register_channel(channel_walls, w_ch, wseg)
				"v":
					var vz = Objects.ZoneTile.new()
					vz.kind = "viscous"
					vz.palette = palette
					vz.position = pos
					add_child(vz)
				"T", "t":
					portal_cells[ch] = {"pos": pos, "id": ch, "channel": _channel_at(portal_channels, x, y)}
				"E":
					var ex = Objects.ExitPortal.new()
					ex.palette = palette
					ex.position = pos
					ex.exited.connect(_on_exit)
					add_child(ex)
					exit_node = ex
	# portals
	for key in portal_cells.keys():
		var p = Objects.Portal.new()
		p.palette = palette
		p.position = portal_cells[key]["pos"]
		p.pair_id = key
		p.linked_room = self
		var pch := int(portal_cells[key].get("channel", -1))
		p.channel = pch
		p.active = pch < 0
		add_child(p)
		portals[key] = p
		if pch >= 0:
			_register_channel(channel_portals, pch, p)
			if bool(channel_active.get(pch, false)):
				p.set_active(true)

func _build_extras() -> void:
	# crates
	var has_magnetic := false
	for c in level.get("crates", []):
		var crate = Objects.Crate.new()
		crate.setup(str(c.get("kind", "normal")), palette, self)
		crate.position = cell_to_local(int(c["x"]), int(c["y"]))
		crate.add_to_group("crate")
		if str(c.get("kind", "")) == "heavy":
			crate.add_to_group("heavy_crate")
		if str(c.get("kind", "")) == "magnetic":
			has_magnetic = true
		add_child(crate)
	# puzzles platforms
	for p in level.get("platforms", []):
		var plat = Objects.Platform.new()
		plat.palette = palette
		plat.start_pos = cell_to_local(int(p["x"]), int(p["y"]))
		plat.target_pos = cell_to_local(int(p["to_x"]), int(p["to_y"]))
		plat.position = plat.start_pos
		var plat_ch := int(p.get("channel", -1))
		plat.channel = plat_ch
		plat.kind = str(p.get("kind", "platform"))
		plat.set_meta("channel", plat_ch)
		plat.set_meta("start_pos", plat.start_pos)
		plat.set_meta("target_pos", plat.target_pos)
		plat.set_meta("active", false)
		add_child(plat)
		platforms.append(plat)
		_register_channel(channel_platforms, plat_ch, plat)
	# collectibles
	for c in level.get("collectibles", []):
		var uid := str(c.get("uid", ""))
		var def_id := str(c.get("def", ""))
		if uid != "" and GameState.progress.get("collectibles", {}).has(uid):
			continue
		var item = Objects.Collectible.new()
		item.uid = uid
		item.def_id = def_id
		item.item = GameState.get_item(def_id)
		item.palette = palette
		item.linked_room = self
		item.position = cell_to_local(int(c["x"]), int(c["y"]))
		item.collected.connect(_on_collectible)
		add_child(item)
		collectibles_by_uid[uid] = item
	# story pickup
	var sp = level.get("story_pickup", null)
	if sp is Dictionary and str(sp.get("id", "")) != "" and not GameState.has_record(str(sp.get("id", ""))) and not level.has("boss"):
		var pickup = Objects.StoryPickup.new()
		pickup.record_id = str(sp["id"])
		pickup.palette = palette
		pickup.linked_room = self
		if sp.has("x") and sp.has("y"):
			pickup.position = cell_to_local(int(sp["x"]), int(sp["y"]))
		else:
			pickup.position = exit_local()
		pickup.picked.connect(_on_story_pickup)
		add_child(pickup)
	# magnetic device for magnetic puzzles
	if has_magnetic:
		var chosen := Vector2i(-1, -1)
		for y in range(1, ROWS - 1):
			for x in range(COLS - 2, 1, -1):
				if get_cell(x, y) == "." and chosen.x < 0:
					chosen = Vector2i(x, y)
		if chosen.x >= 0:
			has_magnet = true
			magnet_pos = cell_to_local(chosen.x, chosen.y)
			magnet_points.append(magnet_pos)

func _inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < COLS and y < ROWS

func _beam_reflect(d: Vector2, orient: String) -> Vector2:
	if orient == "/":
		return Vector2(-d.y, -d.x)
	return Vector2(d.y, d.x)

func _add_beam_hazard(cell: Vector2i, bdir: Vector2, bkind: String, benabled := true) -> Variant:
	var hz = Objects.BeamHazard.new()
	hz.kind = bkind
	hz.dir = bdir
	hz.palette = palette
	hz.position = cell_to_local(cell.x, cell.y)
	add_child(hz)
	hz.set_enabled(benabled)
	beam_hazards.append(hz)
	if not beam_hazards_by_cell.has(cell):
		beam_hazards_by_cell[cell] = []
	(beam_hazards_by_cell[cell] as Array).append(hz)
	return hz

func _trace_beam(emitter_cell: Vector2i, bdir: Vector2, kind: String) -> Dictionary:
	var x := emitter_cell.x
	var y := emitter_cell.y
	var dx := int(round(bdir.x))
	var dy := int(round(bdir.y))
	if dx == 0 and dy == 0:
		dx = 1
	var path: Array = []
	var seen := {}
	var recv := Vector2i(-1, -1)
	for _step in range(180):
		var skey := "%d,%d,%d,%d" % [x, y, dx, dy]
		if seen.has(skey):
			break
		seen[skey] = true
		var nx := x + dx
		var ny := y + dy
		if not _inside(nx, ny) or get_cell(nx, ny) == "#":
			if kind == "orb":
				dx = -dx
				dy = -dy
				continue
			break
		var ch := get_cell(nx, ny)
		if ch == "m":
			x = nx
			y = ny
			var mir = mirrors.get(Vector2i(x, y))
			var orient := "/"
			if mir != null and is_instance_valid(mir):
				orient = str(mir.orient)
			var nd := _beam_reflect(Vector2(dx, dy), orient)
			dx = int(round(nd.x))
			dy = int(round(nd.y))
			continue
		if ch == "Q":
			recv = Vector2i(nx, ny)
			break
		if ch == "O" or ch == "e" or ch == "J":
			if kind == "orb" and nx == emitter_cell.x and ny == emitter_cell.y:
				x = nx
				y = ny
				continue
			break
		x = nx
		y = ny
		path.append({"cell": Vector2i(nx, ny), "dir": Vector2(dx, dy)})
	return {"path": path, "receiver": recv}

func _build_beams() -> void:
	_static_beam_channels.clear()
	for e in emitters:
		if not (e is Dictionary):
			continue
		var ecell: Vector2i = e["cell"]
		var edir: Vector2 = e["dir"]
		var ekind := str(e["kind"])
		var res := _trace_beam(ecell, edir, ekind)
		for seg in res["path"]:
			_add_beam_hazard(seg["cell"], seg["dir"], ekind, true)
		var rcell: Vector2i = res["receiver"]
		if rcell.x >= 0 and receivers.has(rcell):
			var rn = receivers[rcell]
			if rn != null and is_instance_valid(rn):
				rn.hit = true
				rn.queue_redraw()
				if int(rn.channel) >= 0:
					_static_beam_channels[int(rn.channel)] = true
	for t in turrets:
		if not is_instance_valid(t):
			continue
		var tcell: Vector2i = t.cell
		var tdir: Vector2 = t.dir
		var dx := int(round(tdir.x))
		var dy := int(round(tdir.y))
		if dx == 0 and dy == 0:
			dx = 1
		var cx := tcell.x
		var cy := tcell.y
		var tch := int(t.channel)
		var already_off := tch >= 0 and bool(channel_active.get(tch, false))
		for _step in range(80):
			cx += dx
			cy += dy
			if not _inside(cx, cy) or get_cell(cx, cy) == "#":
				break
			var ch2 := get_cell(cx, cy)
			if ch2 == "m":
				var mir2 = mirrors.get(Vector2i(cx, cy))
				var orient2 := "/"
				if mir2 != null and is_instance_valid(mir2):
					orient2 = str(mir2.orient)
				var nd2 := _beam_reflect(Vector2(dx, dy), orient2)
				dx = int(round(nd2.x))
				dy = int(round(nd2.y))
				continue
			if ch2 == "J":
				break
			var hz = _add_beam_hazard(Vector2i(cx, cy), Vector2(dx, dy), "turret", not already_off)
			if already_off and not t.disabled:
				t.disable()
			t.beam_hazards.append(hz)
	for cid_v in _static_beam_channels.keys():
		_force_activate_channel(int(cid_v))

func _force_activate_channel(cid: int) -> void:
	if bool(channel_active.get(cid, false)):
		return
	var req := _channel_req(cid)
	channel_progress[cid] = req
	for b in channel_buttons.get(cid, []):
		if is_instance_valid(b):
			b.channel_progress = req
			b.queue_redraw()
	for d in channel_doors.get(cid, []):
		if is_instance_valid(d):
			d.channel_progress = req
			d.queue_redraw()
	channel_active[cid] = true
	_activate_channel(cid)

func set_robot(r: Robot) -> void:
	robot = r

func lock_exit() -> void:
	if exit_node != null:
		exit_node.locked = true
		exit_node.queue_redraw()

func unlock_exit() -> void:
	if exit_node != null:
		exit_node.locked = false
		exit_node.queue_redraw()
		Audio.play_sfx("sfx_portal", 1.15)

func get_portal_target(pair_id: String):
	if not portals.has(pair_id):
		return null
	var me = portals[pair_id]
	if me == null or not is_instance_valid(me) or not me.active:
		return null
	var other := "t" if pair_id == "T" else "T"
	var target = portals.get(other, null)
	if target == null or not is_instance_valid(target) or not target.active:
		return null
	return target

func _on_channel_activated(channel: int) -> void:
	var cid := int(channel)
	var req := _channel_req(cid)
	var cur := int(channel_progress.get(cid, 0)) + 1
	if cur > req:
		cur = req
	channel_progress[cid] = cur
	for b in channel_buttons.get(cid, []):
		if is_instance_valid(b):
			b.channel_progress = cur
			b.queue_redraw()
	for d in channel_doors.get(cid, []):
		if is_instance_valid(d):
			d.channel_progress = cur
			d.queue_redraw()
	if cur < req:
		# Multi-button lock: partial progress feedback, channel stays closed.
		Audio.play_sfx("sfx_button", 1.15)
		return
	if bool(channel_active.get(cid, false)):
		return
	channel_active[cid] = true
	_activate_channel(cid)

func _activate_channel(cid: int) -> void:
	var opened_any := false
	for d in channel_doors.get(cid, []):
		if is_instance_valid(d) and not d.opened:
			d.open()
			opened_any = true
	for p in channel_platforms.get(cid, []):
		if is_instance_valid(p):
			p.set_meta("active", true)
			p.activate()
	if opened_any:
		var barrier_only := true
		for d in channel_doors.get(cid, []):
			if is_instance_valid(d) and str(d.style) != "barrier":
				barrier_only = false
				break
		Audio.play_sfx("sfx_barrier" if barrier_only else "sfx_door")
		for d in channel_doors.get(cid, []):
			if is_instance_valid(d):
				spawn_burst(d.position, UITheme.col(palette, "accent2"), 6)
	var bridge_opened := false
	for b in channel_bridges.get(cid, []):
		if is_instance_valid(b) and not b.active:
			b.activate()
			bridge_opened = true
	if bridge_opened:
		Audio.play_sfx("sfx_bridge", 1.05)
		for b in channel_bridges.get(cid, []):
			if is_instance_valid(b):
				spawn_burst(b.position, UITheme.col(palette, "accent2"), 8)
	var portal_opened := false
	for pt in channel_portals.get(cid, []):
		if is_instance_valid(pt) and not pt.active:
			pt.set_active(true)
			portal_opened = true
	if portal_opened:
		Audio.play_sfx("sfx_portal", 0.95)
		for pt in channel_portals.get(cid, []):
			if is_instance_valid(pt):
				spawn_burst(pt.position, Color("#b46bff"), 8)
	var wall_opened := false
	for w in channel_walls.get(cid, []):
		if is_instance_valid(w) and not w.opened:
			w.open()
			wall_opened = true
	if wall_opened:
		Audio.play_sfx("sfx_barrier", 1.0)
		for w in channel_walls.get(cid, []):
			if is_instance_valid(w):
				spawn_burst(w.position, UITheme.col(palette, "accent2"), 8)
	var turret_off := false
	for t in channel_turrets.get(cid, []):
		if is_instance_valid(t) and not t.disabled:
			t.disable()
			turret_off = true
			for hz in t.beam_hazards:
				if is_instance_valid(hz):
					hz.set_enabled(false)
	if turret_off:
		Audio.play_sfx("sfx_alert", 0.95)
		for t in channel_turrets.get(cid, []):
			if is_instance_valid(t):
				spawn_burst(t.position, Color("#6bff9e"), 8)
	var magnet_on := false
	for mcell in magnet_channels.keys():
		if int(magnet_channels[mcell]) != cid:
			continue
		magnet_on = true
		if magnet_tiles.has(mcell):
			var mz = magnet_tiles[mcell]
			if is_instance_valid(mz):
				mz.polarity = -int(mz.polarity)
				mz.dir = -mz.dir
				mz.queue_redraw()
				spawn_burst(cell_to_local(mcell.x, mcell.y), Color("#b06bff"), 8)
	if magnet_on:
		Audio.play_sfx("sfx_magnet", 0.95)
	_update_doors_open()
	queue_redraw()

func _update_doors_open() -> void:
	var all_open := not doors.is_empty()
	for d in doors:
		if is_instance_valid(d) and not d.opened:
			all_open = false
			break
	doors_open = all_open
	if doors_open and not _doors_opened_emitted:
		_doors_opened_emitted = true
		doors_opened.emit()

func channel_press_fraction(cid: int) -> float:
	if bool(channel_active.get(cid, false)):
		return 1.0
	var req := _channel_req(cid)
	if req <= 0:
		return 1.0
	return clampf(float(int(channel_progress.get(cid, 0))) / float(req), 0.0, 1.0)

func open_doors() -> void:
	# Compatibility helper: force-open every door and clear active platforms.
	for d in doors:
		if is_instance_valid(d):
			d.open()
	for p in platforms:
		if is_instance_valid(p):
			p.set_meta("active", true)
			p.activate()
	for b in bridges:
		if is_instance_valid(b):
			b.activate()
	for key in portals.keys():
		var pt = portals[key]
		if is_instance_valid(pt):
			pt.set_active(true)
	for w in walls:
		if is_instance_valid(w):
			w.open()
	for t in turrets:
		if is_instance_valid(t):
			t.disable()
			for hz in t.beam_hazards:
				if is_instance_valid(hz):
					hz.set_enabled(false)
	_update_doors_open()
	queue_redraw()

func any_button_pressed() -> bool:
	for b in buttons:
		if is_instance_valid(b) and ("pressed" in b and b.pressed or "pulled" in b and b.pulled):
			return true
	return false

func _on_exit() -> void:
	exit_reached.emit()

func _on_story_pickup(record_id: String) -> void:
	story_found.emit(record_id)

func _on_collectible(uid: String, def_id: String) -> void:
	collectible_taken.emit(uid, def_id)

func _live_particles() -> int:
	var n := 0
	for b in bursts:
		n += (b["parts"] as Array).size()
	return n

func _acquire_particle(p: Vector2, v: Vector2, life: float) -> Dictionary:
	var part: Dictionary
	if _particle_pool.is_empty():
		part = {"p": p, "v": v, "life": life}
	else:
		part = _particle_pool.pop_back()
		part["p"] = p
		part["v"] = v
		part["life"] = life
	return part

func _release_burst(b: Dictionary) -> void:
	var parts: Array = b["parts"]
	for part in parts:
		_particle_pool.append(part)
	parts.clear()
	b["parts"] = parts
	_burst_pool.append(b)

func _push_burst(parts: Array, tint: Color, pos_size := 2.4, max_alpha := 1.0) -> void:
	if parts.is_empty():
		return
	while bursts.size() >= MAX_ACTIVE_BURSTS:
		_release_burst(bursts.pop_front())
	var b: Dictionary
	if _burst_pool.is_empty():
		b = {"parts": parts, "color": tint, "t": 0.0}
	else:
		b = _burst_pool.pop_back()
		b["parts"] = parts
		b["color"] = tint
		b["t"] = 0.0
	if pos_size != 2.4:
		b["size"] = pos_size
	elif b.has("size"):
		b.erase("size")
	if max_alpha < 0.999:
		b["max_alpha"] = max_alpha
	elif b.has("max_alpha"):
		b.erase("max_alpha")
	bursts.append(b)
	queue_redraw()

func spawn_burst(pos: Vector2, tint: Color, count := 8) -> void:
	if not GameState.fx_particles_enabled():
		return
	var room_left := MAX_LIVE_PARTICLES - _live_particles()
	if room_left <= 0:
		return
	count = clampi(count, 1, mini(room_left, MAX_LIVE_PARTICLES))
	var parts: Array = []
	for i in range(count):
		var a := TAU * float(i) / float(count) + randf() * 0.4
		parts.append(_acquire_particle(pos, Vector2.from_angle(a) * randf_range(45.0, 130.0), randf_range(0.25, 0.55)))
	_push_burst(parts, tint)

func _snap_axis_vec(v: Vector2) -> Vector2:
	if absf(v.x) > absf(v.y):
		return Vector2(signf(v.x), 0.0)
	return Vector2(0.0, signf(v.y) if absf(v.y) > 0.001 else 1.0)

func _on_gravity_direction_changed(direction: Vector2) -> void:
	spawn_gravity_fx(direction)
	if push_crate != null and is_instance_valid(push_crate) and push_crate.cell.x >= 0:
		var rc := _robot_cell()
		_settle_push_crate_from(push_crate.cell, direction, rc if rc.x > -9999 else null)

func spawn_gravity_fx(direction: Vector2) -> void:
	# Restrained, clean gravity-shift feedback: one thin short ring (~1 tile) plus one
	# short directional arc (~1.5 tiles) around the robot, and <= 10 tiny particles
	# drifting along the new gravity vector. No screen fill, no loud flash, no big rings.
	var d := _snap_axis_vec(direction)
	var pal := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	var accent := UITheme.col(pal, "accent")
	var accent2 := UITheme.col(pal, "accent2")
	var origin := player_start_local()
	if robot != null and is_instance_valid(robot):
		origin = robot.position
	_shift_flash = 0.22
	while gravity_fx.size() >= MAX_GRAVITY_FX - 1:
		gravity_fx.pop_front()
	gravity_fx.append({
		"pos": origin, "t": 0.0, "life": 0.24, "color": accent2, "dir": d,
		"max_r": TILE * 1.05, "arc": false,
	})
	gravity_fx.append({
		"pos": origin, "t": 0.0, "life": 0.28, "color": accent, "dir": d,
		"max_r": TILE * 1.45, "arc": true,
	})
	if GameState.fx_particles_enabled():
		var room_left := MAX_LIVE_PARTICLES - _live_particles()
		var count := mini(10, room_left)
		if count > 0:
			var parts: Array = []
			var perp := Vector2(-d.y, d.x)
			for i in range(count):
				var off := (float(i) - float(count - 1) * 0.5) * 5.2 + randf_range(-2.0, 2.0)
				var start := origin + perp * off + d * randf_range(3.0, 12.0)
				var speed := randf_range(65.0, 135.0)
				parts.append(_acquire_particle(start, d * speed + perp * randf_range(-12.0, 12.0), randf_range(0.18, 0.30)))
			_push_burst(parts, accent2, 1.7, 0.8)
	_rebuild_gravity_surfaces()
	queue_redraw()

func _rebuild_gravity_surfaces() -> void:
	_gravity_surfaces.clear()
	if gravity == null or grid.is_empty():
		return
	var d := _snap_axis_vec(gravity.gravity_vector())
	var gx := int(round(d.x))
	var gy := int(round(d.y))
	var tangent := Vector2(-d.y, d.x)
	for y in range(grid.size()):
		var row: String = grid[y]
		for x in range(row.length()):
			if row[x] == "#":
				continue
			if get_cell(x + gx, y + gy) == "#":
				var center := cell_to_local(x, y)
				var edge_col := center + d * TILE * 0.5
				_gravity_surfaces.append({
					"a": edge_col - tangent * TILE * 0.44,
					"b": edge_col + tangent * TILE * 0.44,
				})

func _ready() -> void:
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)

func _on_settings_changed() -> void:
	# Re-record dynamic layer and all object visuals immediately after a
	# quality/glow/particle change (frozen low-quality nodes would otherwise
	# keep their previous glow until a gameplay event).
	queue_redraw()
	for c in get_children():
		if c is CanvasItem:
			(c as CanvasItem).queue_redraw()

func _view_rect_local() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(0.0, 0.0, COLS * TILE, ROWS * TILE)
	var inv := get_global_transform_with_canvas().affine_inverse()
	var vr := vp.get_visible_rect()
	var p0: Vector2 = inv * vr.position
	var p1: Vector2 = inv * vr.end
	return Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)),
		Vector2(absf(p1.x - p0.x), absf(p1.y - p0.y)))

func _process(delta: float) -> void:
	_time += delta
	if _shift_flash > 0.0:
		_shift_flash = maxf(0.0, _shift_flash - delta)
	var fx_active := _shift_flash > 0.0 or not gravity_fx.is_empty() or not bursts.is_empty()
	for i in range(gravity_fx.size() - 1, -1, -1):
		var fx: Dictionary = gravity_fx[i]
		fx["t"] = float(fx["t"]) + delta
		if float(fx["t"]) >= float(fx["life"]):
			gravity_fx.remove_at(i)
	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		b["t"] = float(b["t"]) + delta
		var dead := true
		for part in b["parts"]:
			part["p"] = part["p"] + part["v"] * delta
			part["life"] = float(part["life"]) - delta
			if float(part["life"]) > 0.0:
				dead = false
		if dead:
			bursts.remove_at(i)
			_release_burst(b)
	if fx_active:
		# Short particle/transition bursts redraw normally; they are hard-capped.
		_redraw_accum = 0.0
		queue_redraw()
		return
	# Ambient gravity-field pulse is throttled to ~10 Hz and frozen on Low quality.
	if GameState.fx_ambient_enabled() and (gravity != null or has_magnet):
		_redraw_accum += delta
		if _redraw_accum >= 0.1:
			_redraw_accum = 0.0
			queue_redraw()

func _draw_gravity_field(d: Vector2, _accent: Color, accent2: Color, glow_on: bool) -> void:
	var room_size := Vector2(COLS * TILE, ROWS * TILE)
	var anim_on := GameState.fx_ambient_enabled()
	var pulse := (0.5 + 0.5 * sin(_time * 2.6)) if anim_on else 0.5
	var view := _view_rect_local().grow(TILE)
	# Directional landing-surface highlight: shows where the robot/objects will fall.
	for seg in _gravity_surfaces:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		if not view.has_point((a + b) * 0.5):
			continue
		var base_a := 0.10 + 0.04 * pulse
		draw_line(a, b, Color(accent2.r, accent2.g, accent2.b, base_a), 2.0, false)
		if glow_on:
			draw_line(a, b, Color(accent2.r, accent2.g, accent2.b, base_a * 0.30), 4.0, false)
		if _shift_flash > 0.0:
			var f := _shift_flash / 0.22
			draw_line(a, b, Color(1, 1, 1, 0.22 * f), 2.0, false)
	# Slow ambient field streaks flowing along gravity.
	var streak_a := 0.045 + 0.02 * pulse
	if _shift_flash > 0.0:
		streak_a += 0.06 * (_shift_flash / 0.22)
	var perp := Vector2(-d.y, d.x)
	var streak_count := 16 if GameState.quality_level() >= 1 else 0
	for i in range(streak_count):
		var lateral := fposmod(float(i) * 0.6180339 + 0.07, 1.0)
		var flow := fposmod(_time * (0.07 + float(i % 3) * 0.015) + float(i) * 0.171, 1.0)
		var p: Vector2
		if absf(d.y) > 0.5:
			var x := lateral * room_size.x
			var y := (room_size.y + 40.0) * flow - 20.0
			if d.y < 0.0:
				y = room_size.y - y
			p = Vector2(x, y)
		else:
			var y2 := lateral * room_size.y
			var x2 := (room_size.x + 40.0) * flow - 20.0
			if d.x < 0.0:
				x2 = room_size.x - x2
			p = Vector2(x2, y2)
		var tail := p - d * (14.0 + float(i % 4) * 5.0)
		var col := Color(accent2.r, accent2.g, accent2.b, streak_a)
		draw_line(tail, p, col, 1.5, false)
		draw_line(p, p + d * 5.0, Color(1, 1, 1, streak_a * 0.9), 1.4, false)
	# A few large faint chevrons so the pull direction reads even on static frames.
	if glow_on:
		var cy0 := clampi(int(floor(view.position.y / TILE)), 2, ROWS - 1)
		var cx0 := clampi(int(floor(view.position.x / TILE)), 3, COLS - 1)
		var cy1 := clampi(int(ceil(view.end.y / TILE)), 2, ROWS - 1)
		var cx1 := clampi(int(ceil(view.end.x / TILE)), 3, COLS - 1)
		for cy in range(2, ROWS, 4):
			if cy < cy0 or cy > cy1:
				continue
			for cx in range(3, COLS, 6):
				if cx < cx0 or cx > cx1 or get_cell(cx, cy) != ".":
					continue
				var cp := cell_to_local(cx, cy) + d * 8.0
				var sz := 6.0
				var chev := PackedVector2Array([
					cp - d * sz + perp * sz, cp, cp - d * sz - perp * sz
				])
				draw_polyline(chev, Color(accent2.r, accent2.g, accent2.b, 0.09 + 0.04 * pulse), 1.6, false)

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette, "accent")
	var accent2 := UITheme.col(palette, "accent2")
	var glow_on := GameState.fx_glow_enabled()
	if gravity != null:
		_draw_gravity_field(_snap_axis_vec(gravity.gravity_vector()), accent, accent2, glow_on)
	# thin, short, restrained gravity-shift rings/arcs around the robot
	for fx in gravity_fx:
		var life := maxf(0.01, float(fx["life"]))
		var k := clampf(float(fx["t"]) / life, 0.0, 1.0)
		var pos: Vector2 = fx["pos"]
		var col: Color = fx["color"]
		var max_r := float(fx.get("max_r", TILE * 1.2))
		var radius := max_r * (1.0 - pow(1.0 - k, 2.2))
		var a := (1.0 - k) * 0.38
		if bool(fx.get("arc", false)):
			var d: Vector2 = fx.get("dir", Vector2(0, 1))
			var ang := d.angle()
			draw_arc(pos, radius, ang - 0.62, ang + 0.62, 14, Color(col.r, col.g, col.b, a), 1.8, false)
		else:
			draw_arc(pos, radius, 0.0, TAU, 26, Color(col.r, col.g, col.b, a), 1.8, false)
	# magnet device (animated directly over the static RoomArt layer)
	if has_magnet:
		var c := magnet_pos
		var red := Color("#ff5c6c")
		var blue := Color("#5b8bff")
		if glow_on:
			for i in range(2):
				draw_arc(c, 18.0 + i * 7.0 + sin(_time * 3.0 + i) * 2.0, 0, TAU, 24, Color(0.6, 0.4, 1.0, 0.18), 1.5, false)
		draw_circle(c, 13.0, Color(0.05, 0.06, 0.20, 0.72))
		draw_arc(c, 13.0, 0.0, TAU, 24, Color(accent2.r, accent2.g, accent2.b, 0.5), 1.6, false)
		draw_arc(c, 7.0, 0.15, PI - 0.15, 12, red, 3.2, false)
		draw_rect(Rect2(c + Vector2(-8.5, 0), Vector2(4, 7)), red, true)
		draw_rect(Rect2(c + Vector2(4.5, 0), Vector2(4, 7)), blue, true)
	# bursts
	if GameState.fx_particles_enabled():
		for b in bursts:
			var col: Color = b["color"]
			var psize := float(b.get("size", 2.4))
			var max_a := clampf(float(b.get("max_alpha", 1.0)), 0.0, 1.0)
			for part in b["parts"]:
				var life := float(part["life"])
				if life > 0.0:
					draw_circle(part["p"], psize * clampf(life * 3.2, 0.2, 1.0), Color(col.r, col.g, col.b, minf(max_a, clampf(life * 3.0, 0.0, 1.0))))
