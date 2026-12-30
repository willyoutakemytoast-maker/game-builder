extends Node2D
# Enter2Credits' BONK V2 (Mark, Dec 29): a barrage of purple fireballs cast
# from alternating hands that heat-seek every enemy on screen. "A few more for
# a wow factor": COUNT fireballs per cast in THRUSTS alternating-hand thrusts
# (Kane's approved preview: 4 thrusts, 12 balls, inside the 0.72 s cast),
# spread round-robin over the on-screen targets so extras double up. Each
# enemy still takes BONK's damage once per cast: the host applies it on the
# first fireball to reach that enemy; the rest are show.
#
# Art: Kane's BONK V2 Barrage pack, res://street/fx/bonk_barrage/. The
# unlettered fireball turns with its flight; the BONK label stays upright over
# its core so it reads on curving shots. The optional light layer is pure
# light and draws with additive blending (Mark's glow rule).
#
# TEST ONLY until Kane's native cast sheet replaces the hero's BONK pose:
# On for playtest builds (Mark, Dec 29). The arm poses are Kane's temporary
# proxies, unchanged, until his native cast sheet replaces them.

static var test_on := true
# Test only: Kane's archived arm-thrust proxies (reference/, never installed in
# the game). A test script points these at the files; the game leaves them "".
static var proxy_near_path := "res://street/fx/bonk_barrage/temp_arms/palm_near.png"
static var proxy_far_path := "res://street/fx/bonk_barrage/temp_arms/palm_far.png"
# Proxy cells are 160x128 with the foot reference at (80, 125) (Kane).
const PROXY_FEET := Vector2(80, 125)
static var ART_DIR := "res://street/fx/bonk_barrage"

signal fireball_hit(enemy: Node2D, first_for_enemy: bool)

# Kane's approved preview, exactly (BONK-V2-Approved-Motion-Numbers.json):
# 12 balls, 4 alternating-hand thrusts, 3 balls per thrust 22 ms apart.
# Each ball flies Kane's art path: x = palm + 17 + vx*age; y fans to dy over
# 0.60 s (or eases with a gentle wave on the curved middle ball). Mark then
# asked for every enemy to be heat-seeked, so after SEEK_AGE each ball bends
# smoothly onto its target (gentle ramped steering, no snapping or bunching).
const BALLS := [
	{"hand": 0, "release": 0.145, "dy": 0.0, "vx": 650.0, "curve": false},
	{"hand": 0, "release": 0.167, "dy": -52.0, "vx": 715.0, "curve": true},
	{"hand": 0, "release": 0.189, "dy": 58.0, "vx": 780.0, "curve": false},
	{"hand": 1, "release": 0.295, "dy": -18.0, "vx": 650.0, "curve": false},
	{"hand": 1, "release": 0.317, "dy": 42.0, "vx": 715.0, "curve": true},
	{"hand": 1, "release": 0.339, "dy": -75.0, "vx": 780.0, "curve": false},
	{"hand": 0, "release": 0.445, "dy": 80.0, "vx": 650.0, "curve": false},
	{"hand": 0, "release": 0.467, "dy": 15.0, "vx": 715.0, "curve": true},
	{"hand": 0, "release": 0.489, "dy": -42.0, "vx": 780.0, "curve": false},
	{"hand": 1, "release": 0.595, "dy": 56.0, "vx": 650.0, "curve": false},
	{"hand": 1, "release": 0.617, "dy": -9.0, "vx": 715.0, "curve": true},
	{"hand": 1, "release": 0.639, "dy": 27.0, "vx": 780.0, "curve": false},
]
const COUNT := 12
const THRUSTS := 4
const THRUST_TIMES := [0.145, 0.295, 0.445, 0.595]
const CORE_OFFSET := 17.0
const FAN_TIME := 0.60
const SEEK_AGE := 0.40           # art path first, then homing
const TURN_START := 0.6          # radians/s when homing begins
const TURN_LATE := 8.0           # radians/s once settled
const TURN_RAMP := 0.35
const HIT_RADIUS := 26.0
const LIFETIME := 1.2            # Kane: removed after 1.2 s or off screen
const OFFSCREEN := 70.0          # px past the view edge
const GROW_TIME := 0.09          # scale 0.34 -> 1.0
const PALM_DRAW := 0.5833        # palm flash drawn 56 px from its 96 px cell
# Kane's manifest: cell, frames, anchor, fps.
const ART := {
	"ball": {"file": "bonk_projectile_unlettered.png", "frames": 6, "cell": Vector2(128, 64), "anchor": Vector2(88, 32), "fps": 18.0},
	"light": {"file": "bonk_projectile_light.png", "frames": 6, "cell": Vector2(128, 64), "anchor": Vector2(88, 32), "fps": 18.0},
	"label": {"file": "bonk_label.png", "frames": 1, "cell": Vector2(36, 18), "anchor": Vector2(18, 9), "fps": 1.0},
	"palm": {"file": "bonk_palm_flash.png", "frames": 4, "cell": Vector2(96, 96), "anchor": Vector2(48, 48), "fps": 40.0},
	"impact": {"file": "bonk_projectile_impact.png", "frames": 6, "cell": Vector2(96, 96), "anchor": Vector2(48, 48), "fps": 24.0},
}
# Hand offsets from the feet, facing right. Placeholder until Kane's native
# cast sheet gives the drawn palm positions.
var hands: Array = [Vector2(69, -80), Vector2(74, -79)]   # Kane: palms A/B from the foot
var hand_scale := 1.0          # hero draw scale (palms follow the drawn hands)
# Kane's native cast sheet (panda_bonk.png, 12 cells): each thrust's drawn palm
# from the feet, facing right, and each frame's start time in the 0.72 s cast.
# Frame choice: the greatest start <= time (not floor(t*12)).
static var native_cast := false
const NATIVE_PALMS := [Vector2(72, -75), Vector2(74, -67), Vector2(72, -77), Vector2(76, -68)]
const NATIVE_STARTS := [0.0, 0.07, 0.145, 0.233, 0.295, 0.383, 0.445, 0.533, 0.595, 0.683, 0.702, 0.72]
var view_left := -1e9           # camera view (world x of the left edge)
var _ball_i := 0

var tex := {}
var balls: Array = []            # {pos, vel, target, t, frame_t, start}
var flashes: Array = []          # {pos, t}
var bursts: Array = []           # {pos, t}
var _hit_this_cast := {}
var _facing := 1
var _cast_t := -1.0
var _feet := Vector2.ZERO
var _targets: Array = []
var _thrust_i := 0
var _light: Node2D
var proxies: Array = []          # [near, far] Texture2D, test only
var current_hand := -1           # hand of the latest thrust (for the pose)


static func available() -> bool:
	for k in ART:
		if not ResourceLoader.exists(ART_DIR.path_join(str(ART[k]["file"]))):
			return false
	return true


class _LightDraw extends Node2D:
	var ctrl = null
	func _draw() -> void:
		if ctrl == null:
			return
		for b in ctrl.balls:
			ctrl.draw_frame_on(self, "light", b["pos"], b["t"] + float(b["i"]) / 18.0, b["vel"].angle(), true, ctrl.ball_scale(b))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 3
	if not available():
		return
	for k in ART:
		tex[k] = load(ART_DIR.path_join(str(ART[k]["file"])))
	_light = _LightDraw.new()
	_light.ctrl = self
	_light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	add_child(_light)
	if proxy_near_path != "" and proxy_far_path != "":
		for pth in [proxy_near_path, proxy_far_path]:
			if pth.begins_with("res://"):
				var tex: Texture2D = load(pth)
				if tex != null:
					proxies.append(tex)
				continue
			var img := Image.load_from_file(pth)
			if img != null:
				proxies.append(ImageTexture.create_from_image(img))


# Test: the proxy hero is drawn at the hero's scale, so its palms are too.
func use_proxy_hands(scale: float) -> void:
	hand_scale = scale


func is_active() -> bool:
	return _cast_t >= 0.0 or not balls.is_empty() or not flashes.is_empty() or not bursts.is_empty()


# feet: the hero's feet; targets: on-screen enemies, nearest first.
func cast(feet: Vector2, facing: int, targets: Array) -> void:
	_facing = 1 if facing >= 0 else -1
	_feet = feet
	_targets = targets.duplicate()
	_hit_this_cast.clear()
	_cast_t = 0.0
	_thrust_i = 0
	_ball_i = 0


# Palm of thrust k (0-3). Native sheet: that thrust's own drawn palm.
func _hand(k: int) -> Vector2:
	var p: Vector2 = NATIVE_PALMS[k] if native_cast else hands[k % 2]
	return _feet + Vector2(p.x * _facing, p.y) * hand_scale


func _thrust_of(release: float) -> int:
	var k := 0
	for j in THRUSTS:
		if release >= float(THRUST_TIMES[j]) - 0.0001:
			k = j
	return k


# Which of the 12 native cells to show now (-1 when not casting).
func cast_frame() -> int:
	if _cast_t < 0.0:
		return -1
	var f := 0
	for j in NATIVE_STARTS.size():
		if _cast_t >= float(NATIVE_STARTS[j]):
			f = j
	return f


func _release(i: int) -> void:
	var row: Dictionary = BALLS[i]
	var k := _thrust_of(float(row["release"]))
	var origin := (_hand(k) if native_cast else _hand(int(row["hand"]))) + Vector2(CORE_OFFSET * _facing, 0)
	var target = _targets[i % _targets.size()] if not _targets.is_empty() else null
	balls.append({"i": i, "pos": origin, "base": origin, "vel": Vector2(float(row["vx"]) * _facing, 0),
		"target": target, "t": 0.0, "seek": false, "seek_t": 0.0})


func ball_scale(b: Dictionary) -> float:
	return 0.34 + 0.66 * minf(1.0, float(b["t"]) / GROW_TIME)


# Kane's art path for one ball at a given age: [offset from release, velocity].
func _art_path(row: Dictionary, age: float) -> Array:
	var vx: float = float(row["vx"]) * _facing
	var dy: float = float(row["dy"])
	var y: float
	var vy: float
	if bool(row["curve"]):
		y = dy * (1.0 - exp(-4.2 * age)) + 18.0 * sin(7.0 * age) * (1.0 - exp(-2.0 * age))
		vy = dy * 4.2 * exp(-4.2 * age) + 126.0 * cos(7.0 * age) * (1.0 - exp(-2.0 * age)) + 36.0 * sin(7.0 * age) * exp(-2.0 * age)
	else:
		y = dy * minf(1.0, age / FAN_TIME)
		vy = dy / FAN_TIME if age < FAN_TIME else 0.0
	return [Vector2(vx * age, y), Vector2(vx, vy)]


func step(dt: float) -> void:
	if _cast_t >= 0.0:
		_cast_t += dt
		while _thrust_i < THRUSTS and _cast_t >= THRUST_TIMES[_thrust_i]:
			flashes.append({"pos": _hand(_thrust_i), "t": 0.0})
			current_hand = _thrust_i % 2
			_thrust_i += 1
		# Kane: each extended pose holds 88 ms, then the arm retracts.
		if current_hand >= 0 and _thrust_i > 0 and _cast_t - float(THRUST_TIMES[_thrust_i - 1]) >= 0.088:
			current_hand = -1
		while _ball_i < COUNT and _cast_t >= float(BALLS[_ball_i]["release"]):
			_release(_ball_i)
			_ball_i += 1
		if _ball_i >= COUNT and _cast_t >= 0.72:
			_cast_t = -1.0
			current_hand = -1
	for b in balls.duplicate():
		b["t"] += dt
		var row: Dictionary = BALLS[b["i"]]
		var tgt = b["target"]
		if tgt != null and not is_instance_valid(tgt):
			b["target"] = null
			tgt = null
		if not b["seek"] and tgt != null and b["t"] >= SEEK_AGE:
			b["seek"] = true
		if b["seek"] and tgt != null:
			# Homing: keep speed, bend gently toward the target's body.
			b["seek_t"] += dt
			var aim: Vector2 = (tgt.position + Vector2(0, -40)) - b["pos"]
			var cur: float = b["vel"].angle()
			var rate := lerpf(TURN_START, TURN_LATE, clampf(b["seek_t"] / TURN_RAMP, 0.0, 1.0))
			var turn := clampf(wrapf(aim.angle() - cur, -PI, PI), -rate * dt, rate * dt)
			b["vel"] = Vector2.from_angle(cur + turn) * b["vel"].length()
			b["pos"] += b["vel"] * dt
		elif b["seek"]:
			b["pos"] += b["vel"] * dt        # target gone mid-homing: carry on
		else:
			var p: Array = _art_path(row, b["t"])
			b["pos"] = b["base"] + p[0]
			b["vel"] = p[1]
		var done := false
		var burst := true
		if tgt != null and (tgt.position + Vector2(0, -40)).distance_to(b["pos"]) <= HIT_RADIUS:
			var first := not _hit_this_cast.has(tgt)
			_hit_this_cast[tgt] = true
			fireball_hit.emit(tgt, first)
			done = true
		elif tgt == null and (b["t"] >= LIFETIME or b["pos"].x > view_left + 960.0 + OFFSCREEN or b["pos"].x < view_left - OFFSCREEN):
			done = true
			burst = b["t"] >= LIFETIME       # off screen: just gone
		elif b["t"] >= LIFETIME * 2.0:
			done = true                      # a homing ball that never connects
		if done:
			if burst:
				bursts.append({"pos": b["pos"], "t": 0.0})
			balls.erase(b)
	for f in flashes.duplicate():
		f["t"] += dt
		if f["t"] >= 0.1:
			flashes.erase(f)
	for x in bursts.duplicate():
		x["t"] += dt
		if x["t"] >= _duration("impact"):
			bursts.erase(x)
	queue_redraw()
	if is_instance_valid(_light):
		_light.queue_redraw()


func _duration(k: String) -> float:
	return float(ART[k]["frames"]) / float(ART[k]["fps"])


func draw_frame_on(node: CanvasItem, k: String, at: Vector2, t: float, rot := 0.0, loop := false, sc := 1.0) -> void:
	if not tex.has(k):
		return
	var a: Dictionary = ART[k]
	var frames: int = a["frames"]
	var f := int(t * float(a["fps"]))
	f = (f % frames) if loop else mini(f, frames - 1)
	var cell: Vector2 = a["cell"]
	node.draw_set_transform(at.round(), rot, Vector2(sc, sc))
	node.draw_texture_rect_region(tex[k], Rect2(-a["anchor"], cell), Rect2(Vector2(cell.x * f, 0), cell))
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	for f in flashes:
		draw_frame_on(self, "palm", f["pos"], f["t"], 0.0, false, PALM_DRAW)
	for b in balls:
		var sc := ball_scale(b)
		# Kane: frame = floor(age*18 + index) % 6.
		draw_frame_on(self, "ball", b["pos"], b["t"] + float(b["i"]) / 18.0, b["vel"].angle(), true, sc)
		draw_frame_on(self, "label", b["pos"], 0.0, 0.0, false, sc)       # upright over the core
	for x in bursts:
		draw_frame_on(self, "impact", x["pos"], x["t"])
