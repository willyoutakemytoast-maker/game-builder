extends RefCounted
# Core state machine for Dark Kyubi's special attack: LISANDRO LEGION V2.
# Summons up to 9 miniature Lisandro mascots (max 3 per living enemy) through a
# dark void portal in front of Kyubi. Mascots emerge clipped through the portal,
# run toward their assigned enemy, jump and attach to body coordinates, puff up
# and flash, and detonate in staggered enemy groups (first at 2.87s, +0.20s per
# enemy group) with 76px splash radius and 1 damage per individual explosion.

signal target_latched(target: Variant)
signal target_unlatched(target: Variant)
signal blast(center: Vector2, radius: float, damage: int, mascot: Dictionary)
signal cast_finished

const RADIUS := 76.0
const DAMAGE := 1
const MAX_TROOPS := 9
const MAX_PER_ENEMY := 3
const EMERGE_DURATION := 0.27
const PORTAL_OPEN_START := 0.04
const PORTAL_OPEN_END := 0.32
const PORTAL_CLOSE_START := 1.40
const PORTAL_CLOSE_END := 1.86
const FIRST_BURST := 2.87
const GROUP_STAGGER := 0.20
const PUFF_BEFORE_BURST := 0.21
const BURST_VFX_DURATION := 0.70
const TAIL_DURATION := 0.74
const GRIPS: Array[Vector2] = [Vector2(-22.0, -59.0), Vector2(21.0, -46.0), Vector2(-10.0, -24.0)]

var t := -1.0
var charges := 3
var troops: Array[Dictionary] = []
var cast_origin := Vector2.ZERO
var cast_facing := 1
var _latched_counts: Dictionary = {} # target key -> int

static func _target_alive(e: Variant) -> bool:
	if e == null:
		return false
	if e is Dictionary:
		return int(e.get("hp", 0)) > 0
	if e is Node:
		if not is_instance_valid(e):
			return false
		if "down" in e and bool(e.get("down")):
			return false
		if e.has_meta("life"):
			return int(e.get_meta("life")) > 0
		if "hp" in e:
			return int(e.get("hp")) > 0
		return true
	return false

static func _target_pos(e: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if e is Dictionary:
		return Vector2(e.get("pos", fallback))
	if is_instance_valid(e) and e is Node2D:
		return e.position
	return fallback

static func _target_scale(e: Variant) -> float:
	if is_instance_valid(e) and e is Node2D:
		return maxf(0.5, absf(e.scale.y))
	return 1.0

static func _target_key(e: Variant) -> Variant:
	if e is Object:
		return e.get_instance_id()
	return e

func is_active() -> bool:
	return t >= 0.0

func portal_size() -> float:
	if t < 0.0:
		return 0.0
	return smoothstep(PORTAL_OPEN_START, PORTAL_OPEN_END, t) * (1.0 - smoothstep(PORTAL_CLOSE_START, PORTAL_CLOSE_END, t))

func pose() -> int:
	if t < 0.0:
		return 0
	if t >= 0.12 and t < 3.32:
		return 1 if t > 0.46 else 2
	return 0

func cast(enemies: Array, origin: Vector2, facing: int, origin_scale: float = 1.0) -> bool:
	if t >= 0.0 or charges < 1:
		return false
	var targets: Array = []
	for e in enemies:
		if _target_alive(e) and not targets.has(e):
			targets.append(e)
	if targets.is_empty():
		return false
	t = 0.0
	charges -= 1
	cast_origin = origin
	cast_facing = 1 if facing >= 0 else -1
	troops.clear()
	_latched_counts.clear()
	var sc := maxf(0.5, origin_scale)
	var group_count := mini(MAX_TROOPS, targets.size())
	for i in group_count:
		var per_target := mini(MAX_PER_ENEMY, MAX_TROOPS / targets.size() + int(i < (MAX_TROOPS % targets.size())))
		var e: Variant = targets[i]
		var e_pos := _target_pos(e, origin)
		for j in per_target:
			var dir := 1 if e_pos.x >= origin.x else -1
			var grip := GRIPS[j] * Vector2(float(dir), 1.0)
			var start := origin + Vector2(float(cast_facing) * (39.0 + float(i % 3) * 23.0), -10.0 + float((i % 3) - 1) * 5.0) * sc
			var launch := 0.58 + float(j) * 0.24 + float(i) * 0.08
			var leap := launch + clampf(absf(e_pos.x - start.x) / 380.0, 0.38, 0.98)
			troops.append({
				"target": e,
				"target_key": _target_key(e),
				"last_pos": e_pos,
				"last_scale": _target_scale(e),
				"offset": grip,
				"start": start,
				"p": start,
				"dir": dir,
				"group": i,
				"j": j,
				"launch": launch,
				"leap": leap,
				"attach": leap + 0.35,
				"burst": FIRST_BURST + float(i) * GROUP_STAGGER,
				"spent": false,
				"latched": false,
				"host_alive": true,
				"frame": 0,
			})
	return true

func cancel() -> void:
	var was_active := t >= 0.0
	for m in troops:
		if bool(m.latched) and not bool(m.spent):
			_dec_latch(m)
	troops.clear()
	_latched_counts.clear()
	t = -1.0
	if was_active:
		cast_finished.emit()

func _inc_latch(m: Dictionary) -> void:
	var key: Variant = m.target_key
	var prev: int = int(_latched_counts.get(key, 0))
	_latched_counts[key] = prev + 1
	if prev == 0 and _target_alive(m.target):
		target_latched.emit(m.target)

func _dec_latch(m: Dictionary) -> void:
	var key: Variant = m.target_key
	if not _latched_counts.has(key):
		return
	var next: int = maxi(0, int(_latched_counts[key]) - 1)
	if next == 0:
		_latched_counts.erase(key)
		if is_instance_valid(m.target) and m.target is Object:
			target_unlatched.emit(m.target)
		elif m.target is Dictionary:
			target_unlatched.emit(m.target)
	else:
		_latched_counts[key] = next

func step(dt: float) -> void:
	if t < 0.0:
		return
	t += dt
	var remain := false
	for m in troops:
		# Track live target coordinates or freeze last valid ground position if target died early.
		if bool(m.host_alive):
			if _target_alive(m.target):
				m.last_pos = _target_pos(m.target, m.last_pos)
				m.last_scale = _target_scale(m.target)
			else:
				m.host_alive = false
				if bool(m.latched) and not bool(m.spent):
					_dec_latch(m)
		if t < float(m.launch):
			remain = true
			continue
		if not bool(m.spent):
			var host_pos: Vector2 = m.last_pos
			var host_sc: float = float(m.last_scale)
			var goal: Vector2 = host_pos + (Vector2(m.offset) * host_sc if bool(m.host_alive) else Vector2(float(m.j - 1) * 14.0, -18.0 * host_sc))
			var takeoff: Vector2 = host_pos + Vector2(-66.0 * float(m.dir), -18.0 + float(int(m.j) - 1) * 17.0) * host_sc
			if t < float(m.leap):
				var u := (t - float(m.launch)) / maxf(0.001, float(m.leap) - float(m.launch))
				m.p = Vector2(m.start).lerp(takeoff, u) - Vector2(0.0, absf(sin(u * TAU * 2.0)) * 5.0 * host_sc)
				m.frame = int(t * 14.0 + float(m.j)) % 3
			elif t < float(m.attach):
				var u := (t - float(m.leap)) / 0.35
				m.p = takeoff.lerp(goal, u) - Vector2(0.0, 140.0 * host_sc * u * (1.0 - u))
				m.frame = 3
			else:
				if not bool(m.latched):
					m.latched = true
					if bool(m.host_alive):
						_inc_latch(m)
				m.p = goal
				m.frame = 5 if t >= float(m.burst) - PUFF_BEFORE_BURST else 4
			if t >= float(m.burst):
				m.spent = true
				if bool(m.latched) and bool(m.host_alive):
					_dec_latch(m)
				blast.emit(host_pos, RADIUS, DAMAGE, m)
		if t < float(m.burst) + TAIL_DURATION:
			remain = true
	if not remain:
		cancel()
