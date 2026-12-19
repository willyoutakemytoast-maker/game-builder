extends RefCounted
# E-Va NULL RIFT V2 timing / state machine (from the Null Rift V2 reference rift.gd).
# One instance per player. The host owns charges, targeting, HP and enemy state;
# this tracks cast time, the four damage ticks and each target slot.
signal held(target)
signal pulse(target, amount:int, tick_index:int)
signal freed(target)
signal finished

const HIT_TIMES := [0.75, 1.20, 1.65, 2.10]
const HOLD_AT := 0.32
const RELEASE_AT := 2.52
const DURATION := 3.54
const SINK := 0.92
const PORTAL_CLOSE := 0.26

var charges := 3
var t := -1.0
var slots: Array = []
var ticks := 0
var held_started := false

func cast(enemies: Array) -> bool:
	if t >= 0.0 or charges <= 0:
		return false
	slots.clear()
	for e in enemies:
		if e == null or not is_instance_valid(e):
			continue
		if slots.any(func(s): return s.unit == e):
			continue
		slots.append({"unit": e, "anchor": (e as Node2D).position if e is Node2D else Vector2.ZERO, "held": false, "fall": -1.0, "removed": false, "done": false})
	if slots.is_empty():
		return false
	t = 0.0
	ticks = 0
	held_started = false
	charges -= 1
	return true

func slot_for(target) -> Dictionary:
	for s in slots:
		if s.unit == target:
			return s
	return {}

# Host reports that a held target reached 0 HP (from a rift tick or any other hit
# while held). Returns true only the first time, so the sink starts exactly once.
func begin_fall(target) -> bool:
	var s := slot_for(target)
	if s.is_empty() or s.done or s.fall >= 0.0:
		return false
	s.fall = t
	return true

func is_falling(target) -> bool:
	var s := slot_for(target)
	return not s.is_empty() and s.fall >= 0.0

func fall_progress(s: Dictionary) -> float:
	if s.fall < 0.0:
		return -1.0
	return clampf((t - s.fall) / SINK, 0.0, 1.0)

func cancel() -> void:
	if t < 0.0:
		slots.clear()
		return
	for s in slots:
		_finish(s)
	slots.clear()
	t = -1.0
	held_started = false
	finished.emit()

func _finish(s: Dictionary) -> void:
	if s.done:
		return
	s.done = true
	if s.fall < 0.0 and s.held:
		s.held = false
		freed.emit(s.unit)

func step(dt: float) -> void:
	if t < 0.0:
		return
	t += dt
	if not held_started and t >= HOLD_AT:
		held_started = true
		for s in slots:
			if not s.done:
				s.held = true
				held.emit(s.unit)
	while ticks < HIT_TIMES.size() and t >= float(HIT_TIMES[ticks]):
		ticks += 1
		for s in slots:
			if s.fall < 0.0 and not s.done and s.held:
				pulse.emit(s.unit, 1, ticks)
	for s in slots:
		if s.fall < 0.0 and not s.done and t >= RELEASE_AT:
			_finish(s)
	if t >= DURATION:
		cancel()

func pose() -> int:
	if t < 0.09 or t >= 3.32:
		return 0
	if t < 0.30 or t >= 3.08:
		return 1
	return 2
