class_name GravityController
extends Node
## Four-direction gravity with a strict finite state machine.
## Gravity is ALWAYS one of four axis vectors (DOWN/UP/LEFT/RIGHT); the physical
## direction switches instantly (no lerp), while a short transition lock and a
## cooldown prevent swipe spam. Room and camera never rotate.

signal direction_changed(direction: Vector2)
signal transition_started
signal transition_finished

enum Dir { DOWN, UP, LEFT, RIGHT }

const VECTORS := {
	Dir.DOWN: Vector2(0, 1),
	Dir.UP: Vector2(0, -1),
	Dir.LEFT: Vector2(-1, 0),
	Dir.RIGHT: Vector2(1, 0),
}
const BASE_GRAVITY := 980.0
## Short input lock while the gravity shift settles (visual/FX transition).
const TRANSITION_TIME := 0.20
## Minimum time between two accepted gravity changes (0.35–0.45 s as required).
const COOLDOWN_TIME := 0.42

var direction: int = Dir.DOWN
var target_vector: Vector2 = Vector2(0, 1)
var current_vector: Vector2 = Vector2(0, 1)
var transitioning: bool = false
var cooldown: float = 0.0
var _lock_left: float = 0.0
var body_multipliers: Dictionary = {}
var _gravity_area: Area2D

func _ready() -> void:
	# A large Area2D with REPLACE gravity override affects every RigidBody2D in the room
	# (including the boss arena) while keeping StaticBody2D geometry untouched.
	_gravity_area = Area2D.new()
	_gravity_area.name = "GravityOverrideArea"
	_gravity_area.position = Vector2(640, 360)
	_gravity_area.collision_layer = 1
	_gravity_area.collision_mask = 0xFFFFFFFF
	_gravity_area.monitoring = true
	_gravity_area.monitorable = false
	_gravity_area.gravity_space_override = Area2D.SPACE_OVERRIDE_REPLACE
	_gravity_area.priority = 10
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000, 3000)
	shape.shape = rect
	_gravity_area.add_child(shape)
	add_child(_gravity_area)
	_apply_space_gravity(current_vector * BASE_GRAVITY)

func can_switch(dir: int = -1) -> bool:
	if transitioning or cooldown > 0.0:
		return false
	if dir >= 0:
		if dir > 3 or dir == direction:
			return false
	return true

## Returns 0..1 where 1 means the gravity shift is fully charged/ready.
func charge_fraction() -> float:
	if transitioning:
		return 0.0
	return 1.0 - clampf(cooldown / COOLDOWN_TIME, 0.0, 1.0)

func cooldown_fraction() -> float:
	if transitioning:
		return 1.0
	return clampf(cooldown / COOLDOWN_TIME, 0.0, 1.0)

func transition_fraction() -> float:
	if not transitioning:
		return 0.0
	return 1.0 - clampf(_lock_left / TRANSITION_TIME, 0.0, 1.0)

func set_direction(dir: int, instant := false) -> bool:
	if dir < 0 or dir > 3:
		return false
	if dir == direction:
		return false
	if instant:
		direction = dir
		target_vector = VECTORS[dir]
		current_vector = target_vector
		transitioning = false
		_lock_left = 0.0
		cooldown = 0.0
		_apply_space_gravity(current_vector * BASE_GRAVITY)
		_snap_dynamic_bodies()
		direction_changed.emit(current_vector)
		transition_finished.emit()
		return true
	if not can_switch(dir):
		return false
	# Instant physical switch: only one of the four axis vectors, never interpolated.
	direction = dir
	target_vector = VECTORS[dir]
	current_vector = target_vector
	_apply_space_gravity(current_vector * BASE_GRAVITY)
	_snap_dynamic_bodies()
	transitioning = true
	_lock_left = TRANSITION_TIME
	cooldown = COOLDOWN_TIME
	# Emit the axis change first so listeners (robot.up_direction / velocity reset)
	# are updated before the next move_and_slide().
	direction_changed.emit(current_vector)
	transition_started.emit()
	return true

func _snap_dynamic_bodies() -> void:
	# Rigid bodies follow the gravity override instantly. Damp their tangential
	# momentum a little so crates don't keep flying diagonally across the room.
	var tree := get_tree()
	if tree == null:
		return
	var g := current_vector
	for crate in tree.get_nodes_in_group("crate"):
		if crate is RigidBody2D and is_instance_valid(crate):
			var body: RigidBody2D = crate as RigidBody2D
			var along := g.dot(body.linear_velocity)
			body.linear_velocity = g * along * 0.35

func _process(delta: float) -> void:
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
	if transitioning:
		_lock_left = maxf(0.0, _lock_left - delta)
		if _lock_left <= 0.0:
			transitioning = false
			transition_finished.emit()

func _apply_space_gravity(vec: Vector2) -> void:
	if _gravity_area == null:
		return
	var axis := _snap_axis(vec)
	_gravity_area.gravity_direction = axis
	_gravity_area.gravity = BASE_GRAVITY

func _snap_axis(vec: Vector2) -> Vector2:
	if absf(vec.x) > absf(vec.y):
		return Vector2(signf(vec.x), 0.0)
	return Vector2(0.0, signf(vec.y) if absf(vec.y) > 0.001 else 1.0)

func gravity_vector() -> Vector2:
	return current_vector

func up_vector() -> Vector2:
	return -current_vector

func tangent_right() -> Vector2:
	return Vector2(current_vector.y, -current_vector.x)

## Screen-anchored right tangent for the player's < / > movement buttons.
## Floor/ceiling keep screen-left / screen-right; side walls walk along their
## vertical surface in a fixed screen-down / screen-up direction instead of
## mirroring when gravity flips between left and right walls. Never depends on
## the sign of the current gravity vector, only on the surface orientation.
func screen_tangent_right() -> Vector2:
	var t := tangent_right()
	if absf(t.x) >= absf(t.y):
		return Vector2(1.0, 0.0)
	return Vector2(0.0, 1.0)

func visual_angle() -> float:
	return atan2(-current_vector.x, current_vector.y)

func register_body(body: RigidBody2D, multiplier := 1.0) -> void:
	body_multipliers[body.get_instance_id()] = multiplier
	if is_instance_valid(body):
		body.gravity_scale = multiplier

func unregister_body(body: RigidBody2D) -> void:
	body_multipliers.erase(body.get_instance_id())

func direction_name() -> String:
	match direction:
		Dir.DOWN: return "down"
		Dir.UP: return "up"
		Dir.LEFT: return "left"
		Dir.RIGHT: return "right"
	return "down"

func direction_from_vector(v: Vector2) -> int:
	var best := Dir.DOWN
	var best_dot := -2.0
	for k in VECTORS.keys():
		var d: float = v.normalized().dot(VECTORS[k])
		if d > best_dot:
			best_dot = d
			best = k
	return best
