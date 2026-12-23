class_name UIBackdrop
extends Control
## Shared cold sci-fi backdrop for sub-screens and modal overlays.
## The expensive static gradient/nebula/grid is a child layer (drawn once and
## only when resized); this node only animates a light star/mote/beam overlay
## at ~10 Hz and freezes completely on Low quality.

var overlay_mode := false
var accent := Color("#7b5cff")
var accent2 := Color("#39d5ff")
var dim_alpha := 0.82
var _t := 0.0
var _anim_timer: Timer = null
var _base: Control = null

class BackdropBase:
	extends Control
	var overlay_mode := false
	var accent := Color("#7b5cff")
	var accent2 := Color("#39d5ff")
	var dim_alpha := 0.82

	func _soft_blob(c: Vector2, r: float, col: Color, steps := 7) -> void:
		for i in range(steps):
			var k := 1.0 - float(i) / float(steps)
			draw_circle(c, r * (0.26 + 0.74 * k), Color(col.r, col.g, col.b, col.a / float(steps)))

	func _draw() -> void:
		var vp := size
		if vp.x < 10.0 or vp.y < 10.0:
			vp = get_viewport_rect().size
		if vp.x < 10.0 or vp.y < 10.0:
			return
		var vmin := minf(vp.x, vp.y)
		if overlay_mode:
			draw_rect(Rect2(Vector2.ZERO, vp), Color(0.012, 0.020, 0.065, dim_alpha))
		var top_c := Color("#04071a")
		var mid_c := Color("#0a1338")
		var bot_c := Color("#040918")
		if overlay_mode:
			top_c = Color(top_c.r, top_c.g, top_c.b, 0.60)
			mid_c = Color(mid_c.r, mid_c.g, mid_c.b, 0.48)
			bot_c = Color(bot_c.r, bot_c.g, bot_c.b, 0.60)
		var bands := 6
		for i in range(bands):
			var k := float(i) / float(bands - 1)
			var c := top_c.lerp(mid_c, clampf(k * 2.0, 0.0, 1.0)) if k < 0.5 else mid_c.lerp(bot_c, (k - 0.5) * 2.0)
			draw_rect(Rect2(0.0, vp.y * k, vp.x, vp.y / float(bands) + 1.0), c)
		# Static nebula glows (drawn once, no per-frame blob re-recording).
		var glow := 0.20 if not overlay_mode else 0.13
		if GameState.fx_glow_enabled():
			_soft_blob(Vector2(vp.x * 0.18, vp.y * 0.20), vmin * 0.60, Color(accent.r, accent.g, accent.b, glow), 5)
			_soft_blob(Vector2(vp.x * 0.82, vp.y * 0.76), vmin * 0.58, Color(accent2.r, accent2.g, accent2.b, glow * 0.62), 5)
			_soft_blob(Vector2(vp.x * 0.64, vp.y * 0.10), vmin * 0.42, Color(0.22, 0.38, 1.0, glow * 0.55), 4)
		# holographic floor grid (static, drawn once)
		var horizon := vp.y * 0.64
		var grid_col := Color(accent2.r, accent2.g, accent2.b, 0.055 if not overlay_mode else 0.040)
		for i in range(9):
			var gy := horizon + (vp.y - horizon) * pow(float(i) / 8.0, 1.55)
			draw_line(Vector2(0.0, gy), Vector2(vp.x, gy), grid_col, 1.0, false)
		for i in range(13):
			var gx_top := vp.x * 0.5 + (float(i) - 6.0) * vp.x * 0.060
			var gx_bot := vp.x * 0.5 + (float(i) - 6.0) * vp.x * 0.205
			draw_line(Vector2(gx_top, horizon), Vector2(gx_bot, vp.y), grid_col, 1.0, false)
		# corner vignette
		for i in range(4):
			var k2 := float(i) / 3.0
			var alpha := 0.035 + k2 * 0.025
			draw_rect(Rect2(0.0, 0.0, vp.x, 16.0 + k2 * 20.0), Color(0.0, 0.01, 0.04, alpha * 0.4))
			draw_rect(Rect2(0.0, vp.y - (3.0 + k2 * 8.0), vp.x, 3.0 + k2 * 8.0), Color(0.0, 0.0, 0.02, alpha * (0.5 + 0.5 * k2)))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP if overlay_mode else Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var base := BackdropBase.new()
	base.overlay_mode = overlay_mode
	base.accent = accent
	base.accent2 = accent2
	base.dim_alpha = dim_alpha
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.show_behind_parent = true
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.offset_left = 0.0
	base.offset_top = 0.0
	base.offset_right = 0.0
	base.offset_bottom = 0.0
	add_child(base)
	_base = base
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	# Timer-driven 10 Hz ambient overlay instead of queue_redraw() in _process().
	_anim_timer = Timer.new()
	_anim_timer.one_shot = false
	_anim_timer.wait_time = 0.1
	_anim_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_anim_timer.timeout.connect(_on_anim_tick)
	add_child(_anim_timer)
	_apply_ambient_mode()

func _on_resized() -> void:
	if _base != null and is_instance_valid(_base):
		_base.queue_redraw()
	queue_redraw()

func _on_settings_changed() -> void:
	if _base != null and is_instance_valid(_base):
		_base.queue_redraw()
	_apply_ambient_mode()
	queue_redraw()

func _apply_ambient_mode() -> void:
	if _anim_timer == null:
		return
	if GameState.fx_ambient_enabled():
		if _anim_timer.is_stopped():
			_anim_timer.start()
	else:
		_anim_timer.stop()

func _on_anim_tick() -> void:
	if not GameState.fx_ambient_enabled():
		_apply_ambient_mode()
		return
	_t += _anim_timer.wait_time
	queue_redraw()

func _star(seed_i: int, salt: float) -> Vector2:
	var sx := fposmod(sin(float(seed_i) * 127.1 + salt) * 43758.5453, 1.0)
	var sy := fposmod(sin(float(seed_i) * 269.5 + salt * 1.7) * 23421.631, 1.0)
	return Vector2(sx, sy)

func _draw() -> void:
	# Light animated overlay only: twinkling stars, drifting motes, one scan beam.
	var vp := size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size
	if vp.x < 10.0 or vp.y < 10.0:
		return
	var t := _t
	var q := GameState.quality_level()
	if q <= 0:
		return
	var star_count := 36 if q >= 2 else 18
	for i in range(star_count):
		var st := _star(i + 11, 2.0)
		var sx := st.x * vp.x
		var sy := fposmod(st.y + t * 0.0025 * float(i % 3 + 1), 1.0) * vp.y
		var tw := 0.22 + 0.20 * sin(t * 1.2 + float(i) * 1.7)
		var sr := 0.6 + float(i % 4) * 0.28
		var sc := Color(0.80, 0.89, 1.0, tw)
		if i % 8 == 0:
			sc = Color(accent2.r, accent2.g, accent2.b, tw + 0.10)
		draw_circle(Vector2(sx, sy), sr, sc)
	# drifting data motes
	var mote_count := 16 if q >= 2 else 8
	for i in range(mote_count):
		var mp := _star(i + 140, 5.0)
		var drift := fposmod(t * (0.010 + float(i % 4) * 0.004) + mp.y, 1.0)
		var mx := fposmod(mp.x + sin(t * 0.4 + float(i) * 1.3) * 0.02, 1.0) * vp.x
		var my := (1.0 - drift) * vp.y
		var ma := 0.10 + 0.18 * (0.5 + 0.5 * sin(t * 1.5 + float(i) * 2.1))
		var mc := accent2 if i % 3 == 0 else accent
		draw_circle(Vector2(mx, my), 1.0 + float(i % 3) * 0.45, Color(mc.r, mc.g, mc.b, ma))
	if q >= 2 and GameState.fx_glow_enabled():
		var beam_x := fposmod(t * 0.045, 1.35) * vp.x - vp.x * 0.12
		draw_colored_polygon(PackedVector2Array([
			Vector2(beam_x, 0.0), Vector2(beam_x + vp.x * 0.10, 0.0),
			Vector2(beam_x - vp.x * 0.04, vp.y), Vector2(beam_x - vp.x * 0.14, vp.y)
		]), Color(accent2.r, accent2.g, accent2.b, 0.022))
