extends Node
# Reusable per-player Dark Kyubi LISANDRO LEGION V2 visual & state controller.
# Wraps Kyubi/legion.gd so each player slot owns independent charges, timing,
# dark void portal (black void center, swirling dark purple energy, rising
# shadow wisps), clipped Lisandro Sprite2D emergence/run/jump/attach/puff-up
# nodes (nearest-neighbor), and staggered burst explosions strictly beneath HUD.

const LegionScript := preload("res://Kyubi/legion.gd")
const LISANDRO_TEXTURE := preload("res://Kyubi/Lisandro.png")
const CELL_SIZE := 48

signal target_latched(target: Node)
signal target_unlatched(target: Node)
signal blast_triggered(center: Vector2, radius: float, damage: int, facing: int, mascot: Dictionary)
signal cast_finished

var skill: RefCounted = null
var owner_actor: Node2D = null
var owner_sprite: Node = null
var world_root: Node2D = null
var depth_scale_fn: Callable = Callable()

var _portal_fx: Node2D = null
var _mascot_root: Node2D = null
var _mascot_sprites: Array[Sprite2D] = []
var _burst_fx: Node2D = null

var _saved_flip_h := false
var _cast_facing := 1
var _was_active := false

class _PortalFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _dot(p: Vector2, w: float, h: float, c: Color) -> void:
		draw_rect(Rect2(Vector2(roundf(p.x - w * 0.5), roundf(p.y - h * 0.5)), Vector2(w, h)), c)
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.t
		var size: float = ctrl.skill.portal_size()
		if t < 0.0 or size <= 0.001:
			return
		var origin: Vector2 = ctrl.skill.cast_origin
		var facing: float = float(ctrl.skill.cast_facing)
		var sc: float = ctrl._scale_at(origin.y)
		var c := origin + Vector2(facing * 62.0, 10.0) * sc
		var r := Vector2(55.0, 17.0) * size * sc
		# Black void center (perspective-correct ellipse on the ground).
		var ry_i := maxi(1, int(roundf(r.y)))
		for y in range(-ry_i, ry_i + 1):
			var ny := clampf(float(y) / maxf(1.0, r.y), -1.0, 1.0)
			var w := r.x * sqrt(maxf(0.0, 1.0 - ny * ny))
			if w >= 0.5:
				draw_rect(Rect2(Vector2(roundf(c.x - w), roundf(c.y + float(y))), Vector2(roundf(2.0 * w + 1.0), 1.0)), Color("030109"))
		# Dark purple rim and rotating swirling violet energy arms.
		var steps := 180
		for k in steps:
			var a := TAU * float(k) / float(steps)
			var dir := Vector2.from_angle(a)
			var pos := c + dir * r
			_dot(pos, 5.0 * sc, 3.0 * sc, Color("2c104f"))
			_dot(pos, 2.0 * sc, 1.0 * sc, Color("9754cf"))
			var u := float(k % 60) / 60.0
			var q := c + Vector2.from_angle(a - 4.0 * t * facing) * r * (1.14 - 0.54 * u)
			var col := Color("bd91ff") if u < 0.14 else (Color("6330a4") if u < 0.5 else Color("321653"))
			_dot(q, 2.0 * sc, 1.5 * sc, col)
		# Rising violet particles and dark shadow wisps.
		for k in 33:
			var life := fmod(t * 1.45 + float(k) * 0.618, 1.0)
			var pos := c + Vector2.from_angle(float(k) * 4.5 + t * 2.0 * facing) * r * (1.12 - life * 0.25)
			var col := Color("0c0519") if (k % 3 != 0) else Color("9259ce")
			_dot(pos - Vector2(0.0, life * life * 42.0 * size * sc), 2.0 * sc, 3.0 * sc, col)

class _BurstFxDraw extends Node2D:
	var ctrl = null
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _dot(p: Vector2, w: float, h: float, c: Color) -> void:
		draw_rect(Rect2(Vector2(roundf(p.x - w * 0.5), roundf(p.y - h * 0.5)), Vector2(w, h)), c)
	func _draw() -> void:
		if ctrl == null or ctrl.skill == null:
			return
		var t: float = ctrl.skill.t
		if t < 0.0:
			return
		for m in ctrl.skill.troops:
			if not bool(m.spent):
				continue
			var v: float = t - float(m.burst)
			if v < 0.0 or v > 0.70:
				continue
			var p: Vector2 = m.p
			var j: int = int(m.j)
			var sc: float = ctrl._scale_at(p.y)
			var age := v / 0.70
			if v < 0.14:
				for k in 10:
					var dir := Vector2.from_angle(float(k) * TAU / 10.0 + float(j))
					for l in 16:
						var w := float(16 - l) * sc
						_dot(p + dir * float(l) * (2.5 + v * 6.0) * sc, w, w, Color("fff070") if l < 10 else Color("ff902d"))
			for k in 6:
				var a := TAU * float(k) / 6.0 + float(j)
				var q := p + Vector2.from_angle(a) * (5.0 + 29.0 * sqrt(age)) * sc - Vector2(0.0, age * 29.0 * sc)
				var r := (14.0 + 6.0 * sin(a * 7.0)) * sin(PI * pow(age, 0.65)) * sc
				if r < 1.0:
					continue
				draw_circle(q, r, Color("38172d"))
				draw_circle(q - Vector2(0.0, 2.0 * sc), maxf(1.0, r - 2.0 * sc), Color("b33938") if age < 0.56 else Color("735069"))
				if age < 0.52:
					draw_circle(q - Vector2(0.0, 3.0 * sc), maxf(1.0, r - 4.0 * sc), Color("ff8728"))
				if age < 0.36:
					draw_circle(q - Vector2(0.0, 5.0 * sc), maxf(1.0, r - 6.0 * sc), Color("fff499"))
			if age < 0.32:
				draw_circle(p, maxf(1.0, (1.0 - age * 3.0) * 24.0 * sc), Color("fffdd9"))
			for k in 12:
				var q := p + Vector2.from_angle(float(k) * 3.88 + float(j)) * (18.0 + age * 75.0) * sc + Vector2(0.0, age * age * 33.0 * sc)
				_dot(q, 3.0 * sc, 3.0 * sc, Color("ffce60") if (k % 2 != 0) else Color("ffc2d4"))

func setup(anchor: Node2D, sprite: Node, world: Node2D, depth_scale_cb: Callable = Callable()) -> void:
	owner_actor = anchor
	owner_sprite = sprite
	world_root = world
	depth_scale_fn = depth_scale_cb
	skill = LegionScript.new()
	skill.target_latched.connect(_on_target_latched)
	skill.target_unlatched.connect(_on_target_unlatched)
	skill.blast.connect(_on_blast)
	skill.cast_finished.connect(_on_cast_finished)

	_portal_fx = _PortalFxDraw.new()
	_portal_fx.ctrl = self
	_portal_fx.z_index = -1
	world_root.add_child(_portal_fx)

	_mascot_root = Node2D.new()
	_mascot_root.z_index = 2
	_mascot_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_root.add_child(_mascot_root)

	_burst_fx = _BurstFxDraw.new()
	_burst_fx.ctrl = self
	_burst_fx.z_index = 4
	world_root.add_child(_burst_fx)

func _scale_at(y: float) -> float:
	if depth_scale_fn.is_valid():
		return float(depth_scale_fn.call(y))
	return 1.0

func is_active() -> bool:
	return skill != null and skill.is_active()

func get_charges() -> int:
	return skill.charges if skill != null else 0

func set_charges(count: int) -> void:
	if skill != null:
		skill.charges = clampi(count, 0, 3)

func get_mascot_sprites() -> Array[Sprite2D]:
	return _mascot_sprites

func cast(targets: Array, facing: int) -> bool:
	if skill == null or owner_actor == null:
		return false
	var sc := _scale_at(owner_actor.position.y)
	if not skill.cast(targets, owner_actor.position, facing, sc):
		return false
	_cast_facing = 1 if facing >= 0 else -1
	_saved_flip_h = _cast_facing < 0
	_was_active = true
	_ensure_mascot_sprites(skill.troops.size())
	_sync_visuals()
	return true

func step(dt: float) -> void:
	if skill == null:
		return
	if not skill.is_active():
		if _was_active:
			_was_active = false
			_restore_sprite()
			_hide_mascots()
		return
	skill.step(dt)
	if skill.is_active():
		_sync_visuals()
	else:
		_was_active = false
		_restore_sprite()
		_hide_mascots()
		_queue_redraw_all()

func _ensure_mascot_sprites(count: int) -> void:
	while _mascot_sprites.size() < count:
		var spr := Sprite2D.new()
		spr.texture = LISANDRO_TEXTURE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.region_enabled = true
		spr.centered = true
		spr.visible = false
		_mascot_root.add_child(spr)
		_mascot_sprites.append(spr)

func _hide_mascots() -> void:
	for spr in _mascot_sprites:
		if is_instance_valid(spr):
			spr.visible = false
			spr.modulate = Color.WHITE
			spr.scale = Vector2.ONE

func _sync_mascots() -> void:
	if skill == null or not skill.is_active():
		_hide_mascots()
		return
	var t: float = skill.t
	_ensure_mascot_sprites(skill.troops.size())
	for idx in _mascot_sprites.size():
		var spr := _mascot_sprites[idx]
		if not is_instance_valid(spr):
			continue
		if idx >= skill.troops.size():
			spr.visible = false
			continue
		var m: Dictionary = skill.troops[idx]
		var launch: float = float(m.launch)
		var sc: float = _scale_at(Vector2(m.p).y)
		if t < launch - LegionScript.EMERGE_DURATION or bool(m.spent):
			spr.visible = false
			spr.set_meta("phase", "hidden")
			continue
		if t < launch:
			# Physically emerging upward through the portal opening, clipped at the mouth.
			var u := smoothstep(launch - LegionScript.EMERGE_DURATION, launch, t)
			var visible_h := roundi(43.0 * u)
			if visible_h <= 0:
				spr.visible = false
				spr.set_meta("phase", "emerge")
				continue
			spr.visible = true
			spr.centered = false
			spr.region_rect = Rect2(0.0, 0.0, float(CELL_SIZE), float(visible_h))
			spr.flip_h = _cast_facing < 0
			var start_sc := _scale_at(Vector2(m.start).y)
			var mouth := Vector2(m.start) + Vector2(0.0, 19.0 * start_sc)
			spr.position = (mouth - Vector2(24.0 * start_sc, float(visible_h) * start_sc)).round()
			spr.scale = Vector2.ONE * start_sc
			spr.modulate = Color.WHITE
			spr.z_index = 0
			spr.set_meta("phase", "emerge")
			spr.set_meta("visible_h", visible_h)
			continue
		# Running (0-2), jumping (3), grabbing (4), or pre-explosion puff/flash (5).
		var f: int = clampi(int(m.frame), 0, 5)
		spr.visible = true
		spr.centered = true
		spr.region_rect = Rect2(float((f % 3) * CELL_SIZE), float(int(f / 3) * CELL_SIZE), float(CELL_SIZE), float(CELL_SIZE))
		var dir: int = int(m.dir)
		var latched: bool = bool(m.latched)
		spr.flip_h = ((int(m.j) == 1) != (dir < 0)) if latched else (dir < 0)
		spr.position = Vector2(m.p).round()
		var puff := 1.0
		var tint := Color.WHITE
		if f == 5:
			var burst_t: float = float(m.burst)
			var puff_u := clampf(1.0 - (burst_t - t) / LegionScript.PUFF_BEFORE_BURST, 0.0, 1.0)
			puff = 1.0 + 0.14 * puff_u
			if int(t * 16.0) % 2 == 0:
				tint = Color(1.55, 1.48, 1.05, 1.0)
		spr.scale = Vector2.ONE * sc * puff
		spr.modulate = tint
		spr.z_index = 2 if latched else 1
		spr.set_meta("phase", "latched" if latched else ("jump" if f == 3 else "run"))
		spr.set_meta("frame", f)

func cancel(restore_charges: bool = false, default_charges: int = 3) -> void:
	if skill != null:
		skill.cancel()
		if restore_charges:
			skill.charges = default_charges
	_hide_mascots()
	if _was_active:
		_was_active = false
		_restore_sprite()
	_queue_redraw_all()

func _on_target_latched(target: Variant) -> void:
	if is_instance_valid(target) and target is Node:
		target_latched.emit(target)

func _on_target_unlatched(target: Variant) -> void:
	if is_instance_valid(target) and target is Node:
		target_unlatched.emit(target)

func _on_blast(center: Vector2, radius: float, damage: int, mascot: Dictionary) -> void:
	blast_triggered.emit(center, radius, damage, _cast_facing, mascot)

func _on_cast_finished() -> void:
	cast_finished.emit()

func _sync_visuals() -> void:
	if skill.is_active() and owner_sprite != null and owner_sprite.has_method("apply_legion_pose"):
		owner_sprite.apply_legion_pose(skill.pose(), _saved_flip_h)
	_sync_mascots()
	_queue_redraw_all()

func _restore_sprite() -> void:
	if owner_sprite != null and owner_sprite.has_method("clear_legion_pose"):
		owner_sprite.clear_legion_pose(_saved_flip_h)
	_queue_redraw_all()

func _queue_redraw_all() -> void:
	if is_instance_valid(_portal_fx):
		_portal_fx.queue_redraw()
	if is_instance_valid(_burst_fx):
		_burst_fx.queue_redraw()

func cleanup() -> void:
	cancel(false)
	for spr in _mascot_sprites:
		if is_instance_valid(spr):
			spr.queue_free()
	_mascot_sprites.clear()
	for n in [_portal_fx, _mascot_root, _burst_fx]:
		if is_instance_valid(n):
			n.queue_free()
