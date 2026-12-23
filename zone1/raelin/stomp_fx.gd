extends Node
# Raelin Scarlet-Fire • Nine-Tail Stomp visual renderer.
# Matches Raelin-Stomp.mp4 & README.md timings, atlas anchors, pentagram summon circle,
# 325x84 red warning ellipse with perimeter ticks, fiery->charcoal pavement fissures,
# and shrink/dissolve finish. Synchronized with stomp.gd (elapsed = movie_t - 0.65).

const ATLAS_TEX := preload("res://raelin/Raelin-Stomp.png")

# Official README.md timings relative to coin apex (0.65 s into Raelin-Stomp.mp4):
const GROW_START := 0.41       # 1.06 s movie
const WARN_AT := 0.73          # 1.38 s movie (matches stomp.gd warning emit)
const GROW_END := 1.94         # 2.59 s movie (33% -> 100% scale)
const KNEE_AT := 2.13          # 2.78 s movie (Pose 1: raised knee)
const STOMP_AT := 3.10         # 3.75 s movie (Pose 2: stomp impact, matches stomp.gd)
const STAND_AT := 4.05         # 4.70 s movie (Pose 0: return to stand, begin shrink/dissolve)
const TOTAL_DURATION := 5.00   # 5.65 s movie (finished, matches stomp.gd)

# Official atlas geometry: 3 horizontal 384x384 cells, bottom anchor (192, 378) -> offset.y = -186.
const STAND_OFFSET_X := 123.0
const STOMP_OFFSET_X := 124.0
const START_SCALE := 0.33
const FULL_SCALE := 1.00

var active := false
var clock := 0.0
var center := Vector2.ZERO
var radii := Vector2(325.0, 84.0)
var facing := 1
var warning_shown := false
var impact_shown := false
var current_scale := START_SCALE
# Body size. The support sets both to Rosa's size so Raelin rises out of her
# circle like the other summons instead of growing into a giant.
var start_s := START_SCALE
var full_s := FULL_SCALE
var own_circle := true   # false: the shared summon gate draws the circle

var ground_node: Node2D = null
var body_node: Node2D = null
var sprite: Sprite2D = null

var _cracks: Array = []
var _rubble: Array = []
var _embers: Array = []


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


func setup(actors_parent: Node2D) -> void:
	cleanup()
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

	sprite = Sprite2D.new()
	sprite.texture = ATLAS_TEX
	sprite.hframes = 3
	sprite.vframes = 1
	sprite.offset = Vector2(0.0, -186.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_node.add_child(sprite)


func cleanup() -> void:
	active = false
	clock = 0.0
	warning_shown = false
	impact_shown = false
	current_scale = START_SCALE
	if is_instance_valid(ground_node):
		ground_node.queue_free()
	if is_instance_valid(body_node):
		body_node.queue_free()
	ground_node = null
	body_node = null
	sprite = null


func is_active() -> bool:
	return active


func is_warning_active() -> bool:
	return active and warning_shown and clock < STOMP_AT


func has_cracked_pavement() -> bool:
	return active and (impact_shown or clock >= STOMP_AT)


func get_stand_anchor() -> Vector2:
	return center - Vector2(float(facing) * STAND_OFFSET_X * full_s / FULL_SCALE, 0.0)


func get_stomp_anchor() -> Vector2:
	return center - Vector2(float(facing) * STOMP_OFFSET_X * full_s / FULL_SCALE, 0.0)


func get_phase() -> String:
	if not active:
		return "idle"
	if clock < GROW_START:
		return "emerge"
	if clock < KNEE_AT:
		return "grow"
	if clock < STOMP_AT:
		return "warn"
	if clock < STAND_AT:
		return "stomp"
	return "shrink"


func start(impact_center: Vector2, warning_radii: Vector2, dir: int) -> bool:
	if ground_node == null or body_node == null or sprite == null:
		return false
	active = true
	clock = 0.0
	center = impact_center
	radii = warning_radii
	facing = -1 if dir < 0 else 1
	warning_shown = false
	impact_shown = false
	current_scale = START_SCALE

	ground_node.position = Vector2.ZERO
	body_node.position = Vector2.ZERO
	ground_node.visible = true
	body_node.visible = true

	_build_deterministic_fx()
	_sync_visuals()
	return true


func show_warning(warn_center: Vector2, warn_radii: Vector2) -> void:
	center = warn_center
	radii = warn_radii
	warning_shown = true
	if is_instance_valid(ground_node):
		ground_node.queue_redraw()


func trigger_impact() -> void:
	impact_shown = true
	if is_instance_valid(ground_node):
		ground_node.queue_redraw()
	if is_instance_valid(body_node):
		body_node.queue_redraw()


func sync_elapsed(elapsed: float) -> void:
	if not active:
		return
	clock = maxf(0.0, elapsed)
	if clock >= WARN_AT:
		warning_shown = true
	if clock >= STOMP_AT:
		impact_shown = true
	_sync_visuals()


func cancel() -> void:
	active = false
	clock = 0.0
	warning_shown = false
	impact_shown = false
	current_scale = START_SCALE
	if is_instance_valid(ground_node):
		ground_node.visible = false
	if is_instance_valid(body_node):
		body_node.visible = false


func _build_deterministic_fx() -> void:
	_cracks.clear()
	_rubble.clear()
	_embers.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9412026
	# 13 curved radiating fissures centered right under Raelin's stomping heel (matching MP4 00:04..00:06)
	for i in 13:
		var base_ang := (TAU * float(i) / 13.0) + rng.randf_range(-0.14, 0.14)
		var seg_count := 6
		var pts := PackedVector2Array([Vector2.ZERO])
		var cur := Vector2.ZERO
		var ang := base_ang
		var reach_mult := rng.randf_range(0.75, 1.08)
		for s in seg_count:
			var step_len := (260.0 * reach_mult) / float(seg_count)
			ang += rng.randf_range(-0.18, 0.18)
			cur += Vector2(cos(ang) * step_len, sin(ang) * step_len * 0.27)
			pts.append(cur)
		_cracks.append({
			"pts": pts,
			"width": rng.randf_range(2.4, 4.2),
			"branch_idx": rng.randi_range(2, 4),
			"branch_ang": base_ang + rng.randf_range(-0.55, 0.55),
			"branch_len": rng.randf_range(34.0, 68.0),
		})
	# 22 flying asphalt rubble chunks on stomp impact
	for i in 22:
		var ang := rng.randf_range(0.0, TAU)
		var spd := rng.randf_range(110.0, 290.0)
		_rubble.append({
			"vx": cos(ang) * spd,
			"vy_ground": sin(ang) * spd * 0.30,
			"vz": rng.randf_range(150.0, 310.0),
			"size": rng.randf_range(3.5, 7.5),
			"col": Color("3a2f44") if i % 2 == 0 else Color("6c5b75"),
		})
	# 18 rising scarlet embers during summon & growth
	for i in 18:
		_embers.append({
			"ang": rng.randf_range(0.0, TAU),
			"rad": rng.randf_range(16.0, 78.0),
			"speed": rng.randf_range(55.0, 125.0),
			"phase": rng.randf_range(0.0, 1.0),
			"size": rng.randf_range(2.0, 4.2),
		})


func _ease_out_cubic(t: float) -> float:
	var u := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u


func _ease_in_out_cubic(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0


func _sync_visuals() -> void:
	if sprite == null:
		return
	var stand_anchor := get_stand_anchor()
	var stomp_anchor := get_stomp_anchor()
	var sc_x := start_s
	var sc_y := start_s
	var alpha := 1.0
	var tint := Color.WHITE
	var pose := 0
	var pos := stand_anchor
	var lift := 0.0

	if clock < GROW_START:
		var t := clampf(clock / GROW_START, 0.0, 1.0)
		var e := _ease_out_cubic(t)
		current_scale = start_s
		sc_x = start_s
		sc_y = start_s
		alpha = clampf(t * 1.5, 0.0, 1.0)
		lift = lerpf(-14.0, 0.0, e)
		tint = Color("ff7864").lerp(Color.WHITE, e)
		pose = 0
		pos = stand_anchor
	elif clock < GROW_END:
		var t := clampf((clock - GROW_START) / (GROW_END - GROW_START), 0.0, 1.0)
		var e := _ease_in_out_cubic(t)
		current_scale = lerpf(start_s, full_s, e)
		sc_x = current_scale
		sc_y = current_scale
		var flare := sin(t * PI)
		tint = Color.WHITE.lerp(Color(1.15, 0.94, 0.84, 1.0), flare * 0.35)
		pose = 0
		pos = stand_anchor
	elif clock < KNEE_AT:
		current_scale = full_s
		sc_x = full_s
		sc_y = full_s
		pose = 0
		pos = stand_anchor
	elif clock < STOMP_AT:
		var t := clampf((clock - KNEE_AT) / (STOMP_AT - KNEE_AT), 0.0, 1.0)
		current_scale = full_s
		pose = 1
		pos = stand_anchor
		if t < 0.85:
			var rise := _ease_out_cubic(t / 0.85)
			lift = 8.0 * rise + sin(t * 12.0) * 1.5
			sc_x = full_s
			sc_y = full_s * (1.0 + 0.02 * rise)
		else:
			var drop_t := (t - 0.85) / 0.15
			lift = lerpf(8.0, -3.0, drop_t * drop_t)
			sc_x = full_s * (1.0 - 0.03 * drop_t)
			sc_y = full_s * (1.0 + 0.05 * drop_t)
	elif clock < STAND_AT:
		var t := clampf((clock - STOMP_AT) / (STAND_AT - STOMP_AT), 0.0, 1.0)
		current_scale = full_s
		pose = 2
		pos = stomp_anchor
		var squash := exp(-t * 11.0)
		sc_x = full_s * (1.0 + 0.09 * squash)
		sc_y = full_s * (1.0 - 0.08 * squash)
		tint = Color.WHITE.lerp(Color(1.24, 1.02, 0.90, 1.0), squash * 0.45)
	else:
		var t := clampf((clock - STAND_AT) / (TOTAL_DURATION - STAND_AT), 0.0, 1.0)
		var e := _ease_in_out_cubic(t)
		current_scale = lerpf(full_s, full_s * 0.30, e)
		pose = 0
		pos = stand_anchor
		sc_x = current_scale
		sc_y = current_scale
		# Dissolve smoothly matching MP4 00:05
		alpha = clampf(1.0 - e * 1.08, 0.0, 1.0)
		tint = Color.WHITE.lerp(Color("d06058"), e * 0.55)

	sprite.frame = pose
	sprite.flip_h = facing < 0
	sprite.position = pos + Vector2(0.0, -lift * full_s / FULL_SCALE)
	sprite.scale = Vector2(sc_x, sc_y)
	sprite.modulate = Color(tint.r, tint.g, tint.b, alpha)

	if is_instance_valid(ground_node):
		ground_node.queue_redraw()
	if is_instance_valid(body_node):
		body_node.queue_redraw()


func _ellipse_points(c: Vector2, rx: float, ry: float, segments: int = 48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_ellipse_outline(canvas: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, width: float, segments: int = 48) -> void:
	var pts := _ellipse_points(c, rx, ry, segments)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	canvas.draw_polyline(closed, col, width, true)


func _draw_ground(canvas: CanvasItem) -> void:
	if not active:
		return

	var stand_anchor := get_stand_anchor()

	# 1. Red Pentagram Summoning Circle at stand_anchor (matching MP4 00:01)
	var circle_alpha := 0.0
	var circle_scale := 1.0
	if clock < GROW_START:
		var t := _ease_out_cubic(clock / GROW_START)
		circle_alpha = t
		circle_scale = lerpf(0.25, 1.0, t)
	elif clock < GROW_END:
		var t := (clock - GROW_START) / (GROW_END - GROW_START)
		circle_alpha = clampf(1.0 - t * 0.75, 0.0, 1.0)
		circle_scale = lerpf(1.0, 1.25, t)
	elif clock >= STAND_AT:
		var t := (clock - STAND_AT) / (TOTAL_DURATION - STAND_AT)
		circle_alpha = clampf(sin(t * PI) * 0.65, 0.0, 0.65)
		circle_scale = lerpf(1.15, 0.35, t)

	if circle_alpha > 0.02 and own_circle:
		var crx := 118.0 * circle_scale
		var cry := 34.0 * circle_scale
		var fill_pts := _ellipse_points(stand_anchor, crx, cry, 40)
		canvas.draw_colored_polygon(fill_pts, Color(0.82, 0.05, 0.08, 0.32 * circle_alpha))
		_draw_ellipse_outline(canvas, stand_anchor, crx, cry, Color(1.0, 0.22, 0.18, 0.95 * circle_alpha), 3.4, 40)
		_draw_ellipse_outline(canvas, stand_anchor, crx * 0.86, cry * 0.86, Color(1.0, 0.56, 0.32, 0.82 * circle_alpha), 1.8, 36)
		# Classic 5-point scarlet pentagram star inside circle (MP4 00:01)
		var rot := clock * 0.9 - PI * 0.5
		for i in 5:
			var a1 := rot + TAU * float(i) / 5.0
			var a2 := rot + TAU * float((i + 2) % 5) / 5.0
			var p1 := stand_anchor + Vector2(cos(a1) * crx * 0.86, sin(a1) * cry * 0.86)
			var p2 := stand_anchor + Vector2(cos(a2) * crx * 0.86, sin(a2) * cry * 0.86)
			canvas.draw_line(p1, p2, Color(1.0, 0.38, 0.24, 0.88 * circle_alpha), 2.4, true)

	# 2. Official 325x84 Red Warning Ellipse with inward perimeter ticks (MP4 00:01..00:03)
	if warning_shown and clock < STOMP_AT:
		var wt := clampf((clock - WARN_AT) / (STOMP_AT - WARN_AT), 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(clock * (18.0 if wt > 0.78 else 9.0))
		var urgent := wt > 0.80
		var outer_pts := _ellipse_points(center, radii.x, radii.y, 64)
		var fill_alpha := lerpf(0.18, 0.30, wt) + 0.05 * pulse
		canvas.draw_colored_polygon(outer_pts, Color(0.78, 0.07, 0.10, fill_alpha))

		# Inner expanding danger fill so player reads exact time remaining to escape
		var fill_frac := clampf(wt, 0.05, 1.0)
		var inner_pts := _ellipse_points(center, radii.x * fill_frac, radii.y * fill_frac, 56)
		canvas.draw_colored_polygon(inner_pts, Color(1.0, 0.14, 0.12, 0.14 + 0.10 * wt))

		# Bold glowing coral-red outer ring + 32 inward tick marks (matching MP4!)
		var ring_col := Color(1.0, 0.88, 0.72, 0.98) if (urgent and pulse > 0.5) else Color(1.0, 0.36, 0.22, 0.96)
		_draw_ellipse_outline(canvas, center, radii.x, radii.y, ring_col, 4.2, 64)
		_draw_ellipse_outline(canvas, center, radii.x - 5.0, radii.y - 2.0, Color(1.0, 0.62, 0.34, 0.55), 1.5, 64)
		for i in 32:
			var a := TAU * float(i) / 32.0
			var p_out := center + Vector2(cos(a) * (radii.x - 2.0), sin(a) * (radii.y - 1.0))
			var p_in := center + Vector2(cos(a) * (radii.x - 16.0), sin(a) * (radii.y - 5.0))
			canvas.draw_line(p_in, p_out, Color(1.0, 0.76, 0.44, 0.88), 2.2, true)

	# 3. Radiating Cracked Pavement Fissures (fiery orange-red on impact -> dark charcoal cracks, MP4 00:04..00:06)
	if impact_shown or clock >= STOMP_AT:
		var st := maxf(0.0, clock - STOMP_AT)
		var fade := 1.0
		if clock > STAND_AT + 0.35:
			fade = clampf(1.0 - (clock - (STAND_AT + 0.35)) / (TOTAL_DURATION - (STAND_AT + 0.35)), 0.0, 1.0)
		var crack_grow := clampf(st / 0.12, 0.2, 1.0)
		# Fiery scarlet-orange glow during stomp hold (MP4 00:04), cooling to dark black fissures (MP4 00:05..00:06)
		var ember_glow := clampf(1.0 - st / 0.85, 0.0, 1.0)
		var crater_pts := _ellipse_points(center, 74.0, 22.0, 32)
		canvas.draw_colored_polygon(crater_pts, Color(0.05, 0.03, 0.07, 0.52 * fade))
		for c_rec in _cracks:
			var raw_pts: PackedVector2Array = c_rec["pts"]
			var pts := PackedVector2Array()
			for p in raw_pts:
				pts.append(center + p * crack_grow)
			var w: float = float(c_rec["width"])
			if ember_glow > 0.04:
				canvas.draw_polyline(pts, Color(1.0, 0.38, 0.14, 0.85 * ember_glow * fade), w + 2.4, true)
			canvas.draw_polyline(pts, Color(0.07, 0.05, 0.09, 0.94 * fade), w, true)
			var b_idx: int = mini(int(c_rec["branch_idx"]), pts.size() - 1)
			var b_start := pts[b_idx]
			var b_ang: float = float(c_rec["branch_ang"])
			var b_len: float = float(c_rec["branch_len"]) * crack_grow
			var b_end := b_start + Vector2(cos(b_ang) * b_len, sin(b_ang) * b_len * 0.28)
			if ember_glow > 0.04:
				canvas.draw_line(b_start, b_end, Color(1.0, 0.34, 0.12, 0.72 * ember_glow * fade), maxf(2.0, w * 0.9), true)
			canvas.draw_line(b_start, b_end, Color(0.08, 0.05, 0.10, 0.88 * fade), maxf(1.5, w * 0.65), true)


func _draw_body_fx(canvas: CanvasItem) -> void:
	if not active:
		return

	var stand_anchor := get_stand_anchor()

	# Rising scarlet embers during emerge & growth
	if clock < GROW_END:
		var alpha := clampf(1.0 - maxf(0.0, (clock - (GROW_END - 0.35)) / 0.35), 0.0, 1.0)
		for em in _embers:
			var ang: float = float(em["ang"]) + clock * 1.3
			var rad: float = float(em["rad"]) * (1.0 + 0.35 * clampf((clock - GROW_START) / 1.5, 0.0, 1.0))
			var progress := fmod(clock * 0.85 + float(em["phase"]), 1.0)
			var px := stand_anchor.x + cos(ang) * rad
			var py := stand_anchor.y + sin(ang) * rad * 0.28 - progress * float(em["speed"]) * 2.1
			var sz: float = float(em["size"]) * (1.0 - 0.45 * progress)
			canvas.draw_circle(Vector2(px, py), sz, Color(1.0, 0.34, 0.20, (1.0 - progress) * 0.85 * alpha))

	# Impact shockwave ring + dust + flying pavement rubble (no second damage!)
	if impact_shown or clock >= STOMP_AT:
		var st := maxf(0.0, clock - STOMP_AT)
		if st < 0.55:
			var sw_t := _ease_out_cubic(st / 0.55)
			var sw_alpha := clampf(1.0 - st / 0.55, 0.0, 1.0)
			var rx := lerpf(42.0, radii.x * 1.05, sw_t)
			var ry := lerpf(14.0, radii.y * 1.05, sw_t)
			_draw_ellipse_outline(canvas, center, rx, ry, Color(1.0, 0.78, 0.38, 0.90 * sw_alpha), lerpf(8.0, 2.0, sw_t), 52)
			_draw_ellipse_outline(canvas, center, rx * 0.84, ry * 0.84, Color(1.0, 0.26, 0.16, 0.72 * sw_alpha), lerpf(5.0, 1.5, sw_t), 48)
			for i in 12:
				var a := TAU * float(i) / 12.0 + 0.15
				var p := center + Vector2(cos(a) * rx * 0.85, sin(a) * ry * 0.85 - 12.0 * sw_t)
				canvas.draw_circle(p, lerpf(15.0, 4.0, sw_t), Color(0.92, 0.84, 0.78, 0.34 * sw_alpha))

		if st < 0.80:
			var r_alpha := clampf(1.0 - maxf(0.0, (st - 0.45) / 0.35), 0.0, 1.0)
			for rb in _rubble:
				var vx: float = float(rb["vx"])
				var vyg: float = float(rb["vy_ground"])
				var vz: float = float(rb["vz"])
				var h := maxf(0.0, vz * st - 0.5 * 820.0 * st * st)
				var pos := center + Vector2(vx * st, vyg * st - h)
				var sz: float = float(rb["size"])
				var col: Color = rb["col"]
				canvas.draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz * 0.75)), Color(col.r, col.g, col.b, r_alpha))
