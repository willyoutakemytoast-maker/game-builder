extends RefCounted
# Dash, dash attack and combo cancel for the player (Mark, Dec 30-31; spec
# "Dash, dash attack and combo cancel", Claude for Kane, Dec 30).
#
#   Double-tap a direction (two presses within 0.25 s; 0.30 s on phones):
#     - during a combo, opposite the facing: cancel the combo and turn around
#       into the guard, ready for a fresh combo (no new art);
#     - otherwise: dash that way, 0.22 s, about 105 px (lanes scale with the
#       slower up/down speed). 0.3 s before the next dash. No invincibility.
#   Attack during a dash: the dash attack (heroes with Kane's dash_attack strip;
#   the others stop the dash and start their normal combo).
#
# Art: hero_reactions/moves/<hero>_dash.png and _dash_attack.png, shown through
# the hero reactor. A hero without a dash strip dashes with its own walk cycle,
# which already speeds up with distance.
# Pure state: the game feeds it input and applies the movement and hits.

const TAP_WINDOW := 0.25
const TAP_WINDOW_TOUCH := 0.30
const DASH_TIME := 0.22
const DASH_DIST := 105.0
const COOLDOWN := 0.30
# Kane's dash strip: F1 push-off 0.04 s, F2/F3 lunge loop at 20 fps, F4 brake (last 0.06 s).
const PUSH_OFF := 0.04
const BRAKE := 0.06
const LOOP_FPS := 20.0
# Kane's dash attack strip: wind-up (still sliding), strike = hit frame, follow-through, recover.
const ATTACK_FRAMES := [0.05, 0.08, 0.10, 0.10]
const ATTACK_HIT_FRAME := 1          # F2 (0-based)
# Where the F2 yo-yo lands, in sheet px from the feet (Kane's manifest: disc centre 74, outermost 84).
const ATTACK_REACH := 84.0

var window := TAP_WINDOW
var dashing := false
var attacking := false
var t := 0.0
var dir := Vector2.ZERO        # unit, cardinal
var speed := Vector2.ZERO      # world px/s while dashing
var cooldown := 0.0
var hit_done := false
var _prev := Vector2.ZERO      # last frame's held direction (-1/0/1 per axis)
var _last_tap := {}            # Vector2i -> time of the last press
var _clock := 0.0


func _init() -> void:
	window = TAP_WINDOW_TOUCH if OS.has_feature("mobile") else TAP_WINDOW


func active() -> bool:
	return dashing or attacking


# Feed the held move vector each frame; returns the direction of a double tap
# (one of the four cardinals) on the frame it completes, else Vector2i.ZERO.
func read_taps(move: Vector2, dt: float) -> Vector2i:
	_clock += dt
	cooldown = maxf(0.0, cooldown - dt)
	var held := Vector2(signf(move.x) if absf(move.x) > 0.5 else 0.0, signf(move.y) if absf(move.y) > 0.5 else 0.0)
	var found := Vector2i.ZERO
	for d in [Vector2i(int(held.x), 0), Vector2i(0, int(held.y))]:
		if d == Vector2i.ZERO:
			continue
		var was := _prev.x == float(d.x) if d.x != 0 else _prev.y == float(d.y)
		if was:
			continue                 # still held from before: not a new press
		var last: float = float(_last_tap.get(d, -99.0))
		if _clock - last <= window:
			found = d
			_last_tap.erase(d)
		else:
			_last_tap[d] = _clock
	_prev = held
	return found


func clear_taps() -> void:
	_last_tap.clear()


# dir_v: a cardinal; move_speed: the hero's normal (x, y) speed in px/s.
func start(dir_v: Vector2i, move_speed: Vector2) -> bool:
	if active() or cooldown > 0.0 or dir_v == Vector2i.ZERO:
		return false
	dir = Vector2(dir_v)
	var dist := DASH_DIST
	if dir_v.y != 0 and move_speed.x > 0.0:
		dist *= move_speed.y / move_speed.x
	speed = dir * dist / DASH_TIME
	dashing = true
	attacking = false
	t = 0.0
	hit_done = false
	_last_tap.clear()
	return true


func start_attack() -> bool:
	if not dashing:
		return false
	attacking = true
	dashing = false
	t = 0.0
	hit_done = false
	return true


func attack_time() -> float:
	var s := 0.0
	for f in ATTACK_FRAMES:
		s += float(f)
	return s


# Advances the move. Returns this frame's travel (world px).
func step(dt: float) -> Vector2:
	if dashing:
		var left := DASH_TIME - t
		var use := minf(dt, maxf(0.0, left))
		t += dt
		if t >= DASH_TIME:
			_end()
		return speed * use
	if attacking:
		var was := t
		t += dt
		var slide := 0.0
		if was < float(ATTACK_FRAMES[0]):    # wind-up: still sliding, easing out
			slide = minf(dt, float(ATTACK_FRAMES[0]) - was) * 0.5
		if t >= attack_time():
			_end()
		return speed * slide
	return Vector2.ZERO


func _end() -> void:
	dashing = false
	attacking = false
	t = 0.0
	cooldown = COOLDOWN


func cancel() -> void:
	if active():
		_end()


# Frame (0..3) of the dash strip at the current time.
func dash_frame() -> int:
	if t < PUSH_OFF:
		return 0
	if t >= DASH_TIME - BRAKE:
		return 3
	return 1 + (int((t - PUSH_OFF) * LOOP_FPS) % 2)


func attack_frame() -> int:
	var acc := 0.0
	for i in ATTACK_FRAMES.size():
		acc += float(ATTACK_FRAMES[i])
		if t < acc:
			return i
	return ATTACK_FRAMES.size() - 1


# True once, on the first frame of the strike.
func take_hit() -> bool:
	if attacking and not hit_done and attack_frame() >= ATTACK_HIT_FRAME:
		hit_done = true
		return true
	return false
