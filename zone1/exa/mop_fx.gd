extends Node
# Exa • Crimson Mop Sweep visual & 3-lane movement controller.
# Sequence:
#   1. GEM_APPEAR  (0.00..0.45s): Faceted ruby-red gemstone spins & glows at the starting edge.
#   2. MATERIALIZE (0.45..0.78s): Ruby flash materializes Exa (Pose 0 -> Pose 1) + rolling bucket.
#   3. SWEEP       (0.78..3.28s): Exa sprints across all 3 lanes (0 -> 1 -> 2) pushing her mop,
#                                 her soapy bucket rolls along her trail behind her, and
#                                 purely-visual afterimages fade whenever she sprints/turns.
#   4. EXIT        (3.28..3.78s): Exa poses (Pose 0), turns back into the red gemstone & vanishes.

signal sweep_step(exa_pos: Vector2, sweep_dir: int)
signal finished

const ATLAS_TEX := preload("res://exa/poses.png")
const LANE_YS := [384.0, 447.0, 510.0]

const GEM_END := 0.45
const MATERIALIZE_END := 0.78
const LANE_SWEEP_DUR := 0.72
const TURN_DUR := 0.17
const EXIT_DUR := 0.50
# She sweeps the three lanes, then keeps sweeping the lane of anyone still
# standing until the screen is clean, up to MAX_PASSES sweeps in all.
const MAX_PASSES := 9
const PASS_DUR := LANE_SWEEP_DUR + TURN_DUR
var SWEEP_END := INF          # set when she decides the screen is clean
var TOTAL_DURATION := INF
var lane_list: Array = []     # y of each sweep so far
var next_lane_fn: Callable    # support: y of an enemy she missed, or NAN when clean

const BUCKET_TRAIL_DIST := 64.0
const AFTERIMAGE_LIFE := 0.30

var active := false
var clock := 0.0
var left_x := 44.0
var right_x := 916.0
var start_dir := 1

var current_pos := Vector2.ZERO
var current_dir := 1
var current_frame := 0
var bucket_pos := Vector2.ZERO
var bucket_dir := 1
var _depth_scale_fn: Callable = Callable()

# Purely visual records (never participate in hit detection!)
var afterimages: Array = []
var _trail_points: Array = []
var _soap_strips: Array = []
var _bubbles: Array = []
var _afterimage_accum := 0.0
var _bubble_accum := 0.0
var _last_dir := 1
var _afterimage_spawned_count := 0
var _turn_afterimages_count := 0

var ground_node: Node2D = null
var body_node: Node2D = null
var bucket_sprite: Sprite2D = null
var exa_sprite: Sprite2D = null
# Crimson Cleanup native FX (Kane, test only), 1:1 at Exa's own scale or the floor.
const RUBY_BURST_TEX := preload("res://exa/fx/cc_ruby_burst.png")     # 8 x 96x96, centre
const RUBY_RETURN_TEX := preload("res://exa/fx/cc_ruby_return.png")   # 6 x 96x96, centre
const WAVE_CURL_TEX := preload("res://exa/fx/cc_wave_curl.png")       # 6 x 112x56, pivot 68,52
const WAVE_BREAK_TEX := preload("res://exa/fx/cc_wave_break.png")     # 4 x 112x56, pivot 68,52
const WAKE_TEX := preload("res://exa/fx/cc_wet_wake.png")             # 4 ages x 6 patches of 64x24
const WAKE_LIGHT_TEX := preload("res://exa/fx/cc_wet_wake_light.png") # same layout, pure light
const SPLASH_TEX := preload("res://exa/fx/cc_contact_splash.png")     # 5 x 96x64, pivot 48,60
var wave_sprite: Sprite2D = null
var wake_light: Node2D = null
var _wakes: Array = []        # {pos, row, age}
var _wake_dist := 0.0
var _wake_count := 0
var _splashes: Array = []     # {pos, age}
var _break_at := -10.0


class GroundDraw extends Node2D:
	var owner_fx = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx._draw_ground(self)


class BodyDraw extends Node2D:
	var owner_fx = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx._draw_body_fx(self)


func setup(actors_parent: Node2D, depth_fn: Callable = Callable()) -> void:
	cleanup()
	_depth_scale_fn = depth_fn

	ground_node = GroundDraw.new()
	ground_node.owner_fx = self
	ground_node.z_index = -1
	ground_node.visible = false
	actors_parent.add_child(ground_node)

	body_node = BodyDraw.new()
	body_node.owner_fx = self
	body_node.z_index = 4
	body_node.visible = false
	actors_parent.add_child(body_node)

	# Rolling mop bucket (cell (1,2) = frame 5 of poses.png, feet/wheels at y=175 -> offset.y = -79)
	bucket_sprite = Sprite2D.new()
	bucket_sprite.texture = ATLAS_TEX
	bucket_sprite.hframes = 3
	bucket_sprite.vframes = 2
	bucket_sprite.frame = 5
	bucket_sprite.offset = Vector2(0.0, -79.0)
	bucket_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_node.add_child(bucket_sprite)

	# Exa herself (frames 0..4 of poses.png, bottom locked at y=175 -> offset.y = -79)
	exa_sprite = Sprite2D.new()
	exa_sprite.texture = ATLAS_TEX
	exa_sprite.hframes = 3
	exa_sprite.vframes = 2
	exa_sprite.frame = 0
	exa_sprite.offset = Vector2(0.0, -79.0)
	exa_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_node.add_child(exa_sprite)
	wave_sprite = Sprite2D.new()
	wave_sprite.centered = false
	wave_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wave_sprite.visible = false
	body_node.add_child(wave_sprite)   # in front of Exa
	wake_light = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	wake_light.material = add
	wake_light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wake_light.draw.connect(_draw_wake_light)
	ground_node.add_child(wake_light)


func cleanup() -> void:
	active = false
	clock = 0.0
	afterimages.clear()
	_trail_points.clear()
	_soap_strips.clear()
	_wakes.clear()
	_splashes.clear()
	_wake_dist = 0.0
	_break_at = -10.0
	_bubbles.clear()
	if is_instance_valid(ground_node):
		ground_node.queue_free()
	if is_instance_valid(body_node):
		body_node.queue_free()
	ground_node = null
	body_node = null
	bucket_sprite = null
	exa_sprite = null


func is_active() -> bool:
	return active


func is_sweeping() -> bool:
	return active and clock >= MATERIALIZE_END and clock < SWEEP_END


func get_phase() -> String:
	if not active:
		return "idle"
	if clock < GEM_END:
		return "gemstone"
	if clock < MATERIALIZE_END:
		return "materialize"
	if clock < SWEEP_END:
		return "sweep"
	return "exit"


func _depth_scale(y: float) -> float:
	if _depth_scale_fn.is_valid():
		return float(_depth_scale_fn.call(y))
	var t := clampf(inverse_lerp(373.0, 520.0, y), 0.0, 1.0)
	return lerpf(0.68, 0.86, t)


func start(cam_left: float, dir: int) -> bool:
	if active or ground_node == null or body_node == null or exa_sprite == null:
		return false
	active = true
	clock = 0.0
	SWEEP_END = INF
	TOTAL_DURATION = INF
	lane_list = [float(LANE_YS[0])]
	left_x = cam_left + 44.0
	right_x = cam_left + 916.0
	start_dir = -1 if dir < 0 else 1
	current_dir = start_dir
	_last_dir = start_dir
	current_frame = 0
	var start_x := left_x if start_dir > 0 else right_x
	current_pos = Vector2(start_x, float(LANE_YS[0]))
	bucket_pos = current_pos - Vector2(float(start_dir) * BUCKET_TRAIL_DIST, 0.0)
	bucket_dir = start_dir

	afterimages.clear()
	_trail_points = [bucket_pos, current_pos]
	_soap_strips.clear()
	_wakes.clear()
	_splashes.clear()
	_wake_dist = 0.0
	_break_at = -10.0
	_bubbles.clear()
	_afterimage_accum = 0.0
	_bubble_accum = 0.0
	_afterimage_spawned_count = 0
	_turn_afterimages_count = 0

	ground_node.position = Vector2.ZERO
	body_node.position = Vector2.ZERO
	ground_node.visible = true
	body_node.visible = true
	_sync_visuals(0.0)
	return true


func cancel() -> void:
	active = false
	clock = 0.0
	afterimages.clear()
	_trail_points.clear()
	_soap_strips.clear()
	_wakes.clear()
	_splashes.clear()
	_wake_dist = 0.0
	_break_at = -10.0
	_bubbles.clear()
	if is_instance_valid(ground_node):
		ground_node.visible = false
	if is_instance_valid(body_node):
		body_node.visible = false


func _spawn_afterimage(pos: Vector2, dir: int, pose_frame: int, initial_alpha: float = 0.62, is_turn: bool = false) -> void:
	afterimages.append({
		"pos": pos,
		"dir": dir,
		"frame": pose_frame,
		"age": 0.0,
		"life": AFTERIMAGE_LIFE + (0.10 if is_turn else 0.0),
		"alpha": initial_alpha,
		"scale": _depth_scale(pos.y) * 0.96,
	})
	_afterimage_spawned_count += 1
	if is_turn:
		_turn_afterimages_count += 1


func _update_bucket_follow() -> void:
	if _trail_points.is_empty() or _trail_points[_trail_points.size() - 1].distance_to(current_pos) >= 3.0:
		_trail_points.append(current_pos)
		if _trail_points.size() > 260:
			_trail_points.remove_at(0)

	# Walk backward along Exa's exact path trail by BUCKET_TRAIL_DIST so the bucket
	# faithfully follows behind her across every lane and turn!
	var rem := BUCKET_TRAIL_DIST
	var idx := _trail_points.size() - 1
	while idx > 0:
		var a: Vector2 = _trail_points[idx]
		var b: Vector2 = _trail_points[idx - 1]
		var seg := a.distance_to(b)
		if seg >= rem and seg > 0.0001:
			var t := rem / seg
			bucket_pos = a.lerp(b, t)
			var dx := a.x - b.x
			if absf(dx) > 0.5:
				bucket_dir = 1 if dx > 0.0 else -1
			return
		rem -= seg
		idx -= 1
	bucket_pos = _trail_points[0]


func step(dt: float) -> void:
	if not active:
		return
	var step_dt := maxf(0.0, dt)
	clock += step_dt

	# Age and expire purely visual afterimages
	var live_ghosts: Array = []
	for g in afterimages:
		var age: float = float(g["age"]) + step_dt
		if age < float(g["life"]):
			g["age"] = age
			live_ghosts.append(g)
	afterimages = live_ghosts

	# Age and expire soapy bubbles & wet floor strips
	var live_bubbles: Array = []
	for b in _bubbles:
		var age: float = float(b["age"]) + step_dt
		if age < float(b["life"]):
			b["age"] = age
			b["pos"] = Vector2(b["pos"]) + Vector2(b["vel"]) * step_dt
			live_bubbles.append(b)
	_bubbles = live_bubbles

	var live_w: Array = []
	for w in _wakes:
		w["age"] = float(w["age"]) + step_dt
		if float(w["age"]) < 0.85:
			live_w.append(w)
	_wakes = live_w
	var live_s: Array = []
	for sp in _splashes:
		sp["age"] = float(sp["age"]) + step_dt
		if float(sp["age"]) < 0.25:
			live_s.append(sp)
	_splashes = live_s
	var live_strips: Array = []
	for st in _soap_strips:
		var age: float = float(st["age"]) + step_dt
		if age < 0.85:
			st["age"] = age
			live_strips.append(st)
	_soap_strips = live_strips

	if clock >= TOTAL_DURATION:
		cancel()
		finished.emit()
		return

	_sync_visuals(step_dt)

	if is_sweeping():
		sweep_step.emit(current_pos, current_dir)


func _pass_dir(k: int) -> int:
	return start_dir if k % 2 == 0 else -start_dir


func _pass_x(k: int, u: float) -> float:
	var d := _pass_dir(k)
	var x_from := left_x if d > 0 else right_x
	var x_to := right_x if d > 0 else left_x
	return lerpf(x_from, x_to, u)


# Decide what comes after sweep k: the next of the three lanes, or the lane of
# an enemy she missed, or nothing (the screen is clean: she leaves).
func _plan_after(k: int) -> void:
	if lane_list.size() > k + 1 or SWEEP_END < INF:
		return
	var y := NAN
	if k + 1 < LANE_YS.size():
		y = float(LANE_YS[k + 1])
	elif k + 1 < MAX_PASSES and next_lane_fn.is_valid():
		y = float(next_lane_fn.call(lane_list[k]))
	if is_nan(y):
		SWEEP_END = MATERIALIZE_END + float(k) * PASS_DUR + LANE_SWEEP_DUR
		TOTAL_DURATION = SWEEP_END + EXIT_DUR
	else:
		lane_list.append(clampf(y, float(LANE_YS[0]) - 6.0, float(LANE_YS[2]) + 4.0))


func _eval_sweep_state(st: float) -> Dictionary:
	# Sweep k runs [k*PASS_DUR, k*PASS_DUR + LANE_SWEEP_DUR], then a turn into
	# the next lane. Directions alternate.
	var k := clampi(int(floor(st / PASS_DUR)), 0, MAX_PASSES - 1)
	while k >= lane_list.size():
		k -= 1
	var local := st - float(k) * PASS_DUR
	if local < LANE_SWEEP_DUR or (lane_list.size() <= k + 1 and SWEEP_END < INF):
		var u := clampf(local / LANE_SWEEP_DUR, 0.0, 1.0)
		return {"pos": Vector2(_pass_x(k, u), float(lane_list[k])), "dir": _pass_dir(k), "turning": false}
	_plan_after(k)
	if lane_list.size() <= k + 1:
		return {"pos": Vector2(_pass_x(k, 1.0), float(lane_list[k])), "dir": _pass_dir(k), "turning": false}
	var u := clampf((local - LANE_SWEEP_DUR) / TURN_DUR, 0.0, 1.0)
	var end_x := _pass_x(k, 1.0)
	var arc_x := end_x + float(_pass_dir(k)) * sin(u * PI) * 26.0
	var y := lerpf(float(lane_list[k]), float(lane_list[k + 1]), u)
	return {"pos": Vector2(arc_x, y), "dir": _pass_dir(k) if u < 0.45 else _pass_dir(k + 1), "turning": true}


func _sync_visuals(dt: float) -> void:
	if exa_sprite == null or bucket_sprite == null:
		return

	var show_exa := false
	var show_bucket := false
	var alpha := 1.0
	var tint := Color.WHITE
	var scale_mult := 1.0
	var prev_pos := current_pos

	if clock < GEM_END:
		show_exa = false
		show_bucket = false
		var sx := left_x if start_dir > 0 else right_x
		current_pos = Vector2(sx, float(LANE_YS[0]))
		current_dir = start_dir
		current_frame = 0
	elif clock < MATERIALIZE_END:
		var t := clampf((clock - GEM_END) / (MATERIALIZE_END - GEM_END), 0.0, 1.0)
		show_exa = true
		show_bucket = t > 0.25
		current_frame = 0 if t < 0.62 else 1
		alpha = clampf(t * 1.8, 0.0, 1.0)
		scale_mult = lerpf(0.82, 1.0, minf(1.0, t * 1.6))
		tint = Color(1.35, 0.72, 0.88, 1.0).lerp(Color.WHITE, minf(1.0, t * 1.4))
		var sx := left_x if start_dir > 0 else right_x
		current_pos = Vector2(sx, float(LANE_YS[0]))
		current_dir = start_dir
		bucket_pos = current_pos - Vector2(float(start_dir) * BUCKET_TRAIL_DIST, 0.0)
		bucket_dir = start_dir
	elif clock < SWEEP_END:
		var st := clock - MATERIALIZE_END
		var state := _eval_sweep_state(st)
		current_pos = state["pos"]
		current_dir = int(state["dir"])
		var turning: bool = bool(state["turning"])
		show_exa = true
		show_bucket = true
		# Crisp 3-frame mop sprint cycle (frames 2, 3, 4); lean grip (frame 1) on sharp turns
		current_frame = 1 if turning else (2 + (int(st * 15.0) % 3))

		# Burst of fading afterimages whenever she changes direction (purely visual!)
		if current_dir != _last_dir:
			_break_at = clock
			_spawn_afterimage(prev_pos, _last_dir, current_frame, 0.78, true)
			_spawn_afterimage(prev_pos.lerp(current_pos, 0.5), _last_dir, 2, 0.58, true)
			_last_dir = current_dir

		_afterimage_accum += dt
		var interval := 0.042 if turning else 0.072
		if _afterimage_accum >= interval:
			_afterimage_accum = 0.0
			_spawn_afterimage(current_pos, current_dir, current_frame, 0.60 if turning else 0.42, turning)

		_update_bucket_follow()

		# Wet soapy mop floor strip + floating turquoise bubbles
		if prev_pos.distance_to(current_pos) > 2.0:
			_soap_strips.append({"a": prev_pos, "b": current_pos, "age": 0.0})
			# Wet wake stamps every 24 px along her real path (turns included).
			_wake_dist += prev_pos.distance_to(current_pos)
			while _wake_dist >= 24.0:
				_wake_dist -= 24.0
				_wake_count += 1
				_wakes.append({"pos": current_pos, "row": (_wake_count * 5) % 6, "age": 0.0})
		_bubble_accum += dt
		if _bubble_accum >= 0.045:
			_bubble_accum = 0.0
			var mop_tip := current_pos + Vector2(float(current_dir) * 44.0, -4.0)
			var ang := fmod(clock * 19.7, TAU)
			_bubbles.append({
				"pos": mop_tip + Vector2(cos(ang) * 10.0, sin(ang) * 4.0),
				"vel": Vector2(-float(current_dir) * 28.0 + cos(ang) * 18.0, -42.0 - absf(sin(ang)) * 22.0),
				"r": 2.5 + fmod(clock * 7.3, 3.2),
				"age": 0.0,
				"life": 0.48,
			})
			# Bucket soap bubble too
			_bubbles.append({
				"pos": bucket_pos + Vector2(0.0, -28.0),
				"vel": Vector2(sin(ang) * 14.0, -34.0),
				"r": 2.2 + fmod(clock * 5.1, 2.5),
				"age": 0.0,
				"life": 0.42,
			})
	else:
		var t := clampf((clock - SWEEP_END) / (TOTAL_DURATION - SWEEP_END), 0.0, 1.0)
		show_exa = t < 0.72
		show_bucket = t < 0.65
		current_frame = 0
		alpha = clampf(1.0 - maxf(0.0, (t - 0.25) / 0.47), 0.0, 1.0)
		scale_mult = lerpf(1.0, 0.76, t)
		tint = Color.WHITE.lerp(Color(1.35, 0.45, 0.68, 1.0), t)

	var exa_sc := _depth_scale(current_pos.y) * 0.96 * scale_mult
	exa_sprite.visible = show_exa
	exa_sprite.frame = current_frame
	exa_sprite.flip_h = current_dir < 0
	exa_sprite.position = current_pos
	exa_sprite.scale = Vector2(exa_sc, exa_sc)
	exa_sprite.modulate = Color(tint.r, tint.g, tint.b, alpha)
	if is_instance_valid(wave_sprite):
		var sweeping := show_exa and clock >= MATERIALIZE_END and clock < SWEEP_END
		wave_sprite.visible = sweeping
		if sweeping:
			var bt := clock - _break_at
			var breaking := bt >= 0.0 and bt < 4.0 / 24.0
			wave_sprite.texture = WAVE_BREAK_TEX if breaking else WAVE_CURL_TEX
			wave_sprite.hframes = 4 if breaking else 6
			wave_sprite.frame = mini(3, int(bt * 24.0)) if breaking else int(clock * 15.0) % 6
			wave_sprite.flip_h = current_dir < 0
			wave_sprite.offset = -Vector2(44.0 if current_dir < 0 else 68.0, 52.0)
			wave_sprite.position = current_pos + Vector2(39.0 * float(current_dir) * exa_sc, 0.0)
			wave_sprite.scale = Vector2(exa_sc, exa_sc)
	if is_instance_valid(wake_light):
		wake_light.queue_redraw()

	var b_sc := _depth_scale(bucket_pos.y) * 0.96 * scale_mult
	var wobble := sin(clock * 22.0) * 1.5 if is_sweeping() else 0.0
	bucket_sprite.visible = show_bucket
	bucket_sprite.frame = 5
	bucket_sprite.flip_h = bucket_dir < 0
	bucket_sprite.position = bucket_pos + Vector2(0.0, -absf(wobble))
	bucket_sprite.scale = Vector2(b_sc, b_sc)
	bucket_sprite.modulate = Color(tint.r, tint.g, tint.b, alpha)

	if is_instance_valid(ground_node):
		ground_node.queue_redraw()
	if is_instance_valid(body_node):
		body_node.queue_redraw()


func _ellipse_points(c: Vector2, rx: float, ry: float, segments: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# Kane's Exa art (exa/fx): the ruby (9 x 64x64 at 20 fps, plays once and
# holds; anchor 32,32, gem ~50 px at the old full radius 18) and the
# afterimages (3 poses x 192x192 per age, anchor 96,176). No extra glow.
const RUBY_TEX := preload("res://exa/fx/ruby_appear.png")
const GHOST_TEX := [preload("res://exa/fx/afterimage_age1.png"), preload("res://exa/fx/afterimage_age2.png"), preload("res://exa/fx/afterimage_age3.png")]


func _draw_ruby_gemstone(canvas: CanvasItem, center: Vector2, radius: float, alpha: float, _spin: float) -> void:
	if alpha <= 0.02 or radius <= 1.0:
		return
	var k := radius / 18.0
	var f := mini(8, int(clock * 20.0))
	canvas.draw_texture_rect_region(RUBY_TEX, Rect2(center - Vector2(32, 32) * k, Vector2(64, 64) * k), Rect2(f * 64, 0, 64, 64), Color(1, 1, 1, alpha))


func _draw_ground(canvas: CanvasItem) -> void:
	if not active:
		return

	# Wet glistening soapy mop trail on the street
	for st in _soap_strips:
		var fade := clampf(1.0 - float(st["age"]) / 0.85, 0.0, 1.0)
		var a: Vector2 = st["a"]
		var b: Vector2 = st["b"]
		pass   # the drawn lines are replaced by Kane's wet wake stamps below
	for w in _wakes:
		var col := mini(3, int(float(w["age"]) / 0.85 * 4.0))
		canvas.draw_texture_rect_region(WAKE_TEX, Rect2(Vector2(w["pos"]).round() - Vector2(32, 12), Vector2(64, 24)), Rect2(col * 64, int(w["row"]) * 24, 64, 24))
	for sp in _splashes:
		canvas.draw_texture_rect_region(SPLASH_TEX, Rect2(Vector2(sp["pos"]).round() - Vector2(48, 60), Vector2(96, 64)), Rect2(mini(4, int(float(sp["age"]) * 20.0)) * 96, 0, 96, 64))

	# Crimson gemstone summon ring during gem appear / materialize / exit
	if clock < MATERIALIZE_END:
		var a := clampf(clock / 0.20, 0.0, 1.0) * clampf(1.0 - maxf(0.0, (clock - GEM_END) / (MATERIALIZE_END - GEM_END)), 0.0, 1.0)
		var pts := _ellipse_points(current_pos, 46.0, 14.0, 28)
		canvas.draw_colored_polygon(pts, Color(0.85, 0.06, 0.24, 0.30 * a))
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		canvas.draw_polyline(closed, Color(1.0, 0.28, 0.46, 0.92 * a), 2.4, true)
	elif clock >= SWEEP_END:
		var t := (clock - SWEEP_END) / (TOTAL_DURATION - SWEEP_END)
		var a := sin(t * PI)
		var pts := _ellipse_points(current_pos, 42.0 * (1.0 - 0.5 * t), 13.0 * (1.0 - 0.5 * t), 24)
		canvas.draw_colored_polygon(pts, Color(0.85, 0.06, 0.24, 0.26 * a))


func _draw_body_fx(canvas: CanvasItem) -> void:
	if not active:
		return
	_draw_ruby_accents(canvas)

	# 1. Purely visual fading afterimages (drawn strictly behind live Exa & bucket, zero hitboxes!)
	for g in afterimages:
		var age: float = float(g["age"])
		var life: float = float(g["life"])
		var fade := clampf(1.0 - age / life, 0.0, 1.0)
		var alpha := float(g["alpha"]) * fade * fade
		if alpha <= 0.01:
			continue
		var pos: Vector2 = g["pos"]
		var dir: int = int(g["dir"])
		var fr: int = int(g["frame"])
		var sc: float = float(g["scale"])
		var age_i := 0 if fade > 0.66 else (1 if fade > 0.33 else 2)
		var pose := clampi(fr - 2, 0, 2)
		var w := 192.0 * sc
		var h := 192.0 * sc
		var dst_rect := Rect2(pos.x - 96.0 * sc, pos.y - 176.0 * sc, w, h)
		if dir < 0:
			dst_rect = Rect2(pos.x + 96.0 * sc, pos.y - 176.0 * sc, -w, h)
		canvas.draw_texture_rect_region(GHOST_TEX[age_i], dst_rect, Rect2(pose * 192.0, 0.0, 192.0, 192.0), Color(1, 1, 1, minf(1.0, alpha * 1.6)))

	# 2. Floating turquoise soap bubbles
	for b in _bubbles:
		var fade := clampf(1.0 - float(b["age"]) / float(b["life"]), 0.0, 1.0)
		var p: Vector2 = b["pos"]
		var r: float = float(b["r"])
		canvas.draw_circle(p, r, Color(0.68, 0.96, 1.0, 0.45 * fade))
		canvas.draw_arc(p, r, 0.0, TAU, 12, Color(0.95, 1.0, 1.0, 0.85 * fade), 1.2, true)

	# 3. Red Gemstone appearing before Exa materializes (and flashing on exit)
	if clock < GEM_END:
		var t := clampf(clock / GEM_END, 0.0, 1.0)
		var gem_center := current_pos + Vector2(0.0, lerpf(-96.0, -56.0, minf(1.0, t * 1.4)) + sin(clock * 12.0) * 3.0)
		var rad := lerpf(6.0, 18.0, minf(1.0, t * 1.6))
		if t > 0.82:
			var flash_u := (t - 0.82) / 0.18
			rad *= (1.0 + 0.45 * flash_u)
		_draw_ruby_gemstone(canvas, gem_center, rad, clampf(t * 2.5, 0.0, 1.0), clock * 7.5)
	elif clock < MATERIALIZE_END:
		var mt := clampf((clock - GEM_END) / (MATERIALIZE_END - GEM_END), 0.0, 1.0)
		if mt < 0.45:
			var gem_center := current_pos + Vector2(0.0, -56.0)
			var fa := 1.0 - mt / 0.45
			_draw_ruby_gemstone(canvas, gem_center, lerpf(22.0, 6.0, mt / 0.45), fa, clock * 10.0)
	elif clock >= SWEEP_END:
		var et := clampf((clock - SWEEP_END) / (TOTAL_DURATION - SWEEP_END), 0.0, 1.0)
		if et >= 0.35:
			var u := (et - 0.35) / 0.65
			var gem_center := current_pos + Vector2(0.0, lerpf(-56.0, -88.0, u))
			var alpha := sin(u * PI)
			_draw_ruby_gemstone(canvas, gem_center, lerpf(16.0, 4.0, u), alpha, clock * 8.5)


func _draw_wake_light() -> void:
	if not active:
		return
	for w in _wakes:
		var col := mini(3, int(float(w["age"]) / 0.85 * 4.0))
		wake_light.draw_texture_rect_region(WAKE_LIGHT_TEX, Rect2(Vector2(w["pos"]).round() - Vector2(32, 12), Vector2(64, 24)), Rect2(col * 64, int(w["row"]) * 24, 64, 24))


# Contact splash at the enemy's feet, on each real applied hit (support.gd calls this).
func add_splash(global_feet: Vector2) -> void:
	if is_instance_valid(ground_node):
		_splashes.append({"pos": ground_node.to_local(global_feet), "age": 0.0})


func _draw_ruby_accents(canvas: CanvasItem) -> void:
	# Rose shards around the rising gem, 0.28-0.64.
	if clock >= 0.28 and clock < 0.64:
		var gt := clampf(clock / GEM_END, 0.0, 1.0)
		var gc := current_pos + (Vector2(0.0, lerpf(-96.0, -56.0, minf(1.0, gt * 1.4))) if clock < GEM_END else Vector2(0.0, -56.0))
		var f := clampi(int((clock - 0.28) * 22.0), 0, 7)
		canvas.draw_texture_rect_region(RUBY_BURST_TEX, Rect2(gc.round() - Vector2(48, 48), Vector2(96, 96)), Rect2(f * 96, 0, 96, 96))
	# Return flourish from the real sweep end + 0.17 to + 0.50.
	if SWEEP_END < INF:
		var rt := clock - SWEEP_END - 0.17
		if rt >= 0.0 and rt < 0.33:
			var rc := current_pos + Vector2(0.0, -56.0)
			canvas.draw_texture_rect_region(RUBY_RETURN_TEX, Rect2(rc.round() - Vector2(48, 48), Vector2(96, 96)), Rect2(mini(5, int(rt * 18.0)) * 96, 0, 96, 96))
