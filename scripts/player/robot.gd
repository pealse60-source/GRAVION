class_name Robot
extends CharacterBody2D
## Service robot "07": sprite cutout of the real reference art
## (assets/characters/robot_07.png) with the reference's white/black segmented
## armour, dark visor with cyan eyes, twin antennas, ear sensors, diamond core,
## "07" shoulder marking and flowing scarf/cape. The sprite is rotated on the
## four gravity axes, mirrored by facing and animated with squash, bob, tilt,
## hurt/win feedback and a subtle world-tinted glow (always cyan-leaning, never
## poisonous green). Collision remains 24x26 so one-tile corridors stay passable.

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
const GRAVITY_FX_TIME := 0.26
const SPRITE_TEX := preload("res://assets/characters/robot_07.png")
const SPRITE_HEIGHT := 34.0
# The cutout includes the flowing cape to the right, so the body centre sits a
# little left of the texture centre. Anchor the torso on the collision body.
const BODY_ANCHOR_X := 0.37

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
var palette: Dictionary = {}
var _state_timer := 0.0
var _was_on_floor := false
var _trail: Array[Vector2] = []
var _turn_timer := 0.0
var _land_squash := 0.0
var _gravity_fx := 0.0
var _gravity_fx_dir := Vector2(0, 1)
var _step_timer := 0.0
var _step_side := 1.0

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
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
	if _turn_timer > 0.0:
		_turn_timer = maxf(0.0, _turn_timer - delta)
	if _land_squash > 0.0:
		_land_squash = maxf(0.0, _land_squash - delta)
	if _gravity_fx > 0.0:
		_gravity_fx = maxf(0.0, _gravity_fx - delta)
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
# Sprite rendering (reference cutout + state animation/FX)
# ---------------------------------------------------------------------------

func _draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, fill)

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent2 := UITheme.col(palette, "accent2")
	var glow_on := bool(GameState.settings.get("glow", true))

	# --- dust trail drawn in unrotated local/world space ---
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in range(_trail.size()):
		var tp := to_local(_trail[i])
		var ta := 0.20 * float(i + 1) / float(maxi(1, _trail.size()))
		var tc := accent2.lerp(Color("#56dcff"), 0.70)
		draw_circle(tp, 1.8, Color(tc.r, tc.g, tc.b, ta))

	# invulnerability blink
	if invuln > 0.0 and int(invuln * 14.0) % 2 == 0 and state != "hurt":
		return

	# --- subtle gravity shift cue (world-space) ---
	# Always cyan/white leaning: a world tint is only a faint hint (W4 has an
	# acid-green accent in worlds.json, which must not turn the robot green).
	var glow_col := accent2.lerp(Color("#59dcff"), 0.88)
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
				draw_line(p_from, p_to, Color(glow_col.r, glow_col.g, glow_col.b, fxa * 0.85), 1.5, true)
			var tip := gd * (27.0 + fxk * 8.0)
			var back := tip - gd * 7.0
			draw_polyline(PackedVector2Array([
				back + perp * 4.2, tip, back - perp * 4.2
			]), Color(glow_col.r, glow_col.g, glow_col.b, fxa), 1.6, true)

	var is_walk := state == "move"
	var is_fall := state == "fall"
	var is_hurt := state == "hurt"
	var is_dead := state == "dead"
	var is_win := state == "win"
	var is_shift := state == "gravity"
	var is_interact := state == "interact"
	var t := anim_time

	var bob := 0.0
	if state == "idle":
		bob = sin(t * 2.6) * 0.55
	elif is_walk:
		bob = absf(sin(t * 13.0)) * 0.9 - 0.35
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
		squash = 0.80
	elif is_shift:
		squash = 0.92 + sin(t * 24.0) * 0.02
	elif is_fall:
		squash = 1.04
	elif is_hurt:
		squash = 0.94

	var walk_tilt := 0.0
	if is_walk:
		walk_tilt = sin(t * 13.0) * 0.045
	elif is_hurt or is_dead:
		walk_tilt = sin(t * 30.0) * 0.06
	elif is_win:
		walk_tilt = sin(t * 7.5) * 0.05
	elif is_interact:
		walk_tilt = sin(t * 18.0) * 0.03
	var transform_origin := Vector2(shake.x, bob + (FOOT_Y * (1.0 - squash)))
	var transform_scale := Vector2(facing * turn_scale * (1.0 + (1.0 - squash) * 0.22), squash)
	draw_set_transform(transform_origin, visual_angle + walk_tilt, transform_scale)

	# --- shadow / soft accent glow under the feet ---
	if not is_fall:
		_draw_ellipse(Vector2(0.0, FOOT_Y + 0.8), Vector2(11.0, 2.1), Color(0.0, 0.0, 0.0, 0.30))
		if glow_on:
			_draw_ellipse(Vector2(0.0, FOOT_Y + 0.9), Vector2(9.0, 1.35),
				Color(glow_col.r, glow_col.g, glow_col.b, 0.14))

	# --- the real reference sprite ---
	var spr_h := SPRITE_HEIGHT
	var spr_w := spr_h * float(SPRITE_TEX.get_width()) / float(maxi(1, SPRITE_TEX.get_height()))
	var spr_rect := Rect2(-spr_w * BODY_ANCHOR_X, FOOT_Y - spr_h, spr_w, spr_h)
	var tint := Color(1.0, 1.0, 1.0, 1.0).lerp(glow_col, 0.035)
	if is_hurt:
		tint = Color(1.16, 0.72, 0.80, 1.0)
	elif is_dead:
		tint = Color(0.56, 0.60, 0.70, 0.86)
	elif is_win:
		tint = glow_col.lerp(Color(1.0, 1.0, 1.0), 0.62)
	draw_texture_rect(SPRITE_TEX, spr_rect, false, tint)

	# --- landing dust puffs (under the boots) ---
	if _land_squash > 0.0:
		var lk := 1.0 - _land_squash / 0.22
		for side in [-1.0, 1.0]:
			var dust_x: float = float(side) * (7.0 + lk * 8.0)
			draw_circle(Vector2(dust_x, FOOT_Y - 1.0), 1.3,
				Color(glow_col.r, glow_col.g, glow_col.b, (1.0 - lk) * 0.40))

	# --- state effects: restrained celebration / hurt sparks ---
	if is_win:
		for i in range(5):
			var wa := t * 2.6 + TAU * float(i) / 5.0
			var sp := Vector2(cos(wa), sin(wa)) * (17.0 + sin(t * 7.0 + float(i)) * 2.0)
			var sc := glow_col if i % 2 == 0 else Color("#c9f3ff")
			draw_line(sp, sp * 1.18, Color(sc.r, sc.g, sc.b, 0.75), 1.4, true)
			draw_circle(sp, 1.2, Color(sc.r, sc.g, sc.b, 0.9))
	if is_hurt:
		for i in range(4):
			var sa := t * 9.0 + float(i) * 1.6
			var p_start := Vector2(cos(sa), sin(sa)) * 13.0
			var p_end := p_start + Vector2(cos(sa), sin(sa)) * 4.0
			draw_line(p_start, p_end, Color(1.0, 0.48, 0.64, 0.75), 1.2, true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
