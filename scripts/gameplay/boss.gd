class_name Boss
extends Node2D
## Multi-phase physical boss encounter. 7 unique boss keys share one adaptive framework:
## touch all energy cores while avoiding projectiles, gravity pulses and magnet fields.

signal defeated(boss_key: String)
signal phase_changed(phase: int)
signal core_destroyed(left: int)

const ROOM_SIZE := Vector2(32 * 36, 18 * 36)

var data: Dictionary = {}
var room: Room
var robot: Robot
var gravity: GravityController
var palette: Dictionary = {}
var key := "guardian"
var attack := "pulse"
var speed := 1.0
var cores: Array = []
var cores_total := 0
var phase := 1
var max_phases := 3
var active := false
var is_defeated := false
var boss_pos := Vector2(900, 180)
var _time := 0.0
var _attack_timer := 1.8
var _pulse_timer := 1.5
var projectiles: Array = []
var rings: Array = []
var _magnet_timer := 0.0
var _base_magnet_points: Array = []
var _attack_index := 0
var _t := 0.0

func setup(level_data: Dictionary, p_room: Room, p_robot: Robot, p_gravity: GravityController, pal: Dictionary) -> void:
	data = level_data.get("boss", {})
	room = p_room
	robot = p_robot
	gravity = p_gravity
	palette = pal
	key = str(data.get("key", "guardian"))
	attack = str(data.get("attack", "pulse"))
	speed = float(data.get("speed", 1.0))
	max_phases = int(data.get("phases", 3))
	_build_cores()

func _build_cores() -> void:
	cores.clear()
	var list: Array = data.get("cores", [])
	for i in range(list.size()):
		var c: Dictionary = list[i]
		var local_pos := room.cell_to_local(int(c.get("x", 4)), int(c.get("y", 4)))
		var area := Area2D.new()
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitoring = true
		area.position = local_pos
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 17.0
		shape.shape = circle
		area.add_child(shape)
		area.body_entered.connect(_on_core_body.bind(i, area))
		add_child(area)
		cores.append({"pos": local_pos, "node": area, "alive": true})
	cores_total = cores.size()

func activate() -> void:
	if active or is_defeated:
		return
	active = true
	_attack_timer = 2.0 / maxf(0.6, speed)
	_pulse_timer = 1.2
	_base_magnet_points = room.magnet_points.duplicate()
	Audio.set_music("boss")

func _on_core_body(body: Node, idx: int, area: Area2D) -> void:
	if not active or is_defeated or body != robot:
		return
	if idx < 0 or idx >= cores.size():
		return
	var c: Dictionary = cores[idx]
	if not c.get("alive", false):
		return
	c["alive"] = false
	area.set_deferred("monitoring", false)
	var pos: Vector2 = c["pos"]
	room.spawn_burst(pos, Color("#c18bff"), 16)
	Audio.play_sfx("sfx_collect", 0.8)
	GameState.vibrate(35)
	robot.interact_flash()
	var left := _cores_left()
	core_destroyed.emit(left)
	var new_phase := clampi(1 + int(float(cores_total - left) / maxf(1.0, float(cores_total) / float(max_phases))), 1, max_phases)
	if new_phase > phase:
		phase = new_phase
		phase_changed.emit(phase)
		_attack_timer = 0.8
		Audio.play_sfx("sfx_alert", 0.85)
		_add_ring(boss_pos, Color("#ff5c8a"))
	if left <= 0:
		_defeat()
	queue_redraw()

func _cores_left() -> int:
	var n := 0
	for c in cores:
		if c.get("alive", false):
			n += 1
	return n

func _defeat() -> void:
	if is_defeated:
		return
	is_defeated = true
	active = false
	projectiles.clear()
	room.spawn_burst(boss_pos, Color("#ffd166"), 24)
	room.spawn_burst(boss_pos, Color("#c18bff"), 24)
	Audio.play_sfx("sfx_win")
	Audio.set_music("puzzle")
	room.magnet_points = _base_magnet_points.duplicate()
	room.unlock_exit()
	defeated.emit(key)
	queue_redraw()

func _physics_process(delta: float) -> void:
	_t += delta
	_time += delta
	queue_redraw()
	# core pulse animation handled in draw
	_update_projectiles(delta)
	_update_rings(delta)
	for c in cores:
		if c.get("alive", false):
			var n: Area2D = c["node"]
			if n != null:
				n.position = c["pos"] + Vector2(0, sin(_t * 3.0 + c["pos"].x * 0.05) * 2.0)
	if not active or is_defeated:
		return
	# boss body drift
	boss_pos.x = 880.0 + sin(_time * 0.55 * speed) * 160.0
	boss_pos.y = 180.0 + cos(_time * 0.43 * speed) * 75.0
	if robot == null or not is_instance_valid(robot):
		return
	# magnet field expires
	if _magnet_timer > 0.0:
		_magnet_timer -= delta
		if _magnet_timer <= 0.0:
			room.magnet_points = _base_magnet_points.duplicate()
	_attack_timer -= delta * speed
	_pulse_timer -= delta * speed
	if _attack_timer <= 0.0:
		_attack_timer = _interval()
		_perform_attack()
	if _pulse_timer <= 0.0:
		_pulse_timer = 2.6
		_add_ring(boss_pos, UITheme.col(palette, "accent2"))

func _interval() -> float:
	var base := 2.35
	match attack:
		"magnet": base = 2.6
		"homing": base = 1.65
		"swap": base = 2.4
		"gravity": base = 2.7
		"combo": base = 1.9
		"all": base = 1.45
	return maxf(0.55, base - (phase - 1) * 0.22)

func _perform_attack() -> void:
	match attack:
		"pulse":
			if _pulse_timer <= 0.0:
				_pulse_timer = 1.8
			_fire_homing(1)
			if phase >= 2:
				_fire_spread(3)
			if phase >= 3 and _attack_index % 2 == 0:
				_shift_gravity()
			_add_ring(boss_pos, UITheme.col(palette, "hazard"))
		"magnet":
			_activate_magnet()
			_fire_homing(2 if phase >= 2 else 1)
			if phase >= 3:
				_fire_spread(4)
		"homing":
			_fire_homing(2 + phase - 1)
		"swap":
			_swap_cores()
			_fire_spread(2 + phase)
		"gravity":
			_shift_gravity()
			_fire_spread(3 + phase)
			_fire_homing(1)
		"combo":
			if _attack_index % 2 == 0:
				_shift_gravity()
			else:
				_activate_magnet()
			_fire_homing(2)
			_fire_spread(2 + phase)
		"all":
			_attack_index += 1
			match _attack_index % 4:
				0: _shift_gravity()
				1: _activate_magnet()
				2: _swap_cores()
				3: _fire_spread(5 + phase)
			_fire_homing(2)
			_fire_spread(2 + phase)
		_:
			_fire_homing(1)
	_attack_index += 1

func _fire_homing(count: int) -> void:
	if robot == null:
		return
	var base_dir := (robot.position - boss_pos).normalized()
	for i in range(count):
		var spread := (float(i) - float(count - 1) * 0.5) * 0.28
		var d := base_dir.rotated(spread)
		projectiles.append({
			"pos": boss_pos + d * 26.0, "vel": d * 185.0, "homing": 0.7,
			"life": 5.0, "color": UITheme.col(palette, "hazard"), "radius": 7.0
		})
	Audio.play_sfx("sfx_alert", 1.25)

func _fire_spread(count: int) -> void:
	var base_dir := (robot.position - boss_pos).normalized() if robot != null else Vector2.LEFT
	for i in range(count):
		var a := TAU * float(i) / float(count) + _time * 0.7
		var d := Vector2.from_angle(a)
		projectiles.append({
			"pos": boss_pos + d * 24.0, "vel": d * 150.0, "homing": 0.0,
			"life": 4.0, "color": UITheme.col(palette, "accent"), "radius": 6.0
		})

func _shift_gravity() -> void:
	if gravity == null:
		return
	var opts := [0, 1, 2, 3]
	opts.erase(gravity.direction)
	var nd: int = opts[randi() % opts.size()]
	gravity.set_direction(nd)
	_add_ring(room.cell_to_local(15, 8), Color("#ff5c8a"))

func _activate_magnet() -> void:
	if room == null or robot == null:
		return
	room.magnet_points = _base_magnet_points.duplicate()
	room.magnet_points.append(robot.position)
	_magnet_timer = 2.8
	_add_ring(robot.position, Color("#5b8bff"))

func _swap_cores() -> void:
	# Portal Keeper shifts surviving cores between their anchor points.
	var alive: Array = []
	for i in range(cores.size()):
		if cores[i].get("alive", false):
			alive.append(i)
	if alive.size() < 2:
		return
	var a: Dictionary = cores[alive[0]]
	var b: Dictionary = cores[alive[alive.size() - 1]]
	var tmp: Vector2 = a["pos"]
	a["pos"] = b["pos"]
	b["pos"] = tmp
	room.spawn_burst(a["pos"], Color("#b46bff"), 10)
	room.spawn_burst(b["pos"], Color("#b46bff"), 10)
	if room.portals.size() >= 2:
		var p1 = room.portals.get("T")
		var p2 = room.portals.get("t")
		if p1 != null and p2 != null:
			var tp: Vector2 = p1.position
			p1.position = p2.position
			p2.position = tp

func _add_ring(pos: Vector2, color: Color) -> void:
	rings.append({"pos": pos, "r": 16.0, "life": 0.75, "max": 0.75, "color": color})

func _update_rings(delta: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		var r: Dictionary = rings[i]
		r["life"] = float(r["life"]) - delta
		r["r"] = float(r["r"]) + delta * 180.0
		if float(r["life"]) <= 0.0:
			rings.remove_at(i)

func _update_projectiles(delta: float) -> void:
	var alive: Array = []
	for p in projectiles:
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			continue
		var pos: Vector2 = p["pos"]
		var vel: Vector2 = p["vel"]
		if float(p.get("homing", 0.0)) > 0.0 and robot != null and is_instance_valid(robot):
			var want := (robot.position - pos).normalized() * maxf(95.0, vel.length())
			vel = vel.lerp(want, clampf(delta * float(p["homing"]) * 2.2, 0.0, 1.0))
			p["vel"] = vel
		pos += vel * delta
		p["pos"] = pos
		var cx := int(pos.x / 36.0)
		var cy := int(pos.y / 36.0)
		if room != null and room.get_cell(cx, cy) == "#":
			room.spawn_burst(pos, p["color"], 4)
			continue
		if robot != null and is_instance_valid(robot) and pos.distance_to(robot.position) < 18.0:
			robot.take_damage(1, pos)
			room.spawn_burst(pos, p["color"], 8)
			continue
		alive.append(p)
	projectiles = alive

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette, "accent")
	var accent2 := UITheme.col(palette, "accent2")
	var hazard := UITheme.col(palette, "hazard")
	var glow := bool(GameState.settings.get("glow", true))
	# pulse rings
	for r in rings:
		var life := float(r["life"]) / float(r["max"])
		var c: Color = r["color"]
		draw_arc(r["pos"], float(r["r"]), 0, TAU, 36, Color(c.r, c.g, c.b, 0.45 * life), 2.5)
	# active cores
	for i in range(cores.size()):
		var core: Dictionary = cores[i]
		if not core.get("alive", false):
			continue
		var p: Vector2 = core["pos"]
		var pulse := 0.75 + 0.25 * sin(_t * 4.5 + i)
		if glow:
			UITheme.draw_glow_circle(self, p, 22.0, accent2)
			draw_circle(p, 14.0, Color(accent2.r, accent2.g, accent2.b, 0.18))
		draw_circle(p, 9.5, Color(0.10, 0.08, 0.26))
		draw_arc(p, 11.5, _t * 1.7 + i, _t * 1.7 + i + PI * 1.4, 18, Color(accent2.r, accent2.g, accent2.b, 0.9 * pulse), 2.4)
		draw_circle(p, 4.5 + sin(_t * 5.0 + i) * 0.7, Color(1.0, 0.95, 1.0, 0.9))
	# boss body
	var bp := boss_pos
	if glow:
		UITheme.draw_glow_circle(self, bp, 62.0, accent)
	var body_col := Color(0.20, 0.16, 0.42)
	var shell := Color(0.34, 0.28, 0.62)
	# orbiting arms (shapes vary by boss)
	if not is_defeated:
		var arm_count := 4 if key in ["guardian", "station_ai"] else 6
		for i in range(arm_count):
			var a := _t * 0.7 * speed + TAU * float(i) / float(arm_count)
			var r := 48.0 + sin(_t * 2.0 + i) * 5.0
			var ap := bp + Vector2.from_angle(a) * r
			draw_line(bp, ap, Color(shell.r, shell.g, shell.b, 0.9), 7.0)
			draw_circle(ap, 10.0, shell)
			draw_circle(ap, 5.0, Color(accent.r, accent.g, accent.b, 0.85))
		draw_circle(bp, 36.0, body_col)
		draw_arc(bp, 36.0, 0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.8), 3.0)
		draw_arc(bp, 27.0, _t, _t + PI * 1.5, 24, Color(accent2.r, accent2.g, accent2.b, 0.55), 2.0)
		var eye_col := hazard if phase >= 2 else accent2
		draw_circle(bp, 14.0 + phase, Color(eye_col.r, eye_col.g, eye_col.b, 0.25))
		draw_circle(bp, 8.0 + sin(_t * 3.0) * 1.5, eye_col)
		draw_circle(bp, 3.5, Color(1, 1, 1, 0.9))
		# phase indicator pips
		for i in range(max_phases):
			var px := bp.x - (max_phases - 1) * 5.0 + i * 10.0
			draw_circle(Vector2(px, bp.y + 48.0), 2.6, Color(1, 1, 1, 0.85) if i < phase else Color(1, 1, 1, 0.2))
	else:
		draw_arc(bp, 30.0, 0, TAU, 24, Color(1, 1, 1, 0.12), 2.0)
	# projectiles
	for p in projectiles:
		var pos: Vector2 = p["pos"]
		var c: Color = p["color"]
		var rad := float(p.get("radius", 6.0))
		if glow:
			draw_circle(pos, rad * 2.1, Color(c.r, c.g, c.b, 0.18))
		draw_circle(pos, rad, c)
		draw_circle(pos, rad * 0.45, Color(1, 1, 1, 0.85))
