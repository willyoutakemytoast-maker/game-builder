extends Node
# Reusable per-player BONK Rain visual & state controller.
# Wraps BonkRain/rain.gd so each player slot owns independent charges, timing,
# sigil/embers, ground target rings, and flaming BONK asteroids without pausing the game.

const RainScript := preload("res://BonkRain/rain.gd")
const SIGIL_TEX := preload("res://BonkRain/Sigil.png")
const BONK_TEX := preload("res://BonkRain/BONK.png")
# BONK asteroids: BONK.png (86x86) scaled to about 70% with nearest-neighbor (60x60).
const ROCK_SCALE := 0.7
const ROCK_SIZE := Vector2(60.0, 60.0)
# Kane's BONK Rain art (BonkRain/fx): embers rising off the sigil (8 x 80x80,
# bottom anchor 40,69, ~70 px wide), the ground target ring (8 x 160x56,
# centre 80,28, drawn half-radii ~74x21) and the asteroid trail (8 x 96x160,
# lower tip 48,152). All 12 fps; same marks, falls and timing.
const BONK_EMBERS := preload("res://BonkRain/fx/bonk_embers.png")
const BONK_RING := preload("res://BonkRain/fx/bonk_target_ring.png")
const BONK_TRAIL := preload("res://BonkRain/fx/asteroid_trail.png")

signal rock_impact(point: Vector2, radius: float, rock_index: int, facing: int)

var rain: RefCounted = null
var owner_actor: Node2D = null
var owner_sprite: Node = null
var world_root: Node2D = null
var depth_scale_fn: Callable = Callable()

var _sigil_back: Node2D = null
var _embers_front: Node2D = null
var _ground_marks: Node2D = null
var _sky_fx: Node2D = null
var _saved_flip_h := false
var _was_active := false
var _cast_rock_index := 0
# Homing: asteroid i follows assigned[i] until impact; null means a fixed random spot.
var assigned: Array = []
var landed: Array[bool] = []

class _SigilDraw extends Node2D:
	var ctrl = null
	var front_layer := false
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.rain == null:
			return
		var t: float = ctrl.rain.t
		if t <= 0.02 or t >= 2.81:
			return
		var fade := smoothstep(0.02, 0.38, t) * (1.0 - smoothstep(2.48, 2.81, t))
		var size := Vector2(maxf(2.0, roundf(164.0 * fade)), maxf(2.0, roundf(60.0 * fade)))
		var center := Vector2(0.0, 2.0)
		var r := size * 0.5
		if not front_layer:
			# Crimson outer ring + unmirrored red-and-silver sigil anchored at feet.
			_draw_ellipse_ring(center, r * 1.065, Color("ab1129"), 2.0)
			draw_texture_rect(SIGIL_TEX, Rect2(center - r, size), false)
		if front_layer:
			var ek := maxf(0.05, (2.0 * r.x * 1.04) / 70.0)
			var ef := int(t * 12.0) % 8
			draw_texture_rect_region(ctrl.BONK_EMBERS, Rect2(center + Vector2(0.0, r.y) - Vector2(40, 69) * ek, Vector2(80, 80) * ek), Rect2(ef * 80, 0, 80, 80), Color(1, 1, 1, fade))

	func _draw_ellipse_ring(center: Vector2, radius: Vector2, color: Color, width: float) -> void:
		var pts := PackedVector2Array()
		var segs := 48
		for i in segs + 1:
			pts.append(center + Vector2.from_angle(TAU * float(i) / float(segs)) * radius)
		draw_polyline(pts, color, width, false)

class _GroundMarksDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.rain == null:
			return
		var t: float = ctrl.rain.t
		if t < 0.0 or ctrl.rain.marks.is_empty():
			return
		for i in ctrl.rain.marks.size():
			if t > 0.37 + ctrl.rain.gap * float(i) and t < ctrl.rain.impact_time(i):
				var p: Vector2 = ctrl.rain.marks[i]
				var sc: float = ctrl.get_depth_scale(p.y)
				var rad := Vector2(38.0, 8.0) * sc
				var kk := Vector2(rad.x / 74.0, rad.y / 21.0)
				var rf := int(t * 12.0) % 8
				draw_texture_rect_region(ctrl.BONK_RING, Rect2(p - Vector2(80, 28) * kk, Vector2(160, 56) * kk), Rect2(rf * 160, 0, 160, 56))

class _SkyFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.rain == null:
			return
		var t: float = ctrl.rain.t
		if t < 0.0 or ctrl.rain.marks.is_empty():
			return
		var side: int = ctrl.rain.side
		for i in ctrl.rain.marks.size():
			var u: float = (t - ctrl.rain.FIRST - float(i) * ctrl.rain.gap) / ctrl.rain.FALL
			if u < 0.0:
				continue
			var dest: Vector2 = ctrl.rain.marks[i]
			if u < 1.0:
				var pos := dest + Vector2(-49.0 * float(side) * (1.0 - u), -42.0 - (dest.y + 8.0) * (1.0 - u * u))
				var tf := int(t * 12.0) % 8
				var tk := ROCK_SCALE * 1.4
				var trail_rect := Rect2(pos - Vector2(48, 152) * tk, Vector2(96, 160) * tk)
				if side < 0:
					trail_rect = Rect2(Vector2(pos.x + 48.0 * tk, trail_rect.position.y), Vector2(-96.0 * tk, 160.0 * tk))
				draw_texture_rect_region(ctrl.BONK_TRAIL, trail_rect, Rect2(tf * 96, 0, 96, 160))
				# Draw BONK asteroid UNMIRRORED so BONK lettering is always readable in both directions.
				draw_texture_rect(BONK_TEX, Rect2((pos.round() - ROCK_SIZE * 0.5).round(), ROCK_SIZE), false)
			else:
				var v: float = (u - 1.0) * ctrl.rain.FALL
				if v > 0.51:
					continue
				if v < 0.2:
					var rad := Vector2(1.0, 0.23) * (28.0 + v * 250.0) * ROCK_SCALE * 1.3
					var pts := PackedVector2Array()
					for s in 41:
						pts.append(dest + Vector2.from_angle(TAU * float(s) / 40.0) * rad)
					draw_polyline(pts, Color("ff8427"), 2.0, false)
					if v < 0.09:
						draw_rect(Rect2(dest - Vector2(24.0, 8.5), Vector2(48.0, 5.0)), Color("fff5ac"))
				for j in 33:
					var dx := cos(float(j) * 52.6)
					var p := dest + Vector2(dx * v * 210.0, (-105.0 - 185.0 * absf(sin(float(j) * 34.1))) * v + 520.0 * v * v) * ROCK_SCALE * 1.3
					if p.y > dest.y:
						continue
					var w := maxf(1.0, floorf((1.0 - v * 1.9) * float(4 + j % 7)))
					var col := Color("4b2834") if (j % 3) != 0 else Color("ffc947")
					draw_rect(Rect2(p - Vector2(w * 0.5, w * 0.5), Vector2(w, w)), col)
					draw_rect(Rect2(p - Vector2(w * 0.5, w * 0.5 + 1.0), Vector2(w, 2.0)), Color("ff5022"))

func setup(actor_node: Node2D, sprite_node: Node, world_node: Node2D, scale_callable: Callable = Callable()) -> void:
	owner_actor = actor_node
	owner_sprite = sprite_node
	world_root = world_node
	depth_scale_fn = scale_callable
	rain = RainScript.new()
	rain.impact.connect(_on_rain_impact)

	_sigil_back = _SigilDraw.new()
	_sigil_back.ctrl = self
	_sigil_back.front_layer = false
	_sigil_back.z_index = -1
	_sigil_back.show_behind_parent = true
	if owner_actor != null:
		owner_actor.add_child(_sigil_back)

	_embers_front = _SigilDraw.new()
	_embers_front.ctrl = self
	_embers_front.front_layer = true
	_embers_front.z_index = 1
	if owner_actor != null:
		owner_actor.add_child(_embers_front)

	_ground_marks = _GroundMarksDraw.new()
	_ground_marks.ctrl = self
	_ground_marks.z_index = 0
	if world_root != null:
		var actors := world_root.get_node_or_null("Actors")
		world_root.add_child(_ground_marks)
		if actors != null:
			world_root.move_child(_ground_marks, actors.get_index())

	_sky_fx = _SkyFxDraw.new()
	_sky_fx.ctrl = self
	# Strictly below HUD CanvasLayer, above street and actors.
	_sky_fx.z_index = 10
	if world_root != null:
		world_root.add_child(_sky_fx)

func get_depth_scale(y: float) -> float:
	if depth_scale_fn.is_valid():
		return float(depth_scale_fn.call(y))
	return 1.0

func is_active() -> bool:
	return rain != null and rain.t >= 0.0

func get_charges() -> int:
	return rain.charges if rain != null else 0

func set_charges(count: int) -> void:
	if rain != null:
		rain.charges = maxi(0, count)

func cast(targets: Array[Vector2], direction: int) -> bool:
	if rain == null:
		return false
	if not rain.cast(targets, direction):
		return false
	_cast_rock_index = 0
	_was_active = true
	if owner_sprite != null and "flip_h" in owner_sprite:
		_saved_flip_h = owner_sprite.flip_h
	_sync_visuals()
	return true

# Bind asteroid i to enemies[i] (same order as the cast marks; null = no homing).
func assign_enemies(enemies_for_rocks: Array) -> void:
	assigned = enemies_for_rocks.duplicate()
	landed.clear()
	for _i in assigned.size():
		landed.append(false)

# Track each assigned enemy's live position until its asteroid lands.
# A defeated/freed enemy leaves the mark frozen at its last known position.
func update_homing(living: Array) -> void:
	if rain == null or rain.t < 0.0:
		return
	for i in mini(assigned.size(), rain.marks.size()):
		if i < landed.size() and landed[i]:
			continue
		if i < rain.fired:
			if i < landed.size():
				landed[i] = true
			continue
		var e = assigned[i]
		if e != null and is_instance_valid(e) and living.has(e):
			rain.marks[i] = e.position

func step(dt: float) -> void:
	if rain == null:
		return
	var active_before: bool = rain.t >= 0.0
	update_homing(world_root.enemies if world_root != null and "enemies" in world_root else [])
	rain.step(dt)
	# Rocks that landed during this step freeze at their impact point.
	for i in mini(landed.size(), rain.fired):
		landed[i] = true
	if active_before or _was_active:
		_sync_visuals()
	if rain.t < 0.0 and _was_active:
		_was_active = false
		_restore_sprite()

func cancel(restore_charges: bool = false, default_charges: int = 3) -> void:
	if rain != null:
		rain.t = -1.0
		rain.fired = 0
		rain.marks.clear()
		if restore_charges:
			rain.charges = default_charges
	_cast_rock_index = 0
	assigned.clear()
	landed.clear()
	if _was_active:
		_was_active = false
		_restore_sprite()
	_queue_redraw_all()

func _on_rain_impact(point: Vector2, radius: float) -> void:
	var idx := _cast_rock_index
	_cast_rock_index += 1
	rock_impact.emit(point, radius, idx, rain.side)

func _sync_visuals() -> void:
	if owner_sprite != null and owner_sprite.has_method("apply_bonk_rain_pose"):
		var p: int = rain.pose()
		var lift_px: float = rain.lift()
		owner_sprite.apply_bonk_rain_pose(p, lift_px, _saved_flip_h)
	_queue_redraw_all()

func _restore_sprite() -> void:
	if owner_sprite != null and owner_sprite.has_method("clear_bonk_rain_pose"):
		owner_sprite.clear_bonk_rain_pose(_saved_flip_h)
	_queue_redraw_all()

func _queue_redraw_all() -> void:
	if is_instance_valid(_sigil_back):
		_sigil_back.queue_redraw()
	if is_instance_valid(_embers_front):
		_embers_front.queue_redraw()
	if is_instance_valid(_ground_marks):
		_ground_marks.queue_redraw()
	if is_instance_valid(_sky_fx):
		_sky_fx.queue_redraw()

func cleanup() -> void:
	for n in [_sigil_back, _embers_front, _ground_marks, _sky_fx]:
		if is_instance_valid(n):
			n.queue_free()
