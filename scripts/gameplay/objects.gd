extends RefCounted
## Gameplay interactive objects. Instantiated by Room via Objects.Crate.new() etc.

class Crate:
	extends RigidBody2D
	var kind := "normal"
	var linked_room = null
	var palette: Dictionary = {}
	var broken := false
	var _t := 0.0

	func setup(crate_kind: String, pal: Dictionary, p_room) -> void:
		kind = crate_kind
		palette = pal
		linked_room = p_room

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
		if kind == "magnetic" and linked_room != null and linked_room.magnet_points.size() > 0:
			var best := Vector2.ZERO
			var best_d := 99999.0
			for mp in linked_room.magnet_points:
				var target: Vector2 = linked_room.to_global(mp)
				var d := global_position.distance_to(target)
				if d < best_d:
					best_d = d
					best = target
			if best_d > 8.0:
				var dir := (best - global_position).normalized()
				apply_central_force(dir * 420.0)
		if GameState.should_redraw_fx(self, delta):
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
			Audio.play_sfx("sfx_crate", 0.9)

	func break_crate() -> void:
		if broken:
			return
		broken = true
		visible = false
		set_deferred("freeze", true)
		set_deferred("collision_layer", 0)
		Audio.play_sfx("sfx_fragile", 1.05)
		if linked_room != null and linked_room.has_method("spawn_burst"):
			linked_room.spawn_burst(global_position, Color("#ffb347"), 10)
		queue_free()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var col := UITheme.col(palette, "accent")
		var edge_col := UITheme.col(palette, "wall_edge")
		var glow_on := GameState.fx_glow_enabled()
		var bg := Color(0.44, 0.29, 0.17)
		var border := Color("#d79a5d")
		var hi := Color(0.85, 0.62, 0.38)
		var inner := Color(0.31, 0.20, 0.12)
		match kind:
			"heavy":
				bg = Color(0.24, 0.26, 0.32)
				border = Color(0.62, 0.68, 0.78)
				hi = Color(0.80, 0.85, 0.93)
				inner = Color(0.14, 0.16, 0.22)
			"magnetic":
				bg = Color(0.14, 0.18, 0.40)
				border = Color("#6f8dff")
				hi = Color("#a9bcff")
				inner = Color(0.07, 0.09, 0.24)
			"energy":
				bg = Color(0.22, 0.11, 0.44)
				border = col
				hi = col.lerp(Color(1, 1, 1), 0.45)
				inner = Color(0.11, 0.05, 0.26)
			"breakable":
				bg = Color(0.38, 0.25, 0.13)
				border = Color("#ffb347")
				hi = Color(1.0, 0.82, 0.5)
				inner = Color(0.24, 0.14, 0.07)
		var r := Rect2(-13, -13, 26, 26)
		draw_rect(Rect2(-11, -10, 26, 26), Color(0, 0, 0, 0.30), true)
		if kind == "energy" and glow_on:
			var gp := 0.15 + 0.06 * sin(_t * 4.0)
			draw_circle(Vector2.ZERO, 19.0, Color(border.r, border.g, border.b, gp * 0.6))
		if kind == "magnetic" and glow_on:
			draw_circle(Vector2.ZERO, 18.0, Color(0.42, 0.55, 1.0, 0.10))
		draw_rect(r, bg, true)
		draw_rect(Rect2(-11, -11, 22, 22), inner, true)
		draw_rect(Rect2(-11, -11, 22, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-11, -11, 2, 22), Color(1, 1, 1, 0.07), true)
		draw_rect(Rect2(-11, 9, 22, 2), Color(0, 0, 0, 0.30), true)
		draw_rect(Rect2(9, -11, 2, 22), Color(0, 0, 0, 0.24), true)
		draw_rect(r, border, false, 2.0, false)
		draw_rect(Rect2(-11, -11, 22, 22), Color(border.r, border.g, border.b, 0.35), false, 1.0, false)
		for corner_v in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var corner: Vector2 = corner_v
			draw_circle(corner, 1.5, hi)
		if kind == "magnetic":
			draw_arc(Vector2(0, -1), 6.4, 0.15, PI - 0.15, 14, Color("#ff5c6c"), 2.8, false)
			draw_rect(Rect2(-8, 0, 4, 6), Color("#ff5c6c"), true)
			draw_rect(Rect2(4, 0, 4, 6), Color("#5b8bff"), true)
			draw_line(Vector2(-6, 0), Vector2(-6, 4), Color("#ff9aa4"), 1.0, false)
			draw_line(Vector2(6, 0), Vector2(6, 4), Color("#9db6ff"), 1.0, false)
		elif kind == "energy":
			var ep := 0.7 + 0.3 * sin(_t * 5.0)
			if glow_on:
				draw_circle(Vector2.ZERO, 8.5, Color(border.r, border.g, border.b, 0.22 * ep))
			var dc := PackedVector2Array([Vector2(0, -7), Vector2(6, 0), Vector2(0, 7), Vector2(-6, 0)])
			draw_colored_polygon(dc, Color(border.r, border.g, border.b, 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -3.4), Vector2(2.8, 0), Vector2(0, 3.4), Vector2(-2.8, 0)]), Color(1, 1, 1, 0.85))
			draw_polyline(PackedVector2Array([dc[0], dc[1], dc[2], dc[3], dc[0]]), hi, 1.2, false)
		elif kind == "breakable":
			draw_rect(Rect2(-9, -9, 18, 18), Color(0, 0, 0, 0.16), true)
			draw_polyline(PackedVector2Array([Vector2(-8, -10), Vector2(-2, -2), Vector2(-9, 4), Vector2(-1, 10)]), Color(1, 0.8, 0.4, 0.95), 1.8, false)
			draw_polyline(PackedVector2Array([Vector2(6, -10), Vector2(2, -1), Vector2(8, 5)]), Color(1, 0.8, 0.4, 0.9), 1.6, false)
			draw_line(Vector2(-2, -2), Vector2(4, -3), Color(1, 0.72, 0.35, 0.7), 1.2, false)
			draw_rect(Rect2(-3, 6, 6, 3), Color("#ffcf7a"), true)
		elif kind == "heavy":
			draw_rect(Rect2(-8, -8, 16, 16), Color(0.38, 0.42, 0.50), false, 1.6, false)
			draw_rect(Rect2(-6, -6, 12, 12), Color(0, 0, 0, 0.22), true)
			draw_circle(Vector2.ZERO, 4.0, border.darkened(0.25))
			draw_circle(Vector2.ZERO, 2.4, hi)
			for corner_v in [Vector2(-10, -10), Vector2(10, -10), Vector2(-10, 10), Vector2(10, 10)]:
				var cx: Vector2 = corner_v
				draw_circle(cx, 1.1, Color(0.9, 0.93, 1.0, 0.6))
		else:
			draw_rect(Rect2(-9, -9, 18, 18), Color(0, 0, 0, 0.16), true)
			draw_line(Vector2(-8, -8), Vector2(8, 8), Color(border.r, border.g, border.b, 0.7), 1.8, false)
			draw_line(Vector2(8, -8), Vector2(-8, 8), Color(border.r, border.g, border.b, 0.45), 1.4, false)
			draw_circle(Vector2.ZERO, 3.0, hi)
			draw_circle(Vector2.ZERO, 1.4, inner)
		if glow_on:
			draw_circle(Vector2(0, 9.5), 3.6, Color(edge_col.r, edge_col.g, edge_col.b, 0.18))
		draw_circle(Vector2(0, 9.5), 1.6, Color(edge_col.r, edge_col.g, edge_col.b, 0.92))


class PressureButton:
	extends Area2D
	signal activated
	var channel := -1
	var channel_requirement := 1
	var channel_progress := 0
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

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _on_body(_body: Node) -> void:
		if pressed:
			return
		pressed = true
		Audio.play_sfx("sfx_button")
		activated.emit(channel)
		queue_redraw()

	func press_from_crate() -> void:
		if pressed:
			return
		pressed = true
		Audio.play_sfx("sfx_button", 0.92)
		activated.emit(channel)
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.5 + 0.5 * sin(_t * 4.5)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0, 0, 0, 0.28), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.12, 0.14, 0.30), true)
		draw_rect(Rect2(-14, -14, 28, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-14, -14, 2, 28), Color(1, 1, 1, 0.08), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(accent.r, accent.g, accent.b, 0.9), false, 2.0, false)
		for corner_v in [Vector2(-11, -11), Vector2(11, -11), Vector2(-11, 11), Vector2(11, 11)]:
			var corner: Vector2 = corner_v
			draw_circle(corner, 1.3, Color(0.80, 0.85, 1.0, 0.65))
		var state_col := Color("#4be3a2") if pressed else Color("#ff4d6d")
		draw_circle(Vector2.ZERO, 10.5, Color(0.05, 0.06, 0.16))
		if glow_on:
			draw_circle(Vector2.ZERO, 14.0, Color(state_col.r, state_col.g, state_col.b, 0.10 + 0.06 * pulse))
		draw_arc(Vector2.ZERO, 10.5, 0.0, TAU, 28, Color(state_col.r, state_col.g, state_col.b, 0.85), 2.0, false)
		var pad_r := 6.6 if pressed else 8.2
		draw_circle(Vector2.ZERO, pad_r + 1.2, Color(0, 0, 0, 0.35))
		draw_circle(Vector2.ZERO, pad_r, state_col)
		draw_circle(Vector2(-pad_r * 0.32, -pad_r * 0.32), pad_r * 0.42, Color(1, 1, 1, 0.45))
		draw_arc(Vector2.ZERO, pad_r, 0.0, TAU, 22, Color(1, 1, 1, 0.35), 1.0, false)
		if pressed:
			draw_arc(Vector2.ZERO, 12.5, 0.0, TAU, 26, Color(0.3, 0.9, 0.65, 0.35 + 0.3 * pulse), 1.4, false)
		else:
			draw_arc(Vector2.ZERO, 12.5 + pulse * 1.5, 0.0, TAU, 26, Color(accent2.r, accent2.g, accent2.b, 0.25 + 0.25 * (1.0 - pulse)), 1.2, false)
		if channel_requirement > 1:
			_draw_lock_pips(accent2.r, accent2.g, accent2.b)

	func _draw_lock_pips(cr: float, cg: float, cb: float) -> void:
		var n: int = mini(channel_requirement, 6)
		var span := float(n - 1) * 4.6
		for i in range(n):
			var px := -span * 0.5 + float(i) * 4.6
			var filled: bool = i < channel_progress
			var col := Color(0.34, 0.92, 0.70, 0.95) if filled else Color(cr, cg, cb, 0.28)
			draw_circle(Vector2(px, 11.8), 1.7, Color(0.03, 0.04, 0.12, 0.85))
			draw_circle(Vector2(px, 11.8), 1.25, col)


class Lever:
	extends Area2D
	## Wall/floor lever: activates permanently when the robot touches it.
	signal activated
	var channel := -1
	var channel_requirement := 1
	var channel_progress := 0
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

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _on_body(_body: Node) -> void:
		if pulled:
			return
		pulled = true
		Audio.play_sfx("sfx_lever", 1.0)
		activated.emit(channel)
		queue_redraw()

	func pull_from_crate() -> void:
		if pulled:
			return
		pulled = true
		Audio.play_sfx("sfx_lever", 0.95)
		activated.emit(channel)
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var state_col := Color("#4be3a2") if pulled else Color("#ffb347")
		var pulse := 0.5 + 0.5 * sin(_t * 3.8)
		draw_rect(Rect2(-13, -13, 26, 26), Color(0, 0, 0, 0.28), true)
		draw_rect(Rect2(-13, -13, 26, 26), Color(0.11, 0.13, 0.28), true)
		draw_rect(Rect2(-13, -13, 26, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-13, -13, 26, 26), Color(accent.r, accent.g, accent.b, 0.85), false, 1.8, false)
		for corner_v in [Vector2(-10, -10), Vector2(10, -10), Vector2(-10, 10), Vector2(10, 10)]:
			var corner: Vector2 = corner_v
			draw_circle(corner, 1.2, Color(0.8, 0.85, 1.0, 0.55))
		if glow_on:
			draw_circle(Vector2.ZERO, 14.0, Color(state_col.r, state_col.g, state_col.b, 0.08 + 0.05 * pulse))
		draw_arc(Vector2.ZERO, 9.0, -PI * 0.85, -PI * 0.15, 14, Color(0.02, 0.03, 0.10, 0.75), 3.0, false)
		draw_arc(Vector2.ZERO, 9.0, -PI * 0.85, -PI * 0.15, 14, Color(accent2.r, accent2.g, accent2.b, 0.30), 1.0, false)
		var ang := (-PI * 0.35) if not pulled else (PI * 0.35)
		var dir := Vector2.from_angle(ang)
		draw_line(Vector2.ZERO, dir * 15.0, Color(0.02, 0.02, 0.08, 0.85), 6.4, false)
		draw_line(Vector2.ZERO, dir * 15.0, Color(0.82, 0.84, 1.0, 0.95), 3.6, false)
		draw_line(Vector2.ZERO, dir * 13.0, Color(1, 1, 1, 0.28), 1.2, false)
		draw_circle(Vector2.ZERO, 4.4, Color(0.03, 0.04, 0.12))
		draw_circle(Vector2.ZERO, 3.3, Color(0.20, 0.22, 0.42))
		draw_circle(Vector2.ZERO, 1.5, accent2)
		if glow_on:
			draw_circle(dir * 15.0, 7.0, Color(state_col.r, state_col.g, state_col.b, 0.18))
		draw_circle(dir * 15.0, 4.8, Color(0.02, 0.02, 0.08, 0.8))
		draw_circle(dir * 15.0, 3.7, state_col)
		draw_circle(dir * 14.2, 1.4, Color(1, 1, 1, 0.55))
		if channel_requirement > 1:
			var n: int = mini(channel_requirement, 6)
			var span := float(n - 1) * 4.6
			for i in range(n):
				var px := -span * 0.5 + float(i) * 4.6
				var filled: bool = i < channel_progress
				var col := Color(0.34, 0.92, 0.70, 0.95) if filled else Color(accent2.r, accent2.g, accent2.b, 0.28)
				draw_circle(Vector2(px, 11.8), 1.7, Color(0.03, 0.04, 0.12, 0.85))
				draw_circle(Vector2(px, 11.8), 1.25, col)


class Door:
	extends StaticBody2D
	var opened := false
	var channel := -1
	var channel_requirement := 1
	var channel_progress := 0
	var palette: Dictionary = {}
	var is_horizontal := false
	var style := "door"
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

	func _physics_process(delta: float) -> void:
		if opened and _open_t < 1.0:
			_open_t = minf(1.0, _open_t + delta * 4.0)
			queue_redraw()

	func _draw_barrier(edge_col: Color, accent: Color, accent2: Color, glow_on: bool) -> void:
		var pulse := 0.62 + 0.38 * sin(Time.get_ticks_msec() * 0.006)
		var hz := Color("#ff6b4d")
		if opened:
			var a := 1.0 - _open_t
			draw_rect(Rect2(-16, -16, 32, 32), Color(0.08, 0.10, 0.22, 0.35 * a), true)
			draw_line(Vector2(-14, -14), Vector2(14, -14), Color(edge_col.r, edge_col.g, edge_col.b, 0.55 * a), 2.0, false)
			draw_line(Vector2(-14, 14), Vector2(14, 14), Color(edge_col.r, edge_col.g, edge_col.b, 0.55 * a), 2.0, false)
			for sx_v in [-15.0, 15.0]:
				var sx: float = float(sx_v)
				draw_rect(Rect2(sx - 2.0, -14.0, 4.0, 28.0), Color(0.08, 0.10, 0.22, 0.85 * a), true)
				draw_circle(Vector2(sx, 0), 4.6, Color(0.05, 0.07, 0.18, a))
				draw_arc(Vector2(sx, 0), 4.2, 0.0, TAU, 14, Color(edge_col.r, edge_col.g, edge_col.b, 0.8 * a), 1.6, false)
			for i in range(2):
				var yy2: float = -6.0 + float(i) * 12.0
				draw_line(Vector2(-12.0, yy2), Vector2(12.0, yy2), Color(hz.r, hz.g, hz.b, 0.16 * a), 3.0, false)
			return
		# grounded shadow + dark metal barrier frame
		draw_rect(Rect2(-16.0, -16.0, 32.0, 32.0), Color(0.0, 0.0, 0.0, 0.34), true)
		draw_rect(Rect2(-16.0, -16.0, 32.0, 32.0), Color(0.075, 0.086, 0.175, 0.98), true)
		draw_rect(Rect2(-14.0, -14.0, 28.0, 28.0), Color(0.030, 0.038, 0.088, 0.96), true)
		draw_line(Vector2(-13.0, -15.0), Vector2(13.0, -15.0), Color(0.78, 0.84, 1.0, 0.32), 1.2, false)
		# warning stripes on the rails
		for i in range(4):
			var wx: float = -13.2 + float(i) * 6.8
			draw_line(Vector2(wx, -13.4), Vector2(wx + 2.4, -10.8), Color(1.0, 0.66, 0.26, 0.74), 1.3, false)
			draw_line(Vector2(wx, 13.4), Vector2(wx + 2.4, 10.8), Color(1.0, 0.66, 0.26, 0.74), 1.3, false)
		# corner clamps with bolts
		for corner_v in [Vector2(-14.0, -14.0), Vector2(14.0, -14.0), Vector2(-14.0, 14.0), Vector2(14.0, 14.0)]:
			var corner: Vector2 = corner_v
			draw_rect(Rect2(corner - Vector2(2.8, 2.8), Vector2(5.6, 5.6)), Color(0.16, 0.19, 0.32, 0.99), true)
			draw_circle(corner, 1.25, Color(0.62, 0.68, 0.84, 0.86))
		# orange-red energy lattice behind the center emitter
		if glow_on:
			draw_rect(Rect2(-12.0, -10.5, 24.0, 21.0), Color(hz.r, hz.g, hz.b, 0.12 + 0.07 * pulse), true)
			draw_line(Vector2(0.0, -12.0), Vector2(0.0, 12.0), Color(hz.r, hz.g, hz.b, 0.20), 9.0, false)
		for i in range(4):
			var yy := -9.6 + float(i) * 6.4
			draw_line(Vector2(-11.0, yy), Vector2(11.0, yy), Color(hz.r, hz.g, hz.b, 0.46 + 0.30 * pulse), 1.9, false)
			draw_line(Vector2(-9.0, yy + 1.7), Vector2(9.0, yy + 1.7), Color(1.0, 1.0, 1.0, 0.16 + 0.14 * pulse), 1.0, false)
		# central emitter lock + cross
		draw_circle(Vector2.ZERO, 6.6, Color(0.045, 0.055, 0.15, 0.96))
		draw_arc(Vector2.ZERO, 6.2, 0.0, TAU, 18, Color(edge_col.r, edge_col.g, edge_col.b, 0.86), 1.6, false)
		if glow_on:
			draw_circle(Vector2.ZERO, 4.6, Color(hz.r, hz.g, hz.b, 0.22 + 0.10 * pulse))
		draw_circle(Vector2.ZERO, 3.4, Color(hz.r, hz.g, hz.b, 0.92))
		draw_line(Vector2(-2.2, 0.0), Vector2(2.2, 0.0), Color(1.0, 1.0, 1.0, 0.94), 1.6, false)
		draw_line(Vector2(0.0, -2.2), Vector2(0.0, 2.2), Color(1.0, 1.0, 1.0, 0.94), 1.6, false)
		if channel_requirement > 1:
			var n: int = mini(channel_requirement, 4)
			var span := float(n - 1) * 4.8
			draw_rect(Rect2(-span * 0.5 - 5.0, 9.1, span + 10.0, 5.8), Color(0.025, 0.032, 0.08, 0.86), true)
			for i in range(n):
				var px := -span * 0.5 + float(i) * 4.8
				var filled: bool = i < channel_progress
				var col := Color(0.34, 0.92, 0.70, 0.95) if filled else Color(accent2.r, accent2.g, accent2.b, 0.34)
				draw_circle(Vector2(px, 12.0), 1.55, col)

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge_col := UITheme.col(palette, "wall_edge")
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		if style == "barrier":
			_draw_barrier(edge_col, accent, accent2, glow_on)
			return
		if opened:
			var a := 1.0 - _open_t
			draw_rect(Rect2(-16, -16, 4, 32), Color(0.10, 0.12, 0.26, a), true)
			draw_rect(Rect2(12, -16, 4, 32), Color(0.10, 0.12, 0.26, a), true)
			draw_line(Vector2(-14, -14), Vector2(-14, 14), Color(edge_col.r, edge_col.g, edge_col.b, 0.75 * a), 1.6, false)
			draw_line(Vector2(14, -14), Vector2(14, 14), Color(edge_col.r, edge_col.g, edge_col.b, 0.75 * a), 1.6, false)
			if glow_on:
				draw_line(Vector2(0, -13), Vector2(0, 13), Color(accent2.r, accent2.g, accent2.b, 0.35 * a), 4.0, false)
			return
		draw_rect(Rect2(-16, -16, 32, 32), Color(0, 0, 0, 0.35), true)
		draw_rect(Rect2(-16, -16, 32, 32), Color(0.10, 0.12, 0.27), true)
		draw_rect(Rect2(-13, -13, 26, 26), Color(0.15, 0.18, 0.36), true)
		draw_rect(Rect2(-13, -13, 26, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-13, -13, 2, 26), Color(1, 1, 1, 0.07), true)
		draw_rect(Rect2(-13, 11, 26, 2), Color(0, 0, 0, 0.30), true)
		draw_line(Vector2(0, -13), Vector2(0, 13), Color(0, 0, 0, 0.35), 1.4, false)
		for i in range(3):
			draw_line(Vector2(-9, -10 + i * 9), Vector2(9, -10 + i * 9), Color(accent.r, accent.g, accent.b, 0.60), 2.0, false)
		for i in range(2):
			draw_rect(Rect2(-12, -6 + i * 12, 3, 6), Color(accent2.r, accent2.g, accent2.b, 0.55), true)
			draw_rect(Rect2(9, -6 + i * 12, 3, 6), Color(accent2.r, accent2.g, accent2.b, 0.55), true)
		draw_rect(Rect2(-16, -16, 32, 32), Color(edge_col.r, edge_col.g, edge_col.b, 0.95), false, 2.4, false)
		for corner_v in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var corner: Vector2 = corner_v
			draw_circle(corner, 1.4, Color(0.85, 0.88, 1.0, 0.6))
		if glow_on:
			draw_circle(Vector2.ZERO, 7.0, Color(edge_col.r, edge_col.g, edge_col.b, 0.14))
		draw_circle(Vector2.ZERO, 5.0, Color(edge_col.r, edge_col.g, edge_col.b, 0.9))
		draw_circle(Vector2.ZERO, 2.6, Color(0.06, 0.07, 0.18))
		draw_circle(Vector2.ZERO, 1.1, accent2)
		if channel_requirement > 1:
			var n: int = mini(channel_requirement, 4)
			var span := float(n - 1) * 4.4
			for i in range(n):
				var px := -span * 0.5 + float(i) * 4.4
				var filled: bool = i < channel_progress
				var col := Color(0.34, 0.92, 0.70, 0.95) if filled else Color(accent2.r, accent2.g, accent2.b, 0.30)
				draw_circle(Vector2(px, 11.2), 1.35, col)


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
		# Must overlap the robot before its 24x26 body is stopped by the
		# 36x36 solid block (half-extent 18 + robot half 12-13 > 30).
		arect.size = Vector2(40, 40)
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
		Audio.play_sfx("sfx_fragile", 1.0)
		if get_parent() != null and get_parent().has_method("spawn_burst"):
			get_parent().spawn_burst(position, Color("#ffb347"), 8)

	func _draw() -> void:
		if broken:
			return
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var amber := Color("#ffc56e")
		var orange := Color("#ff9a3d")
		draw_rect(Rect2(-18, -18, 36, 36), Color(0, 0, 0, 0.30), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.27, 0.19, 0.14), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.35, 0.25, 0.17), true)
		draw_rect(Rect2(-17, -17, 34, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-17, -17, 2, 34), Color(1, 1, 1, 0.07), true)
		draw_rect(Rect2(-17, 15, 34, 2), Color(0, 0, 0, 0.32), true)
		draw_rect(Rect2(15, -17, 2, 34), Color(0, 0, 0, 0.26), true)
		for i in range(3):
			draw_line(Vector2(-13 + i * 4, 15), Vector2(-9 + i * 4, 11), Color(orange.r, orange.g, orange.b, 0.55), 1.6, false)
			draw_line(Vector2(3 + i * 4, -11), Vector2(7 + i * 4, -15), Color(orange.r, orange.g, orange.b, 0.55), 1.6, false)
		var crack := PackedVector2Array([Vector2(-10, -12), Vector2(-2, -3), Vector2(-9, 5), Vector2(2, 13)])
		draw_polyline(crack, Color(0.10, 0.06, 0.03, 0.75), 3.2, false)
		draw_polyline(crack, amber, 1.8, false)
		draw_polyline(PackedVector2Array([Vector2(8, -12), Vector2(3, -2), Vector2(10, 7)]), Color(0.10, 0.06, 0.03, 0.75), 2.8, false)
		draw_polyline(PackedVector2Array([Vector2(8, -12), Vector2(3, -2), Vector2(10, 7)]), amber, 1.6, false)
		draw_line(Vector2(-2, -3), Vector2(4, -5), Color(1, 0.78, 0.42, 0.85), 1.2, false)
		draw_circle(Vector2(2, 13), 2.2, Color(orange.r, orange.g, orange.b, 0.75))
		draw_rect(Rect2(-18, -18, 36, 36), Color(0.86, 0.62, 0.38, 0.95), false, 2.2, false)


class Platform:
	extends AnimatableBody2D
	var palette: Dictionary = {}
	var channel := -1
	var active := false
	var kind := "platform"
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
		Audio.play_sfx("sfx_bridge", 0.95 if kind == "elevator" else 1.05)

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
		var glow_on := GameState.fx_glow_enabled()
		var pulse: float = 0.65 + 0.35 * sin(_t * 3.0) if active else 0.35
		var body_col := Color(0.12, 0.14, 0.32)
		var top_col := Color(0.24, 0.28, 0.55)
		var edge_col := accent
		if kind == "elevator":
			body_col = Color(0.10, 0.20, 0.24)
			top_col = Color(0.18, 0.42, 0.44)
			edge_col = Color("#5be0c8")
		elif kind == "temporary":
			body_col = Color(0.24, 0.16, 0.30)
			top_col = Color(0.46, 0.30, 0.56)
			edge_col = Color("#d58cff")
		draw_rect(Rect2(-15, -5, 32, 15), Color(0, 0, 0, 0.30), true)
		draw_rect(Rect2(-16, -8, 32, 16), body_col, true)
		draw_rect(Rect2(-16, -8, 32, 3), top_col, true)
		draw_rect(Rect2(-16, -8, 32, 1.5), Color(1, 1, 1, 0.18), true)
		draw_rect(Rect2(-16, 4, 32, 3), Color(0, 0, 0, 0.32), true)
		draw_rect(Rect2(-12, -3, 24, 5), Color(0.06, 0.08, 0.20), true)
		if glow_on and active:
			draw_rect(Rect2(-14, 1, 28, 5), Color(edge_col.r, edge_col.g, edge_col.b, 0.16), true)
		draw_line(Vector2(-11, 0), Vector2(11, 0), Color(edge_col.r, edge_col.g, edge_col.b, 0.9), 2.0, false)
		draw_line(Vector2(-14, 6), Vector2(14, 6), Color(edge_col.r, edge_col.g, edge_col.b, 0.55 + 0.35 * pulse), 1.6, false)
		draw_circle(Vector2(-10, 0), 2.4, accent2)
		draw_circle(Vector2(10, 0), 2.4, accent2)
		draw_circle(Vector2(-14, -5), 1.2, Color(0.85, 0.88, 1.0, 0.55))
		draw_circle(Vector2(14, -5), 1.2, Color(0.85, 0.88, 1.0, 0.55))
		draw_rect(Rect2(-16, -8, 32, 16), Color(edge_col.r, edge_col.g, edge_col.b, 0.92), false, 2.0, false)
		if glow_on:
			for tx_v in [-10.0, 10.0]:
				var tx: float = float(tx_v)
				draw_circle(Vector2(tx, 9.0), 3.6, Color(accent2.r, accent2.g, accent2.b, 0.12 + 0.10 * pulse))
				draw_line(Vector2(tx, 7.0), Vector2(tx, 10.0 + pulse * 2.0), Color(accent2.r, accent2.g, accent2.b, 0.45), 1.6, false)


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
		add_to_group("hazard")
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(30, 30) if kind == "spikes" else (Vector2(32, 32) if kind == "acid" or kind == "swing" else Vector2(34, 22))
		shape.shape = rect
		add_child(shape)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		else:
			for b in get_overlapping_bodies():
				if b.is_in_group("robot"):
					if kind == "laser":
						Audio.play_sfx("sfx_laser", 0.95)
					elif kind == "field":
						Audio.play_sfx("sfx_energy", 0.85)
					b.take_damage(1, global_position)
					_cooldown = 0.45
					break
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var hz: Color = UITheme.col(palette, "hazard")
		var glow_on: bool = GameState.fx_glow_enabled()
		if kind == "spikes":
			_draw_spikes(hz, glow_on)
		elif kind == "laser":
			_draw_laser(hz, glow_on)
		elif kind == "acid":
			_draw_acid(glow_on)
		elif kind == "swing":
			_draw_swing(hz, glow_on)
		else:
			_draw_field(hz, glow_on)

	func _blade(base_l: Vector2, base_r: Vector2, tip: Vector2, face_a: Color, face_b: Color, neon: Color, pulse: float, glow_on: bool, seq: int) -> void:
		var ridge := Vector2(lerpf(base_l.x, base_r.x, 0.44), base_l.y)
		if glow_on:
			draw_circle(tip.lerp(Vector2(0.0, -4.0), 0.3), 7.0, Color(neon.r, neon.g, neon.b, 0.030 + 0.030 * pulse))
		draw_colored_polygon(PackedVector2Array([base_l, tip, ridge]), face_a)
		draw_colored_polygon(PackedVector2Array([ridge, tip, base_r]), face_b)
		# bevel ridge and dark outline
		draw_line(tip, ridge, Color(1.0, 1.0, 1.0, 0.46), 1.1, false)
		draw_polyline(PackedVector2Array([base_l, tip, base_r]), Color(0.012, 0.016, 0.040, 0.88), 1.3, false)
		# hot neon cutting edge on the outer facet
		if glow_on:
			draw_line(tip, base_r, Color(neon.r, neon.g, neon.b, 0.16 + 0.10 * pulse), 4.6, false)
		draw_line(tip, base_r, Color(neon.r, neon.g, neon.b, 0.90), 1.7, false)
		draw_line(tip.lerp(base_r, 0.14), tip.lerp(base_r, 0.70), Color(1.0, 0.84, 0.66, 0.76), 1.0, false)
		# traveling glint along the ridge
		var glint_t: float = fposmod(_t * 0.72 + float(seq) * 0.29, 1.0)
		var glint_a: float = clampf(sin(glint_t * PI), 0.0, 1.0) * 0.70
		if glint_a > 0.02:
			var gp := base_l.lerp(tip, glint_t)
			var gp2 := gp.lerp(ridge, 0.55)
			draw_line(gp, gp + Vector2(0.0, 3.6), Color(1.0, 1.0, 1.0, glint_a), 1.3, false)
			draw_line(gp2, gp2 + Vector2(1.2, 2.4), Color(1.0, 0.94, 0.80, glint_a * 0.75), 1.0, false)

	func _draw_spikes(hz: Color, glow_on: bool) -> void:
		var neon: Color = hz.lerp(Color("#ffb347"), 0.45)
		var pulse: float = 0.55 + 0.45 * sin(_t * 4.4)
		# grounded shadow + massive dark metal base plate
		draw_rect(Rect2(-17.0, 7.0, 34.0, 11.0), Color(0.0, 0.0, 0.0, 0.36), true)
		var base_pts := PackedVector2Array([
			Vector2(-17.0, 5.0), Vector2(-14.0, 2.0), Vector2(14.0, 2.0), Vector2(17.0, 5.0),
			Vector2(17.0, 15.0), Vector2(14.0, 18.0), Vector2(-14.0, 18.0), Vector2(-17.0, 15.0)
		])
		draw_colored_polygon(base_pts, Color(0.070, 0.082, 0.145, 0.99))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-14.0, 4.0), Vector2(14.0, 4.0), Vector2(16.0, 7.0), Vector2(-16.0, 7.0)
		]), Color(0.19, 0.21, 0.31, 0.96))
		draw_rect(Rect2(-13.5, 7.0, 27.0, 8.0), Color(0.035, 0.042, 0.085, 0.96), true)
		# side clamps / bolts
		for side_x in [-15.4, 15.4]:
			var sx: float = float(side_x)
			draw_rect(Rect2(sx - 2.0, 4.0, 4.0, 12.0), Color(0.20, 0.23, 0.34, 0.98), true)
			draw_line(Vector2(sx - 1.2, 5.0), Vector2(sx - 1.2, 15.0), Color(0.72, 0.78, 0.92, 0.22), 1.0, false)
		for bv in [Vector2(-15.0, 6.2), Vector2(-15.0, 13.8), Vector2(15.0, 6.2), Vector2(15.0, 13.8)]:
			var bp: Vector2 = bv
			draw_circle(bp, 1.5, Color(0.05, 0.06, 0.12, 0.95))
			draw_circle(bp, 1.0, Color(0.56, 0.62, 0.78, 0.85))
			draw_circle(bp + Vector2(-0.3, -0.3), 0.4, Color(1.0, 1.0, 1.0, 0.72))
		# warning hazard chevrons on the front lip
		for i in range(4):
			var wx: float = -11.2 + float(i) * 6.4
			draw_colored_polygon(PackedVector2Array([
				Vector2(wx, 13.0), Vector2(wx + 3.0, 13.0), Vector2(wx + 5.0, 17.0), Vector2(wx + 2.0, 17.0)
			]), Color(1.0, 0.68, 0.26, 0.82))
			if glow_on:
				draw_line(Vector2(wx + 1.0, 15.0), Vector2(wx + 2.4, 15.0), Color(neon.r, neon.g, neon.b, 0.28 + 0.14 * pulse), 2.0, false)
		# glowing base rail under the blades
		if glow_on:
			draw_line(Vector2(-13.0, 10.8), Vector2(13.0, 10.8), Color(neon.r, neon.g, neon.b, 0.18 + 0.10 * pulse), 5.0, false)
		draw_line(Vector2(-13.0, 10.8), Vector2(13.0, 10.8), Color(neon.r, neon.g, neon.b, 0.86), 1.8, false)
		draw_line(Vector2(-16.0, 4.0), Vector2(-10.0, 4.0), Color(0.92, 0.96, 1.0, 0.34), 1.1, false)
		draw_line(Vector2(10.0, 4.0), Vector2(16.0, 4.0), Color(0.92, 0.96, 1.0, 0.26), 1.1, false)
		# blades: side pair, then the tall center blade on top
		_blade(Vector2(-12.5, 10.0), Vector2(-5.0, 10.0), Vector2(-10.2, -6.2), Color(0.33, 0.37, 0.50, 0.99), Color(0.15, 0.17, 0.26, 0.99), neon, pulse, glow_on, 0)
		_blade(Vector2(5.0, 10.0), Vector2(12.5, 10.0), Vector2(10.2, -6.2), Color(0.40, 0.44, 0.58, 0.99), Color(0.16, 0.18, 0.29, 0.99), neon, pulse, glow_on, 1)
		_blade(Vector2(-6.2, 11.0), Vector2(6.2, 11.0), Vector2(1.2, -14.8), Color(0.49, 0.53, 0.68, 1.0), Color(0.20, 0.23, 0.35, 1.0), neon, pulse, glow_on, 2)
		# blade sockets on the base
		for sx2 in [-8.8, 9.0, 0.2]:
			var sv: Vector2 = Vector2(float(sx2), 11.3)
			draw_rect(Rect2(sv.x - 3.4, sv.y - 1.6, 6.8, 3.2), Color(0.045, 0.052, 0.10, 0.95), true)
			draw_rect(Rect2(sv.x - 2.6, sv.y - 1.2, 5.2, 1.2), Color(0.58, 0.64, 0.80, 0.45), true)
		# sparks and hot tip glints
		for i in range(4):
			var ph: float = fposmod(_t * (1.35 + float(i) * 0.19) + float(i) * 0.31, 1.0)
			var spx: float = -8.0 + float(i) * 5.6 + sin(_t * 5.0 + float(i) * 1.7) * 2.6
			var spy: float = -5.0 - ph * 10.0
			var sa: float = (1.0 - ph) * 0.82
			if glow_on:
				draw_circle(Vector2(spx, spy), 1.35, Color(1.0, 0.70, 0.30, sa * 0.45))
			draw_circle(Vector2(spx, spy), 0.85, Color(1.0, 0.90, 0.62, sa))
		if glow_on:
			var tip_glow: float = 0.35 + 0.25 * pulse
			draw_circle(Vector2(1.2, -14.8), 2.6, Color(neon.r, neon.g, neon.b, tip_glow * 0.32))
			draw_circle(Vector2(1.2, -14.8), 1.1, Color(1.0, 0.95, 0.86, tip_glow))

	func _draw_laser(hz: Color, glow_on: bool) -> void:
		var neon: Color = hz.lerp(Color("#ffb347"), 0.32)
		var pulse: float = 0.55 + 0.45 * sin(_t * 8.0)
		# housing shadow and metal rail
		draw_rect(Rect2(-17.0, -7.5, 34.0, 15.0), Color(0.0, 0.0, 0.0, 0.35), true)
		draw_rect(Rect2(-17.0, -7.5, 34.0, 15.0), Color(0.045, 0.052, 0.115, 0.95), true)
		draw_rect(Rect2(-15.0, -9.0, 30.0, 2.0), Color(0.16, 0.18, 0.28, 0.90), true)
		draw_rect(Rect2(-15.0, 7.0, 30.0, 2.0), Color(0.02, 0.024, 0.055, 0.94), true)
		# caution ticks along housing
		for i in range(5):
			var tx: float = -12.0 + float(i) * 6.0
			draw_line(Vector2(tx, -9.0), Vector2(tx + 2.6, -7.2), Color(1.0, 0.66, 0.26, 0.70), 1.0, false)
		# emitter pods
		for ex_v in [-15.0, 15.0]:
			var ex: float = float(ex_v)
			draw_rect(Rect2(ex - 3.6, -9.5, 7.2, 19.0), Color(0.12, 0.14, 0.23, 0.99), true)
			draw_rect(Rect2(ex - 2.2, -7.4, 4.4, 14.8), Color(0.28, 0.31, 0.45, 0.95), true)
			draw_line(Vector2(ex - 3.0, -8.0), Vector2(ex + 3.0, -8.0), Color(0.92, 0.96, 1.0, 0.30), 1.0, false)
			draw_circle(Vector2(ex, 0.0), 3.1, Color(0.04, 0.05, 0.11, 1.0))
			draw_circle(Vector2(ex, 0.0), 2.0, Color(neon.r, neon.g, neon.b, 0.88))
			draw_circle(Vector2(ex, 0.0), 0.9, Color(1.0, 1.0, 1.0, 0.95))
			for by in [-7.8, 7.8]:
				draw_circle(Vector2(ex, float(by)), 1.0, Color(0.60, 0.66, 0.82, 0.75))
		# neon beam layers
		if glow_on:
			draw_line(Vector2(-13.0, 0.0), Vector2(13.0, 0.0), Color(neon.r, neon.g, neon.b, 0.14 + 0.06 * pulse), 14.0, false)
			draw_line(Vector2(-13.0, 0.0), Vector2(13.0, 0.0), Color(neon.r, neon.g, neon.b, 0.22 + 0.08 * pulse), 7.0, false)
		draw_line(Vector2(-13.0, 0.0), Vector2(13.0, 0.0), Color(neon.r, neon.g, neon.b, 0.42), 4.2, false)
		draw_line(Vector2(-13.0, 0.0), Vector2(13.0, 0.0), Color(neon.r, neon.g, neon.b, 0.70 + 0.28 * pulse), 2.6, false)
		draw_line(Vector2(-12.5, 0.0), Vector2(12.5, 0.0), Color(1.0, 0.96, 0.90, 0.82), 1.0, false)
		# traveling energy pulses and tick marks
		var px: float = fposmod(_t * 34.0, 24.0) - 12.0
		if glow_on:
			draw_circle(Vector2(px, 0.0), 3.0, Color(neon.r, neon.g, neon.b, 0.40))
		draw_circle(Vector2(px, 0.0), 1.4, Color(1.0, 0.98, 0.92, 0.92))
		for dx in [-6.0, 0.0, 6.0]:
			var cxp: float = float(dx)
			draw_line(Vector2(cxp - 1.4, -3.4), Vector2(cxp + 1.4, 0.0), Color(1.0, 0.88, 0.66, 0.55), 1.0, false)
			draw_line(Vector2(cxp + 1.4, 0.0), Vector2(cxp - 1.4, 3.4), Color(1.0, 0.88, 0.66, 0.55), 1.0, false)

	func _draw_field(hz: Color, glow_on: bool) -> void:
		var neon: Color = hz.lerp(Color("#ff7a59"), 0.35)
		var pulse: float = 0.60 + 0.40 * sin(_t * 5.2)
		# dark metal frame and glass energy core
		draw_rect(Rect2(-16.0, -16.0, 32.0, 32.0), Color(0.0, 0.0, 0.0, 0.32), true)
		draw_rect(Rect2(-17.0, -17.0, 34.0, 34.0), Color(0.072, 0.082, 0.16, 0.99), true)
		draw_rect(Rect2(-15.0, -15.0, 30.0, 30.0), Color(0.020, 0.025, 0.065, 0.97), true)
		draw_rect(Rect2(-13.5, -13.5, 27.0, 11.0), Color(0.22, 0.26, 0.44, 0.10), true)
		if glow_on:
			draw_rect(Rect2(-14.0, -14.0, 28.0, 28.0), Color(neon.r, neon.g, neon.b, 0.10 + 0.06 * pulse), true)
			draw_circle(Vector2.ZERO, 15.0, Color(neon.r, neon.g, neon.b, 0.06 + 0.04 * pulse))
		# scrolling energy lattice
		for i in range(4):
			var yy: float = -10.0 + float(i) * 6.6
			draw_line(Vector2(-11.0, yy), Vector2(11.0, yy), Color(neon.r, neon.g, neon.b, 0.22 + 0.16 * pulse), 1.3, false)
			draw_line(Vector2(-9.0, yy + 1.9), Vector2(9.0, yy + 1.9), Color(1.0, 1.0, 1.0, 0.08 + 0.07 * pulse), 1.0, false)
		draw_line(Vector2(-10.0, -10.0), Vector2(10.0, 10.0), Color(neon.r, neon.g, neon.b, 0.52), 1.6, false)
		draw_line(Vector2(10.0, -10.0), Vector2(-10.0, 10.0), Color(neon.r, neon.g, neon.b, 0.52), 1.6, false)
		var sx: float = fposmod(_t * 16.0, 24.0) - 12.0
		if glow_on:
			draw_line(Vector2(sx, -12.5), Vector2(sx, 12.5), Color(neon.r, neon.g, neon.b, 0.18), 4.4, false)
		draw_line(Vector2(sx, -12.5), Vector2(sx, 12.5), Color(1.0, 0.86, 0.70, 0.42), 1.1, false)
		# frame border + corner clamps
		draw_rect(Rect2(-17.0, -17.0, 34.0, 34.0), Color(0.36, 0.41, 0.58, 0.82), false, 1.8, false)
		draw_line(Vector2(-15.0, -17.0), Vector2(15.0, -17.0), Color(0.72, 0.78, 0.94, 0.24), 1.2, false)
		for corner_v in [Vector2(-14.5, -14.5), Vector2(14.5, -14.5), Vector2(-14.5, 14.5), Vector2(14.5, 14.5)]:
			var corner: Vector2 = corner_v
			draw_rect(Rect2(corner - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), Color(0.20, 0.23, 0.36, 0.99), true)
			draw_circle(corner, 1.5, Color(neon.r, neon.g, neon.b, 0.88))
			draw_circle(corner + Vector2(-0.3, -0.3), 0.55, Color(1.0, 1.0, 1.0, 0.85))
		# central warning diamond
		var dc := Vector2(0.0, 0.0)
		if glow_on:
			draw_circle(dc, 9.2, Color(neon.r, neon.g, neon.b, 0.10 + 0.06 * pulse))
		var diamond := PackedVector2Array([
			dc + Vector2(0.0, -7.0), dc + Vector2(7.0, 0.0), dc + Vector2(0.0, 7.0), dc + Vector2(-7.0, 0.0)
		])
		draw_colored_polygon(diamond, Color(0.055, 0.058, 0.115, 0.92))
		var outline := PackedVector2Array(diamond)
		outline.append(diamond[0])
		draw_polyline(outline, Color(neon.r, neon.g, neon.b, 0.88), 1.6, false)
		draw_line(dc + Vector2(0.0, -3.2), dc + Vector2(0.0, 1.0), Color(1.0, 0.86, 0.62, 0.96), 1.6, false)
		draw_circle(dc + Vector2(0.0, 3.4), 1.0, Color(1.0, 0.86, 0.62, 0.96))

	func _draw_acid(glow_on: bool) -> void:
		var acid: Color = Color("#8dff5a") if glow_on else Color("#5fc74a")
		var pulse: float = 0.65 + 0.35 * sin(_t * 3.8)
		# metal containment tray
		draw_rect(Rect2(-17.0, -17.0, 34.0, 34.0), Color(0.0, 0.0, 0.0, 0.30), true)
		draw_rect(Rect2(-17.0, -17.0, 34.0, 34.0), Color(0.065, 0.078, 0.125, 0.99), true)
		draw_rect(Rect2(-15.0, -15.0, 30.0, 30.0), Color(0.035, 0.085, 0.062, 0.95), true)
		draw_rect(Rect2(-15.0, -15.0, 30.0, 2.2), Color(0.20, 0.23, 0.33, 0.92), true)
		draw_rect(Rect2(-15.0, 12.8, 30.0, 2.2), Color(0.035, 0.045, 0.085, 0.95), true)
		if glow_on:
			draw_rect(Rect2(-14.0, -13.0, 28.0, 26.0), Color(acid.r, acid.g, acid.b, 0.14 + 0.08 * pulse), true)
		# acid liquid and moving waves
		draw_rect(Rect2(-13.0, -11.0, 26.0, 22.0), Color(acid.r * 0.35, acid.g * 0.45, acid.b * 0.32, 0.68), true)
		for i in range(3):
			var yy: float = 5.0 + float(i) * 4.0
			var pts := PackedVector2Array()
			for j in range(8):
				var xx: float = -12.0 + float(j) * 3.45
				pts.append(Vector2(xx, yy + sin(_t * 3.2 + float(j) * 0.9 + float(i)) * 1.9))
			draw_polyline(pts, Color(acid.r, acid.g, acid.b, 0.78 - float(i) * 0.16), 1.7, false)
		# bubbles and toxic glow
		for i in range(4):
			var bx: float = -9.0 + float(i) * 6.0
			var by: float = -8.0 + sin(_t * 2.4 + float(i) * 1.6) * 4.2
			var br: float = 1.8 + 0.5 * sin(_t * 4.0 + float(i))
			draw_circle(Vector2(bx, by), br, Color(acid.r, acid.g, acid.b, 0.72 * pulse))
			draw_circle(Vector2(bx - 0.5, by - 0.5), br * 0.35, Color(1.0, 1.0, 0.86, 0.55))
		# neon acid rim + corner bolts + tiny hazard tape
		draw_rect(Rect2(-15.0, -15.0, 30.0, 30.0), Color(acid.r, acid.g, acid.b, 0.80), false, 1.8, false)
		if glow_on:
			draw_rect(Rect2(-14.0, -14.0, 28.0, 28.0), Color(acid.r, acid.g, acid.b, 0.10 + 0.06 * pulse), false, 3.0, false)
		for corner_v in [Vector2(-15.0, -15.0), Vector2(15.0, -15.0), Vector2(-15.0, 15.0), Vector2(15.0, 15.0)]:
			var corner: Vector2 = corner_v
			draw_circle(corner, 2.1, Color(0.14, 0.16, 0.25, 1.0))
			draw_circle(corner, 1.1, Color(0.66, 0.72, 0.86, 0.82))
		for i in range(3):
			var tx: float = -8.0 + float(i) * 8.0
			draw_line(Vector2(tx, 13.6), Vector2(tx + 3.4, 15.4), Color(1.0, 0.70, 0.26, 0.80), 1.4, false)

	func _draw_swing(hz: Color, glow_on: bool) -> void:
		var neon: Color = hz.lerp(Color("#ffb347"), 0.35)
		var pulse: float = 0.55 + 0.45 * sin(_t * 7.0)
		var sw: float = sin(_t * 3.4) * 0.75
		var bl := Vector2(sin(sw), cos(sw))
		var pivot := Vector2(0.0, -12.0)
		var arm_end := pivot + bl * 12.5
		var blade_c := arm_end
		# ceiling mount plate
		draw_rect(Rect2(-16.0, -17.0, 32.0, 34.0), Color(0.10, 0.05, 0.16, 0.18), true)
		draw_rect(Rect2(-10.0, -17.0, 20.0, 6.0), Color(0.15, 0.17, 0.27, 0.98), true)
		draw_rect(Rect2(-8.0, -15.8, 16.0, 1.4), Color(0.78, 0.84, 0.96, 0.28), true)
		for bx in [-7.0, 7.0]:
			draw_circle(Vector2(float(bx), -14.0), 1.3, Color(0.62, 0.68, 0.84, 0.82))
		# motion telegraph arc
		draw_arc(pivot, 18.0, PI * 0.5 - 0.82, PI * 0.5 + 0.82, 18, Color(neon.r, neon.g, neon.b, 0.20), 1.4, false)
		# chain rod
		draw_line(pivot, arm_end, Color(0.025, 0.030, 0.07, 0.95), 4.4, false)
		draw_line(pivot, arm_end, Color(0.52, 0.57, 0.72, 0.86), 2.2, false)
		draw_line(pivot + Vector2(0.0, 1.5), arm_end + Vector2(0.0, 1.5), Color(0.80, 0.86, 1.0, 0.30), 1.1, false)
		draw_circle(pivot, 3.4, Color(0.08, 0.10, 0.19, 1.0))
		draw_circle(pivot, 2.0, Color(0.55, 0.60, 0.78, 0.92))
		draw_circle(pivot, 0.8, Color(neon.r, neon.g, neon.b, 0.90))
		# rotating saw blade
		var rot: float = _t * 5.6
		var teeth := 10
		var saw := PackedVector2Array()
		for i in range(teeth * 2):
			var ang: float = rot + TAU * float(i) / float(teeth * 2)
			var rad: float = 8.7 if i % 2 == 0 else 6.4
			saw.append(blade_c + Vector2(cos(ang), sin(ang)) * rad)
		if glow_on:
			draw_circle(blade_c, 11.5, Color(neon.r, neon.g, neon.b, 0.09 + 0.05 * pulse))
		draw_colored_polygon(saw, Color(0.24, 0.27, 0.39, 0.98))
		var saw_outline := PackedVector2Array(saw)
		saw_outline.append(saw[0])
		draw_polyline(saw_outline, Color(neon.r, neon.g, neon.b, 0.88), 1.5, false)
		draw_arc(blade_c, 5.1, 0.0, TAU, 20, Color(0.70, 0.76, 0.92, 0.68), 1.8, false)
		draw_arc(blade_c, 3.4, 0.0, TAU, 16, Color(neon.r, neon.g, neon.b, 0.75), 1.3, false)
		draw_circle(blade_c, 2.4, Color(0.06, 0.08, 0.15, 1.0))
		draw_circle(blade_c, 1.2, Color(1.0, 0.88, 0.60, 0.90))
		for i in range(3):
			var ang2: float = rot * 1.7 + TAU * float(i) / 3.0
			draw_line(blade_c + Vector2(cos(ang2), sin(ang2)) * 3.8, blade_c + Vector2(cos(ang2), sin(ang2)) * 5.8, Color(1.0, 1.0, 1.0, 0.28), 1.0, false)
		# hot edge glints
		for i in range(2):
			var gp: Vector2 = blade_c + Vector2(cos(rot + float(i) * PI), sin(rot + float(i) * PI)) * 8.3
			if glow_on:
				draw_circle(gp, 2.2, Color(neon.r, neon.g, neon.b, 0.34 * pulse))
			draw_circle(gp, 0.9, Color(1.0, 0.94, 0.76, 0.78))


class Portal:
	extends Area2D
	var pair_id := "T"
	var palette: Dictionary = {}
	var linked_room = null
	var channel := -1
	var active := true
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

	func _physics_process(delta: float) -> void:
		_t += delta
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _on_body(body: Node) -> void:
		if _cooldown > 0.0 or linked_room == null or not active or not body.is_in_group("robot"):
			return
		var other = linked_room.get_portal_target(pair_id)
		if other == null or other == self or not other.active:
			return
		_cooldown = 0.7
		other._cooldown = 0.7
		Audio.play_sfx("sfx_portal", 1.0)
		if linked_room.has_method("spawn_burst"):
			linked_room.spawn_burst(global_position, Color("#b46bff"), 10)
			linked_room.spawn_burst(other.global_position, Color("#b46bff"), 10)
		body.velocity = Vector2.ZERO
		body.global_position = other.global_position

	func set_active(v: bool) -> void:
		if active == v:
			return
		active = v
		if active:
			_cooldown = 0.35
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.75 + 0.25 * sin(_t * 4.5)
		if not active:
			# Channel-gated portal offline: dormant floor socket.
			draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 28, Color(0.30, 0.32, 0.44, 0.42), 1.6, false)
			draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 22, Color(0.24, 0.26, 0.36, 0.32), 1.2, false)
			for i in range(4):
				var a := TAU * float(i) / 4.0 + PI * 0.25
				draw_circle(Vector2(cos(a), sin(a)) * 12.5, 1.5, Color(0.42, 0.44, 0.58, 0.5))
			draw_circle(Vector2.ZERO, 2.2, Color(0.42, 0.44, 0.58, 0.45))
			return
		if glow_on:
			draw_circle(Vector2.ZERO, 19.0, Color(accent.r, accent.g, accent.b, 0.12 + 0.04 * pulse))
			draw_circle(Vector2.ZERO, 12.0, Color(accent2.r, accent2.g, accent2.b, 0.09))
		draw_circle(Vector2.ZERO, 14.0, Color(0.06, 0.04, 0.18, 0.85))
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 30, Color(accent.r, accent.g, accent.b, 0.65), 1.8, false)
		for i in range(3):
			draw_arc(Vector2.ZERO, 6.0 + i * 4.0 + sin(_t * 3.0 + i) * 1.2, _t * (i + 1), _t * (i + 1) + PI * 1.4, 18, Color(accent2.r, accent2.g, accent2.b, 0.85 * pulse), 2.2, false)
		draw_circle(Vector2.ZERO, 5.0, Color(0.03, 0.02, 0.10))
		draw_circle(Vector2.ZERO, 2.8 + sin(_t * 5.0) * 0.5, Color(accent2.r, accent2.g, accent2.b, 0.75))
		draw_circle(Vector2.ZERO, 1.3, Color(1, 1, 1, 0.9))
		for i in range(4):
			var a := _t * 1.6 + TAU * float(i) / 4.0
			var op := Vector2(cos(a), sin(a)) * 10.0
			draw_circle(op, 1.3, Color(accent2.r, accent2.g, accent2.b, 0.8))


class Collectible:
	extends Area2D
	signal collected(uid: String, def_id: String)
	var uid := ""
	var def_id := ""
	var item: Dictionary = {}
	var palette: Dictionary = {}
	var linked_room = null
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

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _on_body(body: Node) -> void:
		if taken or not body.is_in_group("robot"):
			return
		taken = true
		Audio.play_sfx("sfx_collect", 0.96 + randf() * 0.08)
		GameState.vibrate(15)
		if linked_room != null and is_instance_valid(linked_room) and linked_room.has_method("spawn_burst"):
			var c := Color(str(item.get("color", "#39d5ff")))
			linked_room.spawn_burst(global_position, c, 12)
		collected.emit(uid, def_id)
		queue_free()

	func _draw() -> void:
		if item.is_empty():
			return
		var c := Color(str(item.get("color", "#39d5ff")))
		var bob := sin(_t * 3.4) * 3.0
		var p := Vector2(0, bob)
		var glow_on := GameState.fx_glow_enabled()
		draw_arc(Vector2(0, 12), 9.0, 0.0, TAU, 18, Color(c.r, c.g, c.b, 0.22), 1.4, false)
		if glow_on:
			draw_circle(p, 17.0, Color(c.r, c.g, c.b, 0.12))
			draw_circle(p, 9.0, Color(c.r, c.g, c.b, 0.20))
			draw_line(p + Vector2(0, -10), p + Vector2(0, -19), Color(c.r, c.g, c.b, 0.20), 2.0, false)
		for i in range(4):
			var a := _t * 1.8 + TAU * float(i) / 4.0
			var sp := p + Vector2(cos(a), sin(a) * 0.65) * 13.0
			draw_circle(sp, 1.2, Color(1, 1, 1, 0.55 + 0.3 * sin(_t * 4.0 + float(i))))
		var shape_name := str(item.get("shape", "chip"))
		match shape_name:
			"gear":
				for i in range(8):
					var a := TAU * float(i) / 8.0 + _t * 0.8
					draw_line(p + Vector2.from_angle(a) * 6.0, p + Vector2.from_angle(a) * 10.5, c, 3.0, false)
				draw_arc(p, 6.0, 0, TAU, 16, c, 3.0, false)
				draw_circle(p, 2.5, Color(0.08, 0.08, 0.2))
			"cube":
				var s := 8.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, -s * 0.5), p + Vector2(s, s * 0.5), p + Vector2(0, s), p + Vector2(-s, s * 0.5), p + Vector2(-s, -s * 0.5)]), Color(c.r, c.g, c.b, 0.85))
				draw_polyline(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, -s * 0.5), p + Vector2(s, s * 0.5), p + Vector2(0, s), p + Vector2(-s, s * 0.5), p + Vector2(-s, -s * 0.5), p + Vector2(0, -s)]), Color(1, 1, 1, 0.9), 1.6, false)
			"core":
				draw_circle(p, 8.0, c)
				draw_circle(p, 4.0, Color(1, 1, 1, 0.65))
				draw_arc(p, 11.0, _t, _t + PI * 1.4, 16, Color(c.r, c.g, c.b, 0.7), 1.6, false)
			"shard":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(7, 0), p + Vector2(0, 11), p + Vector2(-7, 0)]), Color(c.r, c.g, c.b, 0.9))
				draw_line(p + Vector2(0, -11), p + Vector2(0, 11), Color(1, 1, 1, 0.7), 1.4, false)
			_:
				draw_rect(Rect2(p + Vector2(-9, -7), Vector2(18, 14)), Color(0.04, 0.06, 0.16, 0.85), true)
				draw_rect(Rect2(p + Vector2(-8, -6), Vector2(16, 12)), c, true)
				draw_rect(Rect2(p + Vector2(-5, -3), Vector2(10, 6)), Color(1, 1, 1, 0.5), false, 1.2, false)
				for i in range(3):
					draw_line(p + Vector2(-11, -7 + i * 5), p + Vector2(-8, -7 + i * 5), c, 2.0, false)
					draw_line(p + Vector2(8, -7 + i * 5), p + Vector2(11, -7 + i * 5), c, 2.0, false)


class StoryPickup:
	extends Area2D
	signal picked(record_id: String)
	var record_id := ""
	var palette: Dictionary = {}
	var linked_room = null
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

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _on_body(body: Node) -> void:
		if taken or not body.is_in_group("robot"):
			return
		taken = true
		Audio.play_sfx("sfx_pickup")
		if linked_room != null and is_instance_valid(linked_room) and linked_room.has_method("spawn_burst"):
			linked_room.spawn_burst(global_position, Color(str(palette.get("accent2", "#39d5ff"))), 10)
		picked.emit(record_id)
		queue_free()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent2")
		var accent2 := UITheme.col(palette, "accent")
		var glow_on := GameState.fx_glow_enabled()
		var p := Vector2(0, sin(_t * 3.0) * 2.5)
		var pulse := 0.6 + 0.4 * sin(_t * 4.0)
		if glow_on:
			draw_circle(p, 17.0, Color(accent.r, accent.g, accent.b, 0.12 + 0.05 * pulse))
		draw_rect(Rect2(p + Vector2(-9, -11), Vector2(18, 22)), Color(0, 0, 0, 0.30), true)
		draw_rect(Rect2(p + Vector2(-9, -11), Vector2(18, 22)), Color(0.12, 0.16, 0.34), true)
		draw_rect(Rect2(p + Vector2(-7, -9), Vector2(14, 16)), Color(0.07, 0.09, 0.22), true)
		draw_rect(Rect2(p + Vector2(-9, -11), Vector2(18, 2)), Color(1, 1, 1, 0.12), true)
		for i in range(3):
			draw_line(p + Vector2(-5, -5 + i * 5), p + Vector2(5, -5 + i * 5), Color(accent.r, accent.g, accent.b, 0.75), 1.6, false)
		draw_rect(Rect2(p + Vector2(-9, -11), Vector2(18, 22)), Color(accent.r, accent.g, accent.b, 0.95), false, 1.8, false)
		draw_colored_polygon(PackedVector2Array([p + Vector2(5, -11), p + Vector2(9, -11), p + Vector2(9, -7)]), Color(accent.r, accent.g, accent.b, 0.8))
		draw_circle(p + Vector2(5.5, 9.0), 1.4, Color(accent2.r, accent2.g, accent2.b, 0.9))
		if glow_on:
			draw_arc(p, 14.0, _t * 1.2, _t * 1.2 + PI * 1.1, 16, Color(accent.r, accent.g, accent.b, 0.35), 1.2, false)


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

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _on_body(body: Node) -> void:
		if not locked and body.is_in_group("robot"):
			exited.emit()

	func unlock() -> void:
		locked = false
		Audio.play_sfx("sfx_portal", 1.15)
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var col := Color(1.0, 0.4, 0.5) if locked else UITheme.col(palette, "accent2")
		var accent := UITheme.col(palette, "accent")
		var edge_col := UITheme.col(palette, "wall_edge")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.8 + 0.2 * sin(_t * 4.0)
		if glow_on:
			draw_circle(Vector2.ZERO, 27.0, Color(col.r, col.g, col.b, 0.12))
			draw_rect(Rect2(-15, -18, 30, 36), Color(col.r, col.g, col.b, 0.08), true)
		draw_rect(Rect2(-13, -16, 26, 32), Color(0.07, 0.07, 0.20), true)
		draw_rect(Rect2(-13, -16, 26, 3), Color(0.20, 0.22, 0.48), true)
		draw_rect(Rect2(-13, 13, 26, 3), Color(0.04, 0.04, 0.14), true)
		draw_rect(Rect2(-13, -16, 3, 32), Color(0.15, 0.17, 0.40), true)
		draw_rect(Rect2(10, -16, 3, 32), Color(0.15, 0.17, 0.40), true)
		for i in range(4):
			var yy := -10.0 + float(i) * 7.0
			draw_rect(Rect2(-11, yy, 2.0, 3.5), Color(col.r, col.g, col.b, 0.45 + 0.25 * pulse), true)
			draw_rect(Rect2(9, yy, 2.0, 3.5), Color(col.r, col.g, col.b, 0.45 + 0.25 * pulse), true)
		draw_rect(Rect2(-13, -16, 26, 32), Color(col.r, col.g, col.b, 0.95), false, 2.4, false)
		for corner_v in [Vector2(-13, -16), Vector2(13, -16), Vector2(-13, 16), Vector2(13, 16)]:
			var corner: Vector2 = corner_v
			draw_circle(corner, 1.8, edge_col)
		if locked:
			for i in range(3):
				draw_line(Vector2(-9, -11 + i * 10), Vector2(9, -11 + i * 10), Color(col.r, col.g, col.b, 0.65), 2.4, false)
			draw_circle(Vector2.ZERO, 6.5, Color(col.r, col.g, col.b, 0.35))
			draw_circle(Vector2.ZERO, 4.8, Color(0.08, 0.06, 0.16))
			draw_arc(Vector2.ZERO, 3.2, 0.0, TAU, 14, Color(col.r, col.g, col.b, 0.8), 1.6, false)
		else:
			draw_circle(Vector2.ZERO, 10.0, Color(col.r, col.g, col.b, 0.10 + 0.06 * pulse))
			for i in range(2):
				draw_arc(Vector2.ZERO, 5.0 + i * 3.5 + sin(_t * 5.0 + i) * 1.0, _t * 2.0, _t * 2.0 + PI * 1.5, 14, Color(col.r, col.g, col.b, pulse), 1.8, false)
			draw_arc(Vector2.ZERO, 11.0, -PI * 0.5, PI * 0.5, 12, Color(accent.r, accent.g, accent.b, 0.6), 1.4, false)
			draw_circle(Vector2.ZERO, 3.2, Color(1, 1, 1, 0.85))
			draw_line(Vector2(0, -12), Vector2(0, -14), Color(col.r, col.g, col.b, 0.8), 1.8, false)


class Bridge:
	extends StaticBody2D
	## Channel-gated hard-light bridge cell spanning a broken corridor.
	## Inactive: gap blocker (solid, no deck). Active: passable lit deck.
	var active := false
	var channel := -1
	var palette: Dictionary = {}
	var _shape: CollisionShape2D = null
	var _t := 0.0
	var _active_t := 0.0

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		_shape = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(36, 36)
		_shape.shape = rect
		add_child(_shape)

	func activate() -> void:
		if active:
			return
		active = true
		_active_t = 0.0
		collision_layer = 0
		set_deferred("collision_layer", 0)
		if _shape != null:
			_shape.set_deferred("disabled", true)
		queue_redraw()

	func _physics_process(delta: float) -> void:
		_t += delta
		if active:
			_active_t = minf(1.0, _active_t + delta * 3.2)
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		if not active:
			var a := 0.32 + 0.16 * sin(_t * 2.6)
			draw_rect(Rect2(-17, -17, 34, 34), Color(0.03, 0.04, 0.10, 0.78), true)
			for i in range(5):
				var yy := -14.0 + float(i) * 7.0
				draw_line(Vector2(-15, yy), Vector2(15, yy + 8.0), Color(edge.r, edge.g, edge.b, a * 0.28), 1.4, false)
				draw_line(Vector2(-15, yy + 8.0), Vector2(15, yy), Color(edge.r, edge.g, edge.b, a * 0.20), 1.0, false)
			draw_rect(Rect2(-16, -16, 32, 32), Color(0.78, 0.30, 0.26, a * 0.55), false, 1.8, false)
			draw_rect(Rect2(-12, -12, 24, 24), Color(0.78, 0.30, 0.26, a * 0.25), false, 1.0, false)
			for c_v in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15)]:
				var c: Vector2 = c_v
				draw_circle(c, 2.2, Color(edge.r, edge.g, edge.b, 0.70))
				draw_line(c, c + Vector2(1 if c.x < 0 else -1, 0) * 5.0, Color(edge.r, edge.g, edge.b, 0.72), 1.4, false)
			return
		var k := smoothstep(0.0, 1.0, _active_t)
		var pulse := 0.72 + 0.28 * sin(_t * 4.0)
		draw_rect(Rect2(-16, -16, 32, 32), Color(0.03, 0.05, 0.14, 0.88 * k), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.11, 0.15, 0.34, 0.96 * k), true)
		draw_rect(Rect2(-14, -14, 28, 3), Color(0.24, 0.30, 0.58, k), true)
		draw_rect(Rect2(-14, -14, 3, 28), Color(0.20, 0.25, 0.50, k), true)
		draw_rect(Rect2(-14, 11, 28, 3), Color(0, 0, 0, 0.32 * k), true)
		draw_rect(Rect2(11, -14, 3, 28), Color(0, 0, 0, 0.28 * k), true)
		for i in range(3):
			var xx := -9.0 + float(i) * 9.0
			draw_line(Vector2(xx, -11), Vector2(xx + 5.0, 11), Color(accent2.r, accent2.g, accent2.b, 0.36 * k), 1.5, false)
			draw_line(Vector2(xx + 5.0, 11), Vector2(xx, -11), Color(1, 1, 1, 0.10 * k), 1.0, false)
		draw_rect(Rect2(-16, -16, 32, 32), Color(edge.r, edge.g, edge.b, 0.95 * k), false, 2.2, false)
		if glow_on:
			draw_rect(Rect2(-17, -17, 34, 34), Color(edge.r, edge.g, edge.b, 0.10 + 0.06 * pulse), false, 4.0, false)
			for c_v in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15)]:
				var c: Vector2 = c_v
				draw_circle(c, 4.0, Color(edge.r, edge.g, edge.b, 0.22 * pulse))
		for c_v in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15)]:
			var c: Vector2 = c_v
			draw_circle(c, 1.9, Color(edge.r, edge.g, edge.b, 0.95 * k))
			draw_circle(c, 0.9, Color(1, 1, 1, 0.85 * k))


class FragileTile:
	extends StaticBody2D
	## Unstable/collapsible support tile: solid until the robot rests on it and leaves.
	var room = null
	var cell := Vector2i(-1, -1)
	var palette: Dictionary = {}
	var loaded := false
	var broken := false
	var _load_t := 0.0
	var _t := 0.0
	var _shape: CollisionShape2D = null

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		_shape = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(36, 36)
		_shape.shape = rect
		add_child(_shape)

	func _physics_process(delta: float) -> void:
		_t += delta
		if broken:
			return
		if room == null or not is_instance_valid(room):
			return
		var rob = room.robot
		if rob == null or not is_instance_valid(rob):
			return
		var rc := Vector2i(int(floor(rob.position.x / 36.0)), int(floor(rob.position.y / 36.0)))
		var g := Vector2(0, 1)
		if room.gravity != null:
			g = room.gravity.gravity_vector()
		var step := Vector2i(int(round(g.x)), int(round(g.y)))
		var touching := (rc + step) == cell
		if touching:
			loaded = true
			_load_t = minf(1.0, _load_t + delta * 1.6)
		elif loaded:
			break_tile()
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func break_tile() -> void:
		if broken:
			return
		broken = true
		collision_layer = 0
		set_deferred("collision_layer", 0)
		if _shape != null:
			_shape.set_deferred("disabled", true)
		Audio.play_sfx("sfx_fragile", 0.92)
		if room != null and is_instance_valid(room) and room.has_method("spawn_burst"):
			room.spawn_burst(position, Color("#ffb347"), 10)
		queue_redraw()

	func _draw() -> void:
		if broken:
			return
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var amber := Color("#ffb347")
		var edge_col := UITheme.col(palette, "wall_edge")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.55 + 0.45 * sin(_t * 3.4)
		draw_rect(Rect2(-18, -18, 36, 36), Color(0.10, 0.11, 0.22), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.19, 0.17, 0.26), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.24, 0.20, 0.28), true)
		draw_rect(Rect2(-17, -17, 34, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-17, -17, 2, 34), Color(1, 1, 1, 0.07), true)
		draw_rect(Rect2(-17, 15, 34, 2), Color(0, 0, 0, 0.34), true)
		draw_rect(Rect2(15, -17, 2, 34), Color(0, 0, 0, 0.28), true)
		var crack := PackedVector2Array([Vector2(-11, -13), Vector2(-3, -5), Vector2(-11, 2), Vector2(-2, 9), Vector2(-7, 14)])
		draw_polyline(crack, Color(0.08, 0.05, 0.04, 0.85), 3.2, false)
		draw_polyline(crack, Color(amber.r, amber.g, amber.b, 0.72 + 0.25 * pulse), 1.8, false)
		draw_polyline(PackedVector2Array([Vector2(10, -14), Vector2(4, -4), Vector2(12, 4), Vector2(5, 13)]), Color(0.08, 0.05, 0.04, 0.82), 2.8, false)
		draw_polyline(PackedVector2Array([Vector2(10, -14), Vector2(4, -4), Vector2(12, 4), Vector2(5, 13)]), Color(amber.r, amber.g, amber.b, 0.66 + 0.22 * pulse), 1.6, false)
		draw_rect(Rect2(-17, -17, 34, 34), Color(amber.r, amber.g, amber.b, (0.55 + 0.25 * pulse) if load_high() else 0.45), false, 1.8, false)
		if glow_on:
			draw_circle(Vector2.ZERO, 6.0, Color(amber.r, amber.g, amber.b, 0.08 + 0.06 * pulse))
		for c_v in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var c: Vector2 = c_v
			draw_circle(c, 1.4, Color(edge_col.r, edge_col.g, edge_col.b, 0.55))

	func load_high() -> bool:
		return _load_t > 0.45


class FlowTile:
	extends Node2D
	## Animated conveyor / fan / slide-flow tile. Room supplies direction vector.
	var dir := Vector2.RIGHT
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var edge_col := UITheme.col(palette, "wall_edge")
		var glow_on := GameState.fx_glow_enabled()
		var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
		var perp := Vector2(-d.y, d.x)
		var pulse := 0.62 + 0.38 * sin(_t * 4.2)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.04, 0.06, 0.13, 0.72), true)
		draw_rect(Rect2(-15, -15, 30, 30), Color(0.10, 0.12, 0.22), true)
		draw_line(-perp * 14.0 + d * 14.0, perp * 14.0 + d * 14.0, Color(edge_col.r, edge_col.g, edge_col.b, 0.42), 2.2, false)
		draw_line(-perp * 14.0 - d * 14.0, perp * 14.0 - d * 14.0, Color(edge_col.r, edge_col.g, edge_col.b, 0.42), 2.2, false)
		draw_line(-perp * 14.0, -perp * 14.0 + d * 10.0, Color(accent.r, accent.g, accent.b, 0.75), 2.4, false)
		draw_line(perp * 14.0, perp * 14.0 + d * 10.0, Color(accent.r, accent.g, accent.b, 0.75), 2.4, false)
		for i in range(3):
			var phase := fposmod(_t * 0.95 + float(i) / 3.0, 1.0)
			var along := -11.0 + phase * 22.0
			var cp := d * along
			var w := 5.2
			var h := 6.2
			var tri := PackedVector2Array([
				cp + d * w + perp * h,
				cp + d * (w + 3.6),
				cp + d * w - perp * h,
			])
			var a := 0.35 + 0.55 * (1.0 - absf(phase - 0.5) * 2.0)
			if glow_on:
				draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2]]), Color(accent2.r, accent2.g, accent2.b, a * 0.35), 5.0, false)
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2]]), Color(accent2.r, accent2.g, accent2.b, a), 2.0, false)
		draw_rect(Rect2(-17, -17, 34, 34), Color(edge_col.r, edge_col.g, edge_col.b, 0.28 + 0.16 * pulse), false, 1.4, false)
		for c_v in [Vector2(-14, -14), Vector2(14, -14), Vector2(-14, 14), Vector2(14, 14)]:
			var c: Vector2 = c_v
			draw_circle(c, 1.2, Color(edge_col.r, edge_col.g, edge_col.b, 0.72))


class PushCrate:
	extends StaticBody2D
	## Grid-simulated pushable crate (`c` tile): pushed tangentially by the robot,
	## falls along gravity, presses plates, never teleports.
	var palette: Dictionary = {}
	var cell := Vector2i(-1, -1)
	var kind := "normal"
	var _shape: CollisionShape2D = null
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 1 | 4
		collision_mask = 0
		add_to_group("push_crate")
		_shape = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(31, 31)
		_shape.shape = rect
		add_child(_shape)

	func snap_to_cell(p_cell: Vector2i, p_pos: Vector2) -> void:
		cell = p_cell
		position = p_pos

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var accent := UITheme.col(palette, "accent")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.6 + 0.4 * sin(_t * 2.8)
		var body_col := Color(0.29, 0.21, 0.12)
		var inner_col := Color(0.40, 0.29, 0.16)
		var edge_col := Color(0.88, 0.66, 0.32)
		var brace_col := Color(0.18, 0.12, 0.06, 0.65)
		if kind == "heavy":
			body_col = Color(0.22, 0.24, 0.31)
			inner_col = Color(0.31, 0.34, 0.43)
			edge_col = Color(0.66, 0.72, 0.84)
			brace_col = Color(0.10, 0.12, 0.18, 0.75)
		elif kind == "magnetic":
			body_col = Color(0.13, 0.17, 0.38)
			inner_col = Color(0.20, 0.26, 0.54)
			edge_col = Color("#6f8dff")
			brace_col = Color(0.06, 0.08, 0.22, 0.75)
		elif kind == "energy":
			body_col = Color(0.22, 0.11, 0.42)
			inner_col = Color(0.35, 0.19, 0.62)
			edge_col = accent
			brace_col = Color(0.10, 0.04, 0.24, 0.75)
		elif kind == "breakable":
			body_col = Color(0.36, 0.25, 0.14)
			inner_col = Color(0.50, 0.35, 0.19)
			edge_col = Color("#ffb347")
			brace_col = Color(0.20, 0.12, 0.05, 0.75)
		draw_rect(Rect2(-16, -16, 32, 32), Color(0, 0, 0, 0.32), true)
		draw_rect(Rect2(-15, -15, 30, 30), body_col, true)
		draw_rect(Rect2(-12, -12, 24, 24), inner_col, true)
		draw_rect(Rect2(-15, -15, 30, 2), Color(1, 1, 1, 0.12), true)
		draw_rect(Rect2(-15, -15, 2, 30), Color(1, 1, 1, 0.08), true)
		draw_rect(Rect2(-15, 13, 30, 2), Color(0, 0, 0, 0.34), true)
		draw_rect(Rect2(13, -15, 2, 30), Color(0, 0, 0, 0.28), true)
		# cross-brace + push arrows
		draw_line(Vector2(-10, -10), Vector2(10, 10), brace_col, 2.4, false)
		draw_line(Vector2(10, -10), Vector2(-10, 10), brace_col, 2.4, false)
		if glow_on:
			draw_rect(Rect2(-17, -17, 34, 34), Color(accent.r, accent.g, accent.b, 0.10 + 0.06 * pulse), false, 3.0, false)
		draw_rect(Rect2(-15, -15, 30, 30), edge_col, false, 2.0, false)
		for c_v in [Vector2(-12, -12), Vector2(12, -12), Vector2(-12, 12), Vector2(12, 12)]:
			var c: Vector2 = c_v
			draw_circle(c, 1.8, accent2)


class CratePlate:
	extends Node2D
	## Crate-only heavy pressure plate (`K` tile). The robot cannot activate it.
	signal activated(channel)
	var channel := -1
	var pressed := false
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func press_from_crate() -> void:
		if pressed:
			return
		pressed = true
		Audio.play_sfx("sfx_button", 0.78)
		activated.emit(channel)
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var glow_on := GameState.fx_glow_enabled()
		var state_col := Color("#4be3a2") if pressed else Color("#ffb347")
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_rect(Rect2(-15, -15, 30, 30), Color(0, 0, 0, 0.30), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.16, 0.13, 0.12), true)
		draw_rect(Rect2(-14, -14, 28, 2), Color(1, 1, 1, 0.12), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(state_col.r, state_col.g, state_col.b, 0.88), false, 2.2, false)
		draw_circle(Vector2.ZERO, 9.5, Color(0.06, 0.06, 0.10))
		draw_arc(Vector2.ZERO, 9.5, 0.0, TAU, 24, Color(state_col.r, state_col.g, state_col.b, 0.85), 2.0, false)
		# heavy crate-only glyph: nested squares with a down chevron
		draw_rect(Rect2(-5.0, -5.0, 10.0, 10.0), state_col, true)
		draw_rect(Rect2(-2.6, -2.6, 5.2, 5.2), Color(0.08, 0.08, 0.12), true)
		draw_line(Vector2(-7.0, 8.0), Vector2(0, 11.0), Color(state_col.r, state_col.g, state_col.b, 0.65 + 0.3 * pulse), 1.8, false)
		draw_line(Vector2(0, 11.0), Vector2(7.0, 8.0), Color(state_col.r, state_col.g, state_col.b, 0.65 + 0.3 * pulse), 1.8, false)
		if glow_on:
			draw_circle(Vector2.ZERO, 13.0, Color(state_col.r, state_col.g, state_col.b, 0.08 + 0.05 * pulse))


class ZoneTile:
	extends Node2D
	## Floor zone visual: gravity override (G), slide zone (S), magnetic field (M/N).
	var kind := "gravity"
	var polarity := 1
	var dir := Vector2.RIGHT
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge_col := UITheme.col(palette, "wall_edge")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.62 + 0.38 * sin(_t * 3.4)
		var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
		var perp := Vector2(-d.y, d.x)
		if kind == "gravity":
			var col := Color("#b482ff")
			draw_rect(Rect2(-17, -17, 34, 34), Color(0.06, 0.04, 0.16, 0.78), true)
			draw_rect(Rect2(-15, -15, 30, 30), Color(0.13, 0.09, 0.28), true)
			if glow_on:
				draw_rect(Rect2(-16, -16, 32, 32), Color(col.r, col.g, col.b, 0.10 + 0.06 * pulse), true)
			# rotating direction chevrons
			for i in range(3):
				var along := -9.0 + float(i) * 8.0 + fposmod(_t * 18.0, 8.0)
				var cp := d * (along - 4.0)
				var tri := PackedVector2Array([
					cp + d * 4.0,
					cp - d * 3.0 + perp * 6.0,
					cp - d * 3.0 - perp * 6.0,
				])
				draw_polyline(PackedVector2Array([tri[1], tri[0], tri[2]]), Color(col.r, col.g, col.b, 0.75), 2.2, false)
			draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.72), 1.6, false)
			draw_circle(Vector2.ZERO, 3.0, Color(col.r, col.g, col.b, 0.85))
		elif kind == "slide":
			var col2 := Color("#64e4ff")
			draw_rect(Rect2(-17, -17, 34, 34), Color(0.03, 0.08, 0.14, 0.74), true)
			draw_rect(Rect2(-15, -15, 30, 30), Color(0.07, 0.17, 0.26), true)
			# slick diagonal sheen lines
			for i in range(4):
				var yy := -13.0 + float(i) * 8.5
				draw_line(Vector2(-13, yy + 5.0), Vector2(13, yy - 5.0), Color(col2.r, col2.g, col2.b, 0.24 + 0.10 * pulse), 2.0, false)
			if glow_on:
				draw_rect(Rect2(-16, -16, 32, 32), Color(col2.r, col2.g, col2.b, 0.08 + 0.05 * pulse), false, 3.0, false)
			draw_rect(Rect2(-17, -17, 34, 34), Color(col2.r, col2.g, col2.b, 0.70), false, 1.6, false)
			draw_circle(Vector2(-8, 8), 2.0, Color(col2.r, col2.g, col2.b, 0.8))
			draw_circle(Vector2(8, -8), 2.0, Color(col2.r, col2.g, col2.b, 0.8))
		elif kind == "viscous":
			var colv := Color("#9dff6a")
			draw_rect(Rect2(-17, -17, 34, 34), Color(0.04, 0.09, 0.07, 0.80), true)
			draw_rect(Rect2(-15, -15, 30, 30), Color(0.08, 0.19, 0.13), true)
			if glow_on:
				draw_rect(Rect2(-16, -16, 32, 32), Color(colv.r, colv.g, colv.b, 0.08 + 0.05 * pulse), true)
			for i in range(3):
				var yy2 := -11.0 + float(i) * 8.0 + sin(_t * 2.2 + float(i)) * 2.0
				var pts2 := PackedVector2Array()
				for j in range(7):
					var xx2 := -13.0 + float(j) * 4.3
					pts2.append(Vector2(xx2, yy2 + sin(_t * 3.0 + float(j) * 0.8 + float(i)) * 2.4))
				draw_polyline(pts2, Color(colv.r, colv.g, colv.b, 0.45 + 0.10 * pulse), 2.2, false)
			for i in range(4):
				var bx2 := -10.0 + float(i) * 6.6
				var by2 := -11.0 + fposmod(_t * 13.0 + float(i) * 9.0, 22.0)
				draw_circle(Vector2(bx2, by2), 2.3, Color(colv.r, colv.g, colv.b, 0.55))
				draw_circle(Vector2(bx2 - 0.6, by2 - 0.6), 0.9, Color(1, 1, 1, 0.45))
			draw_rect(Rect2(-17, -17, 34, 34), Color(colv.r, colv.g, colv.b, 0.72), false, 1.8, false)
			for cv in [Vector2(-14, -14), Vector2(14, -14), Vector2(-14, 14), Vector2(14, 14)]:
				var c2: Vector2 = cv
				draw_circle(c2, 1.5, Color(colv.r, colv.g, colv.b, 0.72))
		else:
			# magnetic field M/N: red pushes along the stored axis, blue is reversed
			var col3 := Color("#ff6a7a") if polarity > 0 else Color("#6f8dff")
			draw_rect(Rect2(-17, -17, 34, 34), Color(0.05, 0.05, 0.15, 0.76), true)
			draw_rect(Rect2(-15, -15, 30, 30), Color(0.10, 0.11, 0.28), true)
			if glow_on:
				draw_rect(Rect2(-16, -16, 32, 32), Color(col3.r, col3.g, col3.b, 0.08 + 0.05 * pulse), true)
			# field rails and pole arrows
			draw_line(-perp * 12.0, perp * 12.0, Color(edge_col.r, edge_col.g, edge_col.b, 0.5), 2.0, false)
			for i in range(2):
				var cp2 := -d * 5.0 + d * float(i) * 10.0
				draw_line(cp2 - d * 5.0, cp2 + d * 5.0, Color(col3.r, col3.g, col3.b, 0.82), 2.2, false)
				draw_line(cp2 + d * 5.0, cp2 + d * 1.5 + perp * 3.0, Color(col3.r, col3.g, col3.b, 0.82), 2.0, false)
				draw_line(cp2 + d * 5.0, cp2 + d * 1.5 - perp * 3.0, Color(col3.r, col3.g, col3.b, 0.82), 2.0, false)
			draw_rect(Rect2(-17, -17, 34, 34), Color(col3.r, col3.g, col3.b, 0.75), false, 1.6, false)
			draw_circle(Vector2(0, 0), 3.4, Color(col3.r, col3.g, col3.b, 0.9))


class LaserEmitter:
	extends Node2D
	## O (laser) / e (bouncing orb) emitter. Beam path is built by Room as
	## BeamHazard cells; this node only renders the emitter housing.
	var kind := "laser"
	var dir := Vector2.RIGHT
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent := UITheme.col(palette, "accent")
		var glow_on := GameState.fx_glow_enabled()
		var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
		var col := Color("#ffd166") if kind == "laser" else Color("#7dffea")
		var pulse := 0.6 + 0.4 * sin(_t * 5.0)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.05, 0.06, 0.14, 0.86), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.12, 0.13, 0.27), true)
		draw_rect(Rect2(-14, -14, 28, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-14, -14, 2, 28), Color(1, 1, 1, 0.07), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(edge.r, edge.g, edge.b, 0.95), false, 2.0, false)
		# Barrel oriented along the firing direction.
		draw_line(-d * 4.0, d * 13.0, Color(0.05, 0.06, 0.12), 9.0, false)
		draw_line(-d * 4.0, d * 13.0, Color(edge.r, edge.g, edge.b, 0.85), 5.0, false)
		draw_line(-d * 2.0, d * 12.5, Color(col.r, col.g, col.b, 0.55 + 0.35 * pulse), 2.2, false)
		draw_circle(-d * 2.0, 8.0, Color(0.04, 0.05, 0.12))
		draw_circle(-d * 2.0, 6.2, Color(edge.r, edge.g, edge.b, 0.9))
		if kind == "laser":
			draw_circle(-d * 2.0, 3.4, Color(col.r, col.g, col.b, 0.9))
			draw_circle(-d * 2.0, 1.4, Color(1, 1, 1, 0.9))
		else:
			draw_arc(-d * 2.0, 4.4, 0.0, TAU, 16, Color(col.r, col.g, col.b, 0.9), 1.8, false)
			draw_circle(-d * 2.0, 1.8, Color(1, 1, 1, 0.9))
		if glow_on:
			draw_circle(d * 13.0, 6.0, Color(col.r, col.g, col.b, 0.12 + 0.08 * pulse))
		for cv in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var c: Vector2 = cv
			draw_circle(c, 1.5, Color(accent.r, accent.g, accent.b, 0.7))


class MirrorTile:
	extends Node2D
	## m mirror: reflects laser/orb beams according to "/" or "\\".
	var orient := "/"
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent := UITheme.col(palette, "accent")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.62 + 0.38 * sin(_t * 4.6)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.04, 0.06, 0.14, 0.9), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.10, 0.13, 0.25), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(edge.r, edge.g, edge.b, 0.9), false, 2.0, false)
		var a := Vector2(-12, -12) if orient == "/" else Vector2(-12, 12)
		var b := Vector2(12, 12) if orient == "/" else Vector2(12, -12)
		draw_line(a, b, Color(0.03, 0.04, 0.10), 9.0, false)
		draw_line(a, b, Color(0.70, 0.86, 1.0, 0.85), 5.0, false)
		if glow_on:
			draw_line(a, b, Color(0.55, 0.88, 1.0, 0.16 + 0.12 * pulse), 15.0, false)
		draw_line(a.lerp(b, 0.18), a.lerp(b, 0.82), Color(1, 1, 1, 0.72), 1.4, false)
		for cv in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var c: Vector2 = cv
			draw_circle(c, 1.5, Color(accent.r, accent.g, accent.b, 0.75))


class ReceiverNode:
	extends Node2D
	## Q receiver: powers its channel while a beam ends on this cell.
	var channel := -1
	var hit := false
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var pulse := 0.62 + 0.38 * sin(_t * 4.2)
		var col := Color("#6bffb0") if hit else Color("#ff6b7d")
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.04, 0.05, 0.13, 0.9), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.10, 0.12, 0.26), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(edge.r, edge.g, edge.b, 0.92), false, 2.0, false)
		# Lens / coil rings.
		for i in range(3):
			draw_arc(Vector2.ZERO, 11.0 - float(i) * 3.2, 0.0, TAU, 18, Color(col.r, col.g, col.b, (0.35 + 0.45 * pulse) if hit else 0.45), 1.8, false)
		draw_circle(Vector2.ZERO, 4.2, Color(0.04, 0.05, 0.12))
		draw_circle(Vector2.ZERO, 3.0, Color(col.r, col.g, col.b, 0.9 if hit else 0.55))
		if glow_on:
			draw_circle(Vector2.ZERO, 14.0, Color(col.r, col.g, col.b, (0.10 + 0.08 * pulse) if hit else 0.04))
		for cv in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var c: Vector2 = cv
			draw_circle(c, 1.6, Color(accent2.r, accent2.g, accent2.b, 0.8))
		if hit:
			draw_line(Vector2(-6, 0), Vector2(-1, 5), Color(0.9, 1.0, 0.92, 0.95), 2.2, false)
			draw_line(Vector2(-1, 5), Vector2(7, -5), Color(0.9, 1.0, 0.92, 0.95), 2.2, false)


class BeamHazard:
	extends Area2D
	## Hazardous beam cell (laser/orb/turret). Always damages the robot while
	## enabled; turret beams are disabled when their control channel activates.
	var kind := "laser"
	var dir := Vector2.RIGHT
	var enabled := true
	var palette: Dictionary = {}
	var _cooldown := 0.0
	var _t := 0.0
	var _shape: CollisionShape2D = null

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = enabled
		visible = enabled
		add_to_group("hazard")
		_shape = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(32, 32)
		_shape.shape = rect
		_shape.disabled = not enabled
		add_child(_shape)

	func set_enabled(v: bool) -> void:
		enabled = v
		visible = v
		monitoring = v
		if _shape != null:
			_shape.set_deferred("disabled", not v)
		queue_redraw()

	func _physics_process(delta: float) -> void:
		_t += delta
		if _cooldown > 0.0:
			_cooldown = maxf(0.0, _cooldown - delta)
		elif enabled and monitoring:
			for b in get_overlapping_bodies():
				if b.is_in_group("robot"):
					Audio.play_sfx("sfx_laser" if kind != "orb" else "sfx_energy", 0.95)
					b.take_damage(1, global_position)
					_cooldown = 0.45
					break
		if enabled and GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func _draw() -> void:
		if not enabled:
			return
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var glow_on := GameState.fx_glow_enabled()
		var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
		var perp := Vector2(-d.y, d.x)
		var col := Color("#ff5c6c")
		if kind == "orb":
			col = Color("#6ff2ff")
		elif kind == "laser":
			col = Color("#ff7a59")
		elif kind == "turret":
			col = Color("#ff4f7d")
		var pulse := 0.62 + 0.38 * sin(_t * 9.0)
		# dark metal conduit housing keeps the beam readable on any floor.
		draw_line(-d * 16.0, d * 16.0, Color(0.012, 0.018, 0.055, 0.72), 10.5, false)
		draw_line(-d * 15.0, d * 15.0, Color(0.10, 0.13, 0.28, 0.86), 7.0, false)
		if glow_on:
			draw_line(-d * 17.0, d * 17.0, Color(col.r, col.g, col.b, 0.16 + 0.08 * pulse), 16.0, false)
			draw_line(-d * 16.0, d * 16.0, Color(col.r, col.g, col.b, 0.26 + 0.08 * pulse), 9.0, false)
		draw_line(-d * 16.0, d * 16.0, Color(col.r, col.g, col.b, 0.62), 6.0, false)
		draw_line(-d * 16.0, d * 16.0, Color(col.r, col.g, col.b, 0.72 + 0.26 * pulse), 3.0, false)
		draw_line(-d * 15.5, d * 15.5, Color(1.0, 1.0, 1.0, 0.86), 1.15, false)
		# travelling energy pulses give the live beam a clear telegraph.
		for i in range(2):
			var off := fposmod(_t * 38.0 + float(i) * 18.0, 36.0) - 18.0
			var pp := d * off
			draw_line(pp - perp * 4.0, pp + perp * 4.0, Color(col.r, col.g, col.b, 0.84), 2.0, false)
		# bright clamp caps + inward chevrons mark each cell edge.
		for sgn in [-1.0, 1.0]:
			var sf: float = float(sgn)
			var cap := d * sf * 15.4
			draw_line(cap - perp * 5.6, cap + perp * 5.6, Color(col.r, col.g, col.b, 0.90), 2.0, false)
			draw_circle(cap, 1.7, Color(1.0, 0.98, 0.96, 0.88))
			var in_a := cap - d * sf * 4.2
			var in_b := cap - d * sf * 1.6
			draw_line(in_a - perp * 3.2, in_b, Color(col.r, col.g, col.b, 0.54), 1.4, false)
			draw_line(in_a + perp * 3.2, in_b, Color(col.r, col.g, col.b, 0.54), 1.4, false)
		# Small cross ticks make the beam cell readable on dark floors.
		draw_line(-perp * 5.0, perp * 5.0, Color(col.r, col.g, col.b, 0.55), 1.4, false)
		if kind == "orb":
			for i in range(2):
				var orb_off := fposmod(_t * 42.0 + float(i) * 18.0, 36.0) - 18.0
				var op := d * orb_off
				if glow_on:
					draw_circle(op, 5.0, Color(0.55, 0.95, 1.0, 0.18))
				draw_circle(op, 2.6, Color(0.92, 1.0, 1.0, 0.95))


class Turret:
	extends Node2D
	## J turret: fires its beam cells while its channel is inactive.
	var cell := Vector2i(-1, -1)
	var dir := Vector2.RIGHT
	var channel := -1
	var disabled := false
	var beam_hazards: Array = []
	var palette: Dictionary = {}
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		if GameState.should_redraw_fx(self, delta):
			queue_redraw()

	func disable() -> void:
		if disabled:
			return
		disabled = true
		queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
		var col := Color("#6bff9e") if disabled else Color("#ff4f7d")
		var pulse := 0.6 + 0.4 * sin(_t * 6.0)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.04, 0.05, 0.13, 0.92), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.11, 0.12, 0.26), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(edge.r, edge.g, edge.b, 0.92), false, 2.0, false)
		draw_circle(Vector2.ZERO, 9.0, Color(0.05, 0.06, 0.15))
		draw_circle(Vector2.ZERO, 7.4, Color(edge.r, edge.g, edge.b, 0.9))
		draw_circle(Vector2.ZERO, 4.4, Color(0.04, 0.05, 0.12))
		draw_circle(Vector2.ZERO, 2.6, Color(col.r, col.g, col.b, 0.9 if not disabled else 0.75))
		draw_line(d * 3.0, d * 15.0, Color(0.04, 0.05, 0.12), 7.0, false)
		draw_line(d * 3.0, d * 15.0, Color(edge.r, edge.g, edge.b, 0.9), 4.2, false)
		draw_line(d * 12.0, d * 15.0, Color(col.r, col.g, col.b, 0.8 if not disabled else 0.35), 2.2, false)
		draw_arc(Vector2.ZERO, 11.5, 0.0, TAU, 18, Color(col.r, col.g, col.b, (0.35 + 0.2 * pulse) if not disabled else 0.25), 1.6, false)
		if glow_on and not disabled:
			draw_circle(d * 15.0, 5.0, Color(col.r, col.g, col.b, 0.12 + 0.08 * pulse))
		for cv in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			var c: Vector2 = cv
			draw_circle(c, 1.5, Color(accent2.r, accent2.g, accent2.b, 0.8))


class WallSegment:
	extends StaticBody2D
	## I retractable wall segment: solid block while its channel is inactive.
	var opened := false
	var channel := -1
	var palette: Dictionary = {}
	var _open_t := 0.0
	var _shape: CollisionShape2D = null

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		_shape = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(36, 36)
		_shape.shape = rect
		add_child(_shape)

	func open() -> void:
		if opened:
			return
		opened = true
		collision_layer = 0
		set_deferred("collision_layer", 0)
		if _shape != null:
			_shape.set_deferred("disabled", true)
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if opened and _open_t < 1.0:
			_open_t = minf(1.0, _open_t + delta * 4.0)
			queue_redraw()

	func _draw() -> void:
		if palette.is_empty():
			palette = UITheme.WORLD_DEFAULT
		var edge := UITheme.col(palette, "wall_edge")
		var accent2 := UITheme.col(palette, "accent2")
		var glow_on := GameState.fx_glow_enabled()
		if opened:
			var a := 1.0 - _open_t
			draw_rect(Rect2(-16, -16, 32, 32), Color(0.06, 0.08, 0.16, 0.30 * a), true)
			for i in range(4):
				var yy := -12.0 + float(i) * 8.0
				draw_line(Vector2(-15, yy), Vector2(15, yy), Color(edge.r, edge.g, edge.b, 0.42 * a), 1.4, false)
			draw_rect(Rect2(-16, -16, 32, 32), Color(accent2.r, accent2.g, accent2.b, 0.35 * a), false, 1.6, false)
			return
		draw_rect(Rect2(-17, -17, 34, 34), Color(0, 0, 0, 0.35), true)
		draw_rect(Rect2(-17, -17, 34, 34), Color(0.17, 0.19, 0.30), true)
		draw_rect(Rect2(-14, -14, 28, 28), Color(0.23, 0.26, 0.39), true)
		draw_rect(Rect2(-14, -14, 28, 2), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(-14, -14, 2, 28), Color(1, 1, 1, 0.07), true)
		draw_rect(Rect2(-14, 12, 28, 2), Color(0, 0, 0, 0.32), true)
		draw_rect(Rect2(12, -14, 2, 28), Color(0, 0, 0, 0.26), true)
		for i in range(4):
			var yy2 := -11.0 + float(i) * 7.4
			draw_line(Vector2(-11, yy2), Vector2(11, yy2), Color(accent2.r, accent2.g, accent2.b, 0.55), 1.6, false)
			draw_circle(Vector2(-12, yy2), 1.8, Color(edge.r, edge.g, edge.b, 0.88))
			draw_circle(Vector2(12, yy2), 1.8, Color(edge.r, edge.g, edge.b, 0.88))
		draw_rect(Rect2(-17, -17, 34, 34), Color(edge.r, edge.g, edge.b, 0.95), false, 2.2, false)
		if glow_on:
			draw_rect(Rect2(-16, -16, 32, 32), Color(accent2.r, accent2.g, accent2.b, 0.14), false, 4.0, false)
