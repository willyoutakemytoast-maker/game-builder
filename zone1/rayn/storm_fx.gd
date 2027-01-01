extends Node
# Storm Verdict native FX (Kane, test only): same-layout replacements plus new sheets.
const RAYN_RING := preload("res://rayn/fx/guard_ring_v2.png")
const SOCKET_CLOUD := preload("res://rayn/fx/socket_cloud.png")   # 8 x 56x34, centre 28,17
const SOCKET_GUARD := preload("res://rayn/fx/socket_guard.png")   # 8 x 40x24, centre 20,12
const STRIKE_TEX := preload("res://rayn/fx/storm_verdict_strike.png")   # 6 x 128x336, tip 64,331
const UPWARD_TEX := preload("res://rayn/fx/upward_call.png")      # 6 x 96x320, palm 48,316
const RAYN_COLUMN := preload("res://rayn/fx/lightning_column.png")
const RAYN_GLINT := preload("res://rayn/fx/strike_glint_v2.png")
# Rayn Taranis • Electric Summon visual renderer (Official Rayn-Electric-Kit).
# Uses verbatim Rayn-Cast.png (3x2 of 192x192, pivot 96,180), Rayn-Electric-Circle.png
# (4x3 of 256x192, pivot 128,150, 12 fps), Rayn-Dagger.png (48x16 rotated +90 deg, tip 46,8),
# and Storm.png (1200x212) strictly below the 44 px HUD bar.

const CAST_TEX := preload("res://rayn/Rayn-Cast.png")
const CIRCLE_TEX := preload("res://rayn/Rayn-Electric-Circle.png")
const RED_CIRCLE_SHADER := preload("res://rayn/red_circle.gdshader")
const DAGGER_TEX := preload("res://rayn/Rayn-Dagger.png")
const STORM_TEX := preload("res://rayn/Storm_v2.png")   # native 1200x136, drawn 1:1
const GoldBoltScript := preload("res://reactions/shock/gold_bolt.gd")

const HUD_HEIGHT := 44.0
const VIEW_W := 960.0
const VIEW_H := 540.0
const CIRCLE_FPS := 12.0
var own_circle := true   # false: the shared summon gate draws Rayn's circle
# Relative to coin apex (0.65 s into Rayn-Electric.mp4):
const CIRCLE_FADE_START := 2.10
const CIRCLE_END := 2.38       # 3.03 s movie
const CLOUD_CLEAR_START := 4.35
const TOTAL_DURATION := 5.70   # 6.35 s movie

var active := false
var clock := 0.0
var anchor := Vector2.ZERO
var facing := 1
var base_depth_scale := 0.78
var clouds_active := false
var clouds_start_clock := -1.0
var current_pose := 0

var _camera_origin_fn: Callable = Callable()

# enemy instance_id -> { "enemy": Node2D, "sprite": Sprite2D, "state": "cloud"|"fall"|"pinned"|"struck",
#   "x": float, "shoulder_y": float, "start_y": float, "drop_at": float, "flight": float,
#   "strike_at": float, "bolt": PackedVector2Array, "branches": Array, "seed": int }
var daggers: Dictionary = {}

var circle_sprite: Sprite2D = null
var bolt_container: Node2D = null
var active_bolts: Array = []
var actor_node: Node2D = null
var upward: Sprite2D = null   # rising bolt from the raised palm at the cloud cue
var rayn_sprite: Sprite2D = null
var dagger_container: Node2D = null
var weather_layer: CanvasLayer = null
var weather_node: Node2D = null

var _rain: Array = []
var _last_flash_at := -10.0


class ActorDraw extends Node2D:
	var owner_fx = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx._draw_actor_fx(self)


class WeatherDraw extends Node2D:
	var owner_fx = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx._draw_weather(self)


func setup(host_root: Node, actors_parent: Node2D, cam_origin_fn: Callable = Callable()) -> void:
	cleanup()
	_camera_origin_fn = cam_origin_fn

	# Rayn-Electric-Circle.png behind Rayn remapped to crimson-red summoning circle (4x3 of 256x192, pivot 128,150 -> offset.y = -54)
	circle_sprite = Sprite2D.new()
	circle_sprite.texture = CIRCLE_TEX
	circle_sprite.hframes = 4
	circle_sprite.vframes = 3
	circle_sprite.offset = Vector2(0.0, -54.0)
	circle_sprite.z_index = -1
	circle_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var red_mat := ShaderMaterial.new()
	red_mat.shader = RED_CIRCLE_SHADER
	circle_sprite.material = red_mat
	circle_sprite.visible = false
	actors_parent.add_child(circle_sprite)

	# Outer-gold lightning bolts behind all character sprites and above background (per Outer-Gold-Kit README.md)
	bolt_container = Node2D.new()
	bolt_container.z_index = -1
	actors_parent.add_child(bolt_container)

	actor_node = ActorDraw.new()
	actor_node.owner_fx = self
	actor_node.z_index = 4
	actor_node.visible = false
	actors_parent.add_child(actor_node)

	# Rayn-Cast.png (3x2 of 192x192, pivot 96,180 -> offset.y = -84)
	rayn_sprite = Sprite2D.new()
	rayn_sprite.texture = CAST_TEX
	rayn_sprite.hframes = 3
	rayn_sprite.vframes = 2
	rayn_sprite.offset = Vector2(0.0, -84.0)
	rayn_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor_node.add_child(rayn_sprite)
	upward = Sprite2D.new()
	upward.texture = UPWARD_TEX
	upward.centered = false
	upward.region_enabled = true
	upward.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	upward.visible = false
	actor_node.add_child(upward)

	dagger_container = Node2D.new()
	dagger_container.z_index = 1
	actor_node.add_child(dagger_container)

	# Weather CanvasLayer strictly below HUD (layer 1 < HUD layer 2)
	weather_layer = CanvasLayer.new()
	weather_layer.name = "RaynStormLayer"
	weather_layer.layer = 1
	var hud_layer: Node = host_root.get_node_or_null("HUD") if host_root != null else null
	if hud_layer is CanvasLayer and (hud_layer as CanvasLayer).layer <= weather_layer.layer:
		(hud_layer as CanvasLayer).layer = 2
	if host_root != null:
		host_root.add_child(weather_layer)
	else:
		add_child(weather_layer)

	weather_node = WeatherDraw.new()
	weather_node.owner_fx = self
	weather_node.visible = false
	weather_layer.add_child(weather_node)


func _clear_daggers() -> void:
	for k in daggers:
		var rec: Dictionary = daggers[k]
		var spr: Node = rec.get("sprite")
		if is_instance_valid(spr):
			spr.queue_free()
	daggers.clear()
	for b in active_bolts:
		if is_instance_valid(b):
			b.queue_free()
	active_bolts.clear()


func cleanup() -> void:
	active = false
	clock = 0.0
	clouds_active = false
	clouds_start_clock = -1.0
	_clear_daggers()
	if is_instance_valid(circle_sprite):
		circle_sprite.queue_free()
	if is_instance_valid(bolt_container):
		bolt_container.queue_free()
	if is_instance_valid(actor_node):
		actor_node.queue_free()
	if is_instance_valid(weather_layer):
		weather_layer.queue_free()
	circle_sprite = null
	bolt_container = null
	actor_node = null
	rayn_sprite = null
	dagger_container = null
	weather_layer = null
	weather_node = null


func is_active() -> bool:
	return active


func has_storm_clouds() -> bool:
	return active and clouds_active and clock < TOTAL_DURATION - 0.15


func _camera_origin() -> Vector2:
	if _camera_origin_fn.is_valid():
		var v: Variant = _camera_origin_fn.call()
		if v is Vector2:
			return v
	return Vector2.ZERO


func start(spawn_anchor: Vector2, dir: int, depth_s: float) -> bool:
	if circle_sprite == null or actor_node == null or rayn_sprite == null:
		return false
	_clear_daggers()
	active = true
	clock = 0.0
	anchor = spawn_anchor
	facing = -1 if dir < 0 else 1
	base_depth_scale = maxf(0.55, depth_s)
	clouds_active = false
	clouds_start_clock = -1.0
	current_pose = 0
	_last_flash_at = -10.0

	_build_rain()
	circle_sprite.position = anchor
	circle_sprite.visible = true
	actor_node.position = Vector2.ZERO
	actor_node.visible = true
	if is_instance_valid(weather_node):
		weather_node.visible = true
	_sync_visuals()
	return true


func cancel() -> void:
	active = false
	clock = 0.0
	clouds_active = false
	clouds_start_clock = -1.0
	_clear_daggers()
	if is_instance_valid(circle_sprite):
		circle_sprite.visible = false
	if is_instance_valid(actor_node):
		actor_node.visible = false
	if is_instance_valid(weather_node):
		weather_node.visible = false


func on_pose(frame_idx: int) -> void:
	current_pose = clampi(frame_idx, 0, 5)
	if rayn_sprite != null:
		rayn_sprite.frame = current_pose


func _step_upward(anchor: Vector2) -> void:
	if not is_instance_valid(upward):
		return
	var ut := clock - clouds_start_clock if clouds_active else -1.0
	var uf := int(ut * 20.0) if ut >= 0.0 else -1
	upward.visible = active and uf >= 0 and uf < 6
	if not upward.visible:
		return
	var sc: float = rayn_sprite.scale.y
	var palm := anchor + Vector2(-24.0 * float(facing) * sc, -147.0 * sc)
	var hud_y := _camera_origin().y + HUD_HEIGHT
	var cut := clampf(hud_y - (palm.y - 316.0), 0.0, 316.0)   # rows under the HUD are cropped, not scaled
	upward.flip_h = facing < 0
	upward.region_rect = Rect2(uf * 96, cut, 96, 320.0 - cut)
	upward.position = palm + Vector2(-48.0, -316.0 + cut)

func on_clouds() -> void:
	clouds_active = true
	clouds_start_clock = clock


func _enemy_shoulder(enemy: Node2D) -> Vector2:
	var sc: float = absf(enemy.scale.y) if absf(enemy.scale.y) > 0.1 else 0.78
	return enemy.global_position + Vector2(0.0, -58.0 * sc)


func on_summon_dagger(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or dagger_container == null:
		return
	var eid := enemy.get_instance_id()
	if daggers.has(eid):
		return
	var spr := Sprite2D.new()
	spr.texture = DAGGER_TEX
	spr.centered = false
	# README.md: Rotate Rayn-Dagger.png clockwise 90 deg; use local tip (46, 8) as pivot!
	spr.offset = Vector2(-46.0, -8.0)
	spr.rotation = PI * 0.5
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dagger_container.add_child(spr)

	var shoulder := _enemy_shoulder(enemy)
	var cam_y := _camera_origin().y
	var cloud_tip_y := cam_y + 164.0
	spr.position = Vector2(shoulder.x, cloud_tip_y)

	daggers[eid] = {
		"enemy": enemy,
		"sprite": spr,
		"state": "cloud",
		"x": shoulder.x,
		"shoulder_y": shoulder.y,
		"start_y": cloud_tip_y,
		"drop_at": -1.0,
		"flight": 0.55,
		"strike_at": -1.0,
		"bolt": PackedVector2Array(),
		"branches": [],
		"seed": (eid * 1103515245 + 12345) & 0x7fff,
	}


func on_drop_dagger(enemy: Node2D, duration: float) -> void:
	if not is_instance_valid(enemy):
		return
	var eid := enemy.get_instance_id()
	if not daggers.has(eid):
		on_summon_dagger(enemy)
	if not daggers.has(eid):
		return
	var rec: Dictionary = daggers[eid]
	rec["state"] = "fall"
	rec["drop_at"] = clock
	rec["flight"] = maxf(0.05, duration)


func on_stun(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	var eid := enemy.get_instance_id()
	if not daggers.has(eid):
		return
	var rec: Dictionary = daggers[eid]
	var shoulder := _enemy_shoulder(enemy)
	rec["state"] = "pinned"
	rec["x"] = shoulder.x
	rec["shoulder_y"] = shoulder.y
	var spr: Sprite2D = rec["sprite"]
	if is_instance_valid(spr):
		spr.position = shoulder


func on_strike(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	var eid := enemy.get_instance_id()
	if not daggers.has(eid):
		return
	var rec: Dictionary = daggers[eid]
	var shoulder := _enemy_shoulder(enemy)
	rec["state"] = "struck"
	rec["strike_at"] = clock
	rec["x"] = shoulder.x
	rec["shoulder_y"] = shoulder.y
	# README.md: connect the bolt to the guard 31 px above the tip using official gold_bolt.gd!
	var guard_pt := shoulder + Vector2(0.0, -31.0)
	var cloud_pt := Vector2(guard_pt.x, _camera_origin().y + HUD_HEIGHT + 44.0)
	rec["cloud_y"] = cloud_pt.y   # the strike sheet is drawn from here down to the guard
	_last_flash_at = clock


func sync_elapsed(elapsed: float, dt: float = 0.0) -> void:
	if not active:
		return
	clock = maxf(0.0, elapsed)
	var live_bolts: Array = []
	for b in active_bolts:
		if is_instance_valid(b):
			if dt > 0.0:
				b._process(dt)
			if float(b.time) > 0.0:
				live_bolts.append(b)
			else:
				b.queue_free()
	active_bolts = live_bolts
	_sync_visuals()


func _generate_bolt(guard_pt: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var top_y := _camera_origin().y + HUD_HEIGHT + 44.0
	var top_pt := Vector2(guard_pt.x + rng.randf_range(-24.0, 24.0), top_y)
	var segs := 10
	var pts := PackedVector2Array([top_pt])
	for i in range(1, segs):
		var t := float(i) / float(segs)
		var base := top_pt.lerp(guard_pt, t)
		var jitter := rng.randf_range(-22.0, 22.0) * sin(t * PI)
		pts.append(base + Vector2(jitter, 0.0))
	pts.append(guard_pt)
	return pts


func _generate_branches(guard_pt: Vector2, rng: RandomNumberGenerator) -> Array:
	var top_y := _camera_origin().y + HUD_HEIGHT + 52.0
	var out: Array = []
	for b in 3:
		var t := rng.randf_range(0.24, 0.72)
		var start_p := Vector2(guard_pt.x + rng.randf_range(-12.0, 12.0), lerpf(top_y, guard_pt.y, t))
		var dir_x := -1.0 if b % 2 == 0 else 1.0
		var mid := start_p + Vector2(dir_x * rng.randf_range(16.0, 34.0), rng.randf_range(20.0, 40.0))
		var fin := mid + Vector2(dir_x * rng.randf_range(10.0, 26.0), rng.randf_range(16.0, 32.0))
		out.append(PackedVector2Array([start_p, mid, fin]))
	return out


func _build_rain() -> void:
	_rain.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4041337
	for i in 76:
		_rain.append({
			"x": rng.randf_range(0.0, VIEW_W + 140.0),
			"y": rng.randf_range(HUD_HEIGHT + 24.0, VIEW_H),
			"len": rng.randf_range(16.0, 28.0),
			"spd": rng.randf_range(470.0, 680.0),
		})


func _sync_visuals() -> void:
	if rayn_sprite == null or circle_sprite == null:
		return

	# 1. Rayn-Electric-Circle.png behind Rayn (12 fps loop, fades as he signals drop)
	if clock < CIRCLE_END and own_circle:
		circle_sprite.visible = true
		circle_sprite.position = anchor
		var c_sc := base_depth_scale * 0.96
		circle_sprite.scale = Vector2(c_sc, c_sc)
		circle_sprite.frame = int(clock * CIRCLE_FPS) % 12
		var fade_in := clampf(clock / 0.16, 0.0, 1.0)
		var fade_out := 1.0 if clock < CIRCLE_FADE_START else clampf(1.0 - (clock - CIRCLE_FADE_START) / (CIRCLE_END - CIRCLE_FADE_START), 0.0, 1.0)
		circle_sprite.modulate = Color(1.0, 1.0, 1.0, fade_in * fade_out)
	else:
		circle_sprite.visible = false

	# 2. Rayn sprite (3x2 of 192x192, pivot 96,180)
	var sc := base_depth_scale * 0.96
	var alpha := clampf(clock / 0.24, 0.0, 1.0)
	if clock > 5.02:
		alpha *= clampf(1.0 - (clock - 5.22) / (TOTAL_DURATION - 5.22), 0.0, 1.0)
	rayn_sprite.frame = current_pose
	rayn_sprite.flip_h = facing < 0
	rayn_sprite.position = anchor
	_step_upward(anchor)
	rayn_sprite.scale = Vector2(sc, sc)
	rayn_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)

	# 3. Update every tracked dagger (cloud float -> 0.55s squared-time fall -> pinned -> fade after strike)
	var cam_y := _camera_origin().y
	for eid in daggers.keys():
		var rec: Dictionary = daggers[eid]
		var spr: Sprite2D = rec["sprite"]
		var enemy = rec["enemy"]
		var state: String = str(rec["state"])
		if not is_instance_valid(spr):
			daggers.erase(eid)
			continue
		if is_instance_valid(enemy) and enemy is Node2D and state in ["cloud", "fall", "pinned"]:
			var sh := _enemy_shoulder(enemy as Node2D)
			rec["x"] = sh.x
			rec["shoulder_y"] = sh.y
		var x: float = float(rec["x"])
		var sy: float = float(rec["shoulder_y"])
		var start_y: float = cam_y + 164.0
		rec["start_y"] = start_y

		if state == "cloud":
			spr.visible = true
			var bob := sin(clock * 8.0 + float(int(rec["seed"]) % 10)) * 3.0
			spr.position = Vector2(x, start_y + bob)
			spr.modulate = Color(1.0, 1.0, 1.0, clampf((clock - 1.77) / 0.16, 0.0, 1.0))
		elif state == "fall":
			spr.visible = true
			var u := clampf((clock - float(rec["drop_at"])) / float(rec["flight"]), 0.0, 1.0)
			# README.md: squared time interpolation!
			var cur_y := lerpf(start_y, sy, u * u)
			spr.position = Vector2(x, cur_y)
			spr.modulate = Color.WHITE
		elif state == "pinned":
			spr.visible = true
			spr.position = Vector2(x, sy)
			spr.modulate = Color.WHITE
		elif state == "struck":
			var st := clock - float(rec["strike_at"])
			var d_alpha := clampf(1.0 - maxf(0.0, (st - 0.20) / 0.35), 0.0, 1.0)
			spr.visible = d_alpha > 0.02
			spr.position = Vector2(x, sy)
			spr.modulate = Color(1.4, 1.32, 0.88, d_alpha)

	if is_instance_valid(actor_node):
		actor_node.queue_redraw()
	if is_instance_valid(weather_node):
		weather_node.queue_redraw()


func _draw_actor_fx(canvas: CanvasItem) -> void:
	if not active:
		return
	var cam_y := _camera_origin().y

	for eid in daggers:
		var rec: Dictionary = daggers[eid]
		var state: String = str(rec["state"])
		var x: float = float(rec["x"])
		var sy: float = float(rec["shoulder_y"])
		var start_y: float = float(rec["start_y"])
		var seed_i: int = int(rec["seed"])

		# Kane's Rayn art (rayn/fx): guard ring (8 x 80x48 at 12 fps, anchor 40,24),
		# lightning column (6 x 128x336 at 20 fps, bottom anchor 64,331) and the
		# strike glint (6 x 96x96 at 20 fps, once). Same states and timing.
		var rf := int(clock * 12.0) % 8
		if state == "fall":
			var u := clampf((clock - float(rec["drop_at"])) / float(rec["flight"]), 0.0, 1.0)
			var cur_y := lerpf(start_y, sy, u * u)
			var portal_c := Vector2(x, start_y - 12.0)
			canvas.draw_texture_rect_region(SOCKET_CLOUD, Rect2(portal_c - Vector2(28, 17), Vector2(56, 34)), Rect2(rf * 56, 0, 56, 34))
			var top := start_y - 12.0
			var bot := cur_y - 16.0
			if bot - top > 1.0:
				# Keep the tapered tip below the anchor (rows 331..335) too (Mark, Dec 29).
				var above := minf(331.0, bot - top)
				var src_h := above + 5.0
				var lf := int(clock * 20.0) % 6
				canvas.draw_texture_rect_region(RAYN_COLUMN, Rect2(Vector2(x - 64.0, bot - above), Vector2(128, src_h)), Rect2(lf * 128, 331.0 - above, 128, src_h))
		elif state == "pinned":
			var guard_pt := Vector2(x, sy - 31.0)
			canvas.draw_texture_rect_region(SOCKET_GUARD, Rect2(guard_pt - Vector2(20, 12), Vector2(40, 24)), Rect2(rf * 40, 0, 40, 24))
		elif state == "struck":
			var st := clock - float(rec["strike_at"])
			if st >= 0.0 and st < 0.55:
				var l_alpha := clampf(1.0 - st / 0.55, 0.0, 1.0)
				var guard_pt := Vector2(x, sy - 31.0)
				# Strike bolt: tip on the guard, top at the cloud line; rows cropped off the top, never stretched.
				var sf := int(st * 20.0)
				if sf < 6 and rec.has("cloud_y"):
					var above := clampf(guard_pt.y - float(rec["cloud_y"]), 0.0, 331.0)
					var s_h := above + 5.0
					canvas.draw_texture_rect_region(STRIKE_TEX, Rect2(Vector2(x - 64.0, guard_pt.y - above), Vector2(128, s_h)), Rect2(sf * 128, 331.0 - above, 128, s_h))
				var gf := int(st * 20.0)
				if gf < 6:
					canvas.draw_texture_rect_region(RAYN_GLINT, Rect2(guard_pt - Vector2(48, 48), Vector2(96, 96)), Rect2(gf * 96, 0, 96, 96))
				var feet_pt := Vector2(x, sy + 44.0)
				var gk := lerpf(28.0, 56.0, st / 0.55) / 40.0
				canvas.draw_texture_rect_region(RAYN_RING, Rect2(feet_pt - Vector2(40, 24) * gk, Vector2(80, 48) * gk), Rect2(rf * 80, 0, 80, 48), Color(1, 1, 1, l_alpha))

	# Keep cam_y referenced cleanly
	if cam_y < -999999.0:
		return


func _draw_weather(canvas: CanvasItem) -> void:
	if not active or not clouds_active:
		return

	var storm := clampf((clock - clouds_start_clock) / 0.65, 0.0, 1.0)
	if clock > CLOUD_CLEAR_START:
		storm *= clampf(1.0 - (clock - CLOUD_CLEAR_START) / (TOTAL_DURATION - CLOUD_CLEAR_START), 0.0, 1.0)
	if storm <= 0.01:
		return

	# 1. Atmospheric storm dim strictly below the 44 px HUD bar
	canvas.draw_rect(Rect2(0.0, HUD_HEIGHT, VIEW_W, VIEW_H - HUD_HEIGHT), Color(0.04, 0.07, 0.15, 0.28 * storm))

	# 2. Brief electric-yellow sky flash on lightning strikes
	if _last_flash_at >= 0.0 and (clock - _last_flash_at) < 0.22:
		var ft := (clock - _last_flash_at) / 0.22
		canvas.draw_rect(Rect2(0.0, HUD_HEIGHT, VIEW_W, VIEW_H - HUD_HEIGHT), Color(1.0, 0.94, 0.58, (1.0 - ft) * 0.32))

	# 3. Slanting rain streaks strictly below HUD
	for rn in _rain:
		var spd: float = float(rn["spd"])
		var rlen: float = float(rn["len"])
		var y_span := VIEW_H - HUD_HEIGHT
		var raw_y := fmod(float(rn["y"]) - HUD_HEIGHT + clock * spd, y_span) + HUD_HEIGHT
		var raw_x := fmod(float(rn["x"]) - clock * spd * 0.24 + VIEW_W * 4.0, VIEW_W + 120.0) - 40.0
		var p_top := Vector2(raw_x, raw_y)
		var p_bot := p_top + Vector2(-rlen * 0.24, rlen)
		if p_top.y >= HUD_HEIGHT:
			canvas.draw_line(p_top, p_bot, Color(0.72, 0.88, 1.0, 0.34 * storm), 1.3, true)

	# 4. Official pixel-art Storm.png rolling clouds strictly below HUD (y = 44)!
	var scroll_x := fmod(clock * 26.0, 1200.0)
	var cloud_h := 136.0
	var cloud_y := HUD_HEIGHT - (1.0 - storm) * cloud_h
	var src_top := maxf(0.0, HUD_HEIGHT - cloud_y)
	var draw_y := maxf(HUD_HEIGHT, cloud_y)
	var draw_h := maxf(0.0, (cloud_y + cloud_h) - draw_y)
	if draw_h > 1.0:
		var src_h := cloud_h - src_top
		var col := Color(1.0, 1.0, 1.0, 0.96 * storm)
		canvas.draw_texture_rect_region(STORM_TEX, Rect2(-scroll_x, draw_y, 1200.0, draw_h), Rect2(0.0, src_top, 1200.0, src_h), col)
		canvas.draw_texture_rect_region(STORM_TEX, Rect2(1200.0 - scroll_x, draw_y, 1200.0, draw_h), Rect2(0.0, src_top, 1200.0, src_h), col)
