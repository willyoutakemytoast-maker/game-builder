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
const FIRELIGHT_TEX := preload("res://raelin/fx/firelight.png")
const GameStateRef := preload("res://game_state.gd")
var summon_glow := Sprite2D.new()
# Nine-Tail Inferno V2 native FX (Kane, test only), drawn 1:1 at her full scale.
const FAN_TEX := preload("res://raelin/fx/inferno_fan.png")            # 4x3 of 448x320, pivot 224,312
const FUNNEL_TEX := preload("res://raelin/fx/inferno_funnel.png")      # 8 x 192x256, pivot 96,250
const STREAK_TEX := preload("res://raelin/fx/inferno_streaks.png")     # 4 x 24x8, pivot 22,4
const CHARGE_TEX := preload("res://raelin/fx/inferno_charge.png")      # 8 x 96x64, pivot 48,40
const CHARGE_LIGHT_TEX := preload("res://raelin/fx/inferno_charge_light.png")  # 96x64 pure light
const HEEL_TEX := preload("res://raelin/fx/inferno_heel_ignition.png") # 8 x 128x192, pivot 64,186
var fan: Sprite2D
var funnel: Sprite2D
var charge: Sprite2D
var charge_light: Sprite2D
var heel: Sprite2D
var streaks: Array = []
var impact_glow := Sprite2D.new()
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
	# Nine-Tail Inferno V2 firelight (Kane, pure light 256x128, pivot 128,64): additive
	# floor glow under the summon and at the heel impact, under the ground FX and fighters.
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	summon_glow = Sprite2D.new()
	impact_glow = Sprite2D.new()
	fan = _fx_sprite(FAN_TEX, 4, 3, Vector2(224, 312), actors_parent)
	fan.z_index = -1
	actors_parent.move_child(fan, ground_node.get_index())   # behind the warning ellipse too
	charge_light = _fx_sprite(CHARGE_LIGHT_TEX, 1, 1, Vector2(48, 40), body_node)
	body_node.move_child(charge_light, 0)                      # behind her body
	var add_l := CanvasItemMaterial.new()
	add_l.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	charge_light.material = add_l
	funnel = _fx_sprite(FUNNEL_TEX, 8, 1, Vector2(96, 250), body_node)
	charge = _fx_sprite(CHARGE_TEX, 8, 1, Vector2(48, 40), body_node)
	heel = _fx_sprite(HEEL_TEX, 8, 1, Vector2(64, 186), body_node)
	streaks.clear()
	for i in 8:
		streaks.append(_fx_sprite(STREAK_TEX, 4, 1, Vector2(22, 4), body_node))
	for g in [summon_glow, impact_glow]:
		g.texture = FIRELIGHT_TEX
		g.material = add
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		g.z_index = -2
		g.visible = false
		actors_parent.add_child(g)


func _fx_sprite(tex: Texture2D, h: int, v: int, pivot: Vector2, parent: Node) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.hframes = h
	sp.vframes = v
	sp.centered = false
	sp.offset = -pivot
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.visible = false
	parent.add_child(sp)
	return sp

# Shoe sole in pose 1 is cell (269,242) = (77,-136) from the foot pivot; follows lift/squash/facing.
func _step_inferno(stand_anchor: Vector2, sc_x: float, sc_y: float) -> void:
	if not is_instance_valid(fan):
		return
	var dim := 0.7 if GameStateRef.reduced_flash else 1.0
	var face := -1.0 if facing < 0 else 1.0
	# Fan: reveal 0.53-1.94, loop to 2.13, pull-in 2.13-2.30.
	var ff := -1
	if clock >= 0.53 and clock < 2.30:
		ff = clampi(int((clock - 0.53) / 1.41 * 6.0), 0, 5) if clock < 1.94 else (6 + int((clock - 1.94) * 8.0) % 4 if clock < 2.13 else clampi(10 + int((clock - 2.13) / 0.085), 10, 11))
	fan.visible = active and ff >= 0
	fan.frame = maxi(ff, 0)
	fan.position = stand_anchor
	fan.scale = Vector2(full_s * face, full_s)
	fan.modulate.a = dim
	var shoe := sprite.position + Vector2(77.0 * face * sc_x, -136.0 * sc_y)
	var in_pose1 := clock >= KNEE_AT and clock < STOMP_AT
	# Converge into the shoe 2.13-2.56.
	var uf := int((clock - KNEE_AT) * 18.6) if in_pose1 else -1
	funnel.visible = active and uf >= 0 and uf < 8
	funnel.frame = clampi(uf, 0, 7)
	funnel.position = shoe
	funnel.scale = Vector2(full_s * face, full_s)
	funnel.modulate.a = dim
	# Eight streaks from the fan edge to the shoe, 2.13-2.72 (four in Reduced Flash).
	for i in streaks.size():
		var st: Sprite2D = streaks[i]
		var u := (clock - KNEE_AT - 0.03 * i) / 0.35
		st.visible = active and u >= 0.0 and u < 1.0 and not (GameStateRef.reduced_flash and i % 2 == 1)
		if not st.visible:
			continue
		var ang := -PI * (0.15 + 0.7 * float(i) / 7.0)
		var from := stand_anchor + Vector2(cos(ang) * 190.0 * face, -120.0 + sin(ang) * 110.0) * full_s
		var p := from.lerp(shoe, u * u)
		st.position = p
		st.rotation = (shoe - from).angle()
		st.frame = mini(3, int(u * 4.0))
	# Charge around the foot 2.26-3.10 (and its small light behind the foot).
	var cf := int((clock - 2.26) * 12.0) % 8 if clock >= 2.26 and clock < STOMP_AT else -1
	for sp in [charge, charge_light]:
		sp.visible = active and cf >= 0
		sp.position = shoe
		sp.scale = Vector2(full_s * face, full_s)
	charge.frame = maxi(cf, 0)
	charge_light.modulate.a = 0.6 if GameStateRef.reduced_flash else 1.0
	# Heel ignition at the real impact centre, 3.10-3.54.
	var hf := int((clock - STOMP_AT) * 18.0) if clock >= STOMP_AT else -1
	heel.visible = active and hf >= 0 and hf < 8
	heel.frame = clampi(hf, 0, 7)
	heel.position = center
	heel.scale = Vector2(full_s * face, full_s)

func _step_glow(stand_anchor: Vector2) -> void:
	if not is_instance_valid(summon_glow):
		return
	var dim := 0.6 if GameStateRef.reduced_flash else 1.0
	var a_s := smoothstep(GROW_START, GROW_START + 0.5, clock) * (1.0 - smoothstep(STAND_AT, TOTAL_DURATION, clock))
	summon_glow.position = stand_anchor
	summon_glow.modulate.a = a_s * dim
	summon_glow.visible = active and a_s > 0.0
	var a_i := (1.0 - smoothstep(STOMP_AT, STOMP_AT + 0.9, clock)) if clock >= STOMP_AT else 0.0
	impact_glow.position = center
	impact_glow.modulate.a = a_i * dim
	impact_glow.visible = active and a_i > 0.0

func cleanup() -> void:
	for g in [summon_glow, impact_glow, fan]:
		if is_instance_valid(g):
			g.visible = false
	active = false
	clock = 0.0
	warning_shown = false
	impact_shown = false
	current_scale = START_SCALE
	if is_instance_valid(ground_node):
		ground_node.queue_free()
	if is_instance_valid(body_node):
		body_node.queue_free()
	for g in [summon_glow, impact_glow, fan]:
		if is_instance_valid(g):
			g.queue_free()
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
	for g in [summon_glow, impact_glow, fan]:
		if is_instance_valid(g):
			g.visible = false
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

	_step_glow(stand_anchor)
	sprite.frame = pose
	sprite.flip_h = facing < 0
	sprite.position = pos + Vector2(0.0, -lift * full_s / FULL_SCALE)
	sprite.scale = Vector2(sc_x, sc_y)
	_step_inferno(stand_anchor, sc_x, sc_y)
	sprite.modulate = Color(tint.r, tint.g, tint.b, alpha)

	if is_instance_valid(ground_node):
		ground_node.queue_redraw()
	if is_instance_valid(body_node):
		body_node.queue_redraw()


const RAELIN_WARN := preload("res://raelin/fx/warning_ellipse.png")
const RAELIN_SHOCK := preload("res://raelin/fx/shockwave.png")
const RAELIN_FISSURE := preload("res://raelin/fx/pavement_fissure.png")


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

	# 2. The 325x84 warning ellipse: Kane's raelin/fx/warning_ellipse.png
	# (8 x 672x192 at 10 fps, anchor 336,96, radii 325x84), scaled to radii.
	if warning_shown and clock < STOMP_AT:
		var k := Vector2(radii.x / 325.0, radii.y / 84.0)
		var wf := int(clock * 10.0) % 8
		canvas.draw_texture_rect_region(RAELIN_WARN, Rect2(center - Vector2(336, 96) * k, Vector2(672, 192) * k), Rect2(wf * 672, 0, 672, 192))

	# 3. Impact: Kane's shockwave (8 x 672x192 at 16 fps, once) and pavement
	# fissure (6 frames at 8 fps, holds the last) fading out as before.
	if impact_shown or clock >= STOMP_AT:
		var st := maxf(0.0, clock - STOMP_AT)
		var fade := 1.0
		if clock > STAND_AT + 0.35:
			fade = clampf(1.0 - (clock - (STAND_AT + 0.35)) / (TOTAL_DURATION - (STAND_AT + 0.35)), 0.0, 1.0)
		var k2 := Vector2(radii.x / 325.0, radii.y / 84.0)
		var ff := mini(5, int(st * 8.0))
		canvas.draw_texture_rect_region(RAELIN_FISSURE, Rect2(center - Vector2(336, 96) * k2, Vector2(672, 192) * k2), Rect2(ff * 672, 0, 672, 192), Color(1, 1, 1, fade))
		var sf := int(st * 16.0)
		if sf < 8:
			canvas.draw_texture_rect_region(RAELIN_SHOCK, Rect2(center - Vector2(336, 96) * k2, Vector2(672, 192) * k2), Rect2(sf * 672, 0, 672, 192))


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
