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

## Static room artwork (background + detailed wall tiles) lives on its own canvas item,
## so animated objects/bursts don't force re-recording hundreds of tile primitives each frame.
class RoomArt:
	extends Node2D
	var palette: Dictionary = {}
	var grid: Array = []
	var stars: Array = []
	const TILE := 36.0
	const COLS := 32
	const ROWS := 18

	func _cell(cx: int, cy: int) -> String:
		if cy < 0 or cy >= grid.size():
			return "#"
		var row: String = grid[cy]
		if cx < 0 or cx >= row.length():
			return "#"
		return row[cx]

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var bg := UITheme.col(palette, "bg")
		var bg2 := UITheme.col(palette, "bg2")
		var wall := UITheme.col(palette, "wall")
		var edge := UITheme.col(palette, "wall_edge")
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := bool(GameState.settings.get("glow", true))
		var room_size := Vector2(COLS * TILE, ROWS * TILE)

		# --- deep space / station backdrop ---
		draw_rect(Rect2(Vector2.ZERO, room_size), bg, true)
		for i in range(14):
			var t := float(i) / 14.0
			var band := Rect2(0, t * room_size.y, room_size.x, room_size.y / 14.0 + 1.0)
			draw_rect(band, Color(bg2.r, bg2.g, bg2.b, 0.08 + 0.26 * (1.0 - t)))
		if glow_on:
			draw_circle(Vector2(room_size.x * 0.74, room_size.y * 0.24), 250.0, Color(accent.r, accent.g, accent.b, 0.06))
			draw_circle(Vector2(room_size.x * 0.22, room_size.y * 0.74), 220.0, Color(edge.r, edge.g, edge.b, 0.045))
			draw_circle(Vector2(room_size.x * 0.50, room_size.y * 0.52), 330.0, Color(accent2.r, accent2.g, accent2.b, 0.025))
		var far := wall.darkened(0.34)
		for i in range(9):
			var bx := room_size.x * (0.06 + float(i) * 0.112)
			var bw := 38.0 + float((i * 13) % 4) * 12.0
			var bh := 90.0 + float((i * 47) % 190)
			var by := room_size.y - bh
			draw_rect(Rect2(bx, by, bw, bh), Color(far.r, far.g, far.b, 0.55))
			draw_rect(Rect2(bx, by, 2.0, bh), Color(edge.r, edge.g, edge.b, 0.10))
			for j in range(int(bh / 34.0)):
				var wy := by + 14.0 + float(j) * 30.0
				var lit := (i * 5 + j * 3) % 5 == 0
				var wc := Color(accent2.r, accent2.g, accent2.b, 0.22) if lit else Color(0, 0, 0, 0.16)
				draw_rect(Rect2(bx + 9.0, wy, bw - 18.0, 3.0), wc)
		draw_arc(Vector2(room_size.x * 0.64, room_size.y * 0.42), 270.0, PI * 0.12, PI * 0.88, 48, Color(edge.r, edge.g, edge.b, 0.055), 8.0, true)
		for st in stars:
			draw_circle(st["p"], st["r"], Color(0.8, 0.86, 1.0, st["a"]))
		for x in range(0, COLS + 1, 4):
			draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, room_size.y), Color(edge.r, edge.g, edge.b, 0.030), 1.0)
		for y in range(0, ROWS + 1, 4):
			draw_line(Vector2(0, y * TILE), Vector2(room_size.x, y * TILE), Color(edge.r, edge.g, edge.b, 0.030), 1.0)
		for x in range(1, COLS):
			draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, room_size.y), Color(edge.r, edge.g, edge.b, 0.012), 1.0)
		for y in range(1, ROWS):
			draw_line(Vector2(0, y * TILE), Vector2(room_size.x, y * TILE), Color(edge.r, edge.g, edge.b, 0.012), 1.0)

		# --- detailed wall panels ---
		for y in range(grid.size()):
			var row: String = grid[y]
			for x in range(row.length()):
				if row[x] != "#":
					continue
				_draw_wall_tile(x, y, x * TILE, y * TILE, wall, edge, accent, accent2, glow_on)

	func _draw_wall_tile(x: int, y: int, px: float, py: float, wall: Color, edge: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		var hsh := absi(x * 73 + y * 151 + x * y * 7)
		var variant := hsh % 6
		var base := wall
		match variant:
			0:
				base = wall.lightened(0.045)
			1:
				base = wall.darkened(0.06)
			2:
				base = wall.lerp(edge, 0.05)
			3:
				base = wall.lerp(accent, 0.035)
			_:
				base = wall
		var r := Rect2(px, py, TILE, TILE)
		draw_rect(r, base, true)
		draw_rect(Rect2(px, py, TILE, 2.0), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(px, py, 2.0, TILE), Color(1, 1, 1, 0.065), true)
		draw_rect(Rect2(px, py + TILE - 2.0, TILE, 2.0), Color(0, 0, 0, 0.28), true)
		draw_rect(Rect2(px + TILE - 2.0, py, 2.0, TILE), Color(0, 0, 0, 0.22), true)
		var inset_alpha := 0.055 if variant % 2 == 0 else 0.0
		var inset := Rect2(px + 3.5, py + 3.5, TILE - 7.0, TILE - 7.0)
		if inset_alpha > 0.0:
			draw_rect(inset, Color(1, 1, 1, inset_alpha), true)
		draw_rect(inset, Color(edge.r, edge.g, edge.b, 0.10), false, 1.0)
		if hsh % 11 == 0:
			draw_rect(Rect2(px + 8.0, py + 10.0, 20.0, 14.0), Color(0, 0, 0, 0.32), true)
			draw_rect(Rect2(px + 8.0, py + 10.0, 20.0, 14.0), Color(edge.r, edge.g, edge.b, 0.20), false, 1.0)
			for i in range(3):
				draw_line(Vector2(px + 11.0, py + 13.0 + float(i) * 4.0), Vector2(px + 25.0, py + 13.0 + float(i) * 4.0), Color(edge.r, edge.g, edge.b, 0.28), 1.2)
		elif hsh % 13 == 0:
			var c_pts := PackedVector2Array([
				Vector2(px + 5.0, py + 26.0), Vector2(px + 3.0 + float(hsh % 11), py + 26.0),
				Vector2(px + 12.0, py + 14.0), Vector2(px + 30.0, py + 14.0)
			])
			draw_polyline(c_pts, Color(accent.r, accent.g, accent.b, 0.30), 1.3, true)
			draw_circle(Vector2(px + 30.0, py + 14.0), 1.6, Color(accent2.r, accent2.g, accent2.b, 0.55))
		elif hsh % 17 == 0:
			draw_rect(Rect2(px + 12.0, py + 23.0, 12.0, 6.0), Color(0, 0, 0, 0.28), true)
			for i in range(3):
				draw_line(Vector2(px + 13.0 + float(i) * 4.0, py + 28.0), Vector2(px + 16.0 + float(i) * 4.0, py + 24.0), Color(edge.r, edge.g, edge.b, 0.32), 1.0)
		if hsh % 3 == 0:
			draw_circle(Vector2(px + 6.0, py + 6.0), 1.1, Color(1, 1, 1, 0.18))
			draw_circle(Vector2(px + TILE - 6.0, py + TILE - 6.0), 1.1, Color(0, 0, 0, 0.30))
		if hsh % 19 == 0:
			if glow_on:
				draw_circle(Vector2(px + TILE - 8.0, py + 8.0), 4.2, Color(accent2.r, accent2.g, accent2.b, 0.16))
			draw_circle(Vector2(px + TILE - 8.0, py + 8.0), 1.8, Color(accent2.r, accent2.g, accent2.b, 0.85))

		var open_up := _cell(x, y - 1) != "#"
		var open_down := _cell(x, y + 1) != "#"
		var open_left := _cell(x - 1, y) != "#"
		var open_right := _cell(x + 1, y) != "#"
		if open_up:
			draw_rect(Rect2(px + 2.0, py + 1.0, TILE - 4.0, 2.0), Color(0, 0, 0, 0.30), true)
			if glow_on:
				draw_line(Vector2(px + 3.0, py + 2.0), Vector2(px + TILE - 3.0, py + 2.0), Color(edge.r, edge.g, edge.b, 0.16), 6.0, true)
			draw_line(Vector2(px + 3.0, py + 2.0), Vector2(px + TILE - 3.0, py + 2.0), Color(edge.r, edge.g, edge.b, 0.88), 2.0, true)
		if open_down:
			if glow_on:
				draw_line(Vector2(px + 4.0, py + TILE - 2.0), Vector2(px + TILE - 4.0, py + TILE - 2.0), Color(edge.r, edge.g, edge.b, 0.07), 4.0, true)
			draw_line(Vector2(px + 4.0, py + TILE - 2.0), Vector2(px + TILE - 4.0, py + TILE - 2.0), Color(edge.r, edge.g, edge.b, 0.42), 1.6, true)
		if open_left:
			if glow_on:
				draw_line(Vector2(px + 2.0, py + 4.0), Vector2(px + 2.0, py + TILE - 4.0), Color(edge.r, edge.g, edge.b, 0.07), 4.0, true)
			draw_line(Vector2(px + 2.0, py + 4.0), Vector2(px + 2.0, py + TILE - 4.0), Color(edge.r, edge.g, edge.b, 0.42), 1.6, true)
		if open_right:
			if glow_on:
				draw_line(Vector2(px + TILE - 2.0, py + 4.0), Vector2(px + TILE - 2.0, py + TILE - 4.0), Color(edge.r, edge.g, edge.b, 0.07), 4.0, true)
			draw_line(Vector2(px + TILE - 2.0, py + 4.0), Vector2(px + TILE - 2.0, py + TILE - 4.0), Color(edge.r, edge.g, edge.b, 0.42), 1.6, true)
		if open_up and open_left:
			draw_polyline(PackedVector2Array([Vector2(px + 2.0, py + 9.0), Vector2(px + 2.0, py + 2.0), Vector2(px + 9.0, py + 2.0)]), Color(accent2.r, accent2.g, accent2.b, 0.85), 1.8, true)
		if open_up and open_right:
			draw_polyline(PackedVector2Array([Vector2(px + TILE - 9.0, py + 2.0), Vector2(px + TILE - 2.0, py + 2.0), Vector2(px + TILE - 2.0, py + 9.0)]), Color(accent2.r, accent2.g, accent2.b, 0.85), 1.8, true)
		if open_down and open_left:
			draw_polyline(PackedVector2Array([Vector2(px + 2.0, py + TILE - 9.0), Vector2(px + 2.0, py + TILE - 2.0), Vector2(px + 9.0, py + TILE - 2.0)]), Color(accent2.r, accent2.g, accent2.b, 0.60), 1.6, true)
		if open_down and open_right:
			draw_polyline(PackedVector2Array([Vector2(px + TILE - 9.0, py + TILE - 2.0), Vector2(px + TILE - 2.0, py + TILE - 2.0), Vector2(px + TILE - 2.0, py + TILE - 9.0)]), Color(accent2.r, accent2.g, accent2.b, 0.60), 1.6, true)

var level: Dictionary = {}
var palette: Dictionary = {}
var gravity: GravityController
var robot: Robot
var grid: Array = []
var doors_open := false
var doors: Array = []
var platforms: Array = []
var buttons: Array = []
var portals: Dictionary = {}
var collectibles_by_uid: Dictionary = {}
var magnet_points: Array = []
var magnet_pos := Vector2.ZERO
var has_magnet := false
var exit_node = null
var bursts: Array = []
var _time := 0.0
var _stars: Array = []
var _art: Node2D = null

func build(p_level: Dictionary, p_gravity: GravityController) -> void:
	level = p_level
	gravity = p_gravity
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
	_build_walls_and_cells()
	_build_extras()
	queue_redraw()

func _clear() -> void:
	for c in get_children():
		c.queue_free()
	doors.clear()
	platforms.clear()
	buttons.clear()
	portals.clear()
	collectibles_by_uid.clear()
	magnet_points.clear()
	bursts.clear()
	has_magnet = false
	exit_node = null

func _build_art() -> void:
	var art := RoomArt.new()
	art.name = "RoomArt"
	art.palette = palette
	art.grid = grid
	art.stars = _stars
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

func _build_walls_and_cells() -> void:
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
	var portal_cells := {}
	for y in range(grid.size()):
		var row: String = grid[y]
		for x in range(row.length()):
			var ch := row[x]
			var pos := cell_to_local(x, y)
			match ch:
				"D":
					var d = Objects.Door.new()
					d.palette = palette
					d.position = pos
					add_child(d)
					doors.append(d)
				"X":
					var b = Objects.Breakable.new()
					b.palette = palette
					b.position = pos
					add_child(b)
				"B":
					var btn = Objects.PressureButton.new()
					btn.palette = palette
					btn.position = pos
					btn.channel = -1
					btn.activated.connect(_on_channel_activated)
					add_child(btn)
					buttons.append(btn)
				"R":
					var lev = Objects.Lever.new()
					lev.palette = palette
					lev.position = pos
					lev.channel = -1
					lev.activated.connect(_on_channel_activated)
					add_child(lev)
					buttons.append(lev)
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
				"T", "t":
					portal_cells[ch] = {"pos": pos, "id": ch}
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
		p.room = self
		add_child(p)
		portals[key] = p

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
		plat.set_meta("channel", int(p.get("channel", -1)))
		plat.set_meta("start_pos", plat.start_pos)
		plat.set_meta("target_pos", plat.target_pos)
		plat.set_meta("active", false)
		add_child(plat)
		platforms.append(plat)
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
		Audio.play_sfx("sfx_button", 1.25)

func get_portal_target(pair_id: String):
	var other := "t" if pair_id == "T" else "T"
	return portals.get(other, null)

func _on_channel_activated(_channel: int) -> void:
	open_doors()

func open_doors() -> void:
	if doors_open:
		return
	doors_open = true
	for d in doors:
		if is_instance_valid(d):
			d.open()
	for p in platforms:
		if not is_instance_valid(p):
			continue
		var channel := -1
		if p.has_meta("channel"):
			channel = int(p.get_meta("channel"))
		if channel == -1:
			p.set_meta("active", true)
			p.activate()
	Audio.play_sfx("sfx_door")
	doors_opened.emit()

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

func spawn_burst(pos: Vector2, color: Color, count := 8) -> void:
	if not bool(GameState.settings.get("particles", true)):
		return
	var parts: Array = []
	for i in range(count):
		var a := TAU * float(i) / float(count) + randf() * 0.4
		parts.append({"p": pos, "v": Vector2.from_angle(a) * randf_range(45.0, 130.0), "life": randf_range(0.25, 0.55)})
	bursts.append({"parts": parts, "color": color, "t": 0.0})
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if has_magnet and bursts.is_empty():
		queue_redraw()
		return
	if bursts.is_empty():
		return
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
	queue_redraw()

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent2 := UITheme.col(palette, "accent2")
	var glow_on := bool(GameState.settings.get("glow", true))
	# magnet device (animated directly over the static RoomArt layer)
	if has_magnet:
		var c := magnet_pos
		var red := Color("#ff5c6c")
		var blue := Color("#5b8bff")
		if glow_on:
			for i in range(2):
				draw_arc(c, 18.0 + i * 7.0 + sin(_time * 3.0 + i) * 2.0, 0, TAU, 24, Color(0.6, 0.4, 1.0, 0.18), 1.5)
		draw_circle(c, 13.0, Color(0.05, 0.06, 0.20, 0.72))
		draw_arc(c, 13.0, 0.0, TAU, 24, Color(accent2.r, accent2.g, accent2.b, 0.5), 1.6, true)
		draw_arc(c, 7.0, 0.15, PI - 0.15, 12, red, 3.2)
		draw_rect(Rect2(c + Vector2(-8.5, 0), Vector2(4, 7)), red, true)
		draw_rect(Rect2(c + Vector2(4.5, 0), Vector2(4, 7)), blue, true)
	# bursts
	for b in bursts:
		var col: Color = b["color"]
		for part in b["parts"]:
			var life := float(part["life"])
			if life > 0.0:
				draw_circle(part["p"], 2.4 * clampf(life * 3.0, 0.2, 1.3), Color(col.r, col.g, col.b, clampf(life * 2.0, 0.0, 1.0)))
