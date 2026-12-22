class_name GravityController
extends Node
## Four-direction gravity with smooth interpolation. Room and camera never rotate.
## Owns the global space gravity vector and per-body multipliers for special objects.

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
const TRANSITION_TIME := 0.24

var direction: int = Dir.DOWN
var target_vector: Vector2 = Vector2(0, 1)
var current_vector: Vector2 = Vector2(0, 1)
var transitioning: bool = false
var _t: float = 1.0
var _from_vector: Vector2 = Vector2(0, 1)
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

func set_direction(dir: int, instant := false) -> bool:
	if dir < 0 or dir > 3:
		return false
	if dir == direction and not transitioning:
		return false
	direction = dir
	target_vector = VECTORS[dir]
	_from_vector = current_vector
	_t = 0.0
	if instant:
		current_vector = target_vector
		_t = 1.0
		transitioning = false
		_apply_space_gravity(current_vector * BASE_GRAVITY)
		direction_changed.emit(current_vector)
		transition_finished.emit()
		return true
	transitioning = true
	transition_started.emit()
	direction_changed.emit(target_vector)
	return true

func _process(delta: float) -> void:
	if transitioning:
		_t = minf(1.0, _t + delta / TRANSITION_TIME)
		var k := smoothstep(0.0, 1.0, _t)
		var a0 := _from_vector.angle()
		var a1 := target_vector.angle()
		var diff := wrapf(a1 - a0, -PI, PI)
		current_vector = Vector2.from_angle(a0 + diff * k).normalized()
		_apply_space_gravity(current_vector * BASE_GRAVITY)
		if _t >= 1.0:
			transitioning = false
			current_vector = target_vector
			transition_finished.emit()

func _apply_space_gravity(vec: Vector2) -> void:
	if _gravity_area == null:
		return
	_gravity_area.gravity_direction = vec.normalized() if vec.length() > 0.001 else Vector2.DOWN
	_gravity_area.gravity = vec.length()

func gravity_vector() -> Vector2:
	return current_vector

func up_vector() -> Vector2:
	return -current_vector

func tangent_right() -> Vector2:
	return Vector2(current_vector.y, -current_vector.x)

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
