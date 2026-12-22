extends RefCounted
## Gameplay interactive objects. Instantiated by Room via Objects.Crate.new() etc.

class Crate:
	extends RigidBody2D
	var kind := "normal"
	var room = null
	var palette: Dictionary = {}
	var broken := false
	var _t := 0.0

	func setup(crate_kind: String, pal: Dictionary, p_room) -> void:
		kind = crate_kind
		palette = pal
		room = p_room

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 1 | 2 | 4
		contact_monitor = true
		max_contacts_reported = 6
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(27, 27)
		shape.shape = rect
		add_child(shape)
		match kind:
			"heavy":
				mass = 3.2
				gravity_scale = 0.55
				linear_damp = 1.2
			"magnetic":
				mass = 1.2
				gravity_scale = 0.8
			"energy":
				mass = 0.9
				gravity_scale = 0.85
			"breakable":
				mass = 0.8
				gravity_scale = 0.9
			_:
				mass = 1.0
				gravity_scale = 0.85
				linear_damp = 0.8
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_t += delta
		if broken:
			return
		if kind == "magnetic" and room != null and room.magnet_points.size() > 0:
			var best := Vector2.ZERO
			var best_d := 99999.0
			for mp in room.magnet_points:
				var target: Vector2 = room.to_global(mp)
				var d := global_position.distance_to(target)
				if d < best_d:
					best_d = d
					best = target
			if best_d > 8.0:
				var dir := (best - global_position).normalized()
				apply_central_force(dir * 420.0)
		queue_redraw()

	func _on_body_entered(body: Node) -> void:
		if broken:
			return
		var speed := linear_velocity.length()
		if kind == "breakable" and (speed > 170.0 or (body.is_in_group("crate") and body.linear_velocity.length() > 120.0)):
			break_crate()
		elif body.is_in_group("heavy_crate") and kind == "breakable":
			break_crate()
		if body.is_in_group("robot") and speed > 120.0:
			Audio.play_sfx("sfx_hit", 0.8)

	func break_crate() -> void:
		if broken:
			return
		broken = true
		visible = false
		set_deferred("freeze", true)
		set_deferred("collision_layer", 0)
		Audio.play_sfx("sfx_hit", 1.25)
		if room != null and room.has_method("spawn_burst"):
			room.spawn_burst(global_position, Color("#ffb347"), 10)
		queue_free()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var col := UITheme.col(palette, "accent")
		var edge := UITheme.col(palette, "wall_edge")
		var bg := Color(0.42, 0.27, 0.16)
		var border := Color("#c58a52")
		match kind:
			"heavy":
				bg = Color(0.22, 0.24, 0.28)
				border = Color(0.55, 0.60, 0.68)
			"magnetic":
				bg = Color(0.14, 0.16, 0.34)
				border = Color("#5b7bff")
			"energy":
				bg = Color(0.20, 0.11, 0.42)
				border = col
			"breakable":
				bg = Color(0.36, 0.24, 0.12)
				border = Color("#ffb347")
		var r := Rect2(Vector2(-13, -13), Vector2(26, 26))
		if kind == "energy" and bool(GameState.settings.get("glow", true)):
			draw_circle(Vector2.ZERO, 18.0, Color(border.r, border.g, border.b, 0.15 + 0.06 * sin(_t * 4.0)))
		draw_rect(r, bg, true)
		draw_rect(r, border, false, 2.0)
		draw_line(Vector2(-11, -11), Vector2(11, 11), Color(border.r, border.g, border.b, 0.65), 1.6)
		if kind == "magnetic":
			draw_arc(Vector2(0, -1), 6.0, 0.2, PI - 0.2, 12, Color("#ff5c6c"), 2.6)
			draw_rect(Rect2(-7, 0, 4, 6), Color("#ff5c6c"), true)
			draw_rect(Rect2(3, 0, 4, 6), Color("#5b8bff"), true)
		elif kind == "energy":
			draw_rect(Rect2(-5, -5, 10, 10), Color(border.r, border.g, border.b, 0.85), true)
			draw_rect(Rect2(-3, -3, 6, 6), Color(1, 1, 1, 0.8), true)
		elif kind == "breakable":
			draw_polyline(PackedVector2Array([Vector2(-8, -10), Vector2(-2, -2), Vector2(-9, 4), Vector2(-1, 10)]), Color(1, 0.8, 0.4, 0.9), 1.6)
			draw_polyline(PackedVector2Array([Vector2(6, -10), Vector2(2, -1), Vector2(8, 5)]), Color(1, 0.8, 0.4, 0.9), 1.6)
		elif kind == "heavy":
			draw_rect(Rect2(-8, -8, 16, 16), Color(0.35, 0.38, 0.44), false, 1.5)
			draw_circle(Vector2.ZERO, 3.0, border)
		else:
			draw_rect(Rect2(-9, -9, 18, 18), Color(0.55, 0.36, 0.21), false, 1.5)
			draw_line(Vector2(-9, -9), Vector2(9, 9), Color(0.75, 0.52, 0.30), 1.5)
		# small palette indicator light
		draw_circle(Vector2(0, 10), 1.8, Color(edge.r, edge.g, edge.b, 0.8))


class PressureButton:
	extends Area2D
	signal activated
	var channel := -1
	var pressed := false
	var palette: Dictionary = {}
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 2 | 4
		monitoring = true
		monitorable = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(28, 28)
		shape.shape = rect
		add_child(shape)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _on_body(_body: Node) -> void:
		if pressed:
			return
		pressed = true
		Audio.play_sfx("sfx_button")
		activated.emit(channel)
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		draw_circle(Vector2.ZERO, 13.0, Color(0.16, 0.17, 0.32))
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 28, Color(accent.r, accent.g, accent.b, 0.8), 2.0)
		if pressed:
			draw_circle(Vector2.ZERO, 8.0, Color("#4be3a2"))
			draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 24, Color(0.3, 0.9, 0.65, 0.5), 1.5)
		else:
			draw_circle(Vector2.ZERO, 8.0, Color("#ff4d6d"))
			draw_circle(Vector2(-2, -2), 3.0, Color(1, 0.75, 0.8, 0.6))


class Lever:
	extends Area2D
	## Wall/floor lever: activates permanently when the robot touches it.
	signal activated
	var channel := -1
	var pulled := false
	var palette: Dictionary = {}
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 2 | 4
		monitoring = true
		monitorable = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(28, 28)
		shape.shape = rect
		add_child(shape)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _on_body(_body: Node) -> void:
		if pulled:
			return
		pulled = true
		Audio.play_sfx("sfx_button", 0.85)
		activated.emit(channel)
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 12.0, Color(0.16, 0.17, 0.32))
		draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 24, Color(0.65, 0.7, 1.0, 0.55), 1.8)
		var ang := (-PI * 0.35) if not pulled else (PI * 0.35)
		var dir := Vector2.from_angle(ang)
		draw_line(Vector2.ZERO, dir * 15.0, Color(0.82, 0.84, 1.0, 0.95), 4.0, true)
		draw_circle(dir * 15.0, 4.5, Color("#4be3a2") if pulled else Color("#ffb347"))
		draw_circle(Vector2.ZERO, 3.2, Color(0.1, 0.12, 0.28))


class Door:
	extends StaticBody2D
	var opened := false
	var palette: Dictionary = {}
	var is_horizontal := false
	var _open_t := 0.0

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(34, 34)
		shape.shape = rect
		add_child(shape)

	func open() -> void:
		if opened:
			return
		opened = true
		collision_layer = 0
		set_deferred("collision_layer", 0)
		for c in get_children():
			if c is CollisionShape2D:
				c.set_deferred("disabled", true)

	func _process(delta: float) -> void:
		if opened and _open_t < 1.0:
			_open_t = minf(1.0, _open_t + delta * 4.0)
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent := UITheme.col(palette, "accent")
		if opened:
			var a := 1.0 - _open_t
			draw_rect(Rect2(-16, -16, 32, 4), Color(edge.r, edge.g, edge.b, 0.5 * a), true)
			draw_rect(Rect2(-16, 12, 32, 4), Color(edge.r, edge.g, edge.b, 0.5 * a), true)
			return
		draw_rect(Rect2(-16, -16, 32, 32), Color(0.12, 0.14, 0.30), true)
		draw_rect(Rect2(-16, -16, 32, 32), Color(edge.r, edge.g, edge.b, 0.9), false, 2.5)
		for i in range(3):
			draw_line(Vector2(-8, -10 + i * 9), Vector2(8, -10 + i * 9), Color(accent.r, accent.g, accent.b, 0.55), 2.0)
		draw_circle(Vector2.ZERO, 4.5, Color(edge.r, edge.g, edge.b, 0.85))
		draw_circle(Vector2.ZERO, 2.0, Color(0.08, 0.08, 0.2))


class Breakable:
	extends StaticBody2D
	var broken := false
	var palette: Dictionary = {}
	var _area: Area2D

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(36, 36)
		shape.shape = rect
		add_child(shape)
		_area = Area2D.new()
		_area.collision_layer = 0
		_area.collision_mask = 2
		var ashape := CollisionShape2D.new()
		var arect := RectangleShape2D.new()
		arect.size = Vector2(30, 30)
		ashape.shape = arect
		_area.add_child(ashape)
		add_child(_area)
		_area.body_entered.connect(_on_body)

	func _on_body(body: Node) -> void:
		if broken or not body.is_in_group("robot"):
			return
		break_block()

	func break_block() -> void:
		if broken:
			return
		broken = true
		visible = false
		collision_layer = 0
		set_deferred("collision_layer", 0)
		for c in get_children():
			if c is CollisionShape2D:
				c.set_deferred("disabled", true)
		Audio.play_sfx("sfx_hit", 1.1)
		if get_parent() != null and get_parent().has_method("spawn_burst"):
			get_parent().spawn_burst(position, Color("#ffb347"), 8)

	func _draw() -> void:
		if broken:
			return
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		draw_rect(Rect2(-18, -18, 36, 36), Color(0.30, 0.22, 0.18), true)
		draw_rect(Rect2(-18, -18, 36, 36), Color(0.78, 0.55, 0.32, 0.9), false, 2.0)
		var crack := PackedVector2Array([Vector2(-10, -12), Vector2(-2, -3), Vector2(-9, 5), Vector2(2, 13)])
		draw_polyline(crack, Color("#ffc56e"), 2.0)
		draw_line(Vector2(8, -12), Vector2(3, -2), Color("#ffc56e"), 1.6)
		draw_line(Vector2(3, -2), Vector2(10, 7), Color("#ffc56e"), 1.6)


class Platform:
	extends AnimatableBody2D
	var palette: Dictionary = {}
	var active := false
	var start_pos := Vector2.ZERO
	var target_pos := Vector2.ZERO
	var _t := 0.0
	var moving := false

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		sync_to_physics = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(32, 16)
		shape.shape = rect
		add_child(shape)

	func activate() -> void:
		if active:
			return
		active = true
		moving = true
		_t = 0.0
		Audio.play_sfx("sfx_door", 1.25)

	func _physics_process(delta: float) -> void:
		if not moving:
			return
		_t = minf(1.0, _t + delta / 0.75)
		var k := smoothstep(0.0, 1.0, _t)
		position = start_pos.lerp(target_pos, k)
		if _t >= 1.0:
			moving = false

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent2")
		var accent2 := UITheme.col(palette, "accent")
		draw_rect(Rect2(-16, -8, 32, 16), Color(0.15, 0.18, 0.38), true)
		draw_rect(Rect2(-16, -8, 32, 16), Color(accent.r, accent.g, accent.b, 0.9), false, 2.0)
		draw_line(Vector2(-11, 0), Vector2(11, 0), Color(accent2.r, accent2.g, accent2.b, 0.7), 2.0)
		draw_circle(Vector2(-10, 0), 2.0, accent2)
		draw_circle(Vector2(10, 0), 2.0, accent2)


class Hazard:
	extends Area2D
	var kind := "spikes"
	var palette: Dictionary = {}
	var _cooldown := 0.0
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(30, 30) if kind == "spikes" else Vector2(34, 22)
		shape.shape = rect
		add_child(shape)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		else:
			for b in get_overlapping_bodies():
				if b.is_in_group("robot"):
					b.take_damage(1, global_position)
					_cooldown = 0.45
					break
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var hz := UITheme.col(palette, "hazard")
		if kind == "spikes":
			var pts := PackedVector2Array([Vector2(-15, 15), Vector2(-9, -10), Vector2(-3, 15), Vector2(3, -12), Vector2(9, 15), Vector2(15, -10), Vector2(15, 15)])
			draw_colored_polygon(PackedVector2Array([Vector2(-15, 15), Vector2(-9, -10), Vector2(-3, 15)]), Color(0.62, 0.66, 0.8))
			draw_colored_polygon(PackedVector2Array([Vector2(-3, 15), Vector2(3, -12), Vector2(9, 15)]), Color(0.72, 0.76, 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(9, 15), Vector2(15, -10), Vector2(15, 15)]), Color(0.55, 0.60, 0.75))
			draw_line(Vector2(-9, -10), Vector2(-9, 14), Color(1, 1, 1, 0.35), 1.2)
			draw_line(Vector2(3, -12), Vector2(3, 14), Color(1, 1, 1, 0.35), 1.2)
		else:
			var a := 0.55 + 0.25 * sin(_t * 8.0)
			if kind == "laser":
				draw_line(Vector2(-17, 0), Vector2(17, 0), Color(hz.r, hz.g, hz.b, 0.25), 8.0)
				draw_line(Vector2(-17, 0), Vector2(17, 0), Color(hz.r, hz.g, hz.b, a), 2.5)
				draw_circle(Vector2(-16, 0), 4.0, Color(0.7, 0.75, 0.9))
				draw_circle(Vector2(16, 0), 4.0, Color(0.7, 0.75, 0.9))
			else:
				draw_rect(Rect2(-16, -11, 32, 22), Color(hz.r, hz.g, hz.b, 0.12), true)
				draw_rect(Rect2(-16, -11, 32, 22), Color(hz.r, hz.g, hz.b, a), false, 1.8)
				draw_line(Vector2(-12, -7), Vector2(10, 7), Color(hz.r, hz.g, hz.b, a * 0.8), 1.5)


class Portal:
	extends Area2D
	var pair_id := "T"
	var palette: Dictionary = {}
	var room = null
	var _cooldown := 0.0
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2 | 4
		monitoring = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(28, 28)
		shape.shape = rect
		add_child(shape)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		queue_redraw()

	func _on_body(body: Node) -> void:
		if _cooldown > 0.0 or room == null or not body.is_in_group("robot"):
			return
		var other = room.get_portal_target(pair_id)
		if other == null or other == self:
			return
		_cooldown = 0.7
		other._cooldown = 0.7
		Audio.play_sfx("sfx_pickup", 1.4)
		if room.has_method("spawn_burst"):
			room.spawn_burst(global_position, Color("#b46bff"), 10)
			room.spawn_burst(other.global_position, Color("#b46bff"), 10)
		body.velocity = Vector2.ZERO
		body.global_position = other.global_position

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var pulse := 0.75 + 0.25 * sin(_t * 4.5)
		if bool(GameState.settings.get("glow", true)):
			draw_circle(Vector2.ZERO, 17.0, Color(accent.r, accent.g, accent.b, 0.15))
		for i in range(3):
			draw_arc(Vector2.ZERO, 6.0 + i * 4.0 + sin(_t * 3.0 + i) * 1.2, _t * (i + 1), _t * (i + 1) + PI * 1.4, 18, Color(accent2.r, accent2.g, accent2.b, 0.85 * pulse), 2.2)
		draw_circle(Vector2.ZERO, 5.0, Color(0.08, 0.05, 0.22))


class Collectible:
	extends Area2D
	signal collected(uid: String, def_id: String)
	var uid := ""
	var def_id := ""
	var item: Dictionary = {}
	var palette: Dictionary = {}
	var _t := 0.0
	var taken := false

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(26, 26)
		shape.shape = rect
		add_child(shape)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _on_body(body: Node) -> void:
		if taken or not body.is_in_group("robot"):
			return
		taken = true
		Audio.play_sfx("sfx_collect")
		GameState.vibrate(15)
		collected.emit(uid, def_id)
		queue_free()

	func _draw() -> void:
		if item.is_empty():
			return
		var c := Color(str(item.get("color", "#39d5ff")))
		var bob := sin(_t * 3.4) * 3.0
		var p := Vector2(0, bob)
		if bool(GameState.settings.get("glow", true)):
			draw_circle(p, 15.0, Color(c.r, c.g, c.b, 0.16))
			draw_circle(p, 8.0, Color(c.r, c.g, c.b, 0.22))
		var shape_name := str(item.get("shape", "chip"))
		match shape_name:
			"gear":
				for i in range(8):
					var a := TAU * float(i) / 8.0 + _t * 0.8
					draw_line(p + Vector2.from_angle(a) * 6.0, p + Vector2.from_angle(a) * 10.5, c, 3.0)
				draw_arc(p, 6.0, 0, TAU, 16, c, 3.0)
				draw_circle(p, 2.5, Color(0.08, 0.08, 0.2))
			"cube":
				var s := 8.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, -s * 0.5), p + Vector2(s, s * 0.5), p + Vector2(0, s), p + Vector2(-s, s * 0.5), p + Vector2(-s, -s * 0.5)]), Color(c.r, c.g, c.b, 0.85))
				draw_polyline(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, -s * 0.5), p + Vector2(s, s * 0.5), p + Vector2(0, s), p + Vector2(-s, s * 0.5), p + Vector2(-s, -s * 0.5), p + Vector2(0, -s)]), Color(1, 1, 1, 0.9), 1.6)
			"core":
				draw_circle(p, 8.0, c)
				draw_circle(p, 4.0, Color(1, 1, 1, 0.65))
				draw_arc(p, 11.0, _t, _t + PI * 1.4, 16, Color(c.r, c.g, c.b, 0.7), 1.6)
			"shard":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(7, 0), p + Vector2(0, 11), p + Vector2(-7, 0)]), Color(c.r, c.g, c.b, 0.9))
				draw_line(p + Vector2(0, -11), p + Vector2(0, 11), Color(1, 1, 1, 0.7), 1.4)
			_:
				draw_rect(Rect2(p + Vector2(-8, -6), Vector2(16, 12)), c, true)
				draw_rect(Rect2(p + Vector2(-5, -3), Vector2(10, 6)), Color(1, 1, 1, 0.5), false, 1.2)
				for i in range(3):
					draw_line(p + Vector2(-11, -7 + i * 5), p + Vector2(-8, -7 + i * 5), c, 2.0)
					draw_line(p + Vector2(8, -7 + i * 5), p + Vector2(11, -7 + i * 5), c, 2.0)


class StoryPickup:
	extends Area2D
	signal picked(record_id: String)
	var record_id := ""
	var palette: Dictionary = {}
	var taken := false
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(28, 28)
		shape.shape = rect
		add_child(shape)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _on_body(body: Node) -> void:
		if taken or not body.is_in_group("robot"):
			return
		taken = true
		Audio.play_sfx("sfx_pickup")
		picked.emit(record_id)
		queue_free()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent2")
		var p := Vector2(0, sin(_t * 3.0) * 2.5)
		if bool(GameState.settings.get("glow", true)):
			draw_circle(p, 15.0, Color(accent.r, accent.g, accent.b, 0.15))
		draw_rect(Rect2(p + Vector2(-8, -10), Vector2(16, 20)), Color(0.14, 0.18, 0.36), true)
		draw_rect(Rect2(p + Vector2(-8, -10), Vector2(16, 20)), Color(accent.r, accent.g, accent.b, 0.95), false, 1.8)
		for i in range(3):
			draw_line(p + Vector2(-5, -5 + i * 5), p + Vector2(5, -5 + i * 5), Color(accent.r, accent.g, accent.b, 0.75), 1.6)


class ExitPortal:
	extends Area2D
	signal exited
	var locked := false
	var palette: Dictionary = {}
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(26, 34)
		shape.shape = rect
		add_child(shape)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _on_body(body: Node) -> void:
		if not locked and body.is_in_group("robot"):
			exited.emit()

	func unlock() -> void:
		locked = false
		Audio.play_sfx("sfx_button", 1.3)
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var col := Color(1.0, 0.4, 0.5) if locked else UITheme.col(palette, "accent2")
		var accent := UITheme.col(palette, "accent")
		var pulse := 0.8 + 0.2 * sin(_t * 4.0)
		if bool(GameState.settings.get("glow", true)):
			draw_circle(Vector2.ZERO, 24.0, Color(col.r, col.g, col.b, 0.14))
		draw_rect(Rect2(-13, -16, 26, 32), Color(0.08, 0.08, 0.22), true)
		draw_rect(Rect2(-13, -16, 26, 32), Color(col.r, col.g, col.b, 0.95), false, 2.4)
		if locked:
			for i in range(3):
				draw_line(Vector2(-9, -11 + i * 10), Vector2(9, -11 + i * 10), Color(col.r, col.g, col.b, 0.65), 2.0)
			draw_circle(Vector2.ZERO, 6.0, Color(col.r, col.g, col.b, 0.5))
		else:
			for i in range(2):
				draw_arc(Vector2.ZERO, 5.0 + i * 3.5 + sin(_t * 5.0 + i) * 1.0, _t * 2.0, _t * 2.0 + PI * 1.5, 14, Color(col.r, col.g, col.b, pulse), 1.8)
			draw_circle(Vector2.ZERO, 3.2, Color(1, 1, 1, 0.85))
