extends Node
# Reusable per-player E-Va NULL RIFT V2 visual & state controller.
# Wraps EVa/null_rift.gd so each player slot owns independent charges, timing,
# the E-Va rift casting pose, cyan/magenta digital glitches, purple/cyan rotating
# black-hole portals, held-enemy pinning and the Thug-Rift-Reach.png portal-sink
# death (full-body frames clipped at the ground-anchored portal centerline).
# The game is never paused.

const RiftScript := preload("res://EVa/null_rift.gd")
const REACH_TEXTURE := preload("res://reactions/Thug-Rift-Reach.png")
const REACH_CELL := Vector2i(128, 144)
const REACH_THRESHOLDS := [0.08, 0.18, 0.31, 0.46, 0.83]
const SINK := 0.92
const PORTAL_RADIUS := Vector2(55.0, 16.0)
const RIFT_GLITCH := preload("res://EVa/fx/rift_glitch.png")     # Kane: 8 x 160x160
const RIFT_SPARKLE := preload("res://EVa/fx/rift_sparkle.png")   # Kane: 6 x 48x48

signal target_held(target: Node)
signal target_pulse(target: Node, damage: int, tick_index: int, facing: int)
signal target_freed(target: Node)
signal cast_finished

var skill: RefCounted = null
var owner_actor: Node2D = null
var owner_sprite: Node = null
var world_root: Node2D = null
var depth_scale_fn: Callable = Callable()

var _caster_fx: Node2D = null
var _portals_fx: Node2D = null
var _sink_root: Node2D = null
var _sink_sprites: Dictionary = {} # instance id -> Sprite2D

var _saved_flip_h := false
var _cast_facing := 1
var _was_active := false
# Brief damage-tick flash timer per target (instance_id -> remaining seconds).
var _pulse_flashes: Dictionary = {}

# ---------------------------------------------------------------- drawing
class _CasterFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.t
		if t < 0.0 or ctrl.skill.pose() != 2:
			return
		var side: float = float(ctrl._cast_facing)
		var seed := int(t * 14.0)
		# Kane's glitch field (EVa/fx/rift_glitch.png, 8 x 160x160, anchor 80,80)
		# over the old bar area around E-Va (x +-51, y -95..-5).
		draw_texture_rect_region(ctrl.RIFT_GLITCH, Rect2(Vector2(-80, -56 - 80), Vector2(160, 160)), Rect2((seed % 8) * 160, 0, 160, 160))
		# Glitch slices of the extended-hand pose offset sideways.
		if ctrl.owner_sprite is AnimatedSprite2D:
			var spr: AnimatedSprite2D = ctrl.owner_sprite
			var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
			if tex != null:
				for j in 3:
					var y := float((seed * 13 + j * 43) % 90 + 17)
					if y <= 40.0:
						continue
					var dx := 51.0 * sin(float(seed) * 35.0 + float(j) * 42.0)
					var src := Rect2(0.0, y, 128.0, 3.0)
					var dst := Rect2(Vector2(-64.0 + dx / 5.0, y - 112.0), Vector2(128.0, 3.0))
					if ctrl._cast_facing < 0:
						dst.position.x = -dst.position.x - dst.size.x
					draw_texture_rect_region(tex, dst, src, Color(1, 1, 1, 0.85))
		# Orbiting cyan sparks at the extended palm.
		var palm := Vector2(34.0 * side, -74.0)
		draw_texture_rect_region(ctrl.RIFT_SPARKLE, Rect2(palm.round() - Vector2(24, 24), Vector2(48, 48)), Rect2((int(t * 12.0) % 6) * 48, 0, 48, 48))

class _PortalsFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _dot(p: Vector2, w: float, h: float, c: Color) -> void:
		var q := p.round()
		draw_rect(Rect2(q - Vector2(floorf(w * 0.5), floorf(h * 0.5)), Vector2(w, h)), c)
	func _hole(p: Vector2, r: float, t: float, sc: float) -> void:
		if r < 0.02:
			return
		var rad: Vector2 = ctrl.PORTAL_RADIUS * r * sc
		# Black portal center.
		var rows := int(rad.y)
		for y in range(-rows, rows + 1):
			var width := rad.x * sqrt(maxf(0.0, 1.0 - pow(float(y) / maxf(rad.y, 0.001), 2.0)))
			_dot(p + Vector2(0.0, float(y)), 2.0 * floorf(width) + 1.0, 1.0, Color("030009"))
		# Purple rim with light edge, and rotating cyan/purple swirl arms.
		for j in 240:
			var a := TAU * float(j) / 240.0
			var at := p + Vector2.from_angle(a) * rad
			_dot(at, 4.0, 3.0, Color("8520cc"))
			_dot(at, 2.0, 1.0, Color("f2adff"))
			var k := float(j % 80) / 80.0
			var pt := p + Vector2.from_angle(a - 5.0 * t) * rad * (1.22 - k * 0.42)
			_dot(pt, 2.0, 2.0, Color("55faff") if k < 0.28 else Color("ae3aff"))
		# Infalling purple motes.
		for j in 22:
			var life := fmod(t * 1.8 + float(j) * 0.618, 1.0)
			var q := p + Vector2.from_angle(11.0 * float(j) + 4.0 * t) * rad * (1.3 - life)
			_dot(q - Vector2(0.0, 27.0 * (1.0 - life) * sc), 2.0, 2.0, Color("b97eff"))
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.t
		if t < 0.0:
			return
		for s in ctrl.skill.slots:
			var p: Vector2 = s.anchor
			var sc: float = ctrl.get_depth_scale(p.y)
			var r: float = ctrl.portal_radius_factor(s)
			_hole(p, r, t, sc)
			# Damage-tick glitch burst on a held enemy.
			var eid: int = s.unit.get_instance_id() if is_instance_valid(s.unit) else 0
			var flash: float = float(ctrl._pulse_flashes.get(eid, 0.0))
			if flash > 0.0 and s.fall < 0.0:
				var u := flash / 0.16
				for j in 5:
					var gy := -90.0 + 16.0 * float(j)
					var gx := 30.0 * sin(float(j) * 7.0 + t * 40.0)
					_dot(p + Vector2(gx, gy) * sc, 14.0, 2.0, Color(0.02, 1.0, 0.85, u) if j % 2 == 0 else Color(0.93, 0.27, 1.0, u))

# ---------------------------------------------------------------- setup
func setup(actor_node: Node2D, sprite_node: Node, world_node: Node2D, scale_callable: Callable = Callable()) -> void:
	owner_actor = actor_node
	owner_sprite = sprite_node
	world_root = world_node
	depth_scale_fn = scale_callable
	skill = RiftScript.new()
	skill.held.connect(_on_skill_held)
	skill.pulse.connect(_on_skill_pulse)
	skill.freed.connect(_on_skill_freed)
	skill.finished.connect(_on_skill_finished)

	_caster_fx = _CasterFxDraw.new()
	_caster_fx.ctrl = self
	_caster_fx.z_index = 2
	if owner_actor != null:
		owner_actor.add_child(_caster_fx)

	_portals_fx = _PortalsFxDraw.new()
	_portals_fx.ctrl = self
	# Above the street (z -10), beneath the y-sorted actors, far below the HUD.
	_portals_fx.z_index = -1
	if world_root != null:
		world_root.add_child(_portals_fx)

	_sink_root = Node2D.new()
	_sink_root.y_sort_enabled = true
	if world_root != null:
		var actors := world_root.get_node_or_null("Actors")
		if actors != null:
			actors.add_child(_sink_root)
		else:
			world_root.add_child(_sink_root)

func get_depth_scale(y: float) -> float:
	if depth_scale_fn.is_valid():
		return float(depth_scale_fn.call(y))
	return 1.0

func is_active() -> bool:
	return skill != null and skill.t >= 0.0

func get_time() -> float:
	return skill.t if skill != null else -1.0

func get_charges() -> int:
	return skill.charges if skill != null else 0

func set_charges(count: int) -> void:
	if skill != null:
		skill.charges = maxi(0, count)

func get_cast_facing() -> int:
	return _cast_facing

func cast(living_targets: Array, direction: int) -> bool:
	if skill == null:
		return false
	if not skill.cast(living_targets):
		return false
	_cast_facing = -1 if direction < 0 else 1
	_saved_flip_h = _cast_facing < 0
	_was_active = true
	_pulse_flashes.clear()
	_sync_visuals()
	return true

func portal_radius_factor(s: Dictionary) -> float:
	var t: float = skill.t
	var open := smoothstep(0.30, 0.69, t)
	var end: float = float(s.fall) + 0.95 if float(s.fall) >= 0.0 else 2.25
	return open * (1.0 - smoothstep(end, end + 0.26, t))

static func sink_drop(u: float) -> int:
	return roundi(91.0 * smoothstep(0.04, 0.73, u) + 36.0 * smoothstep(0.69, 1.0, u))

static func reach_frame(u: float) -> int:
	var frame := 0
	for threshold in REACH_THRESHOLDS:
		if u >= float(threshold):
			frame += 1
	return frame

func step(dt: float) -> void:
	if skill == null:
		return
	for eid in _pulse_flashes.keys():
		var rem: float = float(_pulse_flashes[eid]) - dt
		if rem <= 0.0:
			_pulse_flashes.erase(eid)
		else:
			_pulse_flashes[eid] = rem
	var active_before: bool = skill.t >= 0.0
	skill.step(dt)
	if active_before or _was_active:
		pin_held()
		_sync_visuals()
	if skill.t < 0.0 and _was_active:
		_was_active = false
		_pulse_flashes.clear()
		_clear_sinks()
		_restore_sprite()

# Held and sinking enemies stay on their ground anchor (the portal never moves).
func pin_held() -> void:
	if skill == null or skill.t < 0.0:
		return
	for s in skill.slots:
		if s.done or not (s.held or float(s.fall) >= 0.0):
			continue
		var e = s.unit
		if is_instance_valid(e) and e is Node2D:
			e.position = s.anchor

# Called by the host when a held target reaches 0 HP.
func begin_fall(target: Node) -> bool:
	if skill == null or not skill.begin_fall(target):
		return false
	if target is Sprite2D:
		(target as Sprite2D).visible = false
	var spr := Sprite2D.new()
	spr.texture = target.get_rift_reach_texture() if target.has_method("get_rift_reach_texture") else REACH_TEXTURE
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = false
	spr.region_enabled = true
	spr.flip_h = _cast_facing < 0
	var s: Dictionary = skill.slot_for(target)
	var anchor: Vector2 = s.anchor
	spr.position = anchor.round()
	var sc := get_depth_scale(anchor.y)
	var vsc: Vector2 = target.visual_scale if "visual_scale" in target else Vector2.ONE
	spr.scale = Vector2(sc, sc) * vsc
	if target is CanvasItem:
		spr.modulate = Color.WHITE
		var custom_reach: bool = target.has_method("has_custom_sheet") and target.has_custom_sheet("rift_reach")
		if not custom_reach and (target as CanvasItem).material != null:
			spr.material = (target as CanvasItem).material
	_sink_root.add_child(spr)
	_sink_sprites[target.get_instance_id()] = spr
	_update_sinks()
	return true

func is_sinking(target: Node) -> bool:
	return skill != null and skill.is_falling(target)

func get_sink_sprite(target: Node) -> Sprite2D:
	var spr = _sink_sprites.get(target.get_instance_id(), null)
	return spr if spr != null and is_instance_valid(spr) else null

func _update_sinks() -> void:
	if skill == null:
		return
	for s in skill.slots:
		if float(s.fall) < 0.0 or not is_instance_valid(s.unit):
			continue
		var spr: Sprite2D = get_sink_sprite(s.unit)
		if spr == null:
			continue
		var u: float = skill.fall_progress(s)
		var frame := reach_frame(u)
		# Each rift-reach sheet is a 3x2 grid in its own native cell (128x144 classic,
		# up to 224x176 for Levels 3-8): take the cell from the texture, and scale
		# the sink depth with the cell height so the clip timing is the same.
		var cell := REACH_CELL
		if spr.texture != null:
			cell = Vector2i(spr.texture.get_width() / 3, spr.texture.get_height() / 2)
		var drop := int(round(float(sink_drop(u)) * float(cell.y) / float(REACH_CELL.y)))
		var visible_h := maxi(0, cell.y - drop)
		var col := frame % 3
		var row := frame / 3
		# Clip at the portal centerline (the anchor): only the top visible_h rows
		# of the full-body frame are drawn, bottom edge sitting on the anchor.
		# With flip_h and centered=false the drawn rect spans [-w, 0]; shift by +w.
		spr.region_rect = Rect2(col * cell.x, row * cell.y, cell.x, maxi(1, visible_h))
		# flip_h mirrors the drawn rect about the node origin, so the same offset
		# keeps the cell centered on the portal anchor in both directions.
		spr.offset = Vector2(-float(cell.x) * 0.5, -float(visible_h))
		spr.visible = visible_h > 0 and not bool(s.removed)
		spr.set_meta("reach_frame", frame)
		spr.set_meta("visible_h", visible_h)
		if u >= 1.0 and not bool(s.removed):
			s.removed = true
			spr.visible = false
			removed_sink.emit(s.unit)

signal removed_sink(target: Node)

func _clear_sinks() -> void:
	for k in _sink_sprites.keys():
		var spr = _sink_sprites[k]
		if spr != null and is_instance_valid(spr):
			spr.queue_free()
	_sink_sprites.clear()

func cancel(restore_charges: bool = false, default_charges: int = 3) -> void:
	if skill != null:
		skill.cancel()
		if restore_charges:
			skill.charges = default_charges
	_pulse_flashes.clear()
	_clear_sinks()
	if _was_active:
		_was_active = false
		_restore_sprite()
	_queue_redraw_all()

func _on_skill_held(target: Variant) -> void:
	if is_instance_valid(target) and target is Node:
		target_held.emit(target)

func _on_skill_pulse(target: Variant, dmg: int, tick_index: int) -> void:
	if is_instance_valid(target) and target is Node:
		_pulse_flashes[target.get_instance_id()] = 0.16
		target_pulse.emit(target, dmg, tick_index, _cast_facing)

func _on_skill_freed(target: Variant) -> void:
	if is_instance_valid(target) and target is Node:
		target_freed.emit(target)

func _on_skill_finished() -> void:
	cast_finished.emit()

func _sync_visuals() -> void:
	if skill.t >= 0.0 and owner_sprite != null and owner_sprite.has_method("apply_null_rift_pose"):
		owner_sprite.apply_null_rift_pose(skill.pose(), _saved_flip_h)
	_update_sinks()
	_queue_redraw_all()

func _restore_sprite() -> void:
	if owner_sprite != null and owner_sprite.has_method("clear_null_rift_pose"):
		owner_sprite.clear_null_rift_pose(_saved_flip_h)
	_queue_redraw_all()

func _queue_redraw_all() -> void:
	if is_instance_valid(_caster_fx):
		_caster_fx.queue_redraw()
	if is_instance_valid(_portals_fx):
		_portals_fx.queue_redraw()

func cleanup() -> void:
	cancel(false)
	for n in [_caster_fx, _portals_fx, _sink_root]:
		if is_instance_valid(n):
			n.queue_free()
