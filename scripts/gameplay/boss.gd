class_name Boss
extends Node2D
## NIGHT 3: seven unique physical/gravity bosses.
## Each boss has its own arena, silhouette, attack telegraphs, 3-4 phases and
## a core-shield cycle. Cores can only be collected while their shields are
## destabilized (periodic window, or forced early by the arena mechanic).

signal defeated(boss_key: String)
signal phase_changed(phase: int)
signal core_destroyed(left: int)

const TILE := 36.0
const COLS := 32
const ROWS := 18
const ROOM_SIZE := Vector2(32 * 36, 18 * 36)
const DIR_VECTORS := [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]

const CONFIGS := {
	"guardian": {"vuln": 5.0, "cycle": 4.4, "intro": 2.2, "attack": 2.9, "home_offset": Vector2(0, -72), "route": Vector2(132, 58)},
	"magnet_colossus": {"vuln": 5.0, "cycle": 4.8, "intro": 2.4, "attack": 3.0, "home_offset": Vector2(0, -58)},
	"hunter": {"vuln": 4.8, "cycle": 4.5, "intro": 2.2, "attack": 2.8, "home_offset": Vector2(0, -40)},
	"portal_keeper": {"vuln": 5.0, "cycle": 4.8, "intro": 2.4, "attack": 3.0, "home_offset": Vector2(0, -52)},
	"distorter": {"vuln": 4.8, "cycle": 4.8, "intro": 2.4, "attack": 3.0, "home_offset": Vector2(0, -52)},
	"central_defender": {"vuln": 4.6, "cycle": 5.0, "intro": 2.4, "attack": 2.8, "home_offset": Vector2(0, -42)},
	"station_ai": {"vuln": 4.8, "cycle": 4.6, "intro": 2.6, "attack": 2.9, "home_offset": Vector2(0, -72)},
}

var level: Dictionary = {}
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
var boss_pos := Vector2(576, 260)
var pads: Array = []
var _cfg: Dictionary = {}
var _home_pos := Vector2(576, 260)
var _boss_tint := Color("#6a7dff")
var _t := 0.0
var _time := 0.0
var _phase_time := 0.0
var _attack_timer := 2.4
var _vuln_left := 0.0
var _vuln_window := 4.8
var _cycle_timer := 2.2
var _warn_played := false
var _cycle_index := 0
var _stun_left := 0.0
var _shield_flash := 0.0
var _telegraph_flash := 0.0
var _anim_timer: Timer = null
var _slow_accum := 0.0
var _crate_cache: Array = []
var _crate_cache_t := 0.0
var _arena_flash := 0.0
var _final_stage := false
var _final_stage_timer := 0.0
var _base_gravity_dir := -1
var _hazards: Array = []
var projectiles: Array = []
var rings: Array = []
var _open_dots: Array = []
var _base_magnet_points: Array = []
# shared gravity-shift telegraph (Distorter / Station AI)
var _gravity_warn := 0.0
var _pending_gravity_dir := -1
# guardian
var _patrol_pts: Array = []
var _patrol_i := 0
var _scan_angle := 0.0
# colossus
var _polarity := 1
var _polarity_timer := 2.4
var _coil_crate_cd := 0.0
# hunter
var _hunter_pos := Vector2.ZERO
var _hunter_orbit := 0.0
var _pounce_warn := 0.0
var _pounce_target := Vector2.ZERO
var _hunter_aiming := false
var _pounce_cooldown := 1.0
var _trap_points: Array = []
var _shaft_points: Array = []
var _barrier_timer := 2.4
var _barrier_flip := 0
var _tp_timer := 3.0
var _tp_warn := 0.0
var _tp_dest := Vector2.ZERO
var _tp_i := 0
# portal keeper
var _portal_all_pos: Array = []
var _active_portals := 2
var _portal_timer := 3.6
var _swap_pending := false
var _swap_warn := 0.0
var _crate_bonus_cd := 0.0
# distorter
var _anomaly_zones: Array = []
var _slab_points: Array = []
var _zone_bonus_cd := 0.0
var _wall_shift := 0.0
var _deform_timer := 3.2
var _shrink_timer := 4.0
# central defender
var _magnet_pull := 0.0
var _pattern := 0
var _portal_extra: Array = []
# station ai
var _gravity_pulse_timer := 3.6
var _ai_shield_rot := 0.0

func _ready() -> void:
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	# Timer-driven redraw (15 Hz busy / 10 Hz idle, stopped on Low). No
	# queue_redraw() inside _physics_process.
	_anim_timer = Timer.new()
	_anim_timer.one_shot = false
	_anim_timer.wait_time = 0.1
	_anim_timer.timeout.connect(_on_redraw_tick)
	add_child(_anim_timer)
	_anim_timer.start()

func _on_settings_changed() -> void:
	if _anim_timer == null:
		return
	if _anim_timer.is_stopped():
		_anim_timer.start()
	queue_redraw()

func _on_redraw_tick() -> void:
	if GameState.fx_ambient_enabled():
		# Idle bosses don't need ambient repaints; event handlers redraw on state changes.
		if active or not rings.is_empty() or _arena_flash > 0.0 or _telegraph_flash > 0.0 or _shield_flash > 0.0:
			queue_redraw()
		return
	# Low quality: no ambient pulse, but gameplay-critical hazards/projectiles/rings
	# still animate at ~7 Hz so telegraphs and damage zones never freeze on screen.
	if not _hazards.is_empty() or not projectiles.is_empty() or not rings.is_empty() \
			or _telegraph_flash > 0.0 or _shield_flash > 0.0 or _arena_flash > 0.0:
		queue_redraw()

func setup(level_data: Dictionary, p_room: Room, p_robot: Robot, p_gravity: GravityController, pal: Dictionary) -> void:
	level = level_data
	data = level_data.get("boss", {})
	room = p_room
	robot = p_robot
	gravity = p_gravity
	palette = pal if not pal.is_empty() else UITheme.WORLD_DEFAULT
	key = str(data.get("key", "guardian"))
	attack = str(data.get("attack", "pulse"))
	speed = float(data.get("speed", 1.0))
	_cfg = CONFIGS.get(key, CONFIGS["guardian"])
	max_phases = clampi(int(data.get("phases", 3)), 2, 4)
	_vuln_window = float(_cfg.get("vuln", 4.8))
	_cycle_timer = float(_cfg.get("intro", 2.4))
	_attack_timer = float(_cfg.get("attack", 2.9))
	_apply_world_tint()
	_build_cores()
	_setup_arena()

func _apply_world_tint() -> void:
	var w := int(level.get("world", 1))
	var tint_s := ""
	if w >= 1 and w <= GameState.world_data.size():
		tint_s = str(GameState.world_data[w - 1].get("boss_tint", ""))
	if tint_s != "":
		_boss_tint = Color(tint_s)
	else:
		_boss_tint = UITheme.col(palette, "glow")

func _build_cores() -> void:
	cores.clear()
	var list: Array = data.get("cores", [])
	for i in range(list.size()):
		var c: Dictionary = list[i]
		var cell := Vector2i(int(c.get("x", 4)), int(c.get("y", 4)))
		var local_pos := room.cell_to_local(cell.x, cell.y)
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
		cores.append({"pos": local_pos, "anchor": local_pos, "cell": cell, "node": area, "alive": true, "index": i})
	cores_total = cores.size()

func _setup_arena() -> void:
	_open_dots.clear()
	for y in range(1, ROWS - 1):
		for x in range(1, COLS - 1):
			if room.get_cell(x, y) == ".":
				_open_dots.append(Vector2i(x, y))
	_home_pos = _compute_home()
	boss_pos = _home_pos
	_patrol_pts.clear()
	pads.clear()
	_anomaly_zones.clear()
	_slab_points.clear()
	_trap_points.clear()
	_shaft_points.clear()
	_portal_all_pos.clear()
	_portal_extra.clear()
	# default pads (keys with the gravity-pad overload mechanic)
	var pad_count := 0
	if key in ["guardian", "magnet_colossus", "portal_keeper", "distorter", "central_defender", "station_ai"]:
		pad_count = 2
	if pad_count > 0:
		var pcells := _choose_cells(pad_count, 1, {})
		for cell in pcells:
			var c: Vector2i = cell
			var dir_i := (c.x * 3 + c.y * 5 + int(level.get("id", 1))) % 4
			pads.append({"cell": c, "pos": room.cell_to_local(c.x, c.y), "dir": dir_i, "radius": 31.0, "progress": 0.0, "cooldown": 0.0})
	match key:
		"guardian":
			_patrol_pts = _pick_patrol_points(4)
			if _patrol_pts.is_empty():
				_patrol_pts.append(_home_pos)
			_patrol_i = 0
			boss_pos = _patrol_pts[0]
		"magnet_colossus":
			_polarity = 1
			_polarity_timer = 2.4
		"hunter":
			for y in range(1, ROWS - 1):
				for x in range(1, COLS - 1):
					if room.get_cell(x, y) == "^":
						_trap_points.append(room.cell_to_local(x, y))
			if _trap_points.is_empty():
				var extra := _choose_cells(1, 5, {})
				for cell in extra:
					var c: Vector2i = cell
					_trap_points.append(room.cell_to_local(c.x, c.y))
			var shafts := _choose_cells(3, 6, {})
			for cell in shafts:
				var c: Vector2i = cell
				_shaft_points.append(room.cell_to_local(c.x, c.y))
			_hunter_pos = boss_pos
			_hunter_orbit = 0.4
			_pounce_cooldown = 1.2
			_attack_timer = 2.0
		"portal_keeper":
			for c in cores:
				var cpos: Vector2 = c["anchor"]
				_portal_all_pos.append(cpos)
			var extras := _choose_cells(3, 7, {})
			for cell in extras:
				var c: Vector2i = cell
				_portal_all_pos.append(room.cell_to_local(c.x, c.y))
			_active_portals = 2
			_portal_timer = 3.4
		"distorter":
			var zcells := _choose_cells(4, 8, {})
			for i in range(zcells.size()):
				var cell: Vector2i = zcells[i]
				var dir_i := (cell.x * 2 + cell.y * 3 + i + int(level.get("id", 1))) % 4
				_anomaly_zones.append({"cell": cell, "pos": room.cell_to_local(cell.x, cell.y), "dir": dir_i, "radius": 58.0})
			var scells := _choose_cells(3, 9, {})
			for cell in scells:
				var c: Vector2i = cell
				_slab_points.append(room.cell_to_local(c.x, c.y))
			_deform_timer = 3.2
			_shrink_timer = 4.0
		"central_defender":
			var pcells := _choose_cells(2, 10, {})
			for cell in pcells:
				var c: Vector2i = cell
				_portal_extra.append(room.cell_to_local(c.x, c.y))
			_magnet_pull = 0.0
			_pattern = 0
		"station_ai":
			_gravity_pulse_timer = 3.6
			_ai_shield_rot = 0.0

func _compute_home() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for c in cores:
		var cp: Vector2 = c["anchor"]
		sum += cp
		n += 1
	if n == 0:
		for cell in _open_dots:
			var c2: Vector2i = cell
			sum += room.cell_to_local(c2.x, c2.y)
			n += 1
	var base := sum / float(n) if n > 0 else ROOM_SIZE * 0.5
	var off: Vector2 = _cfg.get("home_offset", Vector2.ZERO)
	return _snap_open(_clamp_room(base + off))

func _snap_open(p: Vector2) -> Vector2:
	var best := _clamp_room(p)
	var best_d := INF
	for cell in _open_dots:
		var c: Vector2i = cell
		var cp := room.cell_to_local(c.x, c.y)
		var d := p.distance_squared_to(cp)
		if d < best_d:
			best_d = d
			best = cp
	return best

func _pick_patrol_points(count: int) -> Array:
	var pts: Array = []
	if _open_dots.is_empty():
		return pts
	pts.append(_snap_open(_home_pos))
	while pts.size() < count:
		var best_p: Vector2 = pts[0]
		var best_d := -1.0
		for cell in _open_dots:
			var c: Vector2i = cell
			var cp := room.cell_to_local(c.x, c.y)
			var dmin := INF
			for q in pts:
				var qp: Vector2 = q
				dmin = minf(dmin, cp.distance_to(qp))
			if dmin > best_d:
				best_d = dmin
				best_p = cp
		if best_d <= 1.0:
			break
		pts.append(best_p)
	return pts

func _clamp_room(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 64.0, ROOM_SIZE.x - 64.0), clampf(p.y, 64.0, ROOM_SIZE.y - 64.0))

func _reserved_cells() -> Dictionary:
	var d := {}
	for c in cores:
		var cc: Vector2i = c["cell"]
		d[cc] = true
	for key_name in ["player_start", "exit"]:
		var v = level.get(key_name, null)
		if v is Dictionary and v.has("x") and v.has("y"):
			d[Vector2i(int(v["x"]), int(v["y"]))] = true
	if room != null:
		for p in room.platforms:
			if is_instance_valid(p):
				var sc := Vector2i(int(floor(p.start_pos.x / TILE)), int(floor(p.start_pos.y / TILE)))
				var tc := Vector2i(int(floor(p.target_pos.x / TILE)), int(floor(p.target_pos.y / TILE)))
				d[sc] = true
				d[tc] = true
	return d

func _choose_cells(count: int, seed_off: int, extra_reserved: Dictionary) -> Array:
	var reserved := _reserved_cells()
	for k in extra_reserved:
		reserved[k] = true
	var pool: Array = []
	for cell in _open_dots:
		if not reserved.has(cell):
			pool.append(cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(level.get("id", 1)) * 131 + seed_off * 977 + 7
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var anchor_cells: Array = []
	for c in cores:
		anchor_cells.append(c["cell"])
	var chosen: Array = []
	while chosen.size() < count and pool.size() > 0:
		var best_i := 0
		var best_score := -9999.0
		for i in range(pool.size()):
			var cell: Vector2i = pool[i]
			var min_d := 99.0
			for cc in anchor_cells:
				var c2: Vector2i = cc
				min_d = minf(min_d, Vector2(float(cell.x), float(cell.y)).distance_to(Vector2(float(c2.x), float(c2.y))))
			var score := min_d
			if score > 7.0:
				score = 7.0 - (score - 7.0) * 0.3
			if score > best_score:
				best_score = score
				best_i = i
		var pick: Vector2i = pool[best_i]
		chosen.append(pick)
		pool.remove_at(best_i)
		anchor_cells.append(pick)
	if chosen.size() < count:
		for cell in _open_dots:
			if chosen.size() >= count:
				break
			if not (cell in chosen):
				chosen.append(cell)
	return chosen

func activate() -> void:
	if active or is_defeated:
		return
	active = true
	_attack_timer = maxf(1.1, float(_cfg.get("attack", 2.9)))
	_cycle_timer = float(_cfg.get("intro", 2.4))
	_vuln_left = 0.0
	_warn_played = false
	_base_magnet_points = room.magnet_points.duplicate()
	_base_gravity_dir = int(gravity.direction) if gravity != null else -1
	Audio.set_music("boss")
	_add_ring(boss_pos, UITheme.col(palette, "hazard"), 22.0, 0.55, 2.6, 200.0)

func _cores_left() -> int:
	var n := 0
	for c in cores:
		if bool(c.get("alive", false)):
			n += 1
	return n

func _cores_vulnerable() -> bool:
	return active and not is_defeated and _vuln_left > 0.0

func _vuln_window_for_phase() -> float:
	return clampf(_vuln_window - 0.28 * float(phase - 1), 3.2, 6.5)

func _cycle_for_phase() -> float:
	return clampf(float(_cfg.get("cycle", 4.6)) + 0.20 * float(phase - 1), 3.8, 7.0)

func _attack_interval() -> float:
	var base := maxf(1.2, float(_cfg.get("attack", 2.9)) - 0.36 * float(phase - 1))
	return maxf(1.05, base / maxf(0.72, speed))

func _on_core_body(body: Node, idx: int, area: Area2D) -> void:
	if not active or is_defeated or body != robot:
		return
	if idx < 0 or idx >= cores.size():
		return
	var c: Dictionary = cores[idx]
	if not bool(c.get("alive", false)):
		return
	if not _cores_vulnerable():
		if _shield_flash <= 0.0:
			_shield_flash = 0.45
			Audio.play_sfx("sfx_boss_shield", 0.95)
			room.spawn_burst(c["pos"], Color(0.62, 0.82, 1.0), 6)
			_add_ring(c["pos"], Color(0.62, 0.82, 1.0), 16.0, 0.25, 2.0, 90.0)
			queue_redraw()
		return
	_collect_core(idx)
	if area != null:
		area.set_deferred("monitoring", false)

func _try_collect_overlap() -> void:
	if not _cores_vulnerable():
		return
	if robot == null or not is_instance_valid(robot) or robot.dead:
		return
	for i in range(cores.size()):
		var c: Dictionary = cores[i]
		if not bool(c.get("alive", false)):
			continue
		if robot.position.distance_to(_core_visual_pos(i)) <= 20.0:
			_collect_core(i)
			return

func _collect_core(idx: int) -> void:
	if idx < 0 or idx >= cores.size() or not _cores_vulnerable():
		return
	var c: Dictionary = cores[idx]
	if not bool(c.get("alive", false)):
		return
	c["alive"] = false
	var pos: Vector2 = c["pos"]
	var node = c.get("node", null)
	if node != null and is_instance_valid(node):
		node.set_deferred("monitoring", false)
	room.spawn_burst(pos, Color("#c18bff"), 16)
	Audio.play_sfx("sfx_collect", 0.8)
	GameState.vibrate(35)
	if robot != null and is_instance_valid(robot):
		robot.interact_flash()
	var left := _cores_left()
	core_destroyed.emit(left)
	var destroyed := cores_total - left
	var new_phase := clampi(1 + int(ceil(float(destroyed) * float(max_phases - 1) / float(maxi(1, cores_total)))), 1, max_phases)
	if new_phase > phase:
		phase = new_phase
		_on_phase_start()
		phase_changed.emit(phase)
	if left <= 0:
		if key == "station_ai":
			# final shutdown sequence plays out before the victory signal
			if not _final_stage:
				phase = max_phases
				_on_phase_start()
				phase_changed.emit(phase)
		else:
			_defeat()
	queue_redraw()

func _on_phase_start() -> void:
	_phase_time = 0.0
	_hazards.clear()
	projectiles.clear()
	_attack_timer = maxf(0.7, _attack_interval() * 0.65)
	_arena_flash = 1.0
	Audio.play_sfx("sfx_boss_phase", 0.95)
	GameState.vibrate(30)
	_add_ring(boss_pos, UITheme.col(palette, "hazard"), 26.0, 0.55, 3.0, 220.0)
	if key == "station_ai" and phase >= max_phases:
		_final_stage = true
		_final_stage_timer = 2.4
		_attack_timer = 999.0
		_vuln_left = 0.0
		_cycle_timer = 999.0
	else:
		_expose(minf(2.0, _vuln_window_for_phase()))

func _defeat() -> void:
	if is_defeated:
		return
	is_defeated = true
	active = false
	_vuln_left = 0.0
	_stun_left = 0.0
	_gravity_warn = 0.0
	_pending_gravity_dir = -1
	_hazards.clear()
	projectiles.clear()
	room.spawn_burst(boss_pos, Color("#ffd166"), 24)
	room.spawn_burst(boss_pos, Color("#c18bff"), 24)
	Audio.play_sfx("sfx_win")
	Audio.set_music("final" if key == "station_ai" else "puzzle")
	if gravity != null and _base_gravity_dir >= 0:
		gravity.set_direction(_base_gravity_dir, true)
	if room != null:
		room.magnet_points = _base_magnet_points.duplicate()
		room.unlock_exit()
	_add_ring(boss_pos, Color("#ffd166"), 30.0, 0.8, 3.2, 260.0)
	defeated.emit(key)
	queue_redraw()

func phase_name() -> String:
	var names = data.get("phase_names_ru" if str(GameState.settings.get("language", "ru")) == "ru" else "phase_names_en", [])
	if names is Array and phase - 1 >= 0 and phase - 1 < names.size():
		return str(names[phase - 1])
	return ""

func status_text() -> String:
	if is_defeated or not active:
		return ""
	if _final_stage:
		return GameState.txt("ЯДРО ОТКЛЮЧАЕТСЯ", "CORE SHUTTING DOWN")
	if _gravity_warn > 0.0 and _pending_gravity_dir >= 0:
		return GameState.txt("СМЕНА ГРАВИТАЦИИ: %.1fс" % _gravity_warn, "GRAVITY SHIFT: %.1fs" % _gravity_warn)
	if _vuln_left > 0.0:
		return GameState.txt("ЯДРА ОТКРЫТЫ: %.1fс" % _vuln_left, "CORES EXPOSED: %.1fs" % _vuln_left)
	if _stun_left > 0.0:
		return GameState.txt("БОСС ОГЛУШЁН", "BOSS STUNNED")
	if _warn_played and _cycle_timer <= 1.2:
		return GameState.txt("ЩИТЫ ПАДАЮТ: %.1fс" % maxf(0.0, _cycle_timer), "SHIELDS FALLING: %.1fs" % maxf(0.0, _cycle_timer))
	return GameState.txt("ЩИТЫ: %.1fс" % maxf(0.0, _cycle_timer), "SHIELDS: %.1fs" % maxf(0.0, _cycle_timer))

func _open_shields() -> void:
	if _vuln_left > 0.0:
		return
	_vuln_left = _vuln_window_for_phase()
	_warn_played = true
	_cycle_index += 1
	Audio.play_sfx("sfx_boss_shield", 0.85)
	_add_ring(boss_pos, Color("#ffd166"), 34.0, 0.45, 2.2, 190.0)
	queue_redraw()

func _close_shields() -> void:
	_vuln_left = 0.0
	_cycle_timer = _cycle_for_phase()
	_warn_played = false
	Audio.play_sfx("sfx_boss_shield", 0.72)
	queue_redraw()

func _expose(seconds: float) -> void:
	if is_defeated or not active:
		return
	_vuln_left = minf(maxf(_vuln_left, seconds), _vuln_window + 2.4)
	_cycle_timer = 0.0
	_warn_played = true
	_attack_timer = maxf(_attack_timer, 0.55)
	queue_redraw()

func _update_cycle(delta: float) -> void:
	if _final_stage:
		return
	if _stun_left > 0.0:
		_stun_left = maxf(0.0, _stun_left - delta)
		return
	if _vuln_left > 0.0:
		_vuln_left = maxf(0.0, _vuln_left - delta)
		if _vuln_left <= 0.0:
			_close_shields()
		return
	_cycle_timer -= delta
	if _cycle_timer <= 0.0:
		_open_shields()
	elif _cycle_timer <= 0.9 and not _warn_played:
		_warn_played = true
		Audio.play_sfx("sfx_boss_telegraph", 0.9)
		_add_ring(boss_pos, Color(1.0, 0.85, 0.4, 0.85), 26.0, 0.45, 2.2, 170.0)

func _update_pads(delta: float) -> void:
	for pad in pads:
		var pd: Dictionary = pad
		if float(pd["cooldown"]) > 0.0:
			pd["cooldown"] = maxf(0.0, float(pd["cooldown"]) - delta)
			pd["progress"] = maxf(0.0, float(pd["progress"]) - delta * 1.6)
			continue
		var near := robot.position.distance_to(pd["pos"]) <= float(pd["radius"])
		var aligned := gravity != null and int(gravity.direction) == int(pd["dir"])
		if near and aligned and not _final_stage:
			pd["progress"] = float(pd["progress"]) + delta
			if float(pd["progress"]) >= 0.45:
				_trigger_pad(pd)
		else:
			pd["progress"] = maxf(0.0, float(pd["progress"]) - delta * 1.8)

func _trigger_pad(pad: Dictionary) -> void:
	pad["progress"] = 0.0
	pad["cooldown"] = 6.5
	var pos: Vector2 = pad["pos"]
	room.spawn_burst(pos, Color("#ffd166"), 12)
	_add_ring(pos, Color("#ffd166"), 20.0, 0.45, 2.4, 170.0)
	Audio.play_sfx("sfx_energy", 0.9)
	GameState.vibrate(20)
	_stun_left = maxf(_stun_left, 0.35)
	_expose(2.5)
	queue_redraw()

func _physics_process(delta: float) -> void:
	_t += delta
	_time += delta
	_phase_time += delta
	_crate_cache_t = maxf(0.0, _crate_cache_t - delta)
	# Redraws are scheduled by _anim_timer (15 Hz while projectiles/hazards are
	# live, 10 Hz idle, off on Low); only tune the timer period here.
	if _anim_timer != null and not _anim_timer.is_stopped():
		var busy_fx := not projectiles.is_empty() or not _hazards.is_empty() \
			or _telegraph_flash > 0.0 or _shield_flash > 0.0
		var want_wait := 0.15 if not GameState.fx_ambient_enabled() else (0.066 if busy_fx else 0.1)
		if absf(_anim_timer.wait_time - want_wait) > 0.001:
			_anim_timer.wait_time = want_wait
	_update_rings(delta)
	_update_hazards(delta)
	_update_projectiles(delta)
	_update_core_nodes()
	if _shield_flash > 0.0:
		_shield_flash = maxf(0.0, _shield_flash - delta)
	if _telegraph_flash > 0.0:
		_telegraph_flash = maxf(0.0, _telegraph_flash - delta)
	if _arena_flash > 0.0:
		_arena_flash = maxf(0.0, _arena_flash - delta)
	if not active or is_defeated:
		return
	if robot == null or not is_instance_valid(robot) or robot.dead:
		return
	_update_cycle(delta)
	_update_pads(delta)
	# Core overlap check only every 50 ms (heavy loop over cores/positions).
	_slow_accum += delta
	if _slow_accum >= 0.05:
		_slow_accum = 0.0
		_try_collect_overlap()
	_update_boss(delta)
	_update_global_gravity(delta)

func _update_core_nodes() -> void:
	for i in range(cores.size()):
		var c: Dictionary = cores[i]
		var node = c.get("node", null)
		if node != null and is_instance_valid(node):
			node.position = _core_visual_pos(i)

func _core_visual_pos(i: int) -> Vector2:
	if i < 0 or i >= cores.size():
		return Vector2.ZERO
	var c: Dictionary = cores[i]
	var p: Vector2 = c["pos"]
	return p + Vector2(0.0, sin(_t * 3.0 + float(i) * 1.4) * 2.0)

func _update_boss(delta: float) -> void:
	match key:
		"guardian":
			_update_guardian(delta)
		"magnet_colossus":
			_update_magnet_colossus(delta)
		"hunter":
			_update_hunter(delta)
		"portal_keeper":
			_update_portal_keeper(delta)
		"distorter":
			_update_distorter(delta)
		"central_defender":
			_update_central_defender(delta)
		"station_ai":
			_update_station_ai(delta)

func _dir_vec(idx: int) -> Vector2:
	if idx >= 0 and idx < DIR_VECTORS.size():
		return DIR_VECTORS[idx]
	return Vector2.ZERO

func _apply_robot_drift(accel: Vector2, delta: float) -> void:
	if robot == null or not is_instance_valid(robot) or robot.dead:
		return
	if accel.length_squared() < 0.01:
		return
	var motion := accel * delta
	if robot is CharacterBody2D:
		(robot as CharacterBody2D).move_and_collide(motion)
	else:
		robot.position += motion

func _crate_nodes() -> Array:
	# Group lookup is cached for 0.15 s; freed nodes are pruned lazily.
	if _crate_cache_t > 0.0:
		for i in range(_crate_cache.size() - 1, -1, -1):
			if not is_instance_valid(_crate_cache[i]):
				_crate_cache.remove_at(i)
		return _crate_cache
	_crate_cache.clear()
	if get_tree() != null:
		for n in get_tree().get_nodes_in_group("crate"):
			if is_instance_valid(n) and n is Node2D:
				_crate_cache.append(n)
	_crate_cache_t = 0.15
	return _crate_cache

func _push_crates(toward: Vector2, strength: float, delta: float) -> void:
	for n in _crate_nodes():
		if not (n is RigidBody2D):
			continue
		var body: RigidBody2D = n as RigidBody2D
		var p: Vector2 = room.to_local(body.global_position)
		var d := toward - p
		if d.length() < 4.0 or d.length() > 340.0:
			continue
		body.apply_central_impulse(d.normalized() * strength * body.mass * delta)

func _start_gravity_shift(dir_idx: int) -> void:
	if gravity == null or dir_idx < 0 or dir_idx > 3:
		return
	_pending_gravity_dir = dir_idx
	_gravity_warn = 1.05
	_telegraph_flash = 1.0
	Audio.play_sfx("sfx_boss_telegraph", 0.9)
	_add_ring(robot.position, Color("#b6ff5e"), 18.0, 0.5, 2.5, 160.0)

func _update_global_gravity(delta: float) -> void:
	if _gravity_warn <= 0.0:
		return
	_gravity_warn = maxf(0.0, _gravity_warn - delta)
	if _gravity_warn <= 0.0 and _pending_gravity_dir >= 0 and gravity != null:
		if gravity.set_direction(_pending_gravity_dir):
			_add_ring(robot.position, Color("#ff7af5"), 18.0, 0.4, 2.6, 200.0)
			_pending_gravity_dir = -1
		else:
			_gravity_warn = 0.12

func _spawn_circle(pos: Vector2, radius: float, warn: float, live: float, color: Color) -> void:
	_hazards.append({"kind": "circle", "pos": pos, "radius": radius, "warn": warn, "total": warn, "live": live, "max_live": live, "hit": false, "color": color, "origin": pos})
	queue_redraw()

func _spawn_line(a: Vector2, b: Vector2, width: float, warn: float, live: float, color: Color) -> void:
	_hazards.append({"kind": "line", "a": a, "b": b, "width": width, "warn": warn, "total": warn, "live": live, "max_live": live, "hit": false, "color": color, "origin": (a + b) * 0.5})
	queue_redraw()

func _spawn_shock(pos: Vector2, radius: float, warn: float, live: float, color: Color) -> void:
	_hazards.append({"kind": "shock", "pos": pos, "radius": radius, "band": 16.0, "warn": warn, "total": warn, "live": live, "max_live": live, "hit": false, "color": color, "origin": pos})
	queue_redraw()

func _spawn_shrink(center: Vector2, half_w: float, half_h: float, warn: float, live: float, color: Color) -> void:
	_hazards.append({"kind": "shrink", "center": center, "half_w": half_w, "half_h": half_h, "band": 14.0, "warn": warn, "total": warn, "live": live, "max_live": live, "hit": false, "color": color, "origin": center})
	queue_redraw()

func _point_seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _hazard_hits_robot(h: Dictionary) -> bool:
	var kind := str(h["kind"])
	var p: Vector2 = robot.position
	match kind:
		"circle":
			var cpos: Vector2 = h["pos"]
			return p.distance_to(cpos) <= float(h["radius"]) + 8.0
		"line":
			var a: Vector2 = h["a"]
			var b: Vector2 = h["b"]
			return _point_seg_dist(p, a, b) <= float(h["width"]) + 8.0
		"shock":
			var spos: Vector2 = h["pos"]
			var t := 1.0 - clampf(float(h["live"]) / maxf(0.001, float(h["max_live"])), 0.0, 1.0)
			var cur_r := float(h["radius"]) * t
			return absf(p.distance_to(spos) - cur_r) <= float(h.get("band", 16.0)) + 8.0
		"shrink":
			var sc: Vector2 = h["center"]
			var t2 := 1.0 - clampf(float(h["live"]) / maxf(0.001, float(h["max_live"])), 0.0, 1.0)
			var cur_hw := lerpf(float(h["half_w"]), 18.0, t2)
			var cur_hh := lerpf(float(h["half_h"]), 18.0, t2)
			if absf(p.y - sc.y) > cur_hh + 10.0:
				return false
			return absf(absf(p.x - sc.x) - cur_hw) <= float(h.get("band", 14.0)) + 8.0
	return false

func _update_hazards(delta: float) -> void:
	for i in range(_hazards.size() - 1, -1, -1):
		var h: Dictionary = _hazards[i]
		var w := float(h["warn"])
		if w > 0.0:
			w = maxf(0.0, w - delta)
			h["warn"] = w
			if w <= 0.0:
				h["live"] = float(h["max_live"])
				queue_redraw()
		else:
			var lv := float(h["live"]) - delta
			h["live"] = lv
			if not bool(h["hit"]) and robot != null and is_instance_valid(robot) and not robot.dead:
				if _hazard_hits_robot(h):
					h["hit"] = true
					var origin: Vector2 = h.get("origin", robot.position)
					robot.take_damage(1, origin)
					room.spawn_burst(robot.position, h["color"], 8)
			if lv <= 0.0:
				_hazards.remove_at(i)
				queue_redraw()

func _add_ring(pos: Vector2, tint: Color, start_r := 14.0, life := 0.45, width := 2.2, grow := 150.0) -> void:
	while rings.size() >= 20:
		rings.pop_front()
	rings.append({"pos": pos, "r": start_r, "life": life, "max": life, "color": tint, "width": width, "grow": grow})
	queue_redraw()

func _update_rings(delta: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		var r: Dictionary = rings[i]
		r["life"] = float(r["life"]) - delta
		r["r"] = float(r["r"]) + delta * float(r.get("grow", 150.0))
		if float(r["life"]) <= 0.0:
			rings.remove_at(i)
			queue_redraw()

func _fire_orb(pos: Vector2, dir: Vector2, color: Color, speed_px := 170.0, homing := 0.0, radius := 7.0, life := 4.5) -> void:
	projectiles.append({"pos": pos, "vel": dir.normalized() * speed_px, "homing": homing, "life": life, "color": color, "radius": radius, "max_life": life})
	queue_redraw()

func _update_projectiles(delta: float) -> void:
	var alive: Array = []
	for p in projectiles:
		var pp: Dictionary = p
		pp["life"] = float(pp["life"]) - delta
		if float(pp["life"]) <= 0.0:
			continue
		var pos: Vector2 = pp["pos"]
		var vel: Vector2 = pp["vel"]
		if float(pp.get("homing", 0.0)) > 0.0 and robot != null and is_instance_valid(robot) and not robot.dead:
			var want := (robot.position - pos).normalized() * maxf(95.0, vel.length())
			vel = vel.lerp(want, clampf(delta * float(pp["homing"]) * 2.2, 0.0, 1.0))
			pp["vel"] = vel
		pos += vel * delta
		pp["pos"] = pos
		if pos.x < 0.0 or pos.y < 0.0 or pos.x > ROOM_SIZE.x or pos.y > ROOM_SIZE.y:
			continue
		var cx := int(pos.x / TILE)
		var cy := int(pos.y / TILE)
		if room != null and room.get_cell(cx, cy) == "#":
			room.spawn_burst(pos, pp["color"], 4)
			continue
		if robot != null and is_instance_valid(robot) and not robot.dead and pos.distance_to(robot.position) < 18.0:
			robot.take_damage(1, pos)
			room.spawn_burst(pos, pp["color"], 8)
			continue
		alive.append(pp)
	if alive.size() != projectiles.size():
		queue_redraw()
	projectiles = alive

# ============================================================================
# Boss-specific behaviour
# ============================================================================

func _update_guardian(delta: float) -> void:
	if _patrol_pts.is_empty():
		return
	var spd := (88.0 + 34.0 * float(phase - 1)) * maxf(0.72, speed)
	if phase >= 3:
		spd *= 1.42
	var target: Vector2 = _patrol_pts[_patrol_i]
	boss_pos = boss_pos.move_toward(target, spd * delta)
	if boss_pos.distance_to(target) < 4.0:
		_patrol_i = (_patrol_i + 1) % _patrol_pts.size()
	_scan_angle += delta * (0.65 + 0.25 * float(phase))
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = _attack_interval()
		_guardian_pulse()
		if phase >= 2:
			_guardian_scan()
		if phase >= 3:
			_guardian_shutters()
		Audio.play_sfx("sfx_boss_attack", 0.92 + 0.05 * float(phase))

func _guardian_pulse() -> void:
	_spawn_shock(boss_pos, 80.0 + 8.0 * float(phase), 0.85, 0.5, UITheme.col(palette, "hazard"))
	_add_ring(boss_pos, UITheme.col(palette, "hazard"), 18.0, 0.35, 2.2, 130.0)

func _guardian_scan() -> void:
	var col := UITheme.col(palette, "accent2")
	for a in [_scan_angle, _scan_angle + PI]:
		var ang: float = float(a)
		var dir := Vector2.from_angle(ang)
		var end := _clamp_room(boss_pos + dir * 430.0)
		_spawn_line(boss_pos, end, 12.0, 0.82, 0.42, col)

func _guardian_shutters() -> void:
	var col := UITheme.col(palette, "accent")
	var cx := clampf(boss_pos.x, 120.0, ROOM_SIZE.x - 120.0)
	var y0 := clampf(boss_pos.y - 165.0, 20.0, ROOM_SIZE.y - 20.0)
	var y1 := clampf(boss_pos.y + 165.0, 20.0, ROOM_SIZE.y - 20.0)
	_spawn_line(Vector2(cx - 110.0, y0), Vector2(cx - 110.0, y1), 15.0, 0.9, 0.62, col)
	_spawn_line(Vector2(cx + 110.0, y0), Vector2(cx + 110.0, y1), 15.0, 0.9, 0.62, col)

func _polarity_color() -> Color:
	return Color("#5b8bff") if _polarity > 0 else Color("#ff9c3b")

func _update_magnet_colossus(delta: float) -> void:
	boss_pos = _home_pos + Vector2(sin(_t * 0.6) * 14.0, cos(_t * 0.8) * 8.0)
	if phase == 1:
		_polarity = 1
	elif phase == 2:
		_polarity = -1
	else:
		_polarity_timer -= delta
		if _polarity_timer <= 0.0:
			_polarity = -_polarity
			_polarity_timer = 2.3
			_telegraph_flash = 0.8
			Audio.play_sfx("sfx_magnet", 0.85)
			_add_ring(boss_pos, _polarity_color(), 26.0, 0.4, 2.6, 180.0)
	var dp := robot.position - boss_pos
	var dist := dp.length()
	if dist > 20.0 and dist < 340.0:
		var strength := (62.0 + 12.0 * float(phase)) * (1.0 if _polarity > 0 else -1.0)
		_apply_robot_drift(dp.normalized() * strength, delta)
		_push_crates(boss_pos if _polarity > 0 else robot.position, 26.0, delta)
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = _attack_interval()
		var pcol := _polarity_color()
		_spawn_shock(boss_pos, 135.0 + 12.0 * float(phase), 0.95, 0.6, pcol)
		if phase >= 2:
			var off := Vector2(cos(_t * 2.1), sin(_t * 1.7)) * 26.0
			_spawn_circle(robot.position + off, 46.0, 0.9, 0.68, UITheme.col(palette, "hazard"))
		if phase >= 3:
			for i in range(2):
				var a := _t * 1.3 + float(i) * PI
				var zpos := _clamp_room(boss_pos + Vector2(cos(a), sin(a)) * 96.0)
				_spawn_circle(zpos, 40.0, 1.0, 0.68, UITheme.col(palette, "accent"))
		Audio.play_sfx("sfx_boss_attack", 0.88)
	_coil_crate_cd = maxf(0.0, _coil_crate_cd - delta)
	if _coil_crate_cd <= 0.0:
		for pad in pads:
			var pd: Dictionary = pad
			if float(pd["cooldown"]) > 0.0:
				continue
			var ppos: Vector2 = pd["pos"]
			for n in _crate_nodes():
				var kind := str(n.get("kind"))
				if kind != "heavy" and kind != "magnetic":
					continue
				var node2d: Node2D = n as Node2D
				var cp: Vector2 = room.to_local(node2d.global_position)
				if cp.distance_to(ppos) < 46.0:
					_trigger_pad(pd)
					_coil_crate_cd = 4.0
					break

func _update_hunter(delta: float) -> void:
	_hunter_orbit += delta * (0.22 + 0.10 * float(phase))
	var radius := 135.0 + 10.0 * float(phase)
	var desired := robot.position + Vector2(cos(_hunter_orbit), sin(_hunter_orbit) * 0.7) * radius
	desired.x = clampf(desired.x, 60.0, ROOM_SIZE.x - 60.0)
	desired.y = clampf(desired.y, 60.0, ROOM_SIZE.y - 60.0)
	if _hunter_aiming:
		_pounce_warn -= delta
		if _pounce_warn <= 0.0:
			_hunter_aiming = false
			_hunter_pos = _pounce_target
			_add_ring(_hunter_pos, Color("#ff5c8a"), 18.0, 0.35, 2.6, 160.0)
			room.spawn_burst(_hunter_pos, Color("#ff5c8a"), 8)
			var trapped := false
			for tp in _trap_points:
				var tpos: Vector2 = tp
				if _pounce_target.distance_to(tpos) <= 58.0:
					trapped = true
					break
			if trapped:
				_stun_left = maxf(_stun_left, 0.85)
				_expose(2.6)
				Audio.play_sfx("sfx_button", 0.7)
				room.spawn_burst(_pounce_target, Color("#ffd166"), 14)
				_add_ring(_pounce_target, Color("#ffd166"), 22.0, 0.5, 2.6, 190.0)
			_attack_timer = _attack_interval()
			_pounce_cooldown = 0.75
	else:
		_hunter_pos = _hunter_pos.move_toward(desired, (95.0 + 22.0 * float(phase)) * delta)
		_pounce_cooldown = maxf(0.0, _pounce_cooldown - delta)
		_attack_timer -= delta
		if _attack_timer <= 0.0 and _pounce_cooldown <= 0.0:
			_start_pounce()
	if phase >= 2:
		_barrier_timer -= delta
		if _barrier_timer <= 0.0:
			_barrier_timer = maxf(2.2, 3.8 - 0.5 * float(phase - 2))
			_hunter_barrier()
	if phase >= 3:
		_tp_timer -= delta
		if _tp_timer <= 0.0:
			_tp_timer = 3.0
			_hunter_teleport_start()
	if _tp_warn > 0.0:
		_tp_warn -= delta
		if _tp_warn <= 0.0:
			_hunter_teleport_finish()
	boss_pos = _hunter_pos

func _start_pounce() -> void:
	_hunter_aiming = true
	_pounce_warn = 0.95 - 0.08 * float(phase - 1)
	var lead := maxf(0.18, 0.46 - 0.07 * float(phase - 1))
	var pred := robot.position + robot.velocity * lead
	pred.x = clampf(pred.x, 40.0, ROOM_SIZE.x - 40.0)
	pred.y = clampf(pred.y, 40.0, ROOM_SIZE.y - 40.0)
	_pounce_target = pred
	_spawn_line(_hunter_pos, pred, 11.0, _pounce_warn, 0.38, Color("#ff5c8a"))
	Audio.play_sfx("sfx_boss_telegraph", 1.05)

func _hunter_barrier() -> void:
	var horiz := (_barrier_flip % 2) == 0
	_barrier_flip += 1
	var cx := clampi(int(floor(robot.position.x / TILE)), 1, COLS - 2)
	var cy := clampi(int(floor(robot.position.y / TILE)), 1, ROWS - 2)
	var col := UITheme.col(palette, "accent")
	if horiz:
		var y := float(cy) * TILE + TILE * 0.5
		_spawn_line(Vector2(float(maxi(0, cx - 5)) * TILE, y), Vector2(float(mini(COLS, cx + 6)) * TILE, y), 13.0, 0.95, 0.65, col)
	else:
		var x := float(cx) * TILE + TILE * 0.5
		_spawn_line(Vector2(x, float(maxi(0, cy - 4)) * TILE), Vector2(x, float(mini(ROWS, cy + 5)) * TILE), 13.0, 0.95, 0.65, col)
	Audio.play_sfx("sfx_boss_attack", 0.98)

func _hunter_teleport_start() -> void:
	if _shaft_points.is_empty():
		return
	_tp_i = (_tp_i + 1) % _shaft_points.size()
	_tp_dest = _shaft_points[_tp_i]
	_tp_warn = 0.55
	_add_ring(_hunter_pos, Color("#b46bff"), 14.0, 0.5, 2.4, 180.0)
	_add_ring(_tp_dest, Color("#b46bff"), 14.0, 0.5, 2.4, 180.0)
	Audio.play_sfx("sfx_pickup", 1.35)

func _hunter_teleport_finish() -> void:
	room.spawn_burst(_hunter_pos, Color("#ff5c8a"), 8)
	_hunter_pos = _tp_dest
	room.spawn_burst(_hunter_pos, Color("#b46bff"), 10)
	_add_ring(_hunter_pos, Color("#ff5c8a"), 16.0, 0.35, 2.4, 150.0)

func _update_portal_keeper(delta: float) -> void:
	boss_pos = _home_pos + Vector2(sin(_t * 0.5) * 10.0, cos(_t * 0.7) * 12.0)
	_active_portals = 2 if phase == 1 else (4 if phase == 2 else 6)
	_active_portals = mini(_active_portals, _portal_all_pos.size())
	if _swap_pending:
		_swap_warn -= delta
		if _swap_warn <= 0.0:
			_swap_pending = false
			_perform_core_swap()
			_portal_timer = maxf(2.2, 4.6 - 0.5 * float(phase))
	else:
		_portal_timer -= delta
		if _portal_timer <= 0.0:
			_swap_pending = true
			_swap_warn = 0.85
			Audio.play_sfx("sfx_boss_telegraph", 0.9)
			for c in cores:
				if bool(c["alive"]):
					_add_ring(c["pos"], Color("#b46bff"), 20.0, 0.5, 2.4, 160.0)
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = _attack_interval()
		_portal_attack()
		Audio.play_sfx("sfx_boss_attack", 0.9 + 0.04 * float(phase))
	_crate_bonus_cd = maxf(0.0, _crate_bonus_cd - delta)
	if _crate_bonus_cd <= 0.0:
		for n in _crate_nodes():
			if str(n.get("kind")) != "energy":
				continue
			var node2d: Node2D = n as Node2D
			var cp: Vector2 = room.to_local(node2d.global_position)
			for i in range(_active_portals):
				var pp: Vector2 = _portal_all_pos[i]
				if cp.distance_to(pp) < 44.0:
					_crate_bonus_cd = 6.0
					_stun_left = maxf(_stun_left, 0.45)
					_expose(2.7)
					room.spawn_burst(cp, Color("#ffd166"), 14)
					_add_ring(pp, Color("#ffd166"), 24.0, 0.5, 2.6, 190.0)
					Audio.play_sfx("sfx_button", 0.75)
					break
			if _crate_bonus_cd > 0.0:
				break

func _perform_core_swap() -> void:
	var alive_idx: Array = []
	for i in range(cores.size()):
		if bool(cores[i]["alive"]):
			alive_idx.append(i)
	if alive_idx.size() < 2:
		return
	var first_i: int = int(alive_idx[0])
	var first_pos: Vector2 = cores[first_i]["pos"]
	for k in range(alive_idx.size() - 1):
		var a_i: int = int(alive_idx[k])
		var b_i: int = int(alive_idx[k + 1])
		cores[a_i]["pos"] = cores[b_i]["pos"]
	var last_i: int = int(alive_idx[alive_idx.size() - 1])
	cores[last_i]["pos"] = first_pos
	for i in alive_idx:
		var idx: int = int(i)
		var c: Dictionary = cores[idx]
		var cpos: Vector2 = c["pos"]
		room.spawn_burst(cpos, Color("#b46bff"), 10)
		_add_ring(cpos, Color("#b46bff"), 12.0, 0.35, 2.2, 140.0)
	Audio.play_sfx("sfx_pickup", 1.3)

func _portal_attack() -> void:
	if _portal_all_pos.size() < 2:
		return
	var col := UITheme.col(palette, "accent2")
	var p0: Vector2 = _portal_all_pos[0]
	var p1: Vector2 = _portal_all_pos[1]
	if phase >= 2 and _portal_all_pos.size() >= 4:
		var alt := (_cycle_index + _pattern) % 2
		_pattern += 1
		p0 = _portal_all_pos[alt * 2]
		p1 = _portal_all_pos[alt * 2 + 1]
	_spawn_line(p0, p1, 12.0, 0.85, 0.55, col)
	var trap_idx := (_cycle_index + int(_t * 3.0)) % maxi(1, _active_portals)
	var tpos: Vector2 = _portal_all_pos[trap_idx]
	_spawn_circle(tpos, 42.0, 0.9, 0.65, UITheme.col(palette, "hazard"))
	if phase >= 3 and _active_portals >= 4:
		var tpos2: Vector2 = _portal_all_pos[(trap_idx + 2) % _active_portals]
		_spawn_circle(tpos2, 38.0, 1.0, 0.6, UITheme.col(palette, "hazard"))

func _update_distorter(delta: float) -> void:
	boss_pos = _home_pos + Vector2(sin(_t * 1.3) * 10.0, cos(_t * 1.7) * 8.0)
	if phase >= 3:
		boss_pos += Vector2(sin(_t * 23.0), cos(_t * 19.0)) * 2.0
	_wall_shift += delta * (0.45 + 0.16 * float(phase))
	var active_zones := 2 if phase == 1 else (3 if phase == 2 else 4)
	_zone_bonus_cd = maxf(0.0, _zone_bonus_cd - delta)
	for zi in range(mini(active_zones, _anomaly_zones.size())):
		var z: Dictionary = _anomaly_zones[zi]
		var zpos: Vector2 = z["pos"]
		var zdir := _dir_vec(int(z["dir"]))
		if robot.position.distance_to(zpos) <= float(z["radius"]):
			_apply_robot_drift(zdir * (74.0 + 10.0 * float(phase)), delta)
			if _zone_bonus_cd <= 0.0 and gravity != null and int(gravity.direction) == int(z["dir"]):
				_zone_bonus_cd = 6.0
				_stun_left = maxf(_stun_left, 0.4)
				_expose(2.6)
				room.spawn_burst(zpos, Color("#b6ff5e"), 12)
				_add_ring(zpos, Color("#b6ff5e"), 26.0, 0.5, 2.5, 190.0)
				Audio.play_sfx("sfx_button", 0.8)
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = _attack_interval()
		_distorter_attack()
		Audio.play_sfx("sfx_boss_attack", 0.9 + 0.05 * float(phase))
	if phase >= 3:
		_deform_timer -= delta
		if _deform_timer <= 0.0 and _gravity_warn <= 0.0:
			_deform_timer = 5.4
			var opts: Array = [0, 1, 2, 3]
			if gravity != null:
				opts.erase(gravity.direction)
			if opts.size() > 0:
				_start_gravity_shift(int(opts[randi() % opts.size()]))
		_shrink_timer -= delta
		if _shrink_timer <= 0.0:
			_shrink_timer = 4.4
			_spawn_shrink(_home_pos, 245.0, 150.0, 0.95, 1.6, UITheme.col(palette, "hazard"))
			Audio.play_sfx("sfx_boss_attack", 0.86)

func _distorter_attack() -> void:
	_spawn_shock(boss_pos, 110.0 + 12.0 * float(phase), 0.9, 0.55, UITheme.col(palette, "hazard"))
	var pred := robot.position + robot.velocity * 0.14
	_spawn_circle(pred, 46.0, 0.9, 0.65, UITheme.col(palette, "accent2"))
	if phase >= 2 and not _slab_points.is_empty():
		var slab: Vector2 = _slab_points[(_cycle_index + _pattern) % _slab_points.size()]
		_pattern += 1
		var cx := clampf(slab.x, 90.0, ROOM_SIZE.x - 90.0)
		var cy := clampf(slab.y, 90.0, ROOM_SIZE.y - 90.0)
		var col := UITheme.col(palette, "hazard")
		if _pattern % 2 == 0:
			_spawn_line(Vector2(cx, clampf(cy - 120.0, 10.0, ROOM_SIZE.y)), Vector2(cx, clampf(cy + 120.0, 10.0, ROOM_SIZE.y)), 16.0, 0.95, 0.6, col)
		else:
			_spawn_line(Vector2(clampf(cx - 140.0, 10.0, ROOM_SIZE.x), cy), Vector2(clampf(cx + 140.0, 10.0, ROOM_SIZE.x), cy), 16.0, 0.95, 0.6, col)

func _update_central_defender(delta: float) -> void:
	boss_pos = _home_pos + Vector2(sin(_t * 0.7) * 10.0, cos(_t * 0.9) * 10.0)
	if _magnet_pull > 0.0:
		_magnet_pull -= delta
		var dp := boss_pos - robot.position
		if dp.length() > 30.0 and dp.length() < 360.0:
			_apply_robot_drift(dp.normalized() * 86.0, delta)
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = _attack_interval()
		_defender_attack()
		Audio.play_sfx("sfx_boss_attack", 0.85 + 0.05 * float(phase))

func _defender_attack() -> void:
	var modules: Array = []
	for i in range(cores.size()):
		if bool(cores[i]["alive"]):
			modules.append(i)
	if modules.is_empty():
		return
	var mod_i: int = int(modules[_pattern % modules.size()])
	_pattern += 1
	match mod_i:
		0:
			_defender_laser()
		1:
			_defender_magnet()
		_:
			_defender_portal()
	if phase >= 3:
		_spawn_circle(robot.position + robot.velocity * 0.12, 48.0, 0.85, 0.6, UITheme.col(palette, "hazard"))

func _defender_laser() -> void:
	var col := UITheme.col(palette, "hazard")
	var cx := clampi(int(floor(clampf(robot.position.x, 0.0, ROOM_SIZE.x - 1.0) / TILE)), 1, COLS - 2)
	var cy := clampi(int(floor(clampf(robot.position.y, 0.0, ROOM_SIZE.y - 1.0) / TILE)), 1, ROWS - 2)
	if _pattern % 2 == 0:
		for off in [0, 2]:
			var yy := clampf(float(cy + int(off)) * TILE + TILE * 0.5, TILE, ROOM_SIZE.y - TILE)
			_spawn_line(Vector2(2.0 * TILE, yy), Vector2(ROOM_SIZE.x - 2.0 * TILE, yy), 14.0, 0.95, 0.55, col)
	else:
		for off in [0, -2]:
			var xx := clampf(float(cx + int(off)) * TILE + TILE * 0.5, TILE, ROOM_SIZE.x - TILE)
			_spawn_line(Vector2(xx, 2.0 * TILE), Vector2(xx, ROOM_SIZE.y - 2.0 * TILE), 14.0, 0.95, 0.55, col)

func _defender_magnet() -> void:
	_spawn_shock(boss_pos, 150.0, 0.9, 0.55, Color("#5b8bff"))
	_magnet_pull = 1.6
	_add_ring(boss_pos, Color("#5b8bff"), 20.0, 0.45, 2.4, 180.0)

func _defender_portal() -> void:
	if _portal_extra.size() < 2:
		return
	var p0: Vector2 = _portal_extra[0]
	var p1: Vector2 = _portal_extra[1]
	_spawn_line(p0, p1, 12.0, 0.85, 0.5, UITheme.col(palette, "accent2"))
	var tp := p0 if (_pattern % 2 == 0) else p1
	_spawn_circle(tp, 44.0, 0.9, 0.65, UITheme.col(palette, "hazard"))

func _update_station_ai(delta: float) -> void:
	boss_pos = _home_pos + Vector2(sin(_t * 0.45) * 8.0, cos(_t * 0.6) * 8.0)
	_ai_shield_rot += delta * (0.25 + 0.12 * float(phase))
	if _final_stage:
		_final_stage_timer -= delta
		if _final_stage_timer <= 0.0:
			_defeat()
		return
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = _attack_interval()
		_station_ai_attack()
		Audio.play_sfx("sfx_boss_attack", 0.9 + 0.04 * float(phase))
	if phase >= 2:
		_gravity_pulse_timer -= delta
		if _gravity_pulse_timer <= 0.0 and _gravity_warn <= 0.0:
			_gravity_pulse_timer = 5.6 if phase == 2 else 4.8
			var opts: Array = [0, 1, 2, 3]
			if gravity != null:
				opts.erase(gravity.direction)
			if opts.size() > 0:
				_start_gravity_shift(int(opts[randi() % opts.size()]))

func _station_ai_attack() -> void:
	var col := UITheme.col(palette, "hazard")
	var cx := clampi(int(floor(clampf(robot.position.x, 0.0, ROOM_SIZE.x - 1.0) / TILE)), 1, COLS - 2)
	var cy := clampi(int(floor(clampf(robot.position.y, 0.0, ROOM_SIZE.y - 1.0) / TILE)), 1, ROWS - 2)
	_spawn_circle(robot.position + robot.velocity * 0.12, 40.0, 0.9, 0.55, UITheme.col(palette, "accent2"))
	if phase <= 1:
		var yy := float(cy) * TILE + TILE * 0.5
		var xx := float(cx) * TILE + TILE * 0.5
		_spawn_line(Vector2(2.0 * TILE, yy), Vector2(ROOM_SIZE.x - 2.0 * TILE, yy), 13.0, 0.95, 0.55, col)
		_spawn_line(Vector2(xx, 2.0 * TILE), Vector2(xx, ROOM_SIZE.y - 2.0 * TILE), 13.0, 0.95, 0.55, col)
	elif phase == 2:
		var yy2 := float(cy) * TILE + TILE * 0.5
		_spawn_line(Vector2(2.0 * TILE, yy2), Vector2(ROOM_SIZE.x - 2.0 * TILE, yy2), 13.0, 0.95, 0.5, col)
		_spawn_shock(boss_pos, 140.0, 0.9, 0.55, Color("#ff7af5"))
	else:
		for dy in [-2, 0, 2]:
			var yy3 := clampf((float(cy) + float(dy)) * TILE + TILE * 0.5, TILE, ROOM_SIZE.y - TILE)
			_spawn_line(Vector2(2.0 * TILE, yy3), Vector2(ROOM_SIZE.x - 2.0 * TILE, yy3), 12.0, 1.0, 0.5, col)
		for dx in [-2, 0, 2]:
			var xx3 := clampf((float(cx) + float(dx)) * TILE + TILE * 0.5, TILE, ROOM_SIZE.x - TILE)
			_spawn_line(Vector2(xx3, 2.0 * TILE), Vector2(xx3, ROOM_SIZE.y - 2.0 * TILE), 12.0, 1.0, 0.5, col)

# ============================================================================
# Drawing: shared arena, telegraphs, pads, cores
# ============================================================================

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var glow_on := GameState.fx_glow_enabled()
	var accent := UITheme.col(palette, "accent")
	var accent2 := UITheme.col(palette, "accent2")
	var hazard := UITheme.col(palette, "hazard")
	_draw_arena_backdrop(glow_on, accent, accent2, hazard)
	_draw_pads()
	_draw_hazards(glow_on)
	_draw_rings()
	_draw_boss_shape(glow_on, accent, accent2, hazard)
	_draw_cores(glow_on, accent2, hazard)
	_draw_projectiles(glow_on)

func _draw_arena_backdrop(glow_on: bool, accent: Color, accent2: Color, hazard: Color) -> void:
	if _arena_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color(_boss_tint.r, _boss_tint.g, _boss_tint.b, 0.10 * _arena_flash), true)
	match key:
		"guardian":
			for i in range(_patrol_pts.size()):
				var a: Vector2 = _patrol_pts[i]
				var b: Vector2 = _patrol_pts[(i + 1) % _patrol_pts.size()]
				draw_dashed_line(a, b, Color(accent2.r, accent2.g, accent2.b, 0.18), 1.5, 10.0)
			for i in range(3):
				draw_arc(boss_pos, 44.0 + float(i) * 14.0 + sin(_t * 2.0 + float(i)) * 3.0, _t * 0.4 + float(i), _t * 0.4 + float(i) + PI * 0.7, 24, Color(accent2.r, accent2.g, accent2.b, 0.13), 1.5, false)
		"magnet_colossus":
			var pcol := _polarity_color()
			for i in range(3):
				var rr := 80.0 + float(i) * 46.0 + sin(_t * 2.0 + float(i)) * 5.0
				draw_arc(boss_pos, rr, 0.0, TAU, 44, Color(pcol.r, pcol.g, pcol.b, 0.10 + 0.05 * sin(_t * 3.0 + float(i))), 1.8, false)
			if robot != null and is_instance_valid(robot):
				draw_dashed_line(boss_pos, robot.position, Color(pcol.r, pcol.g, pcol.b, 0.16), 1.4, 8.0)
		"hunter":
			for tp in _trap_points:
				var tpos: Vector2 = tp
				var pulse := 0.5 + 0.5 * sin(_t * 5.0 + tpos.x * 0.05)
				draw_arc(tpos, 20.0 + pulse * 3.0, 0.0, TAU, 24, Color(1.0, 0.72, 0.32, 0.30 + 0.25 * pulse), 1.8, false)
				draw_line(tpos + Vector2(-9, -9), tpos + Vector2(9, 9), Color(1.0, 0.72, 0.32, 0.42), 1.6, false)
				draw_line(tpos + Vector2(9, -9), tpos + Vector2(-9, 9), Color(1.0, 0.72, 0.32, 0.42), 1.6, false)
			for sp in _shaft_points:
				var spos: Vector2 = sp
				draw_arc(spos, 15.0, 0.0, TAU, 20, Color(accent.r, accent.g, accent.b, 0.22), 1.4, false)
				draw_arc(spos, 8.0 + sin(_t * 4.0) * 2.0, 0.0, TAU, 16, Color(accent2.r, accent2.g, accent2.b, 0.24), 1.2, false)
			if _tp_warn > 0.0:
				draw_arc(_tp_dest, 22.0 + (0.55 - _tp_warn) * 36.0, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.62), 2.2, false)
			if _hunter_aiming:
				var tpos2 := _pounce_target
				draw_arc(tpos2, 16.0, 0.0, TAU, 20, Color(1.0, 0.36, 0.54, 0.9), 2.0, false)
				draw_line(tpos2 + Vector2(-22, 0), tpos2 + Vector2(22, 0), Color(1.0, 0.36, 0.54, 0.72), 1.5, false)
				draw_line(tpos2 + Vector2(0, -22), tpos2 + Vector2(0, 22), Color(1.0, 0.36, 0.54, 0.72), 1.5, false)
				draw_dashed_line(_hunter_pos, tpos2, Color(1.0, 0.36, 0.54, 0.30), 1.6, 8.0)
		"portal_keeper":
			for i in range(_portal_all_pos.size()):
				var ppos: Vector2 = _portal_all_pos[i]
				var active_p := i < _active_portals
				var col := Color("#b46bff") if active_p else Color(0.45, 0.48, 0.70, 0.35)
				var alpha_k := 1.0 if active_p else 0.45
				if _swap_pending and active_p:
					col = col.lerp(Color("#ffd166"), 0.5 + 0.5 * sin(_t * 22.0))
				for j in range(2):
					var rot := _t * (1.2 if j == 0 else -0.9) + float(i) * 0.7 + float(j) * PI
					draw_arc(ppos, 16.0 + float(j) * 4.0, rot, rot + PI * 1.35, 18, Color(col.r, col.g, col.b, (0.72 - 0.2 * float(j)) * alpha_k), 2.0, false)
				draw_circle(ppos, 5.0 + sin(_t * 4.0 + float(i)) * 1.2, Color(col.r, col.g, col.b, 0.5 * alpha_k))
			var pairs := 2 if phase == 1 else 4
			for k in range(0, mini(pairs, _portal_all_pos.size()) - 1, 2):
				draw_dashed_line(_portal_all_pos[k], _portal_all_pos[k + 1], Color(accent2.r, accent2.g, accent2.b, 0.16), 1.3, 7.0)
		"distorter":
			var active_zones := 2 if phase == 1 else (3 if phase == 2 else 4)
			for zi in range(mini(active_zones, _anomaly_zones.size())):
				var z: Dictionary = _anomaly_zones[zi]
				var zpos: Vector2 = z["pos"]
				var zdir := _dir_vec(int(z["dir"]))
				var zcol := Color("#b6ff5e")
				var pulse := 0.5 + 0.5 * sin(_t * 3.2 + float(zi) * 1.1)
				draw_circle(zpos, float(z["radius"]), Color(zcol.r, zcol.g, zcol.b, 0.055 + 0.02 * pulse))
				draw_arc(zpos, float(z["radius"]), 0.0, TAU, 32, Color(zcol.r, zcol.g, zcol.b, 0.32 + 0.16 * pulse), 1.8, false)
				for q in range(3):
					var off := (float(q) - 1.0) * 16.0
					var base := zpos + Vector2(-zdir.y, zdir.x) * off
					_draw_arrow(base, zdir, 8.0, Color(zcol.r, zcol.g, zcol.b, 0.55), 1.8)
			for si in range(_slab_points.size()):
				var sp: Vector2 = _slab_points[si]
				var ph := _wall_shift + float(si) * 1.7
				var shift := Vector2(sin(ph) * 22.0, cos(ph * 0.8) * 12.0)
				var cut_c := sp + shift
				draw_set_transform(cut_c, sin(ph) * 0.18, Vector2.ONE)
				draw_rect(Rect2(-20, -13, 40, 26), Color(0.36, 0.22, 0.48, 0.30), true)
				draw_rect(Rect2(-20, -13, 40, 26), Color(hazard.r, hazard.g, hazard.b, 0.45), false, 2.0, false)
				draw_line(Vector2(-14, 0), Vector2(14, 0), Color(accent2.r, accent2.g, accent2.b, 0.35), 1.4, false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"central_defender":
			for i in range(_portal_extra.size()):
				var pe: Vector2 = _portal_extra[i]
				draw_arc(pe, 15.0, _t * 1.4 + float(i) * PI, _t * 1.4 + float(i) * PI + PI * 1.4, 18, Color(accent.r, accent.g, accent.b, 0.26), 1.8, false)
			for i in range(cores.size()):
				var c: Dictionary = cores[i]
				var cpos: Vector2 = c["anchor"]
				draw_arc(cpos, 22.0, 0.0, TAU, 24, Color(accent2.r, accent2.g, accent2.b, 0.16), 1.3, false)
		"station_ai":
			var shift := float(phase - 1)
			var tint := _boss_tint.lerp(Color("#ff7af5"), 0.4 + 0.15 * shift)
			for i in range(4):
				var y := ROOM_SIZE.y * (float(i) + 0.5) / 4.0
				draw_rect(Rect2(0.0, y - 1.0, ROOM_SIZE.x, 2.0), Color(tint.r, tint.g, tint.b, 0.07 + 0.04 * shift), true)
			var gpos := _clamp_room(boss_pos + Vector2(0.0, 86.0))
			for k in range(3):
				var rr := 18.0 + float(k) * 8.0 + sin(_t * 3.0 + float(k) * 1.2) * 3.0
				draw_arc(gpos, rr, _ai_shield_rot * (1.0 if k % 2 == 0 else -1.0), _ai_shield_rot * (1.0 if k % 2 == 0 else -1.0) + PI * 1.4, 22, Color(1.0, 0.48, 0.96, 0.22 + 0.08 * float(k)), 1.8, false)
			for c in cores:
				if bool(c["alive"]):
					var cpos2: Vector2 = c["pos"]
					draw_dashed_line(gpos, cpos2, Color(tint.r, tint.g, tint.b, 0.20), 1.4, 7.0)
	if _gravity_warn > 0.0 and _pending_gravity_dir >= 0:
		var gd := _dir_vec(_pending_gravity_dir)
		var blink := 0.45 + 0.35 * sin(_t * 18.0)
		for i in range(3):
			var gp := _clamp_room(_home_pos + gd * (60.0 + float(i) * 36.0))
			_draw_arrow(gp, gd, 14.0, Color(1.0, 0.55, 0.35, blink), 2.6)
		draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color(1.0, 0.45, 0.30, 0.04 + 0.03 * blink), true)

func _draw_rings() -> void:
	for r in rings:
		var rd: Dictionary = r
		var life := clampf(float(rd["life"]) / maxf(0.001, float(rd["max"])), 0.0, 1.0)
		var c: Color = rd["color"]
		var pos: Vector2 = rd["pos"]
		var rr := float(rd["r"])
		var w := float(rd.get("width", 2.2))
		draw_arc(pos, rr, 0.0, TAU, 28, Color(c.r, c.g, c.b, 0.42 * life), w, false)

func _draw_arrow(pos: Vector2, dir: Vector2, size: float, color: Color, width := 2.0) -> void:
	var n := dir.normalized()
	if n.length() < 0.5:
		n = Vector2.DOWN
	var tip := pos + n * size
	var side := Vector2(-n.y, n.x) * width * 1.6
	draw_line(pos - n * size * 0.6, tip, color, width, false)
	draw_line(tip, tip - n * size * 0.7 + side, color, width, false)
	draw_line(tip, tip - n * size * 0.7 - side, color, width, false)

func _draw_pads() -> void:
	for pad in pads:
		var pd: Dictionary = pad
		var ppos: Vector2 = pd["pos"]
		var ready := float(pd["cooldown"]) <= 0.0
		var prog := clampf(float(pd["progress"]) / 0.45, 0.0, 1.0)
		var aligned := gravity != null and int(gravity.direction) == int(pd["dir"]) and robot != null and is_instance_valid(robot) and robot.position.distance_to(ppos) <= float(pd["radius"]) * 1.4
		var base_col := Color("#ffd166") if ready else Color(0.42, 0.46, 0.62, 0.55)
		var pulse := 0.6 + 0.4 * sin(_t * 4.0 + ppos.x * 0.03)
		draw_circle(ppos, 24.0, Color(0.04, 0.06, 0.14, 0.55))
		draw_arc(ppos, 23.0, 0.0, TAU, 28, Color(base_col.r, base_col.g, base_col.b, 0.55 + 0.25 * pulse if ready else 0.35), 2.0, false)
		if ready:
			var dvec := _dir_vec(int(pd["dir"]))
			_draw_arrow(ppos, dvec, 11.0, Color(base_col.r, base_col.g, base_col.b, 0.85 if aligned else 0.62), 2.2)
			draw_arc(ppos, 18.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 22, Color(1.0, 0.94, 0.62, 0.95), 3.0, false)
			if prog > 0.02:
				draw_circle(ppos, 5.0 + prog * 4.0, Color(1.0, 0.94, 0.62, 0.35 + 0.4 * prog))
		else:
			var cd := clampf(float(pd["cooldown"]) / 6.5, 0.0, 1.0)
			draw_arc(ppos, 17.0, -PI * 0.5, -PI * 0.5 + TAU * cd, 18, Color(0.55, 0.58, 0.74, 0.35), 2.0, false)
			draw_line(ppos + Vector2(-6, -6), ppos + Vector2(6, 6), Color(0.55, 0.58, 0.74, 0.42), 1.6, false)
			draw_line(ppos + Vector2(6, -6), ppos + Vector2(-6, 6), Color(0.55, 0.58, 0.74, 0.42), 1.6, false)

func _draw_hazards(glow_on: bool) -> void:
	for h in _hazards:
		var hd: Dictionary = h
		var kind := str(hd["kind"])
		var col: Color = hd["color"]
		var w := float(hd["warn"])
		var lv := float(hd["live"])
		if w > 0.0:
			var warn_k := 1.0 - clampf(w / maxf(0.001, float(hd["total"])), 0.0, 1.0)
			var a := 0.26 + 0.28 * (0.5 + 0.5 * sin(_t * 20.0)) + 0.18 * warn_k
			match kind:
				"circle":
					var cp: Vector2 = hd["pos"]
					draw_circle(cp, float(hd["radius"]) + 8.0, Color(col.r, col.g, col.b, 0.06 + 0.06 * warn_k))
					draw_arc(cp, float(hd["radius"]) + 8.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, a), 2.2, false)
					draw_arc(cp, (float(hd["radius"]) + 8.0) * warn_k, 0.0, TAU, 24, Color(col.r, col.g, col.b, a * 0.65), 1.6, false)
				"line":
					var la: Vector2 = hd["a"]
					var lb: Vector2 = hd["b"]
					draw_dashed_line(la, lb, Color(col.r, col.g, col.b, a * 0.85), 2.0, 12.0)
					draw_line(la, lb, Color(col.r, col.g, col.b, a * 0.28), float(hd["width"]) * 0.4, false)
					draw_circle(la, 5.0, Color(col.r, col.g, col.b, a))
					draw_circle(lb, 5.0, Color(col.r, col.g, col.b, a))
				"shock":
					var sp: Vector2 = hd["pos"]
					draw_arc(sp, float(hd["radius"]), 0.0, TAU, 44, Color(col.r, col.g, col.b, a * 0.8), 2.2, false)
					draw_arc(sp, float(hd["radius"]) * warn_k, 0.0, TAU, 36, Color(col.r, col.g, col.b, a * 0.45), 1.6, false)
				"shrink":
					var sc: Vector2 = hd["center"]
					var hw := float(hd["half_w"])
					var hh := float(hd["half_h"])
					draw_rect(Rect2(sc.x - hw, sc.y - hh, hw * 2.0, hh * 2.0), Color(col.r, col.g, col.b, a * 0.55), false, 2.4, false)
					draw_line(sc + Vector2(-hw - 10, 0), sc + Vector2(-hw + 10, 0), Color(col.r, col.g, col.b, a), 3.0, false)
					draw_line(sc + Vector2(hw - 10, 0), sc + Vector2(hw + 10, 0), Color(col.r, col.g, col.b, a), 3.0, false)
		else:
			var lk := clampf(lv / maxf(0.001, float(hd["max_live"])), 0.0, 1.0)
			var a2 := 0.55 + 0.4 * lk
			match kind:
				"circle":
					var c2: Vector2 = hd["pos"]
					draw_circle(c2, float(hd["radius"]) + 8.0, Color(col.r, col.g, col.b, 0.20 + 0.12 * lk))
					draw_arc(c2, float(hd["radius"]) + 8.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, a2), 3.0, false)
					draw_circle(c2, 6.0 + 3.0 * lk, Color(1.0, 0.95, 0.98, 0.75))
				"line":
					var l2a: Vector2 = hd["a"]
					var l2b: Vector2 = hd["b"]
					var lw := float(hd["width"])
					if glow_on:
						draw_line(l2a, l2b, Color(col.r, col.g, col.b, 0.16), lw + 14.0, false)
					draw_line(l2a, l2b, Color(col.r, col.g, col.b, 0.72), lw, false)
					draw_line(l2a, l2b, Color(1.0, 0.95, 0.98, 0.72 * lk), maxf(2.0, lw * 0.3), false)
				"shock":
					var s2: Vector2 = hd["pos"]
					var t := 1.0 - lk
					var cur_r := float(hd["radius"]) * t
					if glow_on:
						draw_arc(s2, cur_r, 0.0, TAU, 44, Color(col.r, col.g, col.b, 0.25), 16.0, false)
					draw_arc(s2, cur_r, 0.0, TAU, 44, Color(col.r, col.g, col.b, a2), 4.0, false)
				"shrink":
					var s3: Vector2 = hd["center"]
					var t2 := 1.0 - lk
					var cur_hw := lerpf(float(hd["half_w"]), 18.0, t2)
					var cur_hh := lerpf(float(hd["half_h"]), 18.0, t2)
					draw_line(s3 + Vector2(-cur_hw, -cur_hh), s3 + Vector2(-cur_hw, cur_hh), Color(col.r, col.g, col.b, a2), 4.0, false)
					draw_line(s3 + Vector2(cur_hw, -cur_hh), s3 + Vector2(cur_hw, cur_hh), Color(col.r, col.g, col.b, a2), 4.0, false)
					if glow_on:
						draw_line(s3 + Vector2(-cur_hw, -cur_hh), s3 + Vector2(-cur_hw, cur_hh), Color(col.r, col.g, col.b, 0.16), 14.0, false)
						draw_line(s3 + Vector2(cur_hw, -cur_hh), s3 + Vector2(cur_hw, cur_hh), Color(col.r, col.g, col.b, 0.16), 14.0, false)

func _draw_cores(glow_on: bool, accent2: Color, hazard: Color) -> void:
	var vulnerable := _cores_vulnerable()
	for i in range(cores.size()):
		var c: Dictionary = cores[i]
		var p := _core_visual_pos(i)
		if not bool(c.get("alive", false)):
			draw_arc(p, 11.0, 0.0, TAU, 18, Color(0.40, 0.42, 0.58, 0.32), 1.6, false)
			draw_circle(p, 3.0, Color(0.35, 0.36, 0.50, 0.35))
			continue
		var pulse := 0.72 + 0.28 * sin(_t * 4.6 + float(i) * 1.2)
		if vulnerable:
			if glow_on:
				UITheme.draw_glow_circle(self, p, 24.0, accent2)
				draw_circle(p, 16.0, Color(accent2.r, accent2.g, accent2.b, 0.18))
			draw_circle(p, 9.5, Color(0.10, 0.08, 0.26))
			draw_arc(p, 12.0, _t * 1.9 + float(i), _t * 1.9 + float(i) + PI * 1.4, 18, Color(accent2.r, accent2.g, accent2.b, 0.95 * pulse), 2.5, false)
			draw_circle(p, 4.8 + sin(_t * 5.0 + float(i)) * 0.8, Color(1.0, 0.95, 1.0, 0.94))
		else:
			var blinking := _warn_played and _cycle_timer <= 1.0
			var sh := 0.30 + 0.14 * (0.5 + 0.5 * sin(_t * 5.0 + float(i))) + (0.35 if blinking else 0.0)
			var scol := Color(0.58, 0.78, 1.0, sh)
			if _shield_flash > 0.0:
				scol = Color(1.0, 0.92, 0.78, 0.85)
			draw_arc(p, 17.0, 0.0, TAU, 24, scol, 2.2, false)
			for k in range(6):
				var a := TAU * float(k) / 6.0 + _t * (0.8 if blinking else 0.25)
				var q := p + Vector2.from_angle(a) * 17.0
				draw_line(q + Vector2.from_angle(a + PI * 0.5) * 3.0, q + Vector2.from_angle(a - PI * 0.5) * 3.0, scol, 1.6, false)
			draw_circle(p, 8.0, Color(0.10, 0.10, 0.24, 0.88))
			draw_circle(p, 4.2, Color(accent2.r * 0.55, accent2.g * 0.55, accent2.b * 0.55, 0.72))
			draw_line(p + Vector2(-3.5, 0), p + Vector2(3.5, 0), Color(1, 1, 1, 0.42), 1.4, false)
			draw_line(p + Vector2(0, -3.5), p + Vector2(0, 3.5), Color(1, 1, 1, 0.42), 1.4, false)

func _draw_projectiles(glow_on: bool) -> void:
	for p in projectiles:
		var pd: Dictionary = p
		var pos: Vector2 = pd["pos"]
		var c: Color = pd["color"]
		var rad := float(pd.get("radius", 6.0))
		if glow_on:
			draw_circle(pos, rad * 2.2, Color(c.r, c.g, c.b, 0.18))
		draw_circle(pos, rad, c)
		draw_circle(pos, rad * 0.45, Color(1, 1, 1, 0.85))

# ============================================================================
# Drawing: unique boss silhouettes
# ============================================================================

func _draw_boss_shape(glow_on: bool, accent: Color, accent2: Color, hazard: Color) -> void:
	if is_defeated:
		_draw_dead_wreck(boss_pos, _boss_tint)
		return
	match key:
		"guardian":
			_draw_guardian(glow_on, accent, accent2, hazard)
		"magnet_colossus":
			_draw_colossus(glow_on, accent, accent2, hazard)
		"hunter":
			_draw_hunter(glow_on, accent, accent2, hazard)
		"portal_keeper":
			_draw_portal_keeper(glow_on, accent, accent2, hazard)
		"distorter":
			_draw_distorter(glow_on, accent, accent2, hazard)
		"central_defender":
			_draw_central_defender(glow_on, accent2, hazard, accent)
		"station_ai":
			_draw_station_ai(glow_on, accent2, accent, hazard)
		_:
			_draw_guardian(glow_on, accent, accent2, hazard)

func _draw_shield_bubble(pos: Vector2, radius: float, color: Color) -> void:
	var pulse := 0.6 + 0.4 * sin(_t * 3.0)
	draw_arc(pos, radius, _t * 0.5, _t * 0.5 + TAU, 36, Color(color.r, color.g, color.b, 0.35 + 0.25 * pulse), 2.0, false)
	for k in range(6):
		var a := _t * 0.35 + TAU * float(k) / 6.0
		draw_arc(pos + Vector2.from_angle(a) * radius * 0.82, radius * 0.18, a + PI * 0.2, a + PI * 0.8, 8, Color(color.r, color.g, color.b, 0.45 + 0.3 * pulse), 1.6, false)

func _draw_dead_wreck(pos: Vector2, tint: Color) -> void:
	draw_arc(pos, 30.0, 0.0, TAU, 24, Color(1, 1, 1, 0.10), 2.0, false)
	for k in range(5):
		var a := TAU * float(k) / 5.0 + 0.4
		draw_line(pos + Vector2.from_angle(a) * 10.0, pos + Vector2.from_angle(a + 0.5) * 28.0, Color(tint.r, tint.g, tint.b, 0.20), 2.0, false)
		draw_circle(pos + Vector2.from_angle(a + 0.5) * 28.0, 2.2, Color(tint.r, tint.g, tint.b, 0.30))

func _draw_guardian(glow_on: bool, accent: Color, accent2: Color, hazard: Color) -> void:
	var c := boss_pos
	c.y += sin(_t * 2.2) * 3.0
	if glow_on:
		UITheme.draw_glow_circle(self, c, 66.0, accent)
	if robot != null and is_instance_valid(robot) and active:
		var ang := (robot.position - c).angle()
		var half := 0.24 + 0.05 * float(phase - 1)
		var reach := 170.0 + 40.0 * float(phase)
		var p1 := c + Vector2.from_angle(ang - half) * reach
		var p2 := c + Vector2.from_angle(ang + half) * reach
		draw_colored_polygon(PackedVector2Array([c, p1, p2]), Color(accent2.r, accent2.g, accent2.b, 0.07 + 0.04 * float(phase - 1)))
		draw_line(c, p1, Color(accent2.r, accent2.g, accent2.b, 0.24), 1.4, false)
		draw_line(c, p2, Color(accent2.r, accent2.g, accent2.b, 0.24), 1.4, false)
	# shoulder wings + cannons
	var wing_col := Color(0.24, 0.28, 0.50)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-28, -18), c + Vector2(-62, -34), c + Vector2(-58, -14), c + Vector2(-34, -4)]), wing_col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(28, -18), c + Vector2(62, -34), c + Vector2(58, -14), c + Vector2(34, -4)]), wing_col)
	draw_line(c + Vector2(-44, -24), c + Vector2(-72, -30), Color(0.48, 0.56, 0.78), 5.0, false)
	draw_line(c + Vector2(44, -24), c + Vector2(72, -30), Color(0.48, 0.56, 0.78), 5.0, false)
	draw_circle(c + Vector2(-73, -30), 4.0, accent2)
	draw_circle(c + Vector2(73, -30), 4.0, accent2)
	# hover thrusters
	for sx in [-16.0, 16.0]:
		var tp := c + Vector2(float(sx), 34.0 + sin(_t * 14.0 + float(sx)) * 2.0)
		draw_colored_polygon(PackedVector2Array([tp + Vector2(-5, 0), tp + Vector2(5, 0), tp + Vector2(0, 12.0 + 4.0 * sin(_t * 15.0))]), Color(accent.r, accent.g, accent.b, 0.65))
	# hex torso
	var hex_pts := PackedVector2Array()
	for k in range(6):
		var a := TAU * float(k) / 6.0 + PI / 6.0
		hex_pts.append(c + Vector2.from_angle(a) * 34.0)
	draw_colored_polygon(hex_pts, Color(0.19, 0.16, 0.40))
	draw_polyline(PackedVector2Array([hex_pts[0], hex_pts[1], hex_pts[2], hex_pts[3], hex_pts[4], hex_pts[5], hex_pts[0]]), Color(accent.r, accent.g, accent.b, 0.85), 2.6, false)
	draw_arc(c, 24.0, _t * 0.8, _t * 0.8 + PI * 1.5, 22, Color(accent2.r, accent2.g, accent2.b, 0.5), 1.8, false)
	# visor + eye tracking
	var eye_col := hazard if (phase >= 3 or _vuln_left > 0.0) else accent2
	draw_rect(Rect2(c.x - 19.0, c.y - 6.0, 38.0, 10.0), Color(0.05, 0.06, 0.14, 0.92), true)
	draw_rect(Rect2(c.x - 16.0, c.y - 4.0, 32.0, 6.0), Color(eye_col.r, eye_col.g, eye_col.b, 0.85), true)
	if robot != null and is_instance_valid(robot):
		var look := (robot.position - c).normalized()
		draw_circle(c + Vector2(look.x * 10.0, -1.0), 3.6, Color(1, 1, 1, 0.9))
	# phase lights + battle damage
	for k in range(max_phases):
		var px := c.x - float(max_phases - 1) * 5.0 + float(k) * 10.0
		draw_circle(Vector2(px, c.y + 26.0), 2.4, Color(1.0, 0.86, 0.56, 0.9) if k < phase else Color(1, 1, 1, 0.18))
	if phase >= 2:
		draw_polyline(PackedVector2Array([c + Vector2(-20, 10), c + Vector2(-12, 18), c + Vector2(-18, 26)]), Color(1, 0.62, 0.42, 0.75), 1.6, false)
	if not _cores_vulnerable() and active:
		_draw_shield_bubble(c, 44.0, Color(accent2.r, accent2.g, accent2.b, 0.2))

func _draw_colossus(glow_on: bool, accent: Color, accent2: Color, hazard: Color) -> void:
	var base := boss_pos + Vector2(0, sin(_t * 1.8) * 3.0)
	var pcol := _polarity_color()
	if glow_on:
		UITheme.draw_glow_circle(self, base, 70.0, pcol)
	for k in range(2):
		var rr := 56.0 + float(k) * 12.0 + sin(_t * 3.0 + float(k)) * 4.0
		var a0 := _t * (1.2 if _polarity > 0 else -1.2) + float(k)
		draw_arc(base, rr, a0, a0 + PI * 1.2, 26, Color(pcol.r, pcol.g, pcol.b, 0.25), 2.0, false)
	var ang := -PI * 0.5
	if robot != null and is_instance_valid(robot):
		var dv := robot.position - base
		if dv.length() > 2.0:
			ang = dv.angle()
	draw_set_transform(base, ang, Vector2.ONE)
	# horseshoe magnet opening toward the robot
	draw_arc(Vector2(-18, 0), 32.0, PI * 0.5, PI * 1.5, 22, Color(0.30, 0.34, 0.44), 20.0, false)
	draw_arc(Vector2(-18, 0), 32.0, PI * 0.5, PI * 1.5, 22, pcol.lerp(Color(0.55, 0.56, 0.64), 0.3), 16.0, false)
	for sy in [-32.0, 32.0]:
		draw_rect(Rect2(-18.0, float(sy) - 8.0, 44.0, 16.0), Color(0.26, 0.30, 0.40), true)
		draw_rect(Rect2(-18.0, float(sy) - 8.0, 44.0, 16.0), Color(pcol.r, pcol.g, pcol.b, 0.78), false, 2.0, false)
		draw_rect(Rect2(18.0, float(sy) - 7.0, 8.0, 14.0), Color(1.0, 0.92, 0.90, 0.78), true)
		draw_line(Vector2(-8.0, float(sy)), Vector2(14.0, float(sy)), Color(1, 1, 1, 0.22), 1.6, false)
	# central coil
	draw_circle(Vector2(-4, 0), 22.0, Color(0.14, 0.15, 0.26))
	draw_arc(Vector2(-4, 0), 22.0, 0.0, TAU, 26, Color(pcol.r, pcol.g, pcol.b, 0.85), 2.4, false)
	for k in range(4):
		var a := _t * (1.6 if _polarity > 0 else -1.6) + TAU * float(k) / 4.0
		draw_circle(Vector2(-4, 0) + Vector2.from_angle(a) * 15.0, 3.2, Color(1, 0.92, 0.78, 0.85))
	draw_circle(Vector2(-4, 0), 7.0 + sin(_t * 5.0) * 1.0, Color(1, 0.86, 0.55, 0.85))
	for k in range(3):
		var sp := Vector2(-30.0 - float(k) * 6.0, sin(_t * 7.0 + float(k)) * 22.0)
		draw_circle(sp, 2.2, Color(1.0, 0.68, 0.35, 0.75))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# orbiting heavy plates
	for k in range(2):
		var a2 := _t * (0.7 if k == 0 else -0.5) + float(k) * PI
		var bp := base + Vector2.from_angle(a2) * 56.0
		draw_set_transform(bp, a2, Vector2.ONE)
		draw_rect(Rect2(-11, -7, 22, 14), Color(0.22, 0.24, 0.36), true)
		draw_rect(Rect2(-11, -7, 22, 14), Color(pcol.r, pcol.g, pcol.b, 0.65), false, 1.8, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _cores_vulnerable() and active:
		_draw_shield_bubble(base, 48.0, Color(pcol.r, pcol.g, pcol.b, 0.2))

func _draw_hunter(glow_on: bool, _accent: Color, _accent2: Color, _hazard: Color) -> void:
	var h := _hunter_pos
	var aiming := _hunter_aiming
	var ang := 0.0
	if aiming:
		var dv := _pounce_target - h
		if dv.length() > 1.0:
			ang = dv.angle()
	elif robot != null and is_instance_valid(robot):
		var dv2 := robot.position - h
		if dv2.length() > 1.0:
			ang = dv2.angle()
	if glow_on:
		UITheme.draw_glow_circle(self, h, 46.0, Color("#ff5c8a"))
	for k in range(3):
		var ga := ang + PI + float(k) * 0.08
		draw_arc(h + Vector2.from_angle(ga) * (20.0 + float(k) * 14.0), 6.0 - float(k) * 1.2, 0.0, TAU, 12, Color(0.56, 0.32, 0.78, 0.20 - 0.04 * float(k)), 2.0, false)
	draw_set_transform(h, ang, Vector2(1.0 + (0.12 if aiming else 0.0), 1.0))
	var tail_pts := PackedVector2Array()
	for k in range(7):
		var tx := -18.0 - float(k) * 8.0
		var ty := sin(_t * 6.0 - float(k) * 0.7) * 6.0 * (float(k) / 6.0 + 0.2)
		tail_pts.append(Vector2(tx, ty))
	draw_polyline(tail_pts, Color(0.30, 0.22, 0.46), 4.0, false)
	draw_polyline(tail_pts, Color(1.0, 0.36, 0.54, 0.55), 1.6, false)
	draw_circle(tail_pts[tail_pts.size() - 1], 3.2, Color("#ff5c8a"))
	for sx in [-10.0, 8.0]:
		for sy in [-1.0, 1.0]:
			var hip := Vector2(float(sx), 10.0 * float(sy))
			var knee := Vector2(float(sx) - 8.0, 20.0 * float(sy) + sin(_t * 8.0 + float(sx)) * 2.0)
			var foot := Vector2(float(sx) + 8.0, 25.0 * float(sy))
			draw_polyline(PackedVector2Array([hip, knee, foot]), Color(0.26, 0.20, 0.38), 4.0, false)
			draw_circle(knee, 2.6, Color(0.62, 0.42, 0.78))
	var body_pts := PackedVector2Array([Vector2(34, 0), Vector2(8, -13), Vector2(-16, -10), Vector2(-24, 0), Vector2(-16, 10), Vector2(8, 13)])
	draw_colored_polygon(body_pts, Color(0.18, 0.13, 0.30))
	draw_polyline(PackedVector2Array([body_pts[0], body_pts[1], body_pts[2], body_pts[3], body_pts[4], body_pts[5], body_pts[0]]), Color(1.0, 0.36, 0.54, 0.8), 2.2, false)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -10), Vector2(-18, -20), Vector2(-20, -8)]), Color(0.36, 0.24, 0.52))
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 10), Vector2(-18, 20), Vector2(-20, 8)]), Color(0.36, 0.24, 0.52))
	var eye_glow := 1.0 if aiming else 0.72 + 0.28 * sin(_t * 5.0)
	draw_circle(Vector2(18, -5), 3.2, Color(1.0, 0.24, 0.4, eye_glow))
	draw_circle(Vector2(18, 5), 3.2, Color(1.0, 0.24, 0.4, eye_glow))
	draw_circle(Vector2(19, -5), 1.3, Color(1, 1, 1, 0.9))
	draw_circle(Vector2(19, 5), 1.3, Color(1, 1, 1, 0.9))
	if aiming:
		draw_circle(Vector2(34, 0), 6.0 + 2.0 * sin(_t * 22.0), Color(1.0, 0.36, 0.54, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _cores_vulnerable() and active:
		_draw_shield_bubble(h, 36.0, Color(1.0, 0.36, 0.54, 0.2))

func _draw_portal_keeper(glow_on: bool, accent: Color, accent2: Color, _hazard: Color) -> void:
	var c := boss_pos + Vector2(0, sin(_t * 1.7) * 4.0)
	var pcol := Color("#b46bff")
	if glow_on:
		UITheme.draw_glow_circle(self, c, 60.0, pcol)
	for k in range(2):
		var rot := _t * (0.8 if k == 0 else -1.1)
		var rr := 42.0 + float(k) * 10.0
		draw_arc(c, rr, rot, rot + PI * 1.25, 26, Color(accent.r, accent.g, accent.b, 0.38), 2.0, false)
		draw_arc(c, rr, rot + PI, rot + PI * 2.25, 26, Color(pcol.r, pcol.g, pcol.b, 0.32), 1.8, false)
	for k in range(3):
		var a := _t * (0.9 + 0.2 * float(k)) + TAU * float(k) / 3.0
		var bp := c + Vector2.from_angle(a) * 58.0
		draw_set_transform(bp, a, Vector2.ONE)
		draw_arc(Vector2.ZERO, 10.0, -PI * 0.6, PI * 0.6, 12, Color(pcol.r, pcol.g, pcol.b, 0.8), 3.0, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(bp, 2.4, Color(1, 1, 1, 0.75))
	var ob_pts := PackedVector2Array([c + Vector2(0, -46), c + Vector2(22, -18), c + Vector2(16, 34), c + Vector2(0, 46), c + Vector2(-16, 34), c + Vector2(-22, -18)])
	draw_colored_polygon(ob_pts, Color(0.13, 0.11, 0.28))
	draw_polyline(PackedVector2Array([ob_pts[0], ob_pts[1], ob_pts[2], ob_pts[3], ob_pts[4], ob_pts[5], ob_pts[0]]), Color(pcol.r, pcol.g, pcol.b, 0.78), 2.4, false)
	draw_line(c + Vector2(0, -36), c + Vector2(0, 36), Color(accent2.r, accent2.g, accent2.b, 0.35), 1.6, false)
	draw_line(c + Vector2(-12, -10), c + Vector2(12, -10), Color(accent2.r, accent2.g, accent2.b, 0.25), 1.2, false)
	for k in range(3):
		var ey := float(k - 1) * 13.0
		var active_eye := k <= phase - 1 or _cores_vulnerable()
		var ec := Color(1.0, 0.42, 0.62) if _cores_vulnerable() else (accent2 if active_eye else Color(0.45, 0.48, 0.68, 0.5))
		draw_circle(c + Vector2(0, ey - 2.0), 5.0, Color(ec.r, ec.g, ec.b, 0.85))
		if k == 0:
			draw_circle(c + Vector2(0, ey - 2.0), 2.0, Color(1, 1, 1, 0.9))
	if _swap_pending:
		draw_arc(c, 30.0 + (0.85 - _swap_warn) * 24.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.45, 0.55), 2.2, false)
	if not _cores_vulnerable() and active:
		_draw_shield_bubble(c, 50.0, Color(0.70, 0.42, 1.0, 0.2))

func _draw_distorter(glow_on: bool, _accent: Color, accent2: Color, _hazard: Color) -> void:
	var c := boss_pos
	var lcol := Color("#b6ff5e")
	var pcol := Color("#b24dff")
	if glow_on:
		UITheme.draw_glow_circle(self, c, 58.0, _boss_tint)
	if phase >= 2:
		for k in range(2):
			var off := Vector2(sin(_t * 17.0 + float(k) * 2.0) * 6.0, cos(_t * 13.0 + float(k)) * 5.0)
			draw_arc(c + off, 26.0 + float(k) * 4.0, _t * 1.2, _t * 1.2 + PI, 18, Color(pcol.r, pcol.g, pcol.b, 0.20), 1.6, false)
	for k in range(5):
		var a := _t * (0.65 + 0.12 * float(k)) + TAU * float(k) / 5.0
		var rad := 42.0 + float(k % 2) * 12.0
		var sp := c + Vector2.from_angle(a) * rad
		draw_set_transform(sp, a + sin(_t * 2.0 + float(k)), Vector2.ONE)
		var w := 22.0 if k % 2 == 0 else 14.0
		var h := 8.0 if k % 2 == 0 else 12.0
		draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(0.22, 0.16, 0.38))
		draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(lcol.r, lcol.g, lcol.b, 0.65), false, 1.8, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(c, sin(_t * 1.6) * 0.12 + (0.15 if phase >= 3 else 0.0), Vector2.ONE)
	var prism := PackedVector2Array([Vector2(0, -36), Vector2(26, -6), Vector2(16, 34), Vector2(0, 24), Vector2(-18, 32), Vector2(-26, -8)])
	draw_colored_polygon(prism, Color(0.15, 0.10, 0.28))
	draw_polyline(PackedVector2Array([prism[0], prism[1], prism[2], prism[3], prism[4], prism[5], prism[0]]), Color(pcol.r, pcol.g, pcol.b, 0.85), 2.4, false)
	draw_polyline(PackedVector2Array([Vector2(-8, -28), Vector2(2, -10), Vector2(-6, 6), Vector2(4, 22)]), Color(lcol.r, lcol.g, lcol.b, 0.75), 2.0, false)
	draw_polyline(PackedVector2Array([Vector2(12, -16), Vector2(6, 2), Vector2(14, 18)]), Color(lcol.r, lcol.g, lcol.b, 0.55), 1.6, false)
	draw_circle(Vector2(0, 0), 10.0 + sin(_t * 5.0) * 1.5, Color(pcol.r, pcol.g, pcol.b, 0.55))
	draw_circle(Vector2(0, 0), 5.5, Color(1.0, 0.95, 1.0, 0.92))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _gravity_warn > 0.0:
		draw_arc(c, 62.0 + sin(_t * 22.0) * 4.0, 0.0, TAU, 30, Color(1.0, 0.6, 0.4, 0.45), 2.4, false)
	if not _cores_vulnerable() and active:
		_draw_shield_bubble(c, 46.0, Color(pcol.r, pcol.g, pcol.b, 0.2))

func _draw_central_defender(glow_on: bool, accent2: Color, hazard: Color, _accent: Color) -> void:
	var c := boss_pos + Vector2(0, sin(_t * 1.8) * 3.0)
	var pcol := _boss_tint
	if glow_on:
		UITheme.draw_glow_circle(self, c, 64.0, pcol)
	for i in range(cores.size()):
		var cc: Dictionary = cores[i]
		var cp: Vector2 = cc["anchor"]
		var alive := bool(cc["alive"])
		var modcol := hazard if i == 0 else (Color("#5b8bff") if i == 1 else accent2)
		draw_dashed_line(c, cp, Color(modcol.r, modcol.g, modcol.b, 0.34 if alive else 0.10), 2.0, 8.0)
		if alive:
			var pr := 23.0 + sin(_t * 4.0 + float(i)) * 2.0
			var rot := _t * (0.8 + 0.2 * float(i))
			draw_arc(cp, pr, rot, rot + PI * 1.5, 20, Color(modcol.r, modcol.g, modcol.b, 0.72), 2.4, false)
			draw_circle(cp, 14.0, Color(0.14, 0.13, 0.28, 0.35))
			if i == 0:
				draw_line(cp + Vector2(-11, 0), cp + Vector2(11, 0), modcol, 2.2, false)
				draw_line(cp + Vector2(0, -11), cp + Vector2(0, 11), modcol, 2.2, false)
				draw_circle(cp, 4.5, Color(1, 0.9, 0.9, 0.8))
			elif i == 1:
				draw_arc(cp, 9.0, PI * 0.5, PI * 1.5, 12, modcol, 4.0, false)
				draw_circle(cp + Vector2(8, -8), 2.6, modcol)
				draw_circle(cp + Vector2(8, 8), 2.6, modcol)
			else:
				draw_arc(cp, 9.0, _t * 2.0, _t * 2.0 + PI * 1.4, 14, modcol, 2.2, false)
				draw_circle(cp, 3.5, modcol)
		else:
			draw_arc(cp, 20.0, 0.0, TAU, 18, Color(0.45, 0.46, 0.58, 0.25), 1.6, false)
			draw_line(cp + Vector2(-8, -8), cp + Vector2(8, 8), Color(0.5, 0.5, 0.6, 0.32), 1.6, false)
	# outer armored rings
	var ring_rot := _t * 0.6
	draw_arc(c, 42.0, ring_rot, ring_rot + PI * 1.9, 30, Color(pcol.r, pcol.g, pcol.b, 0.7), 3.0, false)
	draw_arc(c, 48.0, -_t * 0.5, -_t * 0.5 + PI * 1.3, 26, Color(accent2.r, accent2.g, accent2.b, 0.35), 2.0, false)
	# heavy legs
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var hip := c + Vector2(26.0 * float(sx), 18.0 * float(sy))
			var knee := c + Vector2(48.0 * float(sx), 24.0 * float(sy) + sin(_t * 3.0 + float(sx)) * 2.0)
			var foot := c + Vector2(54.0 * float(sx), 40.0 * float(sy))
			draw_polyline(PackedVector2Array([hip, knee, foot]), Color(0.28, 0.28, 0.42), 6.0, false)
			draw_circle(knee, 4.5, Color(0.55, 0.58, 0.78))
			draw_circle(foot, 3.6, pcol)
	# armored orb body
	draw_circle(c, 32.0, Color(0.16, 0.15, 0.34))
	draw_arc(c, 32.0, 0.0, TAU, 30, Color(pcol.r, pcol.g, pcol.b, 0.85), 3.0, false)
	draw_circle(c, 20.0, Color(0.10, 0.10, 0.24))
	var ec := hazard if _cores_vulnerable() else accent2
	draw_circle(c, 12.0 + sin(_t * 4.0) * 1.5, Color(ec.r, ec.g, ec.b, 0.4))
	draw_circle(c, 6.5, Color(ec.r, ec.g, ec.b, 0.95))
	draw_circle(c, 2.8, Color(1, 1, 1, 0.9))
	for k in range(8):
		var ra := TAU * float(k) / 8.0 + _t * 0.2
		draw_circle(c + Vector2.from_angle(ra) * 36.0, 2.0, Color(0.78, 0.82, 1.0, 0.5))
	if _magnet_pull > 0.0:
		draw_arc(c, 54.0 + (1.6 - _magnet_pull) * 20.0, 0.0, TAU, 28, Color(0.36, 0.55, 1.0, 0.5), 2.2, false)
	if not _cores_vulnerable() and active:
		_draw_shield_bubble(c, 52.0, Color(pcol.r, pcol.g, pcol.b, 0.2))

func _draw_station_ai(glow_on: bool, accent2: Color, _accent: Color, _hazard: Color) -> void:
	var c := boss_pos + Vector2(0, sin(_t * 1.4) * 4.0)
	var pcol := _boss_tint
	if glow_on:
		UITheme.draw_glow_circle(self, c, 90.0, pcol)
	var shut := _final_stage
	var flick := 1.0
	if shut:
		flick = 0.35 + 0.25 * sin(_t * 26.0)
	elif phase >= 3:
		flick = 0.82 + 0.18 * sin(_t * 34.0)
	for k in range(4):
		var rr := 58.0 + float(k) * 16.0
		var base_a := _ai_shield_rot * (1.0 + 0.4 * float(k)) * (1.0 if k % 2 == 0 else -1.0)
		var gap := PI * (0.35 + 0.12 * float(k % 2))
		for q in range(2):
			var a0 := base_a + float(q) * PI + float(k) * 0.5
			draw_arc(c, rr, a0, a0 + PI - gap, 26, Color(pcol.r, pcol.g, pcol.b, (0.42 - 0.06 * float(k)) * flick), 2.6, false)
	for cc in cores:
		if bool(cc["alive"]):
			var cp: Vector2 = cc["pos"]
			var mid := (c + cp) * 0.5 + Vector2(0, sin(_t * 3.0 + cp.x * 0.02) * 18.0)
			draw_polyline(PackedVector2Array([c, mid, cp]), Color(pcol.r, pcol.g, pcol.b, 0.24 * flick), 2.0, false)
	var tri := PackedVector2Array([c + Vector2(0, -36), c + Vector2(36, 26), c + Vector2(-36, 26)])
	draw_colored_polygon(tri, Color(0.12, 0.06, 0.24, 0.9 * flick))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(1.0, 0.48, 0.96, 0.85 * flick), 2.6, false)
	draw_circle(c, 26.0 + sin(_t * 3.0) * 2.0, Color(pcol.r, pcol.g, pcol.b, 0.28 * flick))
	var look := Vector2(0, 0.2)
	if robot != null and is_instance_valid(robot):
		var dv := robot.position - c
		if dv.length() > 2.0:
			look = dv.normalized()
	draw_circle(c + look * 6.0, 12.0, Color(0.92, 0.88, 1.0, 0.80 * flick))
	draw_circle(c + look * 8.0, 5.5, Color(0.12, 0.08, 0.22, 0.95))
	draw_circle(c + look * 9.0 + Vector2(-2, -2), 2.0, Color(1, 1, 1, 0.85 * flick))
	if not _cores_vulnerable() and active and not _final_stage:
		for k in range(6):
			var a2 := _ai_shield_rot * 0.8 + TAU * float(k) / 6.0
			var sp := c + Vector2.from_angle(a2) * 64.0
			draw_circle(sp, 3.5, Color(accent2.r, accent2.g, accent2.b, 0.7))
			draw_line(sp, c + Vector2.from_angle(a2) * 44.0, Color(accent2.r, accent2.g, accent2.b, 0.2), 1.5, false)
	if _final_stage:
		draw_arc(c, 80.0 + fmod(_t * 30.0, 40.0), 0.0, TAU, 36, Color(1.0, 0.9, 0.65, 0.4), 2.0, false)
	if not _cores_vulnerable() and active and not _final_stage:
		_draw_shield_bubble(c, 76.0, Color(pcol.r, pcol.g, pcol.b, 0.18))
