class_name Robot
extends CharacterBody2D
## Compact service robot: surface walking, 4-direction gravity adaptation, procedural animation.
## Vector mechanical body (no scarf/cape): chamfered boxy head, dark visor with two vertical
## glowing eyes, round side sensors, antenna, segmented torso with glowing core, articulated
## limbs, heavy contour/shadow and neon highlights tinted by the current world palette.
## Visual footprint is about 0.9 of a 36px tile; collision stays 24x26 (<= 1 tile).

signal hp_changed(hp: int, max_hp: int)
signal died
signal landed
signal state_changed(state: String)

const SPEED := 215.0
const ACCEL := 1900.0
const FRICTION := 2300.0
const AIR_CONTROL := 0.35
const FALL_GRAVITY := 1250.0
const MAX_FALL := 560.0
const JUMP_IMPULSE := 0.0
const COLLISION_SIZE := Vector2(24, 26)
## Visual footprint stays inside one 36px tile (about 0.9 of a tile tall).
const FOOT_Y := 13.0
const HEAD_Y := -9.5
const VISUAL_SCALE := 1.10
const VISUAL_LIFT := -0.8
const GRAVITY_FX_TIME := 0.26
const MAX_PARTICLES := 20
const GRAVITY_KICK_TIME := 0.24
const DAMAGE_FLASH_TIME := 0.24

var gravity: GravityController
var max_hp := 3
var hp := 3
var move_axis := 0.0
var input_enabled := true
var dead := false
var invuln := 0.0
var state := "idle"
var facing := 1.0
var visual_angle := 0.0
var anim_time := 0.0
var _state_timer := 0.0
var _was_on_floor := false
var _trail: Array[Vector2] = []
var palette: Dictionary = {}
var _blink_timer := 2.2
var _blink_left := 0.0
var _turn_timer := 0.0
var _land_squash := 0.0
var _gravity_fx := 0.0
var _gravity_fx_dir := Vector2(0, 1)
var _particles: Array = []
var _particle_pool: Array = []
var _idle_redraw_accum := 0.0
var _step_accum := 0.0
var _damage_flash := 0.0
var _grav_kick := 0.0
var _on_floor := false
var _danger := 0.0
var _danger_target := 0.0
var _danger_check := 0.0
var _dead_fx_timer := 0.0
var _win_fx_timer := 0.0
var _slide_axis := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 10.0
	floor_stop_on_slope = true
	safe_margin = 0.06
	add_to_group("robot")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = COLLISION_SIZE
	shape.shape = rect
	add_child(shape)
	_set_state("idle")
	_blink_timer = randf_range(2.2, 4.6)
	if not GameState.settings_changed.is_connected(queue_redraw):
		GameState.settings_changed.connect(queue_redraw)

func setup(grav: GravityController, pal: Dictionary) -> void:
	gravity = grav
	palette = pal
	if gravity != null:
		visual_angle = gravity.visual_angle()
		up_direction = gravity.up_vector()
		if not gravity.transition_started.is_connected(_on_gravity_start):
			gravity.transition_started.connect(_on_gravity_start)
		if not gravity.direction_changed.is_connected(_on_gravity_changed):
			gravity.direction_changed.connect(_on_gravity_changed)
		if not gravity.transition_finished.is_connected(_on_gravity_finished):
			gravity.transition_finished.connect(_on_gravity_finished)

func _on_gravity_start() -> void:
	if dead:
		return
	# Physical gravity is already switched: kill all residual inertia so the robot
	# never drifts diagonally into the new direction.
	velocity = Vector2.ZERO
	_gravity_fx = GRAVITY_FX_TIME
	_land_squash = 0.0
	_set_state("gravity")

func _on_gravity_changed(dir: Vector2) -> void:
	# Update orientation immediately, before the next move_and_slide().
	up_direction = -dir
	visual_angle = atan2(-dir.x, dir.y)
	_gravity_fx_dir = dir
	velocity = Vector2.ZERO
	_was_on_floor = false
	_on_floor = false
	_slide_axis = 0.0
	_gravity_fx = GRAVITY_FX_TIME
	_grav_kick = GRAVITY_KICK_TIME
	_land_squash = 0.0
	if not dead:
		_state_timer = 0.26
		_set_state("gravity")
		gravity_state_flash()
		_spawn_gravity_impulse_fx(dir)

func _on_gravity_finished() -> void:
	if dead:
		return
	if gravity != null:
		up_direction = gravity.up_vector()
		visual_angle = gravity.visual_angle()
	if state == "gravity":
		if is_on_floor():
			_on_floor = true
			_land_squash = maxf(_land_squash, 0.10)
			_set_state("idle")
		else:
			_set_state("fall")

func gravity_state_flash() -> void:
	_state_timer = 0.28
	Audio.play_sfx("sfx_gravity", 0.96 + randf() * 0.08)
	GameState.vibrate(22)

func _physics_process(delta: float) -> void:
	anim_time += delta
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
	if _turn_timer > 0.0:
		_turn_timer = maxf(0.0, _turn_timer - delta)
	if _land_squash > 0.0:
		_land_squash = maxf(0.0, _land_squash - delta)
	if _gravity_fx > 0.0:
		_gravity_fx = maxf(0.0, _gravity_fx - delta)
	if _grav_kick > 0.0:
		_grav_kick = maxf(0.0, _grav_kick - delta)
	if _damage_flash > 0.0:
		_damage_flash = maxf(0.0, _damage_flash - delta)
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.4, 5.0)
		_blink_left = 0.11
	if _blink_left > 0.0:
		_blink_left = maxf(0.0, _blink_left - delta)
	if _state_timer > 0.0:
		_state_timer -= delta
		if _state_timer <= 0.0 and state in ["hurt", "gravity", "interact"]:
			_set_state("idle")
	_update_danger(delta)
	var had_particles := not _particles.is_empty()
	_update_particles(delta)
	if dead:
		_dead_fx_timer -= delta
		if _dead_fx_timer <= 0.0:
			_dead_fx_timer = randf_range(0.18, 0.36)
			_spawn_dead_fx()
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		if not _particles.is_empty() or had_particles or _dead_fx_timer <= 0.0:
			queue_redraw()
		return
	if state == "win":
		_win_fx_timer -= delta
		if _win_fx_timer <= 0.0:
			_win_fx_timer = randf_range(0.10, 0.20)
			_spawn_win_sparkle()
	if gravity == null:
		if velocity.length_squared() > 4.0 or had_particles or not _particles.is_empty():
			queue_redraw()
		return
	var g := gravity.gravity_vector()
	up_direction = -g
	# Player controls are anchored to screen axes, not to the robot's local
	# orientation. Convert < / > screen input into the local tangent sign used by
	# movement, slides, flow/push and facing. Visual orientation still follows
	# gravity exactly (visual_angle), so the robot keeps its pose on every surface.
	var tangent := gravity.tangent_right()
	var screen_tangent := gravity.screen_tangent_right()
	var tangent_sign := 1.0 if tangent.dot(screen_tangent) >= 0.0 else -1.0
	var want_axis := 0.0
	if input_enabled and not gravity.transitioning and state != "win" and state != "hurt":
		want_axis = clampf(move_axis, -1.0, 1.0) * tangent_sign
	if want_axis != 0.0 and not gravity.transitioning:
		var new_facing := signf(want_axis)
		if new_facing != facing:
			facing = new_facing
			_turn_timer = 0.15
	# Visual orientation snaps strictly to one of the four axis angles. Never lerp:
	# gravity is discrete, so the robot must face the new surface immediately.
	visual_angle = atan2(-g.x, g.y)
	# During the short gravity lock the old "on floor" flag is stale (the previous
	# surface is no longer underneath). Treat it as air so the robot cleanly starts
	# falling along the new axis and never inherits a wrong floor velocity.
	if is_on_floor() and not gravity.transitioning:
		var flow := Vector2.ZERO
		var parent_node := get_parent()
		if parent_node != null and parent_node.has_method("flow_vector_for_local"):
			flow = parent_node.flow_vector_for_local(position)
		var on_slide := false
		if parent_node != null and parent_node.has_method("is_slide_cell_local"):
			on_slide = parent_node.is_slide_cell_local(position)
		var on_viscous := false
		if parent_node != null and parent_node.has_method("is_viscous_cell_local"):
			on_viscous = parent_node.is_viscous_cell_local(position)
		var was_sliding := on_slide and _slide_axis != 0.0
		var cur_tv := tangent.dot(velocity)
		if on_slide:
			# Frictionless slide keeps its initial tangential direction until
			# the robot leaves S or is stopped; only fresh player input seeds
			# it. Belt/magnet/air momentum must not seed an automatic slide —
			# the solver only slides when a tangential M move enters/uses S.
			if _slide_axis == 0.0 and want_axis != 0.0:
				_slide_axis = signf(want_axis)
		else:
			_slide_axis = 0.0
		var drive_axis := 0.0
		var using_flow := false
		if on_slide and _slide_axis != 0.0:
			drive_axis = _slide_axis
		elif want_axis != 0.0 and not on_viscous:
			drive_axis = want_axis
		elif flow != Vector2.ZERO and not on_viscous:
			drive_axis = signf(tangent.dot(flow))
			using_flow = drive_axis != 0.0
			if drive_axis != 0.0 and signf(drive_axis) != facing:
				facing = signf(drive_axis)
		# An automatic slide stops before crates instead of pushing them; only
		# fresh tangential input pressed from rest/outside S may push.
		if want_axis != 0.0 and not was_sliding and not on_viscous and parent_node != null and parent_node.has_method("try_push_crate"):
			parent_node.try_push_crate(self, tangent * signf(want_axis), g)
		var tv := cur_tv
		if drive_axis != 0.0:
			var flow_scale := 0.86 if using_flow else 1.0
			tv = move_toward(tv, drive_axis * SPEED * flow_scale, ACCEL * delta)
		else:
			tv = move_toward(tv, 0.0, FRICTION * delta)
		var n := -g
		velocity = tangent * tv + n * (-8.0)
		if state != "hurt" and state != "gravity" and state != "win" and state != "interact":
			_set_state("move" if absf(drive_axis) > 0.05 else "idle")
		if absf(drive_axis) > 0.05:
			_step_accum += delta * (0.55 + 0.45 * absf(drive_axis))
			if _step_accum >= 0.20:
				_step_accum = 0.0
				_trail.append(global_position + g * 12.0 + tangent * (-facing * 6.0))
				if _trail.size() > 10:
					_trail.pop_front()
				_spawn_step_dust(g, tangent, facing, false)
				Audio.play_sfx("sfx_move", 0.84 + randf() * 0.14)
		else:
			_step_accum = 0.0
	else:
		# air / free fall along gravity with slight tangential control
		_slide_axis = 0.0
		velocity += g * FALL_GRAVITY * delta
		if want_axis != 0.0:
			var tv2 := tangent.dot(velocity)
			tv2 = move_toward(tv2, want_axis * SPEED * AIR_CONTROL, ACCEL * AIR_CONTROL * delta)
			velocity = tangent * tv2 + g * g.dot(velocity)
		if velocity.length() > MAX_FALL:
			velocity = velocity.normalized() * MAX_FALL
		if state != "hurt" and state != "gravity" and state != "win" and state != "interact":
			_set_state("fall")
	# Impact speed must be sampled before move_and_slide(): the floor collision
	# zeroes the normal velocity component, so reading it afterwards would almost
	# never reach the landing dust/spark threshold.
	var pre_speed := velocity.length()
	move_and_slide()
	if _slide_axis != 0.0 and gravity != null:
		var pnode := get_parent()
		if pnode != null and pnode.has_method("is_slide_cell_local") and pnode.is_slide_cell_local(position):
			if absf(velocity.dot(gravity.tangent_right())) < 8.0:
				_slide_axis = 0.0
	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		var was_air := state == "fall" or state == "gravity" or state == "hurt"
		if was_air:
			var impact := pre_speed
			if state == "fall":
				if impact > 70.0:
					Audio.play_sfx("sfx_land", 0.92 if impact > 180.0 else 0.82)
				elif impact > 5.0:
					Audio.play_sfx("sfx_robot", 1.1)
				landed.emit()
			_land_squash = 0.22 if impact > 120.0 else 0.14
			if gravity != null:
				var lg := gravity.gravity_vector()
				_spawn_step_dust(lg, gravity.tangent_right(), facing, true)
				if impact > 150.0:
					_spawn_land_sparks(lg, gravity.tangent_right())
			if state != "hurt" and state != "gravity" and _state_timer <= 0.0:
				_set_state("idle")
	_was_on_floor = now_floor
	for i in range(_trail.size() - 1, -1, -1):
		_trail[i] = _trail[i].move_toward(_trail[i] + g * -6.0, delta * 20.0)
		if i > 0 and _trail[i].distance_to(_trail[i - 1]) < 1.0:
			_trail.remove_at(i)
	# Redraw every physics tick only while something visible is actually moving;
	# at rest, keep the idle breathing/blink on a throttled ~8 Hz cadence and
	# freeze it entirely on Low quality (state changes still redraw immediately).
	var anim_active := velocity.length_squared() > 9.0 or not _on_floor \
		or _state_timer > 0.0 or _damage_flash > 0.0 or _gravity_fx > 0.0 \
		or _blink_left > 0.0 or _land_squash > 0.0 or _turn_timer > 0.0 \
		or had_particles or not _particles.is_empty() or not _trail.is_empty() \
		or state == "win" or state == "hurt" or state == "gravity"
	if anim_active:
		_idle_redraw_accum = 0.0
		queue_redraw()
	elif GameState.fx_ambient_enabled():
		_idle_redraw_accum += delta
		if _idle_redraw_accum >= 0.12:
			_idle_redraw_accum = 0.0
			queue_redraw()

func _set_state(s: String) -> void:
	if state == s:
		return
	state = s
	queue_redraw()
	state_changed.emit(s)

func set_move_axis(axis: float) -> void:
	move_axis = clampf(axis, -1.0, 1.0)

func take_damage(amount := 1, from_pos := Vector2.ZERO) -> void:
	if dead or invuln > 0.0 or state == "win":
		return
	invuln = 1.25
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp, max_hp)
	Audio.play_sfx("sfx_hit")
	GameState.vibrate(45)
	_land_squash = 0.18
	_damage_flash = DAMAGE_FLASH_TIME
	_spawn_damage_sparks(from_pos)
	if from_pos != Vector2.ZERO:
		var away := (global_position - from_pos).normalized()
		if gravity != null:
			var g := gravity.gravity_vector()
			away = away - g * away.dot(g)
			if away.length() < 0.01:
				away = gravity.tangent_right() * (1.0 if randf() > 0.5 else -1.0)
		velocity = away.normalized() * 230.0
	if hp <= 0:
		dead = true
		_set_state("dead")
		Audio.play_sfx("sfx_lose")
		died.emit()
	else:
		_state_timer = 0.35
		_set_state("hurt")

func heal_full() -> void:
	hp = max_hp
	hp_changed.emit(hp, max_hp)

func win() -> void:
	dead = false
	velocity = Vector2.ZERO
	_set_state("win")
	_state_timer = 0.0
	_gravity_fx = GRAVITY_FX_TIME
	_win_fx_timer = 0.0
	Audio.play_sfx("sfx_win")

func interact_flash() -> void:
	_state_timer = 0.3
	_set_state("interact")
	Audio.play_sfx("sfx_robot", 1.2)

# ---------------------------------------------------------------------------
# Particle / feedback helpers
# ---------------------------------------------------------------------------

func _fx_enabled() -> bool:
	return GameState.fx_particles_enabled()

func _spawn_fx_particle(pos: Vector2, vel: Vector2, life: float, size: float, color: Color, kind := "dot", grav_scale := 0.0) -> void:
	if not _fx_enabled():
		return
	var part: Dictionary
	if _particles.size() >= MAX_PARTICLES:
		# Recycle the oldest live particle dict instead of allocating a new one.
		part = _particles.pop_front()
	elif not _particle_pool.is_empty():
		part = _particle_pool.pop_back()
	else:
		part = {}
	part["p"] = pos
	part["v"] = vel
	part["life"] = life
	part["max_life"] = life
	part["size"] = size
	part["color"] = color
	part["kind"] = kind
	part["grav"] = grav_scale
	_particles.append(part)

func _spawn_step_dust(g: Vector2, tangent: Vector2, dir_sign: float, landing: bool) -> void:
	if not _fx_enabled():
		return
	var accent2 := _palette_glow()
	var up := -g
	var foot := global_position + g * (FOOT_Y * VISUAL_SCALE) + up * 1.0
	if landing:
		# landing puffs spread both sides along the floor
		var n := 8
		for i in range(n):
			var side := -1.0 if i % 2 == 0 else 1.0
			var spread := (0.35 + 0.65 * float(i) / float(n)) * side
			var vel := tangent * spread * randf_range(52.0, 105.0) + up * randf_range(18.0, 62.0)
			var col := Color(0.78, 0.84, 1.0, 0.60) if i % 3 != 0 else Color(accent2.r, accent2.g, accent2.b, 0.72)
			_spawn_fx_particle(foot + tangent * spread * randf_range(4.0, 11.0) + up * randf_range(0.0, 2.2),
				vel, randf_range(0.26, 0.46), randf_range(1.5, 2.7), col, "dust", 0.2)
		return
	# two small dust motes kicked back from the boot on each step
	for i in range(2):
		var vel := tangent * (-dir_sign) * randf_range(16.0, 40.0) + up * randf_range(8.0, 24.0) + tangent * randf_range(-12.0, 12.0)
		var col := Color(0.72, 0.80, 1.0, 0.42) if i == 0 else Color(accent2.r, accent2.g, accent2.b, 0.56)
		_spawn_fx_particle(foot - tangent * dir_sign * randf_range(3.0, 7.0) + tangent * randf_range(-2.0, 2.0),
			vel, randf_range(0.20, 0.34), randf_range(1.1, 1.9), col, "dust", 0.15)

func _spawn_land_sparks(g: Vector2, tangent: Vector2) -> void:
	if not _fx_enabled():
		return
	var accent := _palette_accent()
	var accent2 := _palette_glow()
	var foot := global_position + g * (FOOT_Y * VISUAL_SCALE)
	for i in range(5):
		var side := randf_range(-1.0, 1.0)
		var vel := tangent * side * randf_range(70.0, 150.0) - g * randf_range(28.0, 80.0)
		var col := accent if i % 2 == 0 else accent2
		_spawn_fx_particle(foot + tangent * side * 4.0, vel, randf_range(0.16, 0.30), randf_range(1.0, 1.7), col, "spark", 0.35)

func _spawn_gravity_impulse_fx(dir: Vector2) -> void:
	# Small axial impulse burst along the new gravity vector (clean, not a screen effect).
	if not _fx_enabled():
		return
	var accent := _palette_accent()
	var accent2 := _palette_glow()
	var d := dir.normalized() if dir.length_squared() > 0.01 else Vector2(0, 1)
	var perp := Vector2(-d.y, d.x)
	var origin := global_position
	for i in range(8):
		var off := (float(i) - 3.5) * 3.4
		var vel := d * randf_range(55.0, 105.0) + perp * off * 1.8
		var col := accent2 if i % 3 != 0 else accent
		_spawn_fx_particle(origin + perp * off * 0.5 + d * randf_range(2.0, 8.0),
			vel, randf_range(0.16, 0.28), randf_range(1.1, 1.9), col, "spark", 0.15)

func _spawn_damage_sparks(from_pos: Vector2) -> void:
	if not _fx_enabled():
		return
	var glow := _palette_glow()
	var center := global_position
	var base_dir := (center - from_pos)
	if base_dir.length_squared() < 1.0:
		base_dir = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	base_dir = base_dir.normalized()
	for i in range(9):
		var a := base_dir.angle() + randf_range(-1.4, 1.4)
		var vel := Vector2.from_angle(a) * randf_range(70.0, 160.0)
		var col := Color("#ff6a8a") if i % 3 != 0 else glow.lerp(Color("#ffd166"), 0.5)
		_spawn_fx_particle(center + Vector2.from_angle(a) * randf_range(3.0, 9.0),
			vel, randf_range(0.20, 0.38), randf_range(1.2, 2.3), col, "spark", 0.25)
	# tiny shock arcs around the chassis
	for i in range(3):
		var va := randf() * TAU
		_spawn_fx_particle(center + Vector2(cos(va), sin(va)) * 11.0,
			Vector2(cos(va), sin(va)) * randf_range(30.0, 70.0), randf_range(0.14, 0.24),
			randf_range(1.6, 2.6), Color(1.0, 0.55, 0.66, 0.8), "dust", 0.1)

func _spawn_dead_fx() -> void:
	if not _fx_enabled():
		return
	var center := global_position + Vector2(randf_range(-7.0, 7.0), randf_range(-6.0, 5.0))
	var vel := Vector2(randf_range(-16.0, 16.0), randf_range(-52.0, -18.0))
	var col := Color("#ff5c8a") if randf() > 0.45 else Color(0.62, 0.58, 0.78, 0.72)
	_spawn_fx_particle(center, vel, randf_range(0.32, 0.56), randf_range(1.2, 2.3), col, "dust", -0.1)

func _spawn_win_sparkle() -> void:
	if not _fx_enabled():
		return
	var accent := _palette_accent()
	var glow := _palette_glow()
	var a := randf() * TAU
	var r := randf_range(9.0, 17.0)
	var pos := global_position + Vector2(cos(a), sin(a)) * r
	var vel := Vector2(cos(a), sin(a)) * randf_range(8.0, 26.0) + Vector2(0, -24.0)
	var col := glow if randf() > 0.4 else accent.lerp(Color("#ffd166"), 0.55)
	_spawn_fx_particle(pos, vel, randf_range(0.34, 0.62), randf_range(1.1, 2.0), col, "star", 0.0)

func _update_particles(delta: float) -> void:
	if _particles.is_empty():
		return
	var gvec := Vector2.ZERO
	if gravity != null:
		gvec = gravity.gravity_vector()
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particle_pool.append(p)
			_particles.remove_at(i)
			continue
		var v: Vector2 = p["v"]
		var grav_scale := float(p["grav"])
		if grav_scale != 0.0:
			v += gvec * 92.0 * grav_scale * delta
		v *= pow(0.16, delta) if str(p["kind"]) != "spark" else pow(0.30, delta)
		p["v"] = v
		p["p"] = (p["p"] as Vector2) + v * delta

func _update_danger(delta: float) -> void:
	_danger_check -= delta
	if _danger_check <= 0.0:
		_danger_check = 0.12
		_danger_target = 0.0
		var tree := get_tree()
		if tree != null:
			for hz in tree.get_nodes_in_group("hazard"):
				if hz is Node2D and is_instance_valid(hz) and (hz as Node2D).is_inside_tree():
					if (hz as Node2D).global_position.distance_to(global_position) <= 54.0:
						_danger_target = 1.0
						break
	_danger = move_toward(_danger, _danger_target, delta * 4.5)

func _palette_accent() -> Color:
	var pal := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	return UITheme.col(pal, "accent")

func _palette_glow() -> Color:
	var pal := palette if not palette.is_empty() else UITheme.WORLD_DEFAULT
	var raw := UITheme.col(pal, "accent2")
	if raw.g > raw.r * 1.05 and raw.g > raw.b * 1.05 and raw.r < 0.85:
		raw = raw.lerp(Color("#8ee8ff"), 0.62)
	return raw.lerp(Color("#ffffff"), 0.18)

# ---------------------------------------------------------------------------
# Procedural vector art
# ---------------------------------------------------------------------------

func _draw_chamfer_rect(center: Vector2, box: Vector2, cut: float, fill: Color, border: Color, bw := 1.0) -> void:
	var hx := box.x * 0.5
	var hy := box.y * 0.5
	var c := minf(cut, minf(hx, hy) * 0.9)
	var pts := PackedVector2Array([
		center + Vector2(-hx + c, -hy), center + Vector2(hx - c, -hy),
		center + Vector2(hx, -hy + c), center + Vector2(hx, hy - c),
		center + Vector2(hx - c, hy), center + Vector2(-hx + c, hy),
		center + Vector2(-hx, hy - c), center + Vector2(-hx, -hy + c),
	])
	draw_colored_polygon(pts, fill)
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, false)

func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)

func _draw_limb(from: Vector2, elbow: Vector2, hand: Vector2, outline: Color, metal: Color, joint: Color, accent2: Color, glow: bool, claw_open := 0.0) -> void:
	# dark under-stroke acts as a readable contour/shadow
	draw_line(from, elbow, outline, 5.4, false)
	draw_line(elbow, hand, outline, 4.8, false)
	draw_line(from, elbow, metal, 3.4, false)
	draw_line(elbow, hand, metal, 2.8, false)
	draw_circle(elbow, 2.3, joint)
	draw_circle(elbow, 1.0, accent2.darkened(0.15))
	# hand / manipulator pincer
	draw_circle(hand, 2.6, outline)
	draw_circle(hand, 1.9, joint)
	draw_circle(hand, 0.9, accent2)
	var dir := (hand - elbow).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(0, 1)
	var side := Vector2(-dir.y, dir.x)
	var prong := 3.0 + claw_open
	draw_line(hand, hand + dir * prong + side * 1.4, outline, 2.0, false)
	draw_line(hand, hand + dir * prong - side * 1.4, outline, 2.0, false)
	if glow:
		draw_circle(hand, 3.6, Color(accent2.r, accent2.g, accent2.b, 0.16))

func _draw_leg(hip: Vector2, knee: Vector2, foot: Vector2, outline: Color, metal_dark: Color, metal_light: Color, joint: Color, accent2: Color, is_back: bool) -> void:
	var body_col := metal_dark.darkened(0.12) if is_back else metal_dark
	draw_line(hip, knee, outline, 5.6, false)
	draw_line(knee, foot + Vector2(0, -1.5), outline, 5.8, false)
	draw_line(hip, knee, body_col, 3.6, false)
	draw_line(knee, foot + Vector2(0, -1.5), body_col, 3.8, false)
	draw_circle(knee, 2.4, outline)
	draw_circle(knee, 1.5, joint)
	# boot (toe extends forward along local +x)
	var boot := Rect2(foot + Vector2(-3.2, -2.4), Vector2(7.6, 3.6))
	draw_rect(Rect2(boot.position - Vector2(0.6, 0.6), boot.size + Vector2(1.2, 1.2)), outline, true)
	draw_rect(boot, metal_light if not is_back else metal_light.darkened(0.18), true)
	draw_line(Vector2(foot.x - 1.8, foot.y - 2.2), Vector2(foot.x + 3.6, foot.y - 2.2), Color(1, 1, 1, 0.35), 1.0, false)
	draw_line(Vector2(foot.x + 3.0, foot.y - 1.0), Vector2(foot.x + 3.0, foot.y + 0.9), Color(accent2.r, accent2.g, accent2.b, 0.8), 1.0, false)

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette, "accent")
	var raw_glow := UITheme.col(palette, "accent2")
	# Keep the robot's glow clean: acid-green/yellow accents are pulled toward
	# luminous cyan-white so the hero never reads as a green blob in W4.
	if raw_glow.g > raw_glow.r * 1.05 and raw_glow.g > raw_glow.b * 1.05 and raw_glow.r < 0.85:
		raw_glow = raw_glow.lerp(Color("#8ee8ff"), 0.62)
	var glow_col := raw_glow.lerp(Color("#ffffff"), 0.18)
	var accent2 := glow_col
	var core_col := accent
	if core_col.g > core_col.r * 1.15 and core_col.g > core_col.b * 1.15:
		core_col = glow_col
	var glow_on := GameState.fx_glow_enabled()

	# --- dust trail drawn in unrotated local/world space ---
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in range(_trail.size()):
		var p := to_local(_trail[i])
		var a := 0.25 * float(i + 1) / float(maxi(1, _trail.size()))
		draw_circle(p, 2.0, Color(accent2.r, accent2.g, accent2.b, a))

	# --- FX particles (dust motes, gravity impulse, damage sparks) ---
	for part in _particles:
		var plife := float(part["life"])
		var pmax := maxf(0.01, float(part["max_life"]))
		var pk := clampf(plife / pmax, 0.0, 1.0)
		var pc: Color = part["color"]
		var pp: Vector2 = to_local(part["p"] as Vector2)
		var pv: Vector2 = part["v"]
		var psz := float(part["size"])
		match str(part["kind"]):
			"spark":
				var tail := pp - pv.normalized() * minf(pv.length() * 0.035, 6.0)
				draw_line(tail, pp, Color(pc.r, pc.g, pc.b, pc.a * pk), maxf(1.0, psz * 1.15), false)
				draw_circle(pp, maxf(0.6, psz * 0.62), Color(pc.r, pc.g, pc.b, minf(1.0, pk * 1.25)))
			"dust":
				draw_circle(pp, psz * (1.25 - 0.35 * pk), Color(pc.r, pc.g, pc.b, pc.a * pk * 0.72))
			"star":
				var sa := pc.a * pk
				var sr := psz * (0.8 + 0.4 * pk)
				draw_line(pp + Vector2(-sr * 1.8, 0), pp + Vector2(sr * 1.8, 0), Color(pc.r, pc.g, pc.b, sa), 1.2, false)
				draw_line(pp + Vector2(0, -sr * 1.8), pp + Vector2(0, sr * 1.8), Color(pc.r, pc.g, pc.b, sa), 1.2, false)
				draw_circle(pp, sr * 0.55, Color(1, 1, 1, sa * 0.9))
			_:
				draw_circle(pp, psz * pk, Color(pc.r, pc.g, pc.b, pc.a * pk))

	# blink while invulnerable
	if invuln > 0.0 and int(invuln * 14.0) % 2 == 0 and state != "hurt":
		return

	# --- subtle gravity shift cue (world-space, drawn before body transform) ---
	# Short thin trace lines + small chevron along the new gravity vector only.
	if _gravity_fx > 0.0:
		var fxk := 1.0 - clampf(_gravity_fx / GRAVITY_FX_TIME, 0.0, 1.0)
		var fxa := (1.0 - fxk) * 0.40
		if fxa > 0.005:
			var gd := _gravity_fx_dir
			if gd.length_squared() < 0.01:
				gd = Vector2(0, 1)
			gd = gd.normalized()
			var perp := Vector2(-gd.y, gd.x)
			# three tiny parallel trace dashes trailing from the robot
			for i in range(3):
				var off := (float(i) - 1.0) * 4.6
				var base := perp * off
				var p0 := base + gd * (9.0 + fxk * 8.0)
				var p1 := base + gd * (17.0 + fxk * 14.0)
				draw_line(p0, p1, Color(accent2.r, accent2.g, accent2.b, fxa * 0.85), 1.5, false)
			# small chevron pointing in the new gravity direction
			var tip := gd * (27.0 + fxk * 8.0)
			var back := tip - gd * 7.0
			draw_polyline(PackedVector2Array([
				back + perp * 4.2, tip, back - perp * 4.2
			]), Color(accent2.r, accent2.g, accent2.b, fxa), 1.6, false)

	var is_walk := state == "move"
	var is_fall := state == "fall"
	var is_hurt := state == "hurt"
	var is_dead := state == "dead"
	var is_win := state == "win"
	var is_shift := state == "gravity"
	var is_interact := state == "interact"
	var t := anim_time

	# soft ambient halo behind the robot (screen-space circle)
	if glow_on:
		var halo_a := 0.08 + (0.12 if is_win or is_shift else 0.0)
		draw_circle(Vector2(0, 1), 22.0, Color(core_col.r, core_col.g, core_col.b, halo_a))
		draw_circle(Vector2(0, 1), 13.0, Color(accent2.r, accent2.g, accent2.b, 0.07))

	# --- body motion ---
	var bob := 0.0
	if state == "idle":
		bob = sin(t * 2.6) * 0.55
	elif is_walk:
		bob = absf(sin(t * 13.0)) * 0.85 - 0.35
	elif is_win:
		bob = -absf(sin(t * 7.5)) * 3.2
	elif is_shift:
		bob = sin(t * 22.0) * 0.35
	elif is_interact:
		bob = sin(t * 14.0) * 0.35
	elif is_fall:
		bob = sin(t * 8.0) * 0.35
	var shake := Vector2.ZERO
	if is_hurt:
		shake = Vector2(sin(t * 72.0) * 1.25, cos(t * 61.0) * 0.75)

	var turn_scale := 1.0
	if _turn_timer > 0.0:
		var kt := 1.0 - _turn_timer / 0.15
		turn_scale = 0.74 + 0.26 * sin(clampf(kt, 0.0, 1.0) * PI * 0.5)

	var squash := 1.0
	if _land_squash > 0.0:
		squash -= 0.16 * sin((_land_squash / 0.22) * PI)
	if is_dead:
		squash = 0.78
	elif is_shift:
		squash = 0.92 + sin(t * 24.0) * 0.02
	elif is_fall:
		squash = 1.04
	elif is_hurt:
		squash = 0.94
	# No body lean rotation: visual_angle stays an exact multiple of 90 degrees so
	# gravity orientation never reads as an angled/intermediate rotation.
	var transform_origin := Vector2(shake.x, VISUAL_LIFT + shake.y + bob + (FOOT_Y * (1.0 - squash)) * VISUAL_SCALE)
	# tiny settle kick along the new gravity axis (local +Y is down)
	if _grav_kick > 0.0:
		var kk := clampf(_grav_kick / GRAVITY_KICK_TIME, 0.0, 1.0)
		transform_origin.y += sin(kk * PI) * 1.6
	var transform_scale := Vector2(facing * turn_scale * VISUAL_SCALE * (1.0 + (1.0 - squash) * 0.22), squash * VISUAL_SCALE)
	draw_set_transform(transform_origin, visual_angle, transform_scale)

	# --- palette / materials ---
	var dmg_k := clampf(_damage_flash / DAMAGE_FLASH_TIME, 0.0, 1.0) if _damage_flash > 0.0 else 0.0
	# White / grey / dark mechanical shell with world-tinted neon accents.
	var metal_dark := Color(0.16, 0.18, 0.26).lerp(glow_col, 0.05)
	var metal_mid := Color(0.40, 0.44, 0.54).lerp(glow_col, 0.06)
	var metal_light := Color(0.70, 0.74, 0.82).lerp(glow_col, 0.06)
	var metal_hi := Color(0.90, 0.93, 0.97).lerp(glow_col, 0.05)
	var outline := Color(0.055, 0.075, 0.16, 0.95)
	var visor := Color(0.035, 0.04, 0.09)
	var joint := Color(0.26, 0.29, 0.38)
	var eye_col := glow_col.lerp(Color("#f6ecff"), 0.42)
	if is_hurt or is_dead:
		eye_col = Color("#ff5c8a")
	elif is_win:
		eye_col = Color("#7dffcb")
	elif _danger > 0.02 and not is_shift:
		eye_col = eye_col.lerp(Color("#ffc266"), 0.66 * _danger)
	if dmg_k > 0.0:
		var flash_c := Color(1.0, 0.62, 0.70)
		metal_dark = metal_dark.lerp(flash_c, 0.26 * dmg_k)
		metal_mid = metal_mid.lerp(flash_c, 0.34 * dmg_k)
		metal_light = metal_light.lerp(flash_c, 0.42 * dmg_k)
		metal_hi = metal_hi.lerp(Color(1, 1, 1), 0.35 * dmg_k)
		outline = outline.lerp(Color(1.0, 0.80, 0.84), 0.55 * dmg_k)
		eye_col = Color("#ff8aa0")

	# ground contact shadow / glow (local down is +Y after gravity rotation)
	if not is_fall:
		var shadow_c := Vector2(0, FOOT_Y)
		var shadow_r := Vector2(11.0, 2.2)
		_draw_ellipse(shadow_c, shadow_r, Color(0.0, 0.0, 0.0, 0.32))
		if glow_on:
			_draw_ellipse(shadow_c, Vector2(9.5, 1.4), Color(accent2.r, accent2.g, accent2.b, 0.14))

	# landing dust puffs
	if _land_squash > 0.0:
		var lk := 1.0 - _land_squash / 0.22
		for side in [-1.0, 1.0]:
			var px: float = float(side) * (7.0 + lk * 8.0)
			draw_circle(Vector2(px, FOOT_Y - 1.0), 1.4, Color(accent2.r, accent2.g, accent2.b, (1.0 - lk) * 0.42))

	# --- magnetic surface clamps ("cling") pulse under the boots when grounded ---
	var grounded := is_on_floor() and not is_fall and not is_dead and not is_win
	if grounded and gravity != null and gravity.transitioning:
		grounded = false
	if grounded:
		var cling_p := 0.5 + 0.5 * sin(t * 3.6)
		for side in [-1.0, 1.0]:
			var csf: float = float(side)
			var fx := csf * 5.2
			var fa := 0.30 + 0.34 * cling_p
			draw_circle(Vector2(fx, FOOT_Y + 0.5), 3.4,
				Color(accent2.r, accent2.g, accent2.b, 0.08 + 0.10 * cling_p))
			draw_line(Vector2(fx - 3.4, FOOT_Y + 0.9), Vector2(fx - 1.0, FOOT_Y + 0.9),
				Color(accent2.r, accent2.g, accent2.b, fa), 1.3, false)
			draw_line(Vector2(fx + 1.0, FOOT_Y + 0.9), Vector2(fx + 3.4, FOOT_Y + 0.9),
				Color(accent2.r, accent2.g, accent2.b, fa), 1.3, false)
			var pulse_w := 1.6 + 4.0 * cling_p
			draw_line(Vector2(fx - pulse_w, FOOT_Y + 1.9), Vector2(fx + pulse_w, FOOT_Y + 1.9),
				Color(accent2.r, accent2.g, accent2.b, 0.10 + 0.18 * (1.0 - cling_p)), 1.3, false)

	# --- limb animation parameters ---
	var phase := t * 13.0
	var swing := sin(phase)
	var leg_lift_a := 0.0
	var leg_lift_b := 0.0
	var leg_dx_a := 0.0
	var leg_dx_b := 0.0
	if is_walk:
		leg_dx_a = swing * 2.3
		leg_dx_b = -swing * 2.3
		leg_lift_a = maxf(0.0, swing) * 1.7
		leg_lift_b = maxf(0.0, -swing) * 1.7
	elif is_fall:
		leg_dx_a = -1.4
		leg_dx_b = 1.4
		leg_lift_a = 0.8
		leg_lift_b = 0.8
	elif is_win:
		leg_dx_a = sin(t * 14.0) * 1.4
		leg_dx_b = -sin(t * 14.0) * 1.4
		leg_lift_a = absf(sin(t * 14.0)) * 1.2
	elif is_shift:
		leg_dx_a = -0.8
		leg_dx_b = 0.8
		leg_lift_a = 0.5
		leg_lift_b = 0.5

	var arm_swing := 0.0
	if is_walk:
		arm_swing = -swing * 1.9
	elif is_fall:
		arm_swing = 1.2
	elif is_win:
		arm_swing = sin(t * 14.0) * 1.2
	if is_dead:
		arm_swing = 0.0

	# --- backpack (behind torso) ---
	_draw_chamfer_rect(Vector2(-9.6, 1.8), Vector2(5.4, 8.8), 1.2, metal_dark, outline, 0.9)
	draw_line(Vector2(-11.4, -1.6), Vector2(-11.4, 4.8), Color(accent.r, accent.g, accent.b, 0.75), 1.2, false)
	draw_circle(Vector2(-9.6, 4.6), 1.0, accent2)

	# --- back arm ---
	var back_arm_claw := 0.0
	var back_hand := Vector2(-11.0, 7.2 + arm_swing * 0.55)
	if is_fall:
		back_hand = Vector2(-12.8, 2.0)
	elif is_win:
		back_hand = Vector2(-12.0, 4.0)
	elif is_shift:
		back_hand = Vector2(-10.4, 4.6)
	_draw_limb(Vector2(-8.8, 0.6), Vector2(-10.2, 4.0), back_hand, outline.darkened(0.25), metal_mid.darkened(0.18), joint.darkened(0.15), accent2, false, back_arm_claw)

	# --- back leg ---
	_draw_leg(
		Vector2(-4.8, 6.0),
		Vector2(-4.8 + leg_dx_b * 0.55, 9.2 - leg_lift_b * 0.6),
		Vector2(-4.8 + leg_dx_b, 11.4 - leg_lift_b),
		outline.darkened(0.25), metal_dark, metal_light, joint, accent2, true)

	# --- torso ---
	_draw_chamfer_rect(Vector2(0, 2.0), Vector2(16.0, 9.6), 2.1, metal_light, outline, 1.2)
	# upper torso highlight bevel
	draw_line(Vector2(-6.6, -2.0), Vector2(5.0, -2.0), Color(1, 1, 1, 0.32), 1.1, false)
	draw_line(Vector2(6.4, -1.4), Vector2(6.4, 4.8), Color(1, 1, 1, 0.14), 1.0, false)
	# chest inset panel
	_draw_chamfer_rect(Vector2(0, 2.2), Vector2(11.6, 6.2), 1.4, metal_dark, Color(accent.r, accent.g, accent.b, 0.45), 0.9)
	# panel seams
	draw_line(Vector2(-4.6, -2.0), Vector2(-4.6, 5.8), Color(0.05, 0.05, 0.16, 0.55), 1.0, false)
	draw_line(Vector2(4.2, -1.6), Vector2(4.2, 5.8), Color(0.05, 0.05, 0.16, 0.55), 1.0, false)
	# chest core (diamond)
	var core_pulse := 0.72 + 0.28 * sin(t * 4.2)
	if is_interact:
		core_pulse = 1.0
	if is_dead:
		core_pulse = 0.18
	var core_c := Vector2(0, 1.9)
	if glow_on:
		draw_circle(core_c, 5.0, Color(core_col.r, core_col.g, core_col.b, 0.18 * core_pulse))
	var core_pts := PackedVector2Array([
		core_c + Vector2(0, -3.2), core_c + Vector2(2.7, 0),
		core_c + Vector2(0, 3.2), core_c + Vector2(-2.7, 0),
	])
	draw_colored_polygon(core_pts, Color(core_col.r, core_col.g, core_col.b, core_pulse))
	var core_in := PackedVector2Array([
		core_c + Vector2(0, -1.7), core_c + Vector2(1.35, 0),
		core_c + Vector2(0, 1.7), core_c + Vector2(-1.35, 0),
	])
	draw_colored_polygon(core_in, Color(1, 1, 1, 0.72 * core_pulse))
	if is_hurt or is_dead:
		# crack sparks on damaged torso
		draw_line(Vector2(-6, 0), Vector2(-2, 2), Color("#ff5c8a"), 1.0, false)
		draw_line(Vector2(5, 4), Vector2(2, 3), Color("#ff5c8a"), 1.0, false)

	# hip belt
	draw_rect(Rect2(-7.4, 6.1, 14.8, 1.6), Color(0.08, 0.07, 0.22, 0.85), true)
	draw_circle(Vector2(-5.2, 6.9), 1.2, joint)
	draw_circle(Vector2(5.2, 6.9), 1.2, joint)

	# shoulders
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		_draw_chamfer_rect(Vector2(sf * 9.6, 0.1), Vector2(4.6, 5.0), 1.1, metal_light, outline, 0.9)
		draw_circle(Vector2(sf * 9.6, 0.1), 1.2, accent2 if sf > 0.0 else joint)

	# --- front leg ---
	_draw_leg(
		Vector2(4.4, 6.0),
		Vector2(4.4 + leg_dx_a * 0.55, 9.2 - leg_lift_a * 0.6),
		Vector2(4.4 + leg_dx_a, 11.4 - leg_lift_a),
		outline, metal_dark, metal_light, joint, accent2, false)

	# --- neck ---
	draw_rect(Rect2(-2.8, -4.0, 5.6, 2.0), metal_dark, true)
	draw_line(Vector2(-2.8, -2.6), Vector2(2.8, -2.6), Color(accent.r, accent.g, accent.b, 0.5), 0.9, false)

	# --- head ---
	var head_off := Vector2(0, HEAD_Y)
	if is_interact:
		head_off.y += sin(t * 26.0) * 0.7 - 0.5
	elif is_shift:
		head_off.y += 0.4
	elif is_fall:
		head_off.y -= 0.4
	elif is_dead:
		head_off.y += 0.8
	if is_hurt:
		head_off.x += sin(t * 50.0) * 0.5
	# round side sensors (signature ears from refs)
	for side in [-1.0, 1.0]:
		var esf: float = float(side)
		var ear := head_off + Vector2(esf * 11.3, 0.2)
		draw_circle(ear, 3.1, outline.darkened(0.15))
		draw_circle(ear, 2.5, metal_dark)
		draw_arc(ear, 1.6, 0.0, TAU, 14, Color(accent2.r, accent2.g, accent2.b, 0.85 if not is_dead else 0.2), 1.1, false)
		if glow_on and not is_dead:
			draw_circle(ear, 1.0, Color(accent2.r, accent2.g, accent2.b, 0.85))
	# antenna
	var ant_sway := sin(t * 5.0) * 0.35
	var ant_base := head_off + Vector2(5.2, -5.7)
	var ant_tip := head_off + Vector2(6.6 + ant_sway, -7.1)
	draw_line(ant_base, ant_tip, outline.darkened(0.2), 2.3, false)
	draw_line(ant_base, ant_tip, metal_hi, 1.3, false)
	if glow_on and not is_dead:
		draw_circle(ant_tip, 3.0, Color(accent2.r, accent2.g, accent2.b, 0.20))
	draw_circle(ant_tip, 1.35, accent2 if not is_dead else Color(0.3, 0.25, 0.4))
	# head shell
	_draw_chamfer_rect(head_off, Vector2(20.0, 12.2), 2.3, metal_hi, outline, 1.2)
	# top ridge highlight + brow bevel
	draw_line(head_off + Vector2(-6.8, -5.2), head_off + Vector2(5.6, -5.2), Color(1, 1, 1, 0.36), 1.1, false)
	draw_line(head_off + Vector2(-8.0, -3.4), head_off + Vector2(-8.0, 3.0), Color(1, 1, 1, 0.14), 1.0, false)
	# face visor
	_draw_chamfer_rect(head_off + Vector2(0, 0.1), Vector2(15.4, 8.2), 1.6, visor, Color(accent.r, accent.g, accent.b, 0.5), 0.9)
	# visor inner scanline
	draw_line(head_off + Vector2(-6.4, 3.0), head_off + Vector2(6.4, 3.0), Color(accent.r, accent.g, accent.b, 0.16), 0.8, false)
	if _danger > 0.02 and not is_dead and not is_win:
		# proximity warning: visor warms toward hazard amber with a scanning underline
		var dk := clampf(_danger, 0.0, 1.0)
		var warn := Color("#ffb257")
		draw_rect(Rect2(head_off + Vector2(-7.2, -3.8), Vector2(14.4, 7.4)), Color(warn.r, warn.g, warn.b, 0.10 * dk), true)
		var scan_x := -6.2 + fposmod(t * 1.8, 1.0) * 12.4
		draw_line(head_off + Vector2(scan_x - 2.2, 3.4), head_off + Vector2(scan_x + 2.2, 3.4), Color(warn.r, warn.g, warn.b, 0.75 * dk), 1.1, false)
		# twin brow ticks above the visor
		draw_line(head_off + Vector2(-8.0, -5.2), head_off + Vector2(-5.6, -4.4), Color(warn.r, warn.g, warn.b, 0.78 * dk), 1.3, false)
		draw_line(head_off + Vector2(8.0, -5.2), head_off + Vector2(5.6, -4.4), Color(warn.r, warn.g, warn.b, 0.78 * dk), 1.3, false)

	# --- eyes / emotions ---
	var eye_glow := 0.22 if glow_on else 0.0
	if is_dead:
		for side in [-1.0, 1.0]:
			var esf1: float = float(side)
			var ec := head_off + Vector2(esf1 * 3.4, 0.0)
			draw_line(ec + Vector2(-2.2, -2.4), ec + Vector2(2.2, 2.4), Color(0.45, 0.4, 0.55, 0.8), 1.7, false)
			draw_line(ec + Vector2(-2.2, 2.4), ec + Vector2(2.2, -2.4), Color(0.45, 0.4, 0.55, 0.8), 1.7, false)
	elif is_hurt:
		for side in [-1.0, 1.0]:
			var esf2: float = float(side)
			var ec2 := head_off + Vector2(esf2 * 3.4, 0.0)
			if glow_on:
				draw_circle(ec2, 4.2, Color(1.0, 0.3, 0.45, 0.22))
			draw_line(ec2 + Vector2(-2.4, -2.6), ec2 + Vector2(2.4, 2.6), eye_col, 2.0, false)
			draw_line(ec2 + Vector2(-2.4, 2.6), ec2 + Vector2(2.4, -2.6), eye_col, 2.0, false)
	elif is_win:
		for side in [-1.0, 1.0]:
			var esf3: float = float(side)
			var ec3 := head_off + Vector2(esf3 * 3.5, 0.4)
			if glow_on:
				draw_circle(ec3, 4.6, Color(accent2.r, accent2.g, accent2.b, 0.22))
			draw_polyline(PackedVector2Array([
				ec3 + Vector2(-2.8, 1.6), ec3 + Vector2(0.0, -2.0), ec3 + Vector2(2.8, 1.6)
			]), eye_col, 2.1, false)
	elif is_shift:
		# narrow determined eyes
		for side in [-1.0, 1.0]:
			var esf4: float = float(side)
			var ec4 := head_off + Vector2(esf4 * 3.4, 0.0)
			if glow_on:
				draw_circle(ec4, 3.8, Color(accent2.r, accent2.g, accent2.b, eye_glow))
			draw_rect(Rect2(ec4 + Vector2(-1.8, -1.5), Vector2(3.6, 3.0)), eye_col, true)
	else:
		var blink_k := 1.0
		if _blink_left > 0.0:
			blink_k = 0.16
		elif _danger > 0.02 and not is_win:
			blink_k = 1.0 - 0.32 * clampf(_danger, 0.0, 1.0)
		var eye_h := 6.0 * blink_k
		var eye_y := -3.0 + (6.0 - eye_h) * 0.5
		var look_x := 0.45 if state == "idle" or is_walk or is_fall else 0.2
		for side in [-1.0, 1.0]:
			var esf5: float = float(side)
			var ex: float = esf5 * 3.4 + look_x - 1.5
			var er := Rect2(head_off + Vector2(ex, eye_y), Vector2(3.0, eye_h))
			if glow_on:
				draw_circle(er.position + er.size * 0.5, 4.4, Color(accent2.r, accent2.g, accent2.b, eye_glow))
			draw_rect(er, eye_col, true)
			if eye_h > 3.0:
				draw_rect(Rect2(er.position + Vector2(0.7, 0.4), Vector2(1.2, eye_h - 0.8)), Color(1, 1, 1, 0.82), true)

	# --- front arm (in front of torso) ---
	var front_hand := Vector2(11.2, 7.2 - arm_swing * 0.55)
	var front_elbow := Vector2(10.2, 4.0)
	var front_claw := 0.0
	if is_fall:
		front_hand = Vector2(13.2, 1.8)
		front_elbow = Vector2(10.6, 3.6)
	elif is_win:
		front_hand = Vector2(12.8, -3.4 + sin(t * 12.0) * 1.4)
		front_elbow = Vector2(11.4, 2.0)
		front_claw = 0.6
	elif is_interact:
		front_hand = Vector2(13.4, 3.2 + sin(t * 18.0) * 0.8)
		front_elbow = Vector2(11.2, 3.6)
		front_claw = 0.8
	elif is_shift:
		front_hand = Vector2(11.0, 4.8)
		front_elbow = Vector2(10.0, 3.2)
	elif is_dead:
		front_hand = Vector2(11.4, 9.0)
		front_elbow = Vector2(10.4, 5.0)
	_draw_limb(Vector2(9.0, 0.6), front_elbow, front_hand, outline, metal_mid, joint, accent2, glow_on, front_claw)

	# --- state effects ---
	if is_win:
		for i in range(5):
			var a := t * 2.6 + TAU * float(i) / 5.0
			var sp := Vector2(cos(a), sin(a)) * (17.0 + sin(t * 7.0 + i) * 2.0)
			var sc := accent2 if i % 2 == 0 else accent
			draw_line(sp, sp * 1.18, Color(sc.r, sc.g, sc.b, 0.75), 1.4, false)
			draw_circle(sp, 1.3, Color(sc.r, sc.g, sc.b, 0.9))
	if is_hurt:
		for i in range(4):
			var sa := t * 9.0 + float(i) * 1.6
			var p0 := Vector2(cos(sa), sin(sa)) * 13.0
			var p1 := p0 + Vector2(cos(sa), sin(sa)) * 4.0
			draw_line(p0, p1, Color(1.0, 0.45, 0.6, 0.75), 1.2, false)
	if dmg_k > 0.0:
		draw_circle(Vector2(0, 1), 20.0, Color(1.0, 0.38, 0.5, 0.16 * dmg_k))
		draw_arc(Vector2(0, 1), 17.0 + (1.0 - dmg_k) * 4.0, 0.0, TAU, 26, Color(1.0, 0.56, 0.66, 0.58 * dmg_k), 2.0, false)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
