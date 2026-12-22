class_name Robot
extends CharacterBody2D
## Compact service robot: surface walking, 4-direction gravity adaptation, procedural animation.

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

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 10.0
	safe_margin = 0.08
	add_to_group("robot")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22, 26)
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
	velocity *= 0.2
	_set_state("gravity")

func _on_gravity_changed(dir: Vector2) -> void:
	if gravity != null:
		up_direction = -dir
	gravity_state_flash()

func _on_gravity_finished() -> void:
	if dead:
		return
	if gravity != null:
		up_direction = gravity.up_vector()
	_set_state("idle")

func gravity_state_flash() -> void:
	_state_timer = 0.28
	Audio.play_sfx("sfx_gravity", 0.92 + randf() * 0.16)
	GameState.vibrate(18)

func _physics_process(delta: float) -> void:
	anim_time += delta
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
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
		facing = signf(want_axis)
	# target visual angle follows gravity
	var target_angle := atan2(-g.x, g.y)
	visual_angle = lerp_angle(visual_angle, target_angle, clampf(delta * 14.0, 0.0, 1.0))
	if is_on_floor():
		var tv := tangent.dot(velocity)
		# tangent_right encodes local-right along the current surface orientation.
		if want_axis != 0.0:
			tv = move_toward(tv, want_axis * SPEED, ACCEL * delta)
		else:
			tv = move_toward(tv, 0.0, FRICTION * delta)
		# keep only tangent component (with tiny gravity press to stay grounded)
		var n := -g
		velocity = tangent * tv + n * (-8.0)
		if state != "hurt" and state != "gravity" and state != "win":
			_set_state("move" if absf(want_axis) > 0.05 else "idle")
		if absf(want_axis) > 0.05 and randf() < delta * 6.0:
			_trail.append(global_position + g * 12.0 + tangent * (-facing * 6.0))
			if _trail.size() > 10:
				_trail.pop_front()
	else:
		# air / free fall along gravity with slight tangential control
		velocity += g * FALL_GRAVITY * delta
		if want_axis != 0.0:
			var tv2 := tangent.dot(velocity)
			tv2 = move_toward(tv2, want_axis * SPEED * AIR_CONTROL, ACCEL * AIR_CONTROL * delta)
			velocity = tangent * tv2 + g * g.dot(velocity)
		if velocity.length() > MAX_FALL:
			velocity = velocity.normalized() * MAX_FALL
		if state != "hurt" and state != "gravity" and state != "win":
			_set_state("fall")
	move_and_slide()
	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor and state == "fall":
		if velocity.length() > 5.0:
			Audio.play_sfx("sfx_robot", 1.1)
		landed.emit()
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
	Audio.play_sfx("sfx_win")

func interact_flash() -> void:
	_state_timer = 0.3
	_set_state("interact")
	Audio.play_sfx("sfx_robot", 1.2)

func _draw() -> void:
	if palette.is_empty():
		palette = UITheme.WORLD_DEFAULT
	var accent := UITheme.col(palette, "accent")
	var accent2 := UITheme.col(palette, "accent2")
	var wall := UITheme.col(palette, "wall")
	var edge := UITheme.col(palette, "wall_edge")
	# dust trail (drawn in screen/world orientation)
	for i in range(_trail.size()):
		var p := to_local(_trail[i])
		var a := 0.25 * float(i + 1) / float(maxi(1, _trail.size()))
		draw_circle(p, 2.2, Color(accent2.r, accent2.g, accent2.b, a))
	# blink when invulnerable
	if invuln > 0.0 and int(invuln * 14.0) % 2 == 0 and state != "hurt":
		return
	draw_set_transform(Vector2.ZERO, visual_angle, Vector2.ONE)
	var bob := sin(anim_time * 3.2) * 0.7 if state == "idle" else 0.0
	var leg_phase := sin(anim_time * 13.0) * 4.0 if state == "move" else 0.0
	var hurt_shake := sin(anim_time * 60.0) * 1.5 if state == "hurt" else 0.0
	var fall := state == "fall"
	var win := state == "win"
	if win:
		bob = sin(anim_time * 8.0) * 2.0
	draw_set_transform(Vector2.ZERO, visual_angle, Vector2.ONE)
	var off := Vector2(hurt_shake, bob)
	# soft glow under/around robot
	if bool(GameState.settings.get("glow", true)):
		draw_circle(off + Vector2(0, 1), 20.0, Color(accent.r, accent.g, accent.b, 0.10))
		draw_circle(off + Vector2(0, 1), 13.0, Color(accent2.r, accent2.g, accent2.b, 0.10))
	# antenna
	draw_line(off + Vector2(5, -17), off + Vector2(8, -24), Color(edge.r, edge.g, edge.b, 0.9), 2.0, true)
	draw_circle(off + Vector2(8, -24), 2.4, accent2)
	# backpack
	draw_rect(Rect2(off + Vector2(-15, -8), Vector2(6, 13)), Color(wall.r, wall.g, wall.b, 1.0), true)
	draw_rect(Rect2(off + Vector2(-15, -8), Vector2(6, 13)), Color(edge.r, edge.g, edge.b, 0.55), false, 1.5)
	# legs
	var leg_y := 7.0
	var sway := 0.0 if state != "move" else leg_phase
	if fall:
		leg_y = 5.0
		sway = 3.0
	draw_rect(Rect2(off + Vector2(-9 + sway * 0.4, leg_y), Vector2(7, 10)), Color(0.23, 0.20, 0.48), true)
	draw_rect(Rect2(off + Vector2(2 - sway * 0.4, leg_y), Vector2(7, 10)), Color(0.23, 0.20, 0.48), true)
	draw_rect(Rect2(off + Vector2(-10 + sway * 0.4, leg_y + 8), Vector2(9, 4)), Color(0.12, 0.10, 0.28), true)
	draw_rect(Rect2(off + Vector2(1 - sway * 0.4, leg_y + 8), Vector2(9, 4)), Color(0.12, 0.10, 0.28), true)
	# body
	var body_rect := Rect2(off + Vector2(-11, -7), Vector2(22, 16))
	draw_rect(body_rect, Color(0.36, 0.32, 0.68), true)
	draw_rect(body_rect, Color(0.72, 0.68, 0.98, 0.85), false, 1.6)
	# chest core light
	var pulse := 0.75 + 0.25 * sin(anim_time * 4.0)
	draw_rect(Rect2(off + Vector2(-4, -2), Vector2(8, 5)), Color(accent.r, accent.g, accent.b, pulse), true)
	# arms
	var arm_swing := 0.0 if state != "move" else -leg_phase * 0.6
	draw_rect(Rect2(off + Vector2(-16, -5 + arm_swing), Vector2(5, 12)), Color(0.27, 0.23, 0.55), true)
	draw_rect(Rect2(off + Vector2(11, -5 - arm_swing), Vector2(5, 12)), Color(0.27, 0.23, 0.55), true)
	draw_rect(Rect2(off + Vector2(-17, -6 + arm_swing), Vector2(7, 3)), Color(edge.r, edge.g, edge.b, 0.7), true)
	draw_rect(Rect2(off + Vector2(10, -6 - arm_swing), Vector2(7, 3)), Color(edge.r, edge.g, edge.b, 0.7), true)
	# head
	var head_off := off + Vector2(0, -17)
	if state == "interact":
		head_off.y -= 1.5
	var head_rect := Rect2(head_off + Vector2(-13, -11), Vector2(26, 20))
	# side sensors (like refs)
	draw_circle(head_off + Vector2(-15, -2), 4.2, Color(0.25, 0.22, 0.5))
	draw_circle(head_off + Vector2(15, -2), 4.2, Color(0.25, 0.22, 0.5))
	if bool(GameState.settings.get("glow", true)):
		draw_circle(head_off + Vector2(-15, -2), 2.2, Color(accent2.r, accent2.g, accent2.b, 0.9))
		draw_circle(head_off + Vector2(15, -2), 2.2, Color(accent2.r, accent2.g, accent2.b, 0.9))
	draw_rect(head_rect, Color(0.40, 0.36, 0.74), true)
	draw_rect(head_rect, Color(0.80, 0.76, 1.0, 0.9), false, 1.8)
	# screen/face plate
	var face := Rect2(head_off + Vector2(-10, -7), Vector2(20, 13))
	draw_rect(face, Color(0.08, 0.07, 0.2), true)
	# eyes
	var eye_col := Color(accent2.r, accent2.g, accent2.b, 0.95)
	if bool(GameState.settings.get("glow", true)):
		draw_circle(head_off + Vector2(-5, -1), 5.5, Color(accent2.r, accent2.g, accent2.b, 0.18))
		draw_circle(head_off + Vector2(5, -1), 5.5, Color(accent2.r, accent2.g, accent2.b, 0.18))
	if state == "hurt" or state == "dead":
		eye_col = Color("#ff5c8a")
		var e1 := head_off + Vector2(-5, -1)
		var e2 := head_off + Vector2(5, -1)
		draw_line(e1 + Vector2(-3, -3), e1 + Vector2(3, 3), eye_col, 2.4, true)
		draw_line(e1 + Vector2(-3, 3), e1 + Vector2(3, -3), eye_col, 2.4, true)
		draw_line(e2 + Vector2(-3, -3), e2 + Vector2(3, 3), eye_col, 2.4, true)
		draw_line(e2 + Vector2(-3, 3), e2 + Vector2(3, -3), eye_col, 2.4, true)
	elif state == "win":
		eye_col = Color("#7dffcb")
		var e1 := head_off + Vector2(-5, 0)
		var e2 := head_off + Vector2(5, 0)
		draw_line(e1 + Vector2(-3, 2), e1 + Vector2(0, -2), eye_col, 2.4, true)
		draw_line(e1 + Vector2(0, -2), e1 + Vector2(3, 2), eye_col, 2.4, true)
		draw_line(e2 + Vector2(-3, 2), e2 + Vector2(0, -2), eye_col, 2.4, true)
		draw_line(e2 + Vector2(0, -2), e2 + Vector2(3, 2), eye_col, 2.4, true)
	else:
		# two vertical glowing eyes (signature look from refs)
		var look := facing * 1.2
		draw_rect(Rect2(head_off + Vector2(-7 + look, -5), Vector2(4, 8)), eye_col, true)
		draw_rect(Rect2(head_off + Vector2(3 + look, -5), Vector2(4, 8)), eye_col, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
