class_name Robot
extends CharacterBody2D
## Service robot "07": white / black / grey segmented armour, dark visor with two cyan
## vertical eyes, twin antennas, round ear sensors, glowing diamond core, and a flowing
## white scarf/cape. Surface walking, 4-direction gravity adaptation, procedural animation.
##
## Visual footprint stays inside one 36px tile (about 0.85 of a tile tall).
## Collision is 24x26 so a one-tile gap is always passable.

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
const FOOT_Y := 13.0
const HEAD_Y := -9.6
const GRAVITY_FX_TIME := 0.26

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
var _look := 0.0
var _step_timer := 0.0
var _step_side := 1.0
var _scarf_phase := 0.0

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
	_blink_timer = randf_range(1.8, 3.4)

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
	velocity = Vector2.ZERO
	_gravity_fx = GRAVITY_FX_TIME
	_land_squash = 0.0
	_set_state("gravity")

func _on_gravity_changed(dir: Vector2) -> void:
	up_direction = -dir
	visual_angle = atan2(-dir.x, dir.y)
	_gravity_fx_dir = dir
	velocity = Vector2.ZERO
	_was_on_floor = false
	_gravity_fx = GRAVITY_FX_TIME
	_land_squash = 0.0
	if not dead:
		_state_timer = 0.26
		_set_state("gravity")
		gravity_state_flash()

func _on_gravity_finished() -> void:
	if dead:
		return
	if gravity != null:
		up_direction = gravity.up_vector()
		visual_angle = gravity.visual_angle()
	if state == "gravity":
		if is_on_floor():
			_land_squash = 0.10
			_set_state("idle")
		else:
			_set_state("fall")

func gravity_state_flash() -> void:
	_state_timer = 0.28
	Audio.play_sfx("sfx_gravity", 0.96 + randf() * 0.08)
	GameState.vibrate(22)

func _physics_process(delta: float) -> void:
	anim_time += delta
	_scarf_phase += delta
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
	if _turn_timer > 0.0:
		_turn_timer = maxf(0.0, _turn_timer - delta)
	if _land_squash > 0.0:
		_land_squash = maxf(0.0, _land_squash - delta)
	if _gravity_fx > 0.0:
		_gravity_fx = maxf(0.0, _gravity_fx - delta)
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.2, 4.8)
		_blink_left = 0.11
	if _blink_left > 0.0:
		_blink_left = maxf(0.0, _blink_left - delta)
	if _state_timer > 0.0:
		_state_timer -= delta
		if _state_timer <= 0.0 and state in ["hurt", "gravity", "interact"]:
			_set_state("idle")
	if dead:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		queue_redraw()
		return
	if gravity == null:
		queue_redraw()
		return
	var g := gravity.gravity_vector()
	up_direction = -g
	var want_axis := 0.0
	if input_enabled and not gravity.transitioning and state != "win" and state != "hurt":
		want_axis = clampf(move_axis, -1.0, 1.0)
	var tangent := gravity.tangent_right()
	if want_axis != 0.0 and not gravity.transitioning:
		var new_facing := signf(want_axis)
		if new_facing != facing:
			facing = new_facing
			_turn_timer = 0.15
	# Discrete orientation: snap to one of the four axis angles.
	visual_angle = atan2(-g.x, g.y)
	if is_on_floor() and not gravity.transitioning:
		var tv := tangent.dot(velocity)
		if want_axis != 0.0:
			tv = move_toward(tv, want_axis * SPEED, ACCEL * delta)
		else:
			tv = move_toward(tv, 0.0, FRICTION * delta)
		var n := -g
		velocity = tangent * tv + n * (-8.0)
		if state != "hurt" and state != "gravity" and state != "win" and state != "interact":
			_set_state("move" if absf(want_axis) > 0.05 else "idle")
		if absf(want_axis) > 0.05:
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = 0.27
				_step_side = -_step_side
				Audio.play_sfx("sfx_step", 0.94 + (0.06 if _step_side > 0.0 else 0.0))
			if randf() < delta * 6.0:
				_trail.append(global_position + g * 12.0 + tangent * (-facing * 6.0))
				if _trail.size() > 8:
					_trail.pop_front()
		else:
			_step_timer = 0.0
	else:
		velocity += g * FALL_GRAVITY * delta
		if want_axis != 0.0:
			var tv2 := tangent.dot(velocity)
			tv2 = move_toward(tv2, want_axis * SPEED * AIR_CONTROL, ACCEL * AIR_CONTROL * delta)
			velocity = tangent * tv2 + g * g.dot(velocity)
		if velocity.length() > MAX_FALL:
			velocity = velocity.normalized() * MAX_FALL
		if state != "hurt" and state != "gravity" and state != "win" and state != "interact":
			_set_state("fall")
	move_and_slide()
	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		var impact := velocity.length()
		if state == "fall":
			if impact > 5.0:
				Audio.play_sfx("sfx_robot", 1.1)
			landed.emit()
			_land_squash = 0.22 if impact > 120.0 else 0.14
			if _state_timer <= 0.0:
				_set_state("idle")
	_was_on_floor = now_floor
	_look = lerpf(_look, clampf(want_axis, -1.0, 1.0), clampf(delta * 7.0, 0.0, 1.0))
	for i in range(_trail.size() - 1, -1, -1):
		_trail[i] = _trail[i].move_toward(_trail[i] + g * -6.0, delta * 20.0)
		if i > 0 and _trail[i].distance_to(_trail[i - 1]) < 1.0:
			_trail.remove_at(i)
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
	Audio.play_sfx("sfx_win")

func interact_flash() -> void:
	_state_timer = 0.3
	_set_state("interact")
	Audio.play_sfx("sfx_robot", 1.2)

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
		draw_polyline(closed, border, bw, true)

func _draw_poly(pts: PackedVector2Array, fill: Color, border: Color, bw := 1.0) -> void:
	draw_colored_polygon(pts, fill)
	if bw > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, border, bw, true)

func _draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, fill)

func _draw_07(origin: Vector2, col: Color, s: float) -> void:
	# Crisp tiny vector "07" for the shoulder pauldron.
	var w := 2.4 * s
	var h := 3.6 * s
	# zero
	draw_polyline(PackedVector2Array([
		origin + Vector2(0, 0.5 * s), origin + Vector2(0.7 * s, 0),
		origin + Vector2(w - 0.7 * s, 0), origin + Vector2(w, 0.6 * s),
		origin + Vector2(w, h - 0.6 * s), origin + Vector2(w - 0.7 * s, h),
		origin + Vector2(0.7 * s, h), origin + Vector2(0, h - 0.6 * s),
		origin + Vector2(0, 0.5 * s)
	]), col, 0.95, true)
	# seven
	var ox := origin.x + w + 1.0 * s
	draw_polyline(PackedVector2Array([
		Vector2(ox, origin.y), Vector2(ox + w, origin.y),
		Vector2(ox + 0.9 * s, origin.y + h)
	]), col, 0.95, true)

func _draw_limb(from: Vector2, elbow: Vector2, hand: Vector2, edge_col: Color, metal: Color, joint: Color, accent2: Color, glow: bool, claw_open := 0.0) -> void:
	# dark under-stroke gives a readable silhouette on any world palette
	draw_line(from, elbow, edge_col, 5.2, true)
	draw_line(elbow, hand, edge_col, 4.6, true)
	draw_line(from, elbow, metal, 3.2, true)
	draw_line(elbow, hand, metal, 2.7, true)
	# white armour cuffs on upper arm and forearm
	var ue := (elbow - hand).normalized()
	draw_line(elbow + ue * 1.4, elbow + ue * 4.0, Color(0.86, 0.89, 0.94, 0.95), 2.2, true)
	draw_circle(elbow, 2.2, edge_col)
	draw_circle(elbow, 1.5, joint)
	draw_circle(elbow, 0.7, accent2.darkened(0.10))
	draw_circle(hand, 2.5, edge_col)
	draw_circle(hand, 1.9, joint)
	draw_circle(hand, 0.85, accent2)
	var dir := (hand - elbow).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(0, 1)
	var side := Vector2(-dir.y, dir.x)
	var prong := 3.0 + claw_open
	draw_line(hand, hand + dir * prong + side * 1.5, edge_col, 2.0, true)
	draw_line(hand, hand + dir * prong - side * 1.5, edge_col, 2.0, true)
	draw_line(hand, hand + dir * prong + side * 1.5, metal.lightened(0.15), 1.0, true)
	draw_line(hand, hand + dir * prong - side * 1.5, metal.lightened(0.15), 1.0, true)
	if glow:
		draw_circle(hand, 3.4, Color(accent2.r, accent2.g, accent2.b, 0.13))

func _draw_leg(hip: Vector2, knee: Vector2, foot: Vector2, edge_col: Color, dark: Color, white: Color, joint: Color, accent2: Color, is_back: bool, glow_on: bool) -> void:
	var armour := white if not is_back else white.darkened(0.16)
	var shade := dark if not is_back else dark.darkened(0.12)
	# thigh (dark inner + white front panel)
	draw_line(hip, knee, edge_col, 5.4, true)
	draw_line(hip, knee, shade, 3.8, true)
	var thigh_dir := (knee - hip).normalized()
	var thigh_perp := Vector2(-thigh_dir.y, thigh_dir.x)
	var thigh_panel := PackedVector2Array([
		hip + thigh_perp * 2.6 - thigh_dir * 0.2,
		hip - thigh_perp * 2.0 - thigh_dir * 0.2,
		knee - thigh_perp * 1.8 + thigh_dir * 1.6,
		knee + thigh_perp * 2.2 + thigh_dir * 1.6,
	])
	_draw_poly(thigh_panel, armour, edge_col, 0.85)
	# shin white greave
	var shin_end := foot + Vector2(0, -1.5)
	draw_line(knee, shin_end, edge_col, 5.8, true)
	draw_line(knee, shin_end, shade, 4.0, true)
	var shin_dir := (shin_end - knee).normalized()
	var shin_perp := Vector2(-shin_dir.y, shin_dir.x)
	var greave := PackedVector2Array([
		knee + shin_perp * 2.8 + shin_dir * 0.8,
		knee - shin_perp * 2.5 + shin_dir * 0.8,
		shin_end - shin_perp * 1.9 - shin_dir * 0.8,
		shin_end + shin_perp * 2.0 - shin_dir * 0.8,
	])
	_draw_poly(greave, armour, edge_col, 0.85)
	# knee joint
	draw_circle(knee, 2.5, edge_col)
	draw_circle(knee, 1.7, joint)
	draw_circle(knee, 0.75, accent2 if glow_on else accent2.darkened(0.25))
	# cyan shin strip
	draw_line(knee + shin_dir * 3.4 + shin_perp * 0.6, shin_end - shin_dir * 2.0 + shin_perp * 0.4, Color(accent2.r, accent2.g, accent2.b, 0.85 if not is_back else 0.35), 0.9, true)
	# big white boot with cyan stripe
	var boot := PackedVector2Array([
		foot + Vector2(-3.6, -2.9), foot + Vector2(3.4, -2.9),
		foot + Vector2(5.4, -1.2), foot + Vector2(5.4, 1.3),
		foot + Vector2(3.6, 2.4), foot + Vector2(-3.8, 2.4),
		foot + Vector2(-4.2, 0.2),
	])
	draw_colored_polygon(PackedVector2Array([
		p0(boot, 0) + Vector2(-0.5, 0.4), p0(boot, 1) + Vector2(0.6, 0.4),
		p0(boot, 2) + Vector2(0.5, 0.7), p0(boot, 3) + Vector2(0.2, 0.8),
		p0(boot, 4) + Vector2(0.2, 0.7), p0(boot, 5) + Vector2(-0.2, 0.7),
	]), edge_col)
	_draw_poly(boot, white if not is_back else white.darkened(0.14), edge_col, 0.9)
	draw_line(foot + Vector2(-2.6, -2.2), foot + Vector2(2.8, -2.2), Color(1, 1, 1, 0.45 if not is_back else 0.18), 0.9, true)
	draw_line(foot + Vector2(0.8, -1.7), foot + Vector2(2.6, -1.7), Color(accent2.r, accent2.g, accent2.b, 0.95 if not is_back else 0.35), 1.2, true)
	draw_line(foot + Vector2(-3.6, 1.4), foot + Vector2(3.8, 1.4), Color(0.08, 0.09, 0.13, 0.55), 1.0, true)

func p0(pts: PackedVector2Array, idx: int) -> Vector2:
	return pts[idx]

func _scarf_poly(start: Vector2, flow: Vector2, length: float, width0: float, width1: float, wave: float, phase: float, lift: float) -> PackedVector2Array:
	var dir := flow.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(-1, 0)
	var perp := Vector2(-dir.y, dir.x)
	var segs := 9
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	for i in range(segs + 1):
		var k := float(i) / float(segs)
		var wav := sin(phase - k * 5.4) * wave * k
		var center := start + dir * (length * k) + perp * wav
		center.y -= sin(k * PI) * lift
		var hw := lerpf(width0, width1, k) * (0.75 + 0.25 * sin(k * PI))
		left_pts.append(center + perp * hw)
		right_pts.append(center - perp * hw)
	var poly := PackedVector2Array()
	for p in left_pts:
		poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly.append(right_pts[i])
	# tattered tip: notch the last point
	var tail_c := (left_pts[segs] + right_pts[segs]) * 0.5
	poly.append(tail_c - dir * 1.8)
	return poly

func _draw_scarf(neck: Vector2, state_name: String, cloth: Color, shade: Color, accent: Color, glow_on: bool, bob: float) -> void:
	var flow := Vector2(-0.92, 0.12)
	var length := 17.0
	var wave := 1.5
	var lift := 0.5
	if state_name == "fall":
		flow = Vector2(-0.30, -1.0)
		length = 19.5
		wave = 2.0
		lift = 0.0
	elif state_name == "gravity":
		flow = Vector2(-0.62, -0.78)
		length = 18.5
		wave = 2.4
		lift = 0.0
	elif state_name == "win":
		flow = Vector2(-0.86, 0.30)
		length = 17.0
		wave = 2.2
		lift = 1.0
	elif state_name == "hurt":
		flow = Vector2(-0.52, 0.64)
		length = 15.5
		wave = 2.6
		lift = 0.0
	elif state_name == "interact":
		flow = Vector2(-0.9, 0.18)
		length = 16.5
		wave = 1.8
	elif state_name == "move":
		flow = Vector2(-1.0, 0.02)
		length = 17.5
		wave = 1.9
	# second, shorter tail for volume
	var phase2 := _scarf_phase * 6.2 + 1.7
	var tail_b := _scarf_poly(neck + Vector2(-1.4, 0.4 - bob * 0.3), (flow + Vector2(-0.15, 0.30)).normalized(), length * 0.72, 1.9, 0.45, wave * 0.85, phase2 + 1.0, lift * 0.5)
	draw_colored_polygon(tail_b, Color(shade.r, shade.g, shade.b, 0.94))
	draw_polyline(PackedVector2Array([tail_b[0], tail_b[1], tail_b[2], tail_b[3], tail_b[4], tail_b[5]]), Color(1, 1, 1, 0.35), 0.7, true)
	var tail_a := _scarf_poly(neck, flow, length, 2.3, 0.55, wave, _scarf_phase * 6.2, lift)
	draw_colored_polygon(tail_a, Color(cloth.r, cloth.g, cloth.b, 0.97))
	# soft inner fold
	var fold_start := neck + flow.normalized() * 2.0
	draw_polyline(PackedVector2Array([
		fold_start, neck + flow.normalized() * 8.0 + Vector2(0, 0.8),
		neck + flow.normalized() * 14.0 + Vector2(0, 1.2)
	]), Color(shade.r, shade.g, shade.b, 0.75), 1.0, true)
	draw_polyline(PackedVector2Array([tail_a[0], tail_a[1], tail_a[2], tail_a[3], tail_a[4], tail_a[5], tail_a[6]]), Color(1, 1, 1, 0.45), 0.65, true)
	# scarf collar wrapped around the neck
	var collar := PackedVector2Array([
		neck + Vector2(-4.8, -1.6), neck + Vector2(-1.8, -2.8),
		neck + Vector2(3.6, -2.6), neck + Vector2(5.2, -0.9),
		neck + Vector2(2.8, 1.4), neck + Vector2(-2.4, 1.8),
		neck + Vector2(-5.0, 0.6),
	])
	_draw_poly(collar, cloth, Color(shade.r, shade.g, shade.b, 0.85), 0.9)
	draw_line(neck + Vector2(-3.4, -0.7), neck + Vector2(3.0, -0.5), Color(1, 1, 1, 0.55), 0.8, true)
	draw_line(neck + Vector2(-2.8, 0.6), neck + Vector2(3.4, 0.5), Color(shade.r, shade.g, shade.b, 0.62), 0.8, true)
	# tiny glowing clasp at the scarf knot
	if glow_on:
		draw_circle(neck + Vector2(2.2, -0.6), 2.4, Color(accent.r, accent.g, accent.b, 0.20))

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette, "accent")
	var accent2 := UITheme.col(palette, "accent2")
	var glow_on := bool(GameState.settings.get("glow", true))

	# --- dust trail drawn in unrotated local/world space ---
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in range(_trail.size()):
		var tp := to_local(_trail[i])
		var ta := 0.20 * float(i + 1) / float(maxi(1, _trail.size()))
		draw_circle(tp, 1.8, Color(accent2.r, accent2.g, accent2.b, ta))

	# invulnerability blink
	if invuln > 0.0 and int(invuln * 14.0) % 2 == 0 and state != "hurt":
		return

	# --- subtle gravity shift cue (world-space) ---
	if _gravity_fx > 0.0:
		var fxk := 1.0 - clampf(_gravity_fx / GRAVITY_FX_TIME, 0.0, 1.0)
		var fxa := (1.0 - fxk) * 0.40
		if fxa > 0.005:
			var gd := _gravity_fx_dir
			if gd.length_squared() < 0.01:
				gd = Vector2(0, 1)
			gd = gd.normalized()
			var perp := Vector2(-gd.y, gd.x)
			for i in range(3):
				var off := (float(i) - 1.0) * 4.6
				var base := perp * off
				var p_from := base + gd * (9.0 + fxk * 8.0)
				var p_to := base + gd * (17.0 + fxk * 14.0)
				draw_line(p_from, p_to, Color(accent2.r, accent2.g, accent2.b, fxa * 0.85), 1.5, true)
			var tip := gd * (27.0 + fxk * 8.0)
			var back := tip - gd * 7.0
			draw_polyline(PackedVector2Array([
				back + perp * 4.2, tip, back - perp * 4.2
			]), Color(accent2.r, accent2.g, accent2.b, fxa), 1.6, true)

	var is_walk := state == "move"
	var is_fall := state == "fall"
	var is_hurt := state == "hurt"
	var is_dead := state == "dead"
	var is_win := state == "win"
	var is_shift := state == "gravity"
	var is_interact := state == "interact"
	var t := anim_time

	# soft ambient halo behind the robot
	if glow_on:
		var halo_a := 0.07 + (0.10 if is_win or is_shift else 0.0)
		draw_circle(Vector2(0, 1), 20.0, Color(accent.r, accent.g, accent.b, halo_a))
		draw_circle(Vector2(0, 1), 12.0, Color(accent2.r, accent2.g, accent2.b, 0.06))

	# --- body motion ---
	var bob := 0.0
	if state == "idle":
		bob = sin(t * 2.6) * 0.45
	elif is_walk:
		bob = absf(sin(t * 13.0)) * 0.8 - 0.3
	elif is_win:
		bob = -absf(sin(t * 7.5)) * 3.0
	elif is_shift:
		bob = sin(t * 22.0) * 0.35
	elif is_interact:
		bob = sin(t * 14.0) * 0.35
	elif is_fall:
		bob = sin(t * 8.0) * 0.35
	var shake := Vector2.ZERO
	if is_hurt:
		shake = Vector2(sin(t * 72.0) * 1.25, cos(t * 61.0) * 0.75)
	if is_dead:
		bob = 1.8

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

	var transform_origin := Vector2(shake.x, bob + (FOOT_Y * (1.0 - squash)))
	var transform_scale := Vector2(facing * turn_scale * (1.0 + (1.0 - squash) * 0.22), squash)
	draw_set_transform(transform_origin, visual_angle, transform_scale)

	# --- palette / materials: white / black / grey base, world-tinted glow ---
	var white_hi := Color(0.955, 0.970, 0.990)
	var white := Color(0.890, 0.915, 0.955)
	var white_shade := Color(0.700, 0.740, 0.810)
	var grey_mid := Color(0.470, 0.510, 0.590)
	var grey_dark := Color(0.230, 0.260, 0.320)
	var dark := Color(0.095, 0.110, 0.150)
	var deep := Color(0.040, 0.048, 0.070)
	var edge_col := Color(0.030, 0.038, 0.060, 0.94)
	var joint := Color(0.170, 0.195, 0.250)
	var visor := Color(0.035, 0.045, 0.075)
	# accent adapts to the current world palette while staying cyan-ish
	var glow_col := accent2.lerp(Color("#48dcff"), 0.45)
	var eye_col := glow_col.lerp(Color("#eafcff"), 0.55)
	if is_hurt or is_dead:
		eye_col = Color("#ff6c92")
	elif is_win:
		eye_col = Color("#8dffd0")
	# scarf stays white with a gentle world tint
	var scarf_tint := accent2.lerp(Color("#ffffff"), 0.62)
	var cloth := Color(0.955, 0.965, 0.985).lerp(scarf_tint, 0.18)
	var cloth_shade := Color(0.640, 0.700, 0.800).lerp(accent, 0.12)

	# ground contact shadow / glow (local down is +Y after gravity rotation)
	if not is_fall:
		var shadow_c := Vector2(0, FOOT_Y)
		_draw_ellipse(shadow_c, Vector2(11.0, 2.1), Color(0.0, 0.0, 0.0, 0.30))
		if glow_on:
			_draw_ellipse(shadow_c, Vector2(9.0, 1.3), Color(glow_col.r, glow_col.g, glow_col.b, 0.13))

	# landing dust puffs
	if _land_squash > 0.0:
		var lk := 1.0 - _land_squash / 0.22
		for side in [-1.0, 1.0]:
			var dust_x: float = float(side) * (7.0 + lk * 8.0)
			draw_circle(Vector2(dust_x, FOOT_Y - 1.0), 1.3, Color(glow_col.r, glow_col.g, glow_col.b, (1.0 - lk) * 0.40))

	# --- scarf / cape behind the body ---
	_draw_scarf(Vector2(-1.6, -4.6), state, cloth, cloth_shade, glow_col, glow_on, bob)

	# --- limb animation parameters ---
	var phase := t * 13.0
	var swing := sin(phase)
	var leg_lift_a := 0.0
	var leg_lift_b := 0.0
	var leg_dx_a := 0.0
	var leg_dx_b := 0.0
	if is_walk:
		leg_dx_a = swing * 2.4
		leg_dx_b = -swing * 2.4
		leg_lift_a = maxf(0.0, swing) * 1.8
		leg_lift_b = maxf(0.0, -swing) * 1.8
	elif is_fall:
		leg_dx_a = -1.5
		leg_dx_b = 1.5
		leg_lift_a = 0.9
		leg_lift_b = 0.9
	elif is_win:
		leg_dx_a = sin(t * 14.0) * 1.4
		leg_dx_b = -sin(t * 14.0) * 1.4
		leg_lift_a = absf(sin(t * 14.0)) * 1.2
	elif is_shift:
		leg_dx_a = -0.9
		leg_dx_b = 0.9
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
	_draw_chamfer_rect(Vector2(-8.8, 1.8), Vector2(5.6, 9.0), 1.2, grey_dark, edge_col, 0.9)
	_draw_chamfer_rect(Vector2(-8.8, 1.6), Vector2(4.2, 5.6), 0.8, white_shade, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), 0.6)
	draw_line(Vector2(-10.6, -1.4), Vector2(-10.6, 4.6), Color(glow_col.r, glow_col.g, glow_col.b, 0.78), 1.2, true)
	draw_circle(Vector2(-9.2, 4.8), 0.9, glow_col)

	# --- back arm ---
	var back_hand := Vector2(-11.0, 7.2 + arm_swing * 0.55)
	if is_fall:
		back_hand = Vector2(-12.8, 2.0)
	elif is_win:
		back_hand = Vector2(-12.0, 3.4)
	elif is_shift:
		back_hand = Vector2(-10.4, 4.4)
	elif is_dead:
		back_hand = Vector2(-11.2, 9.4)
	_draw_limb(Vector2(-8.8, 0.6), Vector2(-10.2, 4.0), back_hand, edge_col, white_shade.darkened(0.10), joint.darkened(0.10), glow_col, false, 0.0)

	# --- back leg ---
	_draw_leg(
		Vector2(-4.8, 6.0),
		Vector2(-4.8 + leg_dx_b * 0.55, 9.2 - leg_lift_b * 0.6),
		Vector2(-4.8 + leg_dx_b, 11.4 - leg_lift_b),
		edge_col, dark, white, joint, glow_col, true, glow_on)

	# --- torso: dark abdomen + white chest plate ---
	_draw_chamfer_rect(Vector2(0.0, 2.6), Vector2(15.4, 8.4), 2.0, dark, edge_col, 1.0)
	# white upper chest / collar armour
	_draw_chamfer_rect(Vector2(0.2, -0.1), Vector2(15.8, 6.2), 2.2, white, edge_col, 1.05)
	draw_line(Vector2(-5.8, -2.6), Vector2(5.2, -2.6), Color(1, 1, 1, 0.52), 1.0, true)
	draw_line(Vector2(-7.0, -1.2), Vector2(-7.0, 2.2), Color(1, 1, 1, 0.20), 0.9, true)
	# dark chest inset around the diamond core
	_draw_chamfer_rect(Vector2(0.4, 0.9), Vector2(8.6, 5.0), 1.3, deep, Color(glow_col.r, glow_col.g, glow_col.b, 0.40), 0.85)
	# abdomen seam / belt
	draw_line(Vector2(-6.4, 4.6), Vector2(6.4, 4.6), Color(0.0, 0.0, 0.0, 0.46), 1.2, true)
	draw_rect(Rect2(-7.0, 5.8, 14.0, 1.5), grey_dark, true)
	draw_circle(Vector2(-5.0, 6.5), 1.1, joint)
	draw_circle(Vector2(5.0, 6.5), 1.1, joint)
	draw_circle(Vector2(0.0, 6.5), 1.0, glow_col)
	# side vents
	for vi in range(2):
		var vy := 2.0 + float(vi) * 2.4
		draw_line(Vector2(-7.2, vy), Vector2(-5.6, vy), Color(grey_mid.r, grey_mid.g, grey_mid.b, 0.85), 0.8, true)
		draw_line(Vector2(6.0, vy), Vector2(7.4, vy), Color(grey_mid.r, grey_mid.g, grey_mid.b, 0.85), 0.8, true)

	# glowing diamond core on chest
	var core_pulse := 0.74 + 0.26 * sin(t * 4.2)
	if is_interact or is_win:
		core_pulse = 1.0
	if is_dead:
		core_pulse = 0.16
	var core_c := Vector2(0.4, 1.0)
	if glow_on:
		draw_circle(core_c, 4.6, Color(glow_col.r, glow_col.g, glow_col.b, 0.22 * core_pulse))
		draw_circle(core_c, 2.8, Color(glow_col.r, glow_col.g, glow_col.b, 0.28 * core_pulse))
	_draw_poly(PackedVector2Array([
		core_c + Vector2(0.0, -3.0), core_c + Vector2(2.5, 0.0),
		core_c + Vector2(0.0, 3.0), core_c + Vector2(-2.5, 0.0),
	]), Color(glow_col.r, glow_col.g, glow_col.b, 0.95 * core_pulse), Color(1, 1, 1, 0.50), 0.55)
	draw_colored_polygon(PackedVector2Array([
		core_c + Vector2(0.0, -1.5), core_c + Vector2(1.25, 0.0),
		core_c + Vector2(0.0, 1.5), core_c + Vector2(-1.25, 0.0),
	]), Color(1, 1, 1, 0.88 * core_pulse))
	if is_hurt or is_dead:
		draw_line(Vector2(-6.0, 0.0), Vector2(-2.4, 2.0), Color("#ff6c92"), 0.9, true)
		draw_line(Vector2(5.0, 3.6), Vector2(2.2, 2.8), Color("#ff6c92"), 0.9, true)

	# shoulders: white pauldrons with a small 07 marking
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		var sh_c := Vector2(sf * 9.8, 0.1)
		_draw_chamfer_rect(sh_c, Vector2(5.0, 5.2), 1.3, white_hi if sf > 0.0 else white, edge_col, 0.95)
		draw_line(sh_c + Vector2(-1.8, -1.6), sh_c + Vector2(1.8, -1.6), Color(1, 1, 1, 0.55), 0.8, true)
		draw_circle(sh_c + Vector2(0.0, 1.4), 1.2, joint)
		draw_circle(sh_c + Vector2(0.0, 1.4), 0.6, glow_col if sf > 0.0 else grey_dark)
		if sf > 0.0:
			_draw_07(sh_c + Vector2(-1.7, -1.0), Color(0.16, 0.18, 0.24, 0.92), 0.62)

	# --- front leg ---
	_draw_leg(
		Vector2(4.4, 6.0),
		Vector2(4.4 + leg_dx_a * 0.55, 9.2 - leg_lift_a * 0.6),
		Vector2(4.4 + leg_dx_a, 11.4 - leg_lift_a),
		edge_col, dark, white, joint, glow_col, false, glow_on)

	# --- neck ---
	draw_rect(Rect2(-2.8, -4.0, 5.6, 2.0), dark, true)
	draw_line(Vector2(-2.8, -2.6), Vector2(2.8, -2.6), Color(glow_col.r, glow_col.g, glow_col.b, 0.55), 0.9, true)

	# --- head ---
	var head_off := Vector2(0.0, HEAD_Y)
	if is_interact:
		head_off.y += sin(t * 26.0) * 0.7 - 0.5
	elif is_shift:
		head_off.y += 0.4
	elif is_fall:
		head_off.y -= 0.4
	elif is_dead:
		head_off.y += 0.8
	elif is_win:
		head_off.y -= absf(sin(t * 7.5)) * 0.8
	if is_hurt:
		head_off.x += sin(t * 50.0) * 0.5
	# subtle head turn / lean while walking
	var head_lean := 0.0
	if is_walk:
		head_lean = sin(phase) * 0.045
	elif is_hurt or is_dead:
		head_lean = sin(t * 30.0) * 0.08
	elif is_fall:
		head_lean = -0.08
	# twin antennas on top of the helmet (signature reference detail)
	for side in [-1.0, 1.0]:
		var asf: float = float(side)
		var sway := sin(t * 5.0 + asf * 1.2) * 0.45 + (1.0 if is_fall else 0.0) * asf * 0.2
		var ant_base := head_off + Vector2(asf * 4.6, -5.8)
		var ant_tip := head_off + Vector2(asf * 6.4 + sway, -8.8 - absf(sway) * 0.3)
		draw_line(ant_base, ant_tip, edge_col, 2.2, true)
		draw_line(ant_base, ant_tip, white_shade, 1.25, true)
		if glow_on and not is_dead:
			draw_circle(ant_tip, 2.6, Color(glow_col.r, glow_col.g, glow_col.b, 0.18))
		draw_circle(ant_tip, 1.1, glow_col if not is_dead else grey_dark)
	# round side sensor "ears"
	for side in [-1.0, 1.0]:
		var esf: float = float(side)
		var ear := head_off + Vector2(esf * 11.0, 0.3)
		draw_circle(ear, 3.0, edge_col)
		draw_circle(ear, 2.4, grey_dark)
		draw_circle(ear, 1.85, white_shade if esf > 0.0 else grey_mid)
		draw_arc(ear, 1.45, 0.0, TAU, 14, Color(glow_col.r, glow_col.g, glow_col.b, 0.90 if not is_dead else 0.22), 0.95, true)
		if glow_on and not is_dead:
			draw_circle(ear, 0.85, Color(glow_col.r, glow_col.g, glow_col.b, 0.90))
	# helmet shell (white chamfered box) with subtle lean
	_draw_chamfer_rect(head_off, Vector2(19.6, 12.2), 2.4, white, edge_col, 1.15)
	# top highlight + brow bevel
	draw_line(head_off + Vector2(-6.6, -5.2), head_off + Vector2(5.4, -5.2), Color(1, 1, 1, 0.56), 1.0, true)
	draw_line(head_off + Vector2(-7.8, -3.4), head_off + Vector2(-7.8, 3.0), Color(1, 1, 1, 0.22), 0.9, true)
	draw_line(head_off + Vector2(7.6, -3.2), head_off + Vector2(7.6, 3.0), Color(0.0, 0.0, 0.0, 0.20), 0.9, true)
	# side cheek plates
	_draw_chamfer_rect(head_off + Vector2(-7.0, 3.4), Vector2(3.2, 4.2), 0.8, white_shade, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), 0.55)
	_draw_chamfer_rect(head_off + Vector2(7.0, 3.4), Vector2(3.2, 4.2), 0.8, white_shade, Color(edge_col.r, edge_col.g, edge_col.b, 0.55), 0.55)
	# dark glass visor
	_draw_chamfer_rect(head_off + Vector2(0.2, 0.1), Vector2(15.0, 8.4), 1.8, visor, Color(glow_col.r, glow_col.g, glow_col.b, 0.50), 0.85)
	draw_line(head_off + Vector2(-6.0, 3.2), head_off + Vector2(6.4, 3.2), Color(glow_col.r, glow_col.g, glow_col.b, 0.16), 0.7, true)

	# --- eyes / emotions ---
	var eye_glow := 0.24 if glow_on else 0.0
	if is_dead:
		for side in [-1.0, 1.0]:
			var esf1: float = float(side)
			var ec := head_off + Vector2(esf1 * 3.4, 0.1)
			draw_line(ec + Vector2(-2.2, -2.4), ec + Vector2(2.2, 2.4), Color(0.55, 0.60, 0.72, 0.85), 1.6, true)
			draw_line(ec + Vector2(-2.2, 2.4), ec + Vector2(2.2, -2.4), Color(0.55, 0.60, 0.72, 0.85), 1.6, true)
	elif is_hurt:
		for side in [-1.0, 1.0]:
			var esf2: float = float(side)
			var ec2 := head_off + Vector2(esf2 * 3.4, 0.1)
			if glow_on:
				draw_circle(ec2, 4.0, Color(1.0, 0.35, 0.50, 0.22))
			draw_line(ec2 + Vector2(-2.3, -2.6), ec2 + Vector2(2.3, 2.6), eye_col, 1.9, true)
			draw_line(ec2 + Vector2(-2.3, 2.6), ec2 + Vector2(2.3, -2.6), eye_col, 1.9, true)
	elif is_win:
		for side in [-1.0, 1.0]:
			var esf3: float = float(side)
			var ec3 := head_off + Vector2(esf3 * 3.5, 0.5)
			if glow_on:
				draw_circle(ec3, 4.4, Color(glow_col.r, glow_col.g, glow_col.b, 0.22))
			draw_polyline(PackedVector2Array([
				ec3 + Vector2(-2.7, 1.6), ec3 + Vector2(0.0, -2.1), ec3 + Vector2(2.7, 1.6)
			]), eye_col, 2.0, true)
	elif is_shift:
		for side in [-1.0, 1.0]:
			var esf4: float = float(side)
			var ec4 := head_off + Vector2(esf4 * 3.4, 0.1)
			if glow_on:
				draw_circle(ec4, 3.8, Color(glow_col.r, glow_col.g, glow_col.b, eye_glow))
			draw_rect(Rect2(ec4 + Vector2(-1.8, -1.6), Vector2(3.6, 3.2)), eye_col, true)
	else:
		var blink_k := 1.0
		if _blink_left > 0.0:
			blink_k = 0.16
		var eye_h := 6.2 * blink_k
		var eye_y := -3.0 + (6.2 - eye_h) * 0.5
		var look_x := _look * 0.9 + (0.35 if state == "idle" or is_walk or is_fall else 0.15)
		for side in [-1.0, 1.0]:
			var esf5: float = float(side)
			var ex: float = esf5 * 3.4 + look_x - 1.4
			var er := Rect2(head_off + Vector2(ex, eye_y), Vector2(2.9, eye_h))
			if glow_on:
				draw_circle(er.position + er.size * 0.5, 4.3, Color(glow_col.r, glow_col.g, glow_col.b, eye_glow))
			if eye_h > 1.8:
				draw_rect(er, eye_col, true)
				if eye_h > 3.2:
					draw_rect(Rect2(er.position + Vector2(0.65, 0.35), Vector2(1.15, eye_h - 0.7)), Color(1, 1, 1, 0.85), true)
			else:
				draw_line(er.position + Vector2(0, 0.45), er.position + Vector2(er.size.x, 0.45), Color(eye_col.r, eye_col.g, eye_col.b, 0.9), 1.1, true)

	# --- front arm (in front of torso) ---
	var front_hand := Vector2(11.2, 7.2 - arm_swing * 0.55)
	var front_elbow := Vector2(10.2, 4.0)
	var front_claw := 0.0
	if is_fall:
		front_hand = Vector2(13.2, 1.6)
		front_elbow = Vector2(10.6, 3.6)
	elif is_win:
		front_hand = Vector2(12.8, -3.6 + sin(t * 12.0) * 1.4)
		front_elbow = Vector2(11.4, 1.8)
		front_claw = 0.7
	elif is_interact:
		front_hand = Vector2(13.4, 3.0 + sin(t * 18.0) * 0.8)
		front_elbow = Vector2(11.2, 3.6)
		front_claw = 0.8
	elif is_shift:
		front_hand = Vector2(11.4, 4.6)
		front_elbow = Vector2(10.0, 3.2)
	elif is_dead:
		front_hand = Vector2(11.4, 9.2)
		front_elbow = Vector2(10.4, 5.0)
	_draw_limb(Vector2(9.0, 0.6), front_elbow, front_hand, edge_col, white, joint, glow_col, glow_on, front_claw)
	# white forearm plate over the front arm
	var fore_dir := (front_hand - front_elbow).normalized()
	if fore_dir.length_squared() > 0.01:
		draw_line(front_elbow.lerp(front_hand, 0.25), front_elbow.lerp(front_hand, 0.82), white_hi, 2.0, true)

	# --- state effects ---
	if is_win:
		for i in range(5):
			var wa := t * 2.6 + TAU * float(i) / 5.0
			var sp := Vector2(cos(wa), sin(wa)) * (17.0 + sin(t * 7.0 + i) * 2.0)
			var sc := glow_col if i % 2 == 0 else accent
			draw_line(sp, sp * 1.18, Color(sc.r, sc.g, sc.b, 0.75), 1.4, true)
			draw_circle(sp, 1.2, Color(sc.r, sc.g, sc.b, 0.9))
	if is_hurt:
		for i in range(4):
			var sa := t * 9.0 + float(i) * 1.6
			var p_start := Vector2(cos(sa), sin(sa)) * 13.0
			var p_end := p_start + Vector2(cos(sa), sin(sa)) * 4.0
			draw_line(p_start, p_end, Color(1.0, 0.48, 0.64, 0.75), 1.2, true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
