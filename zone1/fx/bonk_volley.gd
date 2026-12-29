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
# test_on is off by default, so the shipped game keeps the old BONK.

static var test_on := false
# Test only: Kane's archived arm-thrust proxies (reference/, never installed in
# the game). A test script points these at the files; the game leaves them "".
static var proxy_near_path := ""
static var proxy_far_path := ""
# Proxy cells are 160x128 with feet at (81, 124); palms at (154, 44) / (149, 43).
const PROXY_FEET := Vector2(81, 124)
const PROXY_PALMS := [Vector2(154, 44), Vector2(149, 43)]
static var ART_DIR := "res://street/fx/bonk_barrage"

signal fireball_hit(enemy: Node2D, first_for_enemy: bool)

const COUNT := 12
const THRUSTS := 4
const THRUST_TIMES := [0.12, 0.26, 0.40, 0.54]   # seconds into the cast
const SPEED := 600.0             # px/s
# Kane's study: the volley leaves as a wide forward swarm and only then bends
# onto its targets, so steering starts gentle and tightens with flight time.
const TURN_START := 0.4          # radians/s at launch
const TURN_LATE := 6.0           # radians/s once settled
const TURN_RAMP := 0.55         # seconds to go from start to late
const SPREAD_DEG := 16.0         # each thrust fans its balls this wide (a tight forward band)
const HIT_RADIUS := 26.0
const LIFETIME := 2.4            # a fireball that never arrives bursts here
const FREE_FLIGHT := 420.0       # no targets: fly this far forward, then burst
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
var hands: Array = [Vector2(46, -66), Vector2(58, -60)]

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
			ctrl.draw_frame_on(self, "light", b["pos"], b["frame_t"], b["vel"].angle(), true)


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
			var img := Image.load_from_file(pth)
			if img != null:
				proxies.append(ImageTexture.create_from_image(img))


# Test: hand offsets from the proxy palms at the hero's draw scale.
func use_proxy_hands(scale: float) -> void:
	hands = []
	for pm in PROXY_PALMS:
		hands.append((pm - PROXY_FEET) * scale)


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


func _hand(h: int) -> Vector2:
	return _feet + Vector2(hands[h].x * _facing, hands[h].y)


func _thrust(n: int) -> void:
	var h := n % 2                         # alternate hands
	current_hand = h
	var origin := _hand(h)
	flashes.append({"pos": origin, "t": 0.0})
	var per := COUNT / THRUSTS
	for j in per:
		var i := n * per + j
		var frac := (float(j) / float(maxi(1, per - 1))) - 0.5
		var ang := deg_to_rad(SPREAD_DEG) * frac
		var dir := Vector2(cos(ang) * _facing, sin(ang))
		var target = _targets[i % _targets.size()] if not _targets.is_empty() else null
		balls.append({"pos": origin, "vel": dir * SPEED, "target": target, "t": 0.0,
			"start": origin, "frame_t": randf()})


func step(dt: float) -> void:
	if _cast_t >= 0.0:
		_cast_t += dt
		while _thrust_i < THRUSTS and _cast_t >= THRUST_TIMES[_thrust_i]:
			_thrust(_thrust_i)
			_thrust_i += 1
		if _thrust_i >= THRUSTS and _cast_t >= 0.72:
			_cast_t = -1.0
			current_hand = -1
	for b in balls.duplicate():
		b["t"] += dt
		b["frame_t"] += dt
		var tgt = b["target"]
		var aim := Vector2.ZERO
		if tgt != null and is_instance_valid(tgt):
			aim = (tgt.position + Vector2(0, -40)) - b["pos"]
		elif tgt != null:
			b["target"] = null       # target gone: carry on straight and burst
		if aim != Vector2.ZERO:
			var cur: float = b["vel"].angle()
			var rate := lerpf(TURN_START, TURN_LATE, clampf(b["t"] / TURN_RAMP, 0.0, 1.0))
			var turn := clampf(wrapf(aim.angle() - cur, -PI, PI), -rate * dt, rate * dt)
			b["vel"] = Vector2.from_angle(cur + turn) * SPEED
		b["pos"] += b["vel"] * dt
		var done := false
		if tgt != null and is_instance_valid(tgt) and aim.length() <= HIT_RADIUS:
			var first := not _hit_this_cast.has(tgt)
			_hit_this_cast[tgt] = true
			fireball_hit.emit(tgt, first)
			done = true
		elif b["target"] == null and b["pos"].distance_to(b["start"]) >= FREE_FLIGHT:
			done = true
		elif b["t"] >= LIFETIME:
			done = true
		if done:
			bursts.append({"pos": b["pos"], "t": 0.0})
			balls.erase(b)
	for f in flashes.duplicate():
		f["t"] += dt
		if f["t"] >= _duration("palm"):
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


func draw_frame_on(node: CanvasItem, k: String, at: Vector2, t: float, rot := 0.0, loop := false) -> void:
	if not tex.has(k):
		return
	var a: Dictionary = ART[k]
	var frames: int = a["frames"]
	var f := int(t * float(a["fps"]))
	f = (f % frames) if loop else mini(f, frames - 1)
	var cell: Vector2 = a["cell"]
	node.draw_set_transform(at.round(), rot, Vector2.ONE)
	node.draw_texture_rect_region(tex[k], Rect2(-a["anchor"], cell), Rect2(Vector2(cell.x * f, 0), cell))
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	for f in flashes:
		draw_frame_on(self, "palm", f["pos"], f["t"])
	for b in balls:
		draw_frame_on(self, "ball", b["pos"], b["frame_t"], b["vel"].angle(), true)
		draw_frame_on(self, "label", b["pos"], 0.0)       # upright over the core
	for x in bursts:
		draw_frame_on(self, "impact", x["pos"], x["t"])
