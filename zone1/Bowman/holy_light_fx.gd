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
var _pillars_back: Node2D = null   # Kane's V5: rear field layer, behind the enemies
var _status_fx: Node2D = null

var _saved_flip_h := false
var _cast_facing := 1
var _was_active := false
# Last known ground position per target (instance_id -> Vector2) so pillars dissipate cleanly if a target dies.
var _target_positions: Dictionary = {}
# Brief burn-tick damage burst timer per target (instance_id -> remaining seconds).
var _burn_flashes: Dictionary = {}

# Kane's holy light art (Bowman/fx): the pillar (8 x 96x320 at 12 fps,
# bottom-centre anchor 48,309, beam 72 px wide) and the sparkle cross
# (6 x 40x40, anchor 19,19, ~30 px drawn), sized to the old shapes.
const HOLY_PILLAR := preload("res://Bowman/fx/holy_light_pillar.png")
const FIELD_HOLD_BACK := preload("res://Bowman/fx/holy_field_hold_back.png")
const FIELD_HOLD_FRONT := preload("res://Bowman/fx/holy_field_hold_front.png")
const FIELD_ARRIVAL_BACK := preload("res://Bowman/fx/holy_field_arrival_back.png")
const FIELD_ARRIVAL_FRONT := preload("res://Bowman/fx/holy_field_arrival_front.png")
const HOLY_CROSS := preload("res://Bowman/fx/holy_light_cross.png")

static func _draw_star(canvas: CanvasItem, p: Vector2, n: float) -> void:
	var k := maxf(0.25, (n * 3.0) / 30.0)
	var f := int(Time.get_ticks_msec() / 83) % 6
	canvas.draw_texture_rect_region(HOLY_CROSS, Rect2(p.round() - Vector2(19, 19) * k, Vector2(40, 40) * k), Rect2(f * 40, 0, 40, 40))

static func _draw_pillar(canvas: CanvasItem, foot: Vector2, top_y: float, beam_w: float, alpha: float) -> void:
	var k := beam_w / 72.0
	var h := foot.y - top_y
	if h <= 1.0:
		return
	var src_h := minf(309.0, h / k)
	var f := int(Time.get_ticks_msec() / 83) % 8
	canvas.draw_texture_rect_region(HOLY_PILLAR, Rect2(Vector2(foot.x - 48.0 * k, foot.y - src_h * k), Vector2(96.0 * k, src_h * k)), Rect2(f * 96, 309.0 - src_h, 96, src_h), Color(1, 1, 1, alpha))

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

# Kane's Holy Light V5 "containment field" (Bowman/fx/holy_field_*): a rear
# layer drawn behind the enemy and a front layer after it, 160x720 cells,
# foot anchor (80,693). Arrival frames follow the beam's arrival (0.72..1.0),
# then the hold loop at 12 fps; both fade with the old beam fade (2.58..3.05).
# Drawn width = 160/72 x the old beam width; the lower 112 px + ring keep the
# depth scale and the rest stretches up to the top of the play area (y 44).
class _PillarsFxDraw extends Node2D:
	var ctrl = null
	var back := false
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
		if fade <= 0.0:
			return
		var arriving := t < 1.0
		var tex: Texture2D
		var fr := 0
		if arriving:
			tex = ctrl.FIELD_ARRIVAL_BACK if back else ctrl.FIELD_ARRIVAL_FRONT
			fr = clampi(int(tail * 4.0), 0, 3)
		else:
			tex = ctrl.FIELD_HOLD_BACK if back else ctrl.FIELD_HOLD_FRONT
			fr = int(t * 12.0) % 8
		for e in ctrl.skill.targets:
			var p: Vector2 = ctrl.get_target_pos(e)
			var sc: float = ctrl.get_depth_scale(p.y)
			var beam_w := maxf(16.0, roundf(100.0 * sc))
			var k := beam_w / 72.0
			var w := 160.0 * k
			var x0 := p.x - 80.0 * k
			var col := Color(1, 1, 1, fade)
			# Lower section: source rows 581..719 at the depth scale.
			var low_top := p.y - 112.0 * k
			draw_texture_rect_region(tex, Rect2(Vector2(x0, low_top), Vector2(w, 139.0 * k)), Rect2(fr * 160, 581, 160, 139), col)
			# Upper section: rows 0..580 from the top of the play area down.
			var top := minf(44.0, low_top - 581.0 * k) if low_top - 581.0 * k <= 44.0 else 44.0
			if low_top - top > 1.0:
				draw_texture_rect_region(tex, Rect2(Vector2(x0, top), Vector2(w, low_top - top)), Rect2(fr * 160, 0, 160, 581), col)
			if not back and t < 1.16:
				ctrl._draw_star(self, Vector2(p.x, p.y), 10.0 * sc)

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

	_pillars_back = _PillarsFxDraw.new()
	_pillars_back.ctrl = self
	_pillars_back.back = true
	_pillars_back.z_index = -2
	if world_root != null:
		world_root.add_child(_pillars_back)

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
	if is_instance_valid(_pillars_back):
		_pillars_back.queue_redraw()
	if is_instance_valid(_status_fx):
		_status_fx.queue_redraw()

func cleanup() -> void:
	cancel(false)
	for n in [_caster_fx, _pillars_fx, _pillars_back, _status_fx]:
		if is_instance_valid(n):
			n.queue_free()
