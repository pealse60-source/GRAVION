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
		if is_instance_valid(p) and int(p.get_meta("channel", -1)) == -1:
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
	var bg := UITheme.col(palette, "bg")
	var bg2 := UITheme.col(palette, "bg2")
	var wall := UITheme.col(palette, "wall")
	var edge := UITheme.col(palette, "wall_edge")
	var accent := UITheme.col(palette, "accent")
	var room_size := Vector2(COLS * TILE, ROWS * TILE)
	# background
	draw_rect(Rect2(Vector2.ZERO, room_size), bg, true)
	# atmospheric gradient bands
	for i in range(9):
		var t := float(i) / 9.0
		var band := Rect2(0, t * room_size.y, room_size.x, room_size.y / 9.0 + 1.0)
		draw_rect(band, Color(bg2.r, bg2.g, bg2.b, 0.10 + 0.22 * (1.0 - t)))
	# distant glow behind room
	if bool(GameState.settings.get("glow", true)):
		draw_circle(Vector2(room_size.x * 0.72, room_size.y * 0.28), 210.0, Color(accent.r, accent.g, accent.b, 0.055))
		draw_circle(Vector2(room_size.x * 0.24, room_size.y * 0.72), 170.0, Color(edge.r, edge.g, edge.b, 0.04))
	# stars
	for s in _stars:
		draw_circle(s["p"], s["r"], Color(0.8, 0.86, 1.0, s["a"]))
	# subtle panel grid
	for x in range(1, COLS):
		draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, room_size.y), Color(edge.r, edge.g, edge.b, 0.028), 1.0)
	for y in range(1, ROWS):
		draw_line(Vector2(0, y * TILE), Vector2(room_size.x, y * TILE), Color(edge.r, edge.g, edge.b, 0.028), 1.0)
	# wall tiles with neon edges
	for y in range(grid.size()):
		var row: String = grid[y]
		for x in range(row.length()):
			if row[x] != "#":
				continue
			var r := Rect2(x * TILE, y * TILE, TILE, TILE)
			draw_rect(r, wall, true)
			draw_rect(Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6)), Color(1, 1, 1, 0.025), true)
			# neon edge where wall meets open space
			if get_cell(x, y - 1) != "#":
				draw_line(Vector2(x * TILE, y * TILE), Vector2((x + 1) * TILE, y * TILE), Color(edge.r, edge.g, edge.b, 0.55), 2.0)
			if get_cell(x, y + 1) != "#":
				draw_line(Vector2(x * TILE, (y + 1) * TILE), Vector2((x + 1) * TILE, (y + 1) * TILE), Color(edge.r, edge.g, edge.b, 0.4), 2.0)
			if get_cell(x - 1, y) != "#":
				draw_line(Vector2(x * TILE, y * TILE), Vector2(x * TILE, (y + 1) * TILE), Color(edge.r, edge.g, edge.b, 0.4), 2.0)
			if get_cell(x + 1, y) != "#":
				draw_line(Vector2((x + 1) * TILE, y * TILE), Vector2((x + 1) * TILE, (y + 1) * TILE), Color(edge.r, edge.g, edge.b, 0.4), 2.0)
			# occasional panel bolts
			if (x + y) % 5 == 0:
				draw_circle(Vector2(x * TILE + 7, y * TILE + 7), 1.3, Color(edge.r, edge.g, edge.b, 0.25))
			if (x * 3 + y) % 7 == 0:
				draw_line(Vector2(x * TILE + 6, y * TILE + 29), Vector2((x + 1) * TILE - 6, y * TILE + 29), Color(edge.r, edge.g, edge.b, 0.14), 1.2)
	# exit/portal glow when open is drawn by node itself
	# magnet device
	if has_magnet:
		var c := magnet_pos
		var red := Color("#ff5c6c")
		var blue := Color("#5b8bff")
		if bool(GameState.settings.get("glow", true)):
			for i in range(2):
				draw_arc(c, 18.0 + i * 7.0 + sin(_time * 3.0 + i) * 2.0, 0, TAU, 24, Color(0.6, 0.4, 1.0, 0.18), 1.5)
		draw_arc(c, 7.0, 0.15, PI - 0.15, 12, red, 3.2)
		draw_rect(Rect2(c + Vector2(-8.5, 0), Vector2(4, 7)), red, true)
		draw_rect(Rect2(c + Vector2(4.5, 0), Vector2(4, 7)), blue, true)
	# bursts
	for b in bursts:
		var col: Color = b["color"]
		for part in b["parts"]:
			var life := float(part["life"])
			if life > 0.0:
				draw_circle(part["p"], 2.4 * clampf(life * 3.0, 0.2, 1.0), Color(col.r, col.g, col.b, clampf(life * 2.0, 0.0, 1.0)))
