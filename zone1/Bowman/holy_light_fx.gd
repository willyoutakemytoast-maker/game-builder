extends Node
# Reusable per-player Bowman HOLY LIGHT visual & state controller.
# Wraps Bowman/holy_light.gd so each player slot owns independent charges, timing,
# Bible casting pose & sparkles, descending golden pillars, blue frost around enemy feet,
# and golden holy flames + burn-tick damage bursts without pausing the game.

const HolyLightScript := preload("res://Bowman/holy_light.gd")

signal target_frozen(target: Node, facing: int)
signal target_burn(target: Node, damage: int, tick_index: int, facing: int)
signal target_released(target: Node)

var skill: RefCounted = null
var owner_actor: Node2D = null
var owner_sprite: Node = null
var world_root: Node2D = null
var depth_scale_fn: Callable = Callable()

var _caster_fx: Node2D = null
var _pillars_fx: Node2D = null
var _status_fx: Node2D = null

var _saved_flip_h := false
var _cast_facing := 1
var _was_active := false
# Last known ground position per target (instance_id -> Vector2) so pillars dissipate cleanly if a target dies.
var _target_positions: Dictionary = {}
# Brief burn-tick damage burst timer per target (instance_id -> remaining seconds).
var _burn_flashes: Dictionary = {}

static func _draw_star(canvas: CanvasItem, p: Vector2, n: float) -> void:
	var q := p.round()
	canvas.draw_rect(Rect2(q - Vector2(1.0, roundf(n * 1.5)), Vector2(2.0, roundf(n * 3.0))), Color("ffdd82"))
	canvas.draw_rect(Rect2(q - Vector2(roundf(n), 1.0), Vector2(roundf(n * 2.0), 2.0)), Color("fffcd2"))
	canvas.draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color.WHITE)

class _CasterFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.time
		if t <= 0.45 or t >= 3.04:
			return
		var side: float = float(ctrl._cast_facing)
		# Golden star glint on the open Bible.
		ctrl._draw_star(self, Vector2(15.0 * side, -79.0), 4.0)
		# Brighter heavenly star at Bowman's raised hand while casting pose 5.
		if ctrl.skill.pose() == 5:
			ctrl._draw_star(self, Vector2(21.0 * side, -104.0), 7.0)

class _PillarsFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.time
		if t < 0.72 or ctrl.skill.targets.is_empty():
			return
		var tail := smoothstep(0.72, 1.0, t)
		var fade := 1.0 - smoothstep(2.58, 3.05, t)
		if tail <= 0.0 or fade <= 0.0:
			return
		var top_y: float = ctrl.get_beam_top_y()
		for e in ctrl.skill.targets:
			var p: Vector2 = ctrl.get_target_pos(e)
			var sc: float = ctrl.get_depth_scale(p.y)
			var full_h := maxf(8.0, p.y - top_y)
			var bottom_h := roundf(full_h * tail)
			if bottom_h <= 1.0:
				continue
			var beam_w := maxf(16.0, roundf(100.0 * sc))
			var strips := 25
			var strip_w := beam_w / float(strips)
			var left_x := p.x - beam_w * 0.5
			for i in strips:
				var u := (float(i) + 0.5) / float(strips)
				var power := 1.0 - absf(u * 2.0 - 1.0)
				var sx := (u * 100.0)
				var stripe := pow(maxf(0.0, cos(sx * 0.41 + t * 4.0)), 6.0)
				var col := Color(1.0, 0.75 + power * 0.24, 0.24 + power * 0.60, fade * power * (0.65 + stripe * 0.34))
				draw_rect(Rect2(roundf(left_x + float(i) * strip_w), roundf(top_y), ceilf(strip_w), bottom_h), col)
			if t < 1.16:
				var core_w := maxf(3.0, roundf(5.0 * sc))
				draw_rect(Rect2(roundf(p.x - core_w * 0.5), roundf(top_y), core_w, bottom_h), Color("fffce1"))
				ctrl._draw_star(self, Vector2(p.x, top_y + bottom_h), 10.0 * sc)
			for j in 16:
				var spark_x := p.x + 38.0 * sc * sin(float(j) * 14.2)
				var spark_y := top_y + fmod(83.0 * float(j) + 120.0 * t, bottom_h)
				draw_rect(Rect2(roundf(spark_x), roundf(spark_y), 2.0, 6.0), Color("ffe485"))

class _StatusFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.time
		if t < 0.0:
			return
		for e in ctrl.skill.targets:
			if not is_instance_valid(e):
				continue
			if not ctrl.is_target_living_frozen(e):
				continue
			var p: Vector2 = e.position
			var sc: float = ctrl.get_depth_scale(p.y)
			# 1. Golden holy flames rising around the frozen enemy.
			for j in 15:
				var a := fmod(t * 2.2 + float(j) * 0.37, 1.0)
				var base := p + Vector2(28.0 * sin(float(j) * 3.8), -8.0 - 18.0 * absf(cos(float(j) * 3.0)) - a * 38.0) * sc
				var n := int(22.0 * (1.1 - a))
				for y in range(0, n, 2):
					var w := maxi(1, int(float(n - y) * 0.47 * sc))
					var pt := base + Vector2(sin(t * 15.0 + float(j) + float(y) * 0.24) * float(y) * 0.2, -float(y)) * sc
					draw_rect(Rect2(roundf(pt.x - float(w) * 0.5), roundf(pt.y - 1.0), float(w), 2.0), Color("ff761a"))
					if w > 2:
						draw_rect(Rect2(roundf(pt.x - float(w - 2) * 0.5), roundf(pt.y - 1.0), float(w - 2), 2.0), Color("ffdc40"))
					if w > 5:
						draw_rect(Rect2(roundf(pt.x - float(w - 5) * 0.5), roundf(pt.y - 1.0), float(w - 5), 2.0), Color("fffabe"))
			# 2. Blue frost crystals & frosty rim around the enemy's feet.
			var rim := PackedVector2Array()
			for s in 24:
				rim.append(p + Vector2.from_angle(TAU * float(s) / 24.0) * Vector2(30.0, 6.0) * sc)
			draw_colored_polygon(rim, Color(0.22, 0.60, 0.85, 0.35))
			for j in 8:
				var x: float = (8.0 * float(j) - 28.0) * sc
				var height := maxi(4, int((10.0 + 12.0 * absf(sin(float(j) * 8.5))) * sc))
				for y in range(0, height, 2):
					var q := p + Vector2(x + float(y) * x / maxf(1.0, 75.0 * sc), -float(y))
					var w := maxi(1, int(10.0 * sc * (1.0 - float(y) / float(height))) + 1)
					draw_rect(Rect2(roundf(q.x - float(w) * 0.5), roundf(q.y - 1.0), float(w), 2.0), Color("3998da"))
					var hi_w := maxi(1, w / 2)
					draw_rect(Rect2(roundf(q.x + float(w) * 0.25 - float(hi_w) * 0.5), roundf(q.y - 1.0), float(hi_w), 2.0), Color("bbfaff"))
			# 3. Twinkling golden holy stars around the burning enemy.
			for j in 4:
				var st := p + Vector2(36.0 * sin(8.0 * float(j) + t), -fmod(t * 60.0 + 33.0 * float(j), 103.0)) * sc
				ctrl._draw_star(self, st, 3.0 * sc)
			# 4. Crisp burn-tick damage burst ring/cross when a burn tick lands.
			var eid: int = e.get_instance_id()
			var flash_rem: float = float(ctrl._burn_flashes.get(eid, 0.0))
			if flash_rem > 0.0:
				var u := clampf(flash_rem / 0.16, 0.0, 1.0)
				var hit_center := p + Vector2(0.0, -52.0 * sc)
				var rad := (12.0 + (1.0 - u) * 20.0) * sc
				var pts := PackedVector2Array()
				for s in 25:
					pts.append(hit_center + Vector2.from_angle(TAU * float(s) / 24.0) * rad)
				draw_polyline(pts, Color(1.0, 0.94, 0.72, u * 0.95), 2.0, false)
				ctrl._draw_star(self, hit_center, (6.0 + 4.0 * u) * sc)

func setup(actor_node: Node2D, sprite_node: Node, world_node: Node2D, scale_callable: Callable = Callable()) -> void:
	owner_actor = actor_node
	owner_sprite = sprite_node
	world_root = world_node
	depth_scale_fn = scale_callable
	skill = HolyLightScript.new()
	skill.frozen.connect(_on_skill_frozen)
	skill.burn.connect(_on_skill_burn)
	skill.released.connect(_on_skill_released)

	_caster_fx = _CasterFxDraw.new()
	_caster_fx.ctrl = self
	_caster_fx.z_index = 2
	if owner_actor != null:
		owner_actor.add_child(_caster_fx)

	_pillars_fx = _PillarsFxDraw.new()
	_pillars_fx.ctrl = self
	# Strictly below HUD CanvasLayer, above street and actors.
	_pillars_fx.z_index = 9
	if world_root != null:
		world_root.add_child(_pillars_fx)

	_status_fx = _StatusFxDraw.new()
	_status_fx.ctrl = self
	# Strictly below HUD CanvasLayer, above pillars and actors.
	_status_fx.z_index = 10
	if world_root != null:
		world_root.add_child(_status_fx)

func get_depth_scale(y: float) -> float:
	if depth_scale_fn.is_valid():
		return float(depth_scale_fn.call(y))
	return 1.0

func get_beam_top_y() -> float:
	if world_root != null:
		var cam := world_root.get_node_or_null("Camera")
		if cam != null:
			return cam.position.y - 270.0 + 44.0
	return 44.0

func get_target_pos(e: Variant) -> Vector2:
	# Keyed by the enemy object itself: a freed enemy still compares equal as a
	# Dictionary key, so its last known position is kept for the fading pillar.
	if is_instance_valid(e) and e is Node2D:
		var pos: Vector2 = e.position
		_target_positions[e] = pos
		return pos
	if typeof(e) == TYPE_OBJECT:
		return _target_positions.get(e, Vector2.ZERO)
	return Vector2.ZERO

func is_target_living_frozen(e: Variant) -> bool:
	if not is_instance_valid(e) or not (e is Node2D):
		return false
	if world_root != null and "enemies" in world_root and not world_root.enemies.has(e):
		return false
	if e.has_method("is_frozen"):
		return bool(e.is_frozen())
	return skill != null and skill.locked

func is_active() -> bool:
	return skill != null and skill.time >= 0.0

func get_charges() -> int:
	return skill.charges if skill != null else 0

func set_charges(count: int) -> void:
	if skill != null:
		skill.charges = maxi(0, count)

func cast(living_targets: Array, direction: int) -> bool:
	if skill == null:
		return false
	if not skill.cast(living_targets):
		return false
	_cast_facing = -1 if direction < 0 else 1
	_saved_flip_h = _cast_facing < 0
	_was_active = true
	_target_positions.clear()
	_burn_flashes.clear()
	for e in skill.targets:
		if is_instance_valid(e) and e is Node2D:
			_target_positions[e] = e.position
	_sync_visuals()
	return true

func step(dt: float) -> void:
	if skill == null:
		return
	for eid in _burn_flashes.keys():
		var rem: float = float(_burn_flashes[eid]) - dt
		if rem <= 0.0:
			_burn_flashes.erase(eid)
		else:
			_burn_flashes[eid] = rem
	var active_before: bool = skill.time >= 0.0
	for e in skill.targets:
		if is_instance_valid(e) and e is Node2D:
			_target_positions[e] = e.position
	skill.advance(dt)
	if active_before or _was_active:
		_sync_visuals()
	if skill.time < 0.0 and _was_active:
		_was_active = false
		_burn_flashes.clear()
		_restore_sprite()

func cancel(restore_charges: bool = false, default_charges: int = 3) -> void:
	if skill != null:
		skill.cancel()
		if restore_charges:
			skill.charges = default_charges
	_target_positions.clear()
	_burn_flashes.clear()
	if _was_active:
		_was_active = false
		_restore_sprite()
	_queue_redraw_all()

func _on_skill_frozen(target: Variant) -> void:
	if is_instance_valid(target) and target is Node:
		target_frozen.emit(target, _cast_facing)

func _on_skill_burn(target: Variant, dmg: int) -> void:
	if is_instance_valid(target) and target is Node:
		_burn_flashes[target.get_instance_id()] = 0.16
		target_burn.emit(target, dmg, skill.ticks, _cast_facing)

func _on_skill_released(target: Variant) -> void:
	if is_instance_valid(target) and target is Node:
		target_released.emit(target)

func _sync_visuals() -> void:
	if owner_sprite != null and owner_sprite.has_method("apply_holy_light_pose"):
		owner_sprite.apply_holy_light_pose(skill.pose(), _saved_flip_h)
	_queue_redraw_all()

func _restore_sprite() -> void:
	if owner_sprite != null and owner_sprite.has_method("clear_holy_light_pose"):
		owner_sprite.clear_holy_light_pose(_saved_flip_h)
	_queue_redraw_all()

func _queue_redraw_all() -> void:
	if is_instance_valid(_caster_fx):
		_caster_fx.queue_redraw()
	if is_instance_valid(_pillars_fx):
		_pillars_fx.queue_redraw()
	if is_instance_valid(_status_fx):
		_status_fx.queue_redraw()

func cleanup() -> void:
	cancel(false)
	for n in [_caster_fx, _pillars_fx, _status_fx]:
		if is_instance_valid(n):
			n.queue_free()
