extends Node
# Reusable per-player Comet Eclipse "ECLIPSE BEAST" transformation special controller.
# Transforms Comet into her monstrous 4-tendril creature form for 8.5 seconds:
#   - 100% damage immunity while transformed
#   - 1.45x speed boost with feral ALL-FOURS quadruped gallop cycle [f2 -> f8 -> f8 -> f2]
#   - Boosted 4-hit feral combo [2, 2, 2, 3] damage:
#       Hits 1-3: GIANT 3-character-width (225 px) claw swipes (tear, overhead rip, X-cross launch)
#       Hit 4:    Ground Pound (f8) sending out a travelling seismic shockwave across the street (320 px)!
#   - Never pauses the game; co-op compatible (one instance per player slot).

const BEAST_TEX := preload("res://Comet/Comet-Beast.png")

const LIGHT_COLUMN := preload("res://Comet/fx/light_column.png")
const TF_SPARKS := preload("res://Comet/fx/transformation_sparks.png")
const CRIMSON_AURA := preload("res://Comet/fx/crimson_aura.png")
const DURATION := 8.50
const TRANSFORM_IN := 0.36
const TRANSFORM_OUT := 0.24
const SPEED_MULT := 1.45
const CHARACTER_WIDTH := 75.0
const GIANT_SWIPE_SPACES := 3.0
const GIANT_SWIPE_REACH := CHARACTER_WIDTH * GIANT_SWIPE_SPACES # 225.0 px (3 character widths!)

# All-fours quadruped gallop cycle: coil (f2) -> leaping bound (f8) -> front-paw plant (f8) -> gather (f2)
const GALLOP_STRIDE := 26.0
const GALLOP_CYCLE := [2, 8, 8, 2]

const COMBO_HITS := 4
const LINK_WINDOW := 0.32

# Travelling ground-pound shockwave (Hit 4)
const SHOCKWAVE_START_DIST := 120.0
const SHOCKWAVE_MAX_DIST := 320.0
const SHOCKWAVE_SPEED := 560.0
const SHOCKWAVE_FADE := 0.30

# 4-hit feral combo specs:
#   1: Giant Horizontal 4-Claw Tear (f6)
#   2: Giant Overhead Crescent Rip (f7)
#   3: Giant Feral X-Cross Shred + Launch (f6)
#   4: Ground Pound + Travelling Seismic Shockwave (f8)
const STRIKE_SPECS := [
	{"windup": 0.06, "hold": 0.15, "damage": 2, "lane": 46.0, "kb": 10.0, "pose_wind": 2, "pose_hit": 6},
	{"windup": 0.06, "hold": 0.16, "damage": 2, "lane": 50.0, "kb": 12.0, "pose_wind": 6, "pose_hit": 7},
	{"windup": 0.07, "hold": 0.17, "damage": 2, "lane": 54.0, "kb": 14.0, "pose_wind": 7, "pose_hit": 6},
	{"windup": 0.10, "hold": 0.28, "damage": 3, "lane": 62.0, "kb": 52.0, "pose_wind": 7, "pose_hit": 8},
]

signal beast_hit(strike_number: int, reach: float, lane_tolerance: float, damage: int, knockback: float, facing: int)
signal shockwave_launched(wave_id: int, origin: Vector2, facing: int)
signal shockwave_hit(origin: Vector2, front_dist: float, lane_tolerance: float, damage: int, knockback: float, facing: int, wave_id: int)
signal transform_started
signal transform_finished

var owner_actor: Node2D = null
var owner_sprite: Node = null
var world_root: Node2D = null
var depth_scale_fn: Callable = Callable()

var beast_sprite: Sprite2D = null
var _aura_fx: Node2D = null
var _column_fx: Node2D = null
var _swipe_fx: Node2D = null
var _shockwave_fx: Node2D = null

var charges := 3
var t := -1.0
var _facing := 1

# All-fours quadruped gallop state
var _walk_travel := 0.0
var _was_moving := false
var _dust_puffs: Array[Dictionary] = [] # {local_pos, age, max_age}

# Beast 4-hit combo state
var _combo_stage := 0 # 0 idle, 1..4 active strike
var _combo_next := 1
var _combo_timer := 0.0
var _combo_hit_fired := false
var _combo_link := 0.0
var _combo_queued := 0
var _combo_was_down := false

# Active giant 3-character-width claw swipe visuals (Hits 1..3 + Hit 4 crater)
var _active_swipes: Array[Dictionary] = [] # {stage, age, max_age, facing}

# World-space travelling ground-pound shockwaves (Hit 4)
var _next_wave_id := 0
var _shockwaves: Array[Dictionary] = [] # {id, origin, facing, dist, max_dist, age, fade_age, active, lane, damage, kb, scale}


# Comet light column V2 on its own node with an additive blend (Mark's Dec 29
# rule: soft glow only on pure light, drawn so it brightens what's behind it).
class _ColumnDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var addm := CanvasItemMaterial.new()
		addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = addm
	func _draw() -> void:
		if ctrl == null or ctrl.t < 0.0:
			return
		var t: float = ctrl.t
		if t < ctrl.TRANSFORM_IN:
			var u := clampf(t / ctrl.TRANSFORM_IN, 0.0, 1.0)
			var cf := int(t * 12.0) % 8
			draw_texture_rect_region(ctrl.LIGHT_COLUMN, Rect2(Vector2(-56, -303), Vector2(112, 320)), Rect2(cf * 112, 0, 112, 320), Color(1, 1, 1, 1.0 - u))


class _BeastAuraDraw extends Node2D:
	var ctrl = null

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if ctrl == null or ctrl.t < 0.0:
			return
		var t: float = ctrl.t
		var rem: float = ctrl.remaining_time()
		var flash_end := 1.0 if rem > 1.5 else (0.45 + 0.55 * absf(sin(t * 16.0)))

		# Kane's Comet art (Comet/fx): light column (8 x 112x320 at 12 fps,
		# floor anchor 56,303) and transformation sparks (8 x 224x224 at 16 fps,
		# once, centre 112,112) on the transform in and out; the crimson aura
		# (8 x 320x320 at 12 fps, feet anchor 160,290) behind her while
		# transformed. Same phases and timing as before.
		if t < ctrl.TRANSFORM_IN:
			var u := clampf(t / ctrl.TRANSFORM_IN, 0.0, 1.0)
			var sf := int(t * 16.0)
			if sf < 8:
				draw_texture_rect_region(ctrl.TF_SPARKS, Rect2(Vector2(-112, -60 - 112), Vector2(224, 224)), Rect2(sf * 224, 0, 224, 224))
		elif t > ctrl.DURATION - ctrl.TRANSFORM_OUT:
			var to: float = t - (ctrl.DURATION - ctrl.TRANSFORM_OUT)
			var sf2 := int(to * 16.0)
			if sf2 < 8:
				draw_texture_rect_region(ctrl.TF_SPARKS, Rect2(Vector2(-112, -60 - 112), Vector2(224, 224)), Rect2(sf2 * 224, 0, 224, 224))
		var af := int(t * 12.0) % 8
		draw_texture_rect_region(ctrl.CRIMSON_AURA, Rect2(Vector2(-160, -290), Vector2(320, 320)), Rect2(af * 320, 0, 320, 320), Color(1, 1, 1, flash_end))

		# 3. Quadruped paw-strike dust puffs
		for d in ctrl._dust_puffs:
			var du := clampf(float(d.age) / float(d.max_age), 0.0, 1.0)
			var p: Vector2 = d.local_pos + Vector2(0.0, -du * 14.0)
			var r := (4.5 + du * 6.5) * (1.0 - du * 0.35)
			draw_circle(p, r, Color(0.58, 0.44, 0.54, (1.0 - du) * 0.5))

		# 4. Sleek duration bar right beneath the shadow
		var frac := clampf(rem / ctrl.DURATION, 0.0, 1.0)
		var bar_w := 68.0
		var bx := -bar_w * 0.5
		var by := 12.0
		draw_rect(Rect2(bx - 1.0, by - 1.0, bar_w + 2.0, 6.0), Color(0.06, 0.03, 0.10, 0.85))
		draw_rect(Rect2(bx, by, bar_w, 4.0), Color(0.24, 0.12, 0.22, 0.9))
		var bar_col := Color("ff3b7a") if frac > 0.22 else Color("ff9e3d")
		draw_rect(Rect2(bx, by, roundf(bar_w * frac), 4.0), bar_col)


class _GiantSwipeDraw extends Node2D:
	var ctrl = null

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw_claw_ribbon(pts: PackedVector2Array, width: float, outer: Color, core: Color) -> void:
		if pts.size() < 2:
			return
		draw_polyline(pts, outer, width + 5.0, false)
		draw_polyline(pts, core, width, false)

	func _draw() -> void:
		if ctrl == null or ctrl._active_swipes.is_empty():
			return
		var reach: float = ctrl.GIANT_SWIPE_REACH # 225.0 px (3 character widths!)
		for sw in ctrl._active_swipes:
			var age: float = float(sw.age)
			var max_age: float = float(sw.max_age)
			var u := clampf(age / max_age, 0.0, 1.0)
			var fade := clampf(1.25 - u * 1.35, 0.0, 1.0)
			var dir: float = float(sw.facing)
			var stage: int = int(sw.stage)
			var extend := smoothstep(0.0, 0.22, u)
			var tip_x := reach * extend

			if stage == 1:
				# HIT 1: GIANT HORIZONTAL 4-CLAW TEAR (225 px = 3 character spaces)
				for c in 4:
					var fc := float(c) - 1.5
					var y_off := -72.0 + fc * 18.0
					var pts := PackedVector2Array()
					for s in 14:
						var su := float(s) / 13.0
						var x := dir * (22.0 + (tip_x - 22.0) * su)
						var arc_y := y_off - sin(su * PI) * (16.0 - absf(fc) * 3.0) + fc * su * 10.0
						pts.append(Vector2(x, arc_y))
					var w := (5.5 - absf(fc) * 0.8) * fade
					_draw_claw_ribbon(pts, maxf(1.5, w), Color(0.88, 0.06, 0.32, fade * 0.85), Color(1.0, 0.78, 0.92, fade))
				if u < 0.45:
					var sp := Vector2(dir * tip_x, -68.0)
					draw_circle(sp, 14.0 * fade, Color(1.0, 0.22, 0.56, fade * 0.6))
					draw_circle(sp, 6.0 * fade, Color(1.0, 0.92, 0.98, fade))

			elif stage == 2:
				# HIT 2: MASSIVE OVERHEAD DOUBLE-CLAW CRESCENT RIP (225 px = 3 character spaces)
				for c in 4:
					var fc := float(c) - 1.5
					var pts := PackedVector2Array()
					for s in 16:
						var su := float(s) / 15.0
						var ang := lerpf(-1.25, 0.65, su)
						var rx := (reach * (0.86 + 0.045 * float(c))) * extend
						var ry := (108.0 + fc * 10.0) * extend
						var px := dir * (14.0 + cos(ang) * rx)
						var py := -74.0 + sin(ang) * ry
						pts.append(Vector2(px, py))
					var w := (6.5 - absf(fc) * 0.9) * fade
					_draw_claw_ribbon(pts, maxf(1.5, w), Color(0.95, 0.08, 0.42, fade * 0.88), Color(1.0, 0.85, 0.95, fade))
				for k in 12:
					var fk := float(k)
					var sx := dir * (48.0 + (reach - 48.0) * (fk / 11.0)) * extend
					var sy := -52.0 + sin(fk * 2.7 + u * 8.0) * 34.0
					draw_rect(Rect2(roundf(sx - 3.0), roundf(sy - 1.5), 6.0, 3.0), Color(1.0, 0.72, 0.92, fade))

			elif stage == 3:
				# HIT 3: SAVAGE X-CROSS FERAL DOUBLE SHRED (225 px = 3 character spaces, launcher!)
				for slash_i in 2:
					var slash_dir := -1.0 if slash_i == 0 else 1.0
					for c in 3:
						var fc := float(c - 1) * 14.0
						var pts := PackedVector2Array()
						for s in 14:
							var su := float(s) / 13.0
							var x := dir * (20.0 + (tip_x - 20.0) * su)
							var y := -72.0 + slash_dir * lerpf(-44.0, 44.0, su) + fc - sin(su * PI) * 14.0 * slash_dir
							pts.append(Vector2(x, y))
						var w := (5.8 - absf(float(c - 1)) * 1.1) * fade
						_draw_claw_ribbon(pts, maxf(1.5, w), Color(1.0, 0.06, 0.36, fade * 0.9), Color(1.0, 0.88, 0.96, fade))
				# Upward crimson burst flare at center of X-shred
				if u < 0.55:
					var mid := Vector2(dir * (tip_x * 0.58), -72.0)
					draw_circle(mid, 20.0 * fade, Color(1.0, 0.16, 0.52, fade * 0.48))
					draw_circle(mid, 8.0 * fade, Color(1.0, 0.94, 0.98, fade))

			else:
				# HIT 4: GROUND POUND LOCAL IMPACT FLASH (the travelling shockwave is drawn in world space!)
				var impact_center := Vector2(dir * 34.0, 0.0)
				var r_x := (28.0 + u * 64.0)
				var r_y := (8.0 + u * 18.0)
				var ring := PackedVector2Array()
				for i in 29:
					ring.append(impact_center + Vector2.from_angle(TAU * float(i) / 28.0) * Vector2(r_x, r_y))
				draw_polyline(ring, Color(1.0, 0.24, 0.56, fade * 0.95), 4.0, false)
				if u < 0.4:
					draw_circle(impact_center + Vector2(0.0, -4.0), 18.0 * (1.0 - u * 2.5), Color(1.0, 0.86, 0.94, fade))


class _ShockwaveWorldDraw extends Node2D:
	var ctrl = null

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if ctrl == null or ctrl._shockwaves.is_empty():
			return
		for sw in ctrl._shockwaves:
			var origin: Vector2 = sw.origin
			var dir: float = float(sw.facing)
			var dist: float = float(sw.dist)
			var max_dist: float = float(sw.max_dist)
			var sc: float = float(sw.scale)
			var active: bool = bool(sw.active)
			var fade_age: float = float(sw.fade_age)
			var fade := 1.0 if active else clampf(1.0 - fade_age / ctrl.SHOCKWAVE_FADE, 0.0, 1.0)
			if fade <= 0.01:
				continue

			var world_front := dist * sc
			var impact_pt := origin + Vector2(dir * 26.0 * sc, 0.0)
			var front_pt := origin + Vector2(dir * world_front, 0.0)
			var progress := clampf((dist - ctrl.SHOCKWAVE_START_DIST) / maxf(1.0, max_dist - ctrl.SHOCKWAVE_START_DIST), 0.0, 1.0)

			# 1. Expanding seismic impact crater ring at the pound origin
			var crater_fade := clampf((1.0 - progress * 0.7) * fade, 0.0, 1.0)
			var crater_rad := Vector2((42.0 + progress * 44.0) * sc, (12.0 + progress * 12.0) * sc)
			var crater_pts := PackedVector2Array()
			for i in 32:
				crater_pts.append(impact_pt + Vector2.from_angle(TAU * float(i) / 32.0) * crater_rad)
			draw_colored_polygon(crater_pts, Color(0.82, 0.04, 0.28, 0.28 * crater_fade))
			var crater_ring := crater_pts.duplicate()
			crater_ring.append(crater_pts[0])
			draw_polyline(crater_ring, Color(1.0, 0.18, 0.48, 0.88 * crater_fade), 3.0, false)

			# 2. Glowing cracked-earth fissure trail racing behind the shockwave front
			var trail_len := maxf(8.0, world_front - 20.0 * sc)
			for lane_i in range(-1, 2):
				var lane_y := float(lane_i) * 14.0 * sc
				var pts := PackedVector2Array()
				var segs := 12
				for s in range(segs + 1):
					var su := float(s) / float(segs)
					var x := impact_pt.x + dir * (trail_len * su)
					var zig := (5.0 if s % 2 == 0 else -5.0) * sc * (0.4 + 0.6 * su)
					var y := origin.y + lane_y * (0.35 + 0.65 * su) + zig
					pts.append(Vector2(x, y))
				draw_polyline(pts, Color(0.88, 0.05, 0.30, 0.82 * fade), (4.5 if lane_i == 0 else 2.5), false)
				draw_polyline(pts, Color(1.0, 0.78, 0.92, 0.90 * fade), (2.0 if lane_i == 0 else 1.2), false)

			# 3. Sequential erupting crimson seismic spikes along the travelled path
			var spike_spacing := 34.0 * sc
			var num_spikes := int(trail_len / maxf(12.0, spike_spacing))
			for k in range(1, num_spikes + 1):
				var sp_dist := float(k) * spike_spacing
				var sp_x := impact_pt.x + dir * sp_dist
				var behind_front := clampf((trail_len - sp_dist) / (110.0 * sc), 0.0, 1.0)
				# Spikes erupt tall right near the wave front, then subside behind it
				var pulse := sin(clampf(1.0 - behind_front, 0.0, 1.0) * PI * 0.85 + 0.15)
				var h := (56.0 - float(k) * 2.5) * sc * pulse * fade
				if h > 3.0:
					var w := (8.5 + (1.0 - behind_front) * 4.0) * sc
					var lean := dir * 9.0 * sc
					var outer := PackedVector2Array([
						Vector2(sp_x - w, origin.y + 3.0),
						Vector2(sp_x + lean, origin.y - h),
						Vector2(sp_x + w, origin.y + 3.0),
					])
					draw_colored_polygon(outer, Color(0.92, 0.08, 0.36, 0.86 * fade))
					var inner := PackedVector2Array([
						Vector2(sp_x - w * 0.45, origin.y + 2.0),
						Vector2(sp_x + lean * 0.85, origin.y - h * 0.74),
						Vector2(sp_x + w * 0.45, origin.y + 2.0),
					])
					draw_colored_polygon(inner, Color(1.0, 0.84, 0.95, 0.95 * fade))

			# 4. Leading Seismic Shockwave Crest (tall glowing energy wall rushing forward!)
			var crest_h := (82.0 * sc) * (1.0 - progress * 0.18) * fade
			var crest_w := (24.0 * sc) * fade
			var crest_ring := PackedVector2Array()
			for s in range(15):
				var su := float(s) / 14.0
				var ang := lerpf(-1.35, 1.15, su)
				var cx := front_pt.x + dir * (cos(ang) * crest_w - crest_w * 0.35)
				var cy := origin.y - crest_h * 0.46 + sin(ang) * (crest_h * 0.56)
				crest_ring.append(Vector2(cx, cy))
			draw_polyline(crest_ring, Color(0.98, 0.08, 0.40, 0.92 * fade), 10.0 * sc, false)
			draw_polyline(crest_ring, Color(1.0, 0.88, 0.96, fade), 4.5 * sc, false)

			# Leading ground shock ellipse right under the advancing crest
			var front_ellipse := PackedVector2Array()
			for i in 24:
				front_ellipse.append(front_pt + Vector2.from_angle(TAU * float(i) / 24.0) * Vector2(22.0 * sc, 28.0 * sc))
			draw_colored_polygon(front_ellipse, Color(1.0, 0.14, 0.46, 0.30 * fade))
			var front_ring := front_ellipse.duplicate()
			front_ring.append(front_ellipse[0])
			draw_polyline(front_ring, Color(1.0, 0.65, 0.86, 0.85 * fade), 2.5, false)

			# Flying pixel rock / crimson ember debris kicked up at the wave front
			for p_i in 6:
				var fp := float(p_i)
				var px := front_pt.x - dir * (fp * 14.0 * sc) + sin(fp * 3.1 + float(sw.age) * 14.0) * 8.0
				var py := origin.y - (14.0 + absf(sin(fp * 2.3 + float(sw.age) * 11.0)) * 52.0) * sc
				var sz := (4.0 if p_i % 2 == 0 else 3.0) * sc
				var col := Color(1.0, 0.25, 0.55, fade) if p_i % 2 == 0 else Color(1.0, 0.85, 0.95, fade)
				draw_rect(Rect2(roundf(px - sz * 0.5), roundf(py - sz * 0.5), sz, sz), col)


func setup(actor_node: Node2D, sprite_node: Node, world_node: Node2D, scale_callable: Callable = Callable()) -> void:
	owner_actor = actor_node
	owner_sprite = sprite_node
	world_root = world_node
	depth_scale_fn = scale_callable

	_column_fx = _ColumnDraw.new()
	_column_fx.ctrl = self
	_column_fx.z_index = 2
	if owner_actor != null:
		owner_actor.add_child(_column_fx)
	_aura_fx = _BeastAuraDraw.new()
	_aura_fx.ctrl = self
	_aura_fx.z_index = -1
	_aura_fx.show_behind_parent = true
	if owner_actor != null:
		owner_actor.add_child(_aura_fx)

	beast_sprite = Sprite2D.new()
	beast_sprite.texture = BEAST_TEX
	beast_sprite.hframes = 3
	beast_sprite.vframes = 3
	beast_sprite.centered = true
	beast_sprite.offset = Vector2(0.0, -84.0)
	beast_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	beast_sprite.visible = false
	if owner_actor != null:
		owner_actor.add_child(beast_sprite)

	_swipe_fx = _GiantSwipeDraw.new()
	_swipe_fx.ctrl = self
	_swipe_fx.z_index = 4
	if owner_actor != null:
		owner_actor.add_child(_swipe_fx)

	_shockwave_fx = _ShockwaveWorldDraw.new()
	_shockwave_fx.ctrl = self
	_shockwave_fx.z_index = 3
	if world_root != null:
		world_root.add_child(_shockwave_fx)
	elif owner_actor != null:
		owner_actor.add_child(_shockwave_fx)


func is_active() -> bool:
	return t >= 0.0


func is_transforming() -> bool:
	return t >= 0.0 and (t < TRANSFORM_IN or t > DURATION - TRANSFORM_OUT)


func is_attacking() -> bool:
	return is_active() and (is_transforming() or _combo_stage > 0)


func is_invulnerable() -> bool:
	return is_active()


func has_active_shockwaves() -> bool:
	return not _shockwaves.is_empty()


func remaining_time() -> float:
	return maxf(0.0, DURATION - t) if t >= 0.0 else 0.0


func get_charges() -> int:
	return charges


func set_charges(count: int) -> void:
	charges = maxi(0, count)


func cast(direction: int) -> bool:
	if is_active() or charges <= 0:
		return false
	charges -= 1
	t = 0.0
	_facing = -1 if direction < 0 else 1
	_walk_travel = 0.0
	_was_moving = false
	_dust_puffs.clear()
	_active_swipes.clear()
	_reset_combo()
	if owner_sprite != null:
		if owner_sprite.has_method("cancel_combo"):
			owner_sprite.cancel_combo()
		if owner_sprite.has_method("cancel_summon"):
			owner_sprite.cancel_summon()
		owner_sprite.visible = false
	if beast_sprite != null:
		beast_sprite.visible = true
		beast_sprite.flip_h = _facing < 0
		beast_sprite.frame = 2
		beast_sprite.position = Vector2.ZERO
		beast_sprite.scale = Vector2.ONE
		beast_sprite.modulate = Color.WHITE
	transform_started.emit()
	_queue_redraw_all()
	return true


func _reset_combo() -> void:
	_combo_stage = 0
	_combo_next = 1
	_combo_timer = 0.0
	_combo_hit_fired = false
	_combo_link = 0.0
	_combo_queued = 0
	_combo_was_down = false


func set_facing(flip_left: bool) -> void:
	_facing = -1 if flip_left else 1
	if beast_sprite != null:
		beast_sprite.flip_h = flip_left


func _start_strike(stage_num: int) -> void:
	_combo_stage = stage_num
	_combo_timer = 0.0
	_combo_hit_fired = false
	_combo_link = 0.0
	_walk_travel = 0.0
	if beast_sprite != null:
		beast_sprite.scale = Vector2.ONE


func _spawn_shockwave(spec: Dictionary) -> void:
	_next_wave_id += 1
	var wid := _next_wave_id
	var origin := owner_actor.position if owner_actor != null else Vector2.ZERO
	var sc := 1.0
	if depth_scale_fn.is_valid():
		sc = float(depth_scale_fn.call(origin.y))
	var sw := {
		"id": wid,
		"origin": origin,
		"facing": _facing,
		"dist": SHOCKWAVE_START_DIST,
		"max_dist": SHOCKWAVE_MAX_DIST,
		"age": 0.0,
		"fade_age": 0.0,
		"active": true,
		"lane": float(spec.lane),
		"damage": int(spec.damage),
		"kb": float(spec.kb),
		"scale": sc,
	}
	_shockwaves.append(sw)
	shockwave_launched.emit(wid, origin, _facing)
	# Immediate ground-pound impact burst hits close-to-mid targets right away
	shockwave_hit.emit(origin, SHOCKWAVE_START_DIST, float(spec.lane), int(spec.damage), float(spec.kb), _facing, wid)


func _step_shockwaves(dt: float) -> void:
	for i in range(_shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = _shockwaves[i]
		sw.age = float(sw.age) + dt
		if bool(sw.active):
			var next_dist := minf(float(sw.max_dist), float(sw.dist) + SHOCKWAVE_SPEED * dt)
			sw.dist = next_dist
			shockwave_hit.emit(
				sw.origin,
				next_dist,
				float(sw.lane),
				int(sw.damage),
				float(sw.kb),
				int(sw.facing),
				int(sw.id)
			)
			if next_dist >= float(sw.max_dist):
				sw.active = false
		else:
			sw.fade_age = float(sw.fade_age) + dt
			if float(sw.fade_age) >= SHOCKWAVE_FADE:
				_shockwaves.remove_at(i)


func step(dt: float, moving: bool, distance: float, attack_down: bool, attack_taps: int) -> void:
	# Update lingering swipe trails, dust puffs & world-space shockwaves even after transform ends
	for i in range(_active_swipes.size() - 1, -1, -1):
		_active_swipes[i].age += dt
		if float(_active_swipes[i].age) >= float(_active_swipes[i].max_age):
			_active_swipes.remove_at(i)
	for i in range(_dust_puffs.size() - 1, -1, -1):
		_dust_puffs[i].age += dt
		if float(_dust_puffs[i].age) >= float(_dust_puffs[i].max_age):
			_dust_puffs.remove_at(i)
	_step_shockwaves(dt)

	if not is_active():
		_queue_redraw_all()
		return

	t += dt
	if t >= DURATION:
		_finish_transform()
		return

	# Transform-in cinematic roar (0..0.36s): f2 crouch -> f0 front roar -> f1 ready
	if t < TRANSFORM_IN:
		if beast_sprite != null:
			beast_sprite.flip_h = _facing < 0
			beast_sprite.frame = 2 if t < 0.11 else (0 if t < 0.28 else 1)
			beast_sprite.position = Vector2.ZERO
			beast_sprite.scale = Vector2.ONE
			var flash := 1.0 + 0.55 * sin(clampf(t / TRANSFORM_IN, 0.0, 1.0) * PI)
			beast_sprite.modulate = Color(flash, 0.72 + 0.28 * flash, flash, 1.0)
		_queue_redraw_all()
		return

	# Transform-out crouch (last 0.24s)
	if t > DURATION - TRANSFORM_OUT:
		_reset_combo()
		if beast_sprite != null:
			beast_sprite.flip_h = _facing < 0
			beast_sprite.frame = 2
			beast_sprite.position = Vector2.ZERO
			beast_sprite.scale = Vector2.ONE
			var u := clampf((t - (DURATION - TRANSFORM_OUT)) / TRANSFORM_OUT, 0.0, 1.0)
			beast_sprite.modulate = Color(1.4, 0.65, 0.95, 1.0 - u * 0.6)
		_queue_redraw_all()
		return

	# --- Active Monster Rampage ---
	if beast_sprite != null:
		beast_sprite.modulate = Color.WHITE
		beast_sprite.flip_h = _facing < 0

	# Buffer up to 4 combo taps
	var taps := attack_taps
	if attack_down and not _combo_was_down:
		taps = maxi(taps, 1)
	_combo_was_down = attack_down
	_combo_queued = mini(_combo_queued + taps, COMBO_HITS)

	if _combo_stage > 0:
		var spec: Dictionary = STRIKE_SPECS[_combo_stage - 1]
		var windup: float = float(spec.windup)
		var hold: float = float(spec.hold)
		_combo_timer += dt
		if not _combo_hit_fired and _combo_timer >= windup:
			_combo_hit_fired = true
			_active_swipes.append({
				"stage": _combo_stage,
				"age": 0.0,
				"max_age": 0.24 if _combo_stage < COMBO_HITS else 0.30,
				"facing": _facing,
			})
			if _combo_stage < COMBO_HITS:
				beast_hit.emit(_combo_stage, GIANT_SWIPE_REACH, float(spec.lane), int(spec.damage), float(spec.kb), _facing)
			else:
				# Hit 4: Ground Pound sends out a travelling seismic shockwave!
				_spawn_shockwave(spec)

		if beast_sprite != null:
			beast_sprite.frame = int(spec.pose_hit) if _combo_hit_fired else int(spec.pose_wind)
			beast_sprite.scale = Vector2.ONE
			if _combo_stage == COMBO_HITS:
				# Rear up on windup (f7), slam hard into the street on hit (f8)
				if not _combo_hit_fired:
					beast_sprite.position = Vector2(0.0, -6.0)
				else:
					var slam_u := clampf((_combo_timer - windup) / maxf(0.01, hold), 0.0, 1.0)
					var squash := 1.0 - slam_u
					beast_sprite.position = Vector2(float(_facing) * 10.0, 2.0 * squash)
					beast_sprite.scale = Vector2(1.0 + 0.08 * squash, 1.0 - 0.08 * squash)
			else:
				var lunge := float(_facing) * (8.0 if _combo_stage < 3 else 11.0) if _combo_hit_fired else 0.0
				beast_sprite.position = Vector2(lunge, 0.0)

		if _combo_timer >= windup + hold:
			var finished_stage := _combo_stage
			_combo_stage = 0
			_combo_timer = 0.0
			_combo_hit_fired = false
			if beast_sprite != null:
				beast_sprite.scale = Vector2.ONE
			if finished_stage < COMBO_HITS:
				_combo_next = finished_stage + 1
				if _combo_queued > 0 or attack_down:
					_combo_queued = maxi(0, _combo_queued - 1)
					_start_strike(_combo_next)
				else:
					_combo_link = LINK_WINDOW
			else:
				_combo_next = 1
				_combo_link = 0.0
	else:
		if _combo_link > 0.0:
			_combo_link = maxf(0.0, _combo_link - dt)
			if _combo_link <= 0.0:
				_combo_next = 1
		if _combo_queued > 0 or attack_down:
			_combo_queued = maxi(0, _combo_queued - 1)
			_start_strike(_combo_next)
		else:
			# Feral ALL-FOURS quadruped gallop cycle: f2 (coil) -> f8 (bound) -> f8 (plant) -> f2 (gather)
			if moving:
				if not _was_moving:
					_walk_travel = 0.0
				_was_moving = true
				var prev_step := int(_walk_travel / GALLOP_STRIDE)
				_walk_travel += maxf(distance, dt * 180.0)
				var cur_step := int(_walk_travel / GALLOP_STRIDE)
				var cycle_idx := cur_step % GALLOP_CYCLE.size()
				var phase := fmod(_walk_travel / GALLOP_STRIDE, 1.0)
				if cur_step != prev_step:
					if cycle_idx == 0:
						# Hind paws push off with dust
						_dust_puffs.append({
							"local_pos": Vector2(-float(_facing) * 26.0, 0.0),
							"age": 0.0,
							"max_age": 0.24,
						})
					elif cycle_idx == 2:
						# Front claws plant forward with dust
						_dust_puffs.append({
							"local_pos": Vector2(float(_facing) * 20.0, 0.0),
							"age": 0.0,
							"max_age": 0.22,
						})
				if beast_sprite != null:
					beast_sprite.frame = int(GALLOP_CYCLE[cycle_idx])
					if cycle_idx == 0:
						# Coiled all-fours crouch gather
						beast_sprite.position = Vector2(0.0, 1.0)
						beast_sprite.scale = Vector2(0.96, 1.04)
					elif cycle_idx == 1:
						# Airborne quadruped leap / stretched bound
						var hop := -7.0 * sin(phase * PI)
						beast_sprite.position = Vector2(float(_facing) * 3.0, roundf(hop - 2.0))
						beast_sprite.scale = Vector2(1.06, 0.94)
					elif cycle_idx == 2:
						# Extended all-fours front-paw strike
						beast_sprite.position = Vector2(float(_facing) * 2.0, 0.0)
						beast_sprite.scale = Vector2(1.03, 0.97)
					else:
						# Driving hind legs forward back into tight coil
						beast_sprite.position = Vector2(0.0, -2.0)
						beast_sprite.scale = Vector2(0.98, 1.02)
			else:
				_was_moving = false
				_walk_travel = 0.0
				if beast_sprite != null:
					beast_sprite.frame = 1
					beast_sprite.position = Vector2.ZERO
					beast_sprite.scale = Vector2.ONE

	_queue_redraw_all()


func _finish_transform() -> void:
	t = -1.0
	_reset_combo()
	_walk_travel = 0.0
	_was_moving = false
	if beast_sprite != null:
		beast_sprite.visible = false
		beast_sprite.position = Vector2.ZERO
		beast_sprite.scale = Vector2.ONE
		beast_sprite.modulate = Color.WHITE
	if owner_sprite != null and world_root != null and world_root.has_method("is_comet") and world_root.is_comet():
		owner_sprite.visible = true
	transform_finished.emit()
	_queue_redraw_all()


func cancel(restore_charges: bool = false, default_charges: int = 3) -> void:
	var was_active := is_active()
	t = -1.0
	if restore_charges:
		charges = default_charges
	_reset_combo()
	_walk_travel = 0.0
	_was_moving = false
	_active_swipes.clear()
	_dust_puffs.clear()
	_shockwaves.clear()
	if beast_sprite != null:
		beast_sprite.visible = false
		beast_sprite.position = Vector2.ZERO
		beast_sprite.scale = Vector2.ONE
		beast_sprite.modulate = Color.WHITE
	if was_active and owner_sprite != null and world_root != null and world_root.has_method("is_comet") and world_root.is_comet():
		owner_sprite.visible = true
	_queue_redraw_all()


func _queue_redraw_all() -> void:
	if is_instance_valid(_aura_fx):
		_aura_fx.queue_redraw()
	if is_instance_valid(_column_fx):
		_column_fx.queue_redraw()
	if is_instance_valid(_swipe_fx):
		_swipe_fx.queue_redraw()
	if is_instance_valid(_shockwave_fx):
		_shockwave_fx.queue_redraw()


func cleanup() -> void:
	cancel(false)
	for n in [beast_sprite, _aura_fx, _column_fx, _swipe_fx, _shockwave_fx]:
		if is_instance_valid(n):
			n.queue_free()
