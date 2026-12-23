extends "res://thug.gd"
# Rivals (Rivals-Reactions kit): Knife, Blocker, Acrobat, Charger and Bottle.
# A thug in every other way - reactions, burns, freezes, shocks, supports, the
# heroes' reach rule and drops all work unchanged - with its own approach and
# a telegraphed special attack in place of the thug punch:
#   knife    keeps far, warns along the lane (0.78 s), throws a knife down it
#   blocker  walks in close, guards frontal hits (demo.rival_blocks), punches
#   acrobat  keeps mid range, marks your spot (0.62 s), leaps onto it
#   charger  keeps far, warns along the lane (0.85 s), rushes to the wall,
#            then stands winded - the punish window
#   bottle   keeps far, marks your spot (0.75 s), lobs a bottle that leaves a
#            fire patch for 1.6 s
# Attacks are rationed by the host (attack turns): demo.rival_can_start.
# Numbers follow the kit's Street Trials (street.gd) and are tunable here.

const KIND := {
	"knife":   {"standoff": 295.0, "range": 900.0, "warn": 0.78},
	"blocker": {"standoff": 52.0,  "range": 62.0,  "warn": 0.48},
	"acrobat": {"standoff": 173.0, "range": 200.0, "warn": 0.62},
	"charger": {"standoff": 285.0, "range": 900.0, "warn": 0.85},
	"bottle":  {"standoff": 260.0, "range": 900.0, "warn": 0.75},
}
const COOLDOWN := 1.5
const LANE_ALIGN := 10.0
const KNIFE_SPEED := 550.0
const KNIFE_HIT := Vector2(20.0, 20.0)
const BLOCKER_REACH := 75.0
const BLOCKER_ACTIVE := 0.24
const LEAP_TIME := 0.52
const LEAP_PEAK := 64.0
const LEAP_HIT := 54.0
const RUSH_SPEED := 530.0
const RUSH_HIT := Vector2(40.0, 23.0)
const WINDED := 0.8
const LOB_TIME := 0.72
const FIRE_TIME := 1.6
const FIRE_HALF := Vector2(59.0, 21.0)
const STREET_Y := Vector2(385.0, 512.0)
const GROUND_FIRE := preload("res://props/ground_fire.png")
const GROUND_FIRE_FRAME := Vector2(99.0, 59.0)
const GROUND_FIRE_SCALE := 0.8      # same pixel scale as the brazier (prop ART_SCALE)
const GROUND_FIRE_FPS := 12.0

var rival := "knife"
var host: Node = null
var home := 0                    # spacing among waiting rivals
var r_mode := "wait"             # wait, warn, attack, winded
var r_time := 0.0
var r_cd := 0.0
var r_dir := -1
var r_target := Vector2.ZERO
var r_from := Vector2.ZERO
var r_hit := false
var r_lift := 0.0
var r_clock := 0.0
var block_flash := 0.0
# Hazards outlive the throw: they keep going if the thrower is hit, and vanish
# when the thrower is defeated (clear_hazards).
var knife_on := false
var knife_pos := Vector2.ZERO
var knife_dir := 1
var bottle_on := false
var bottle_t := 0.0
var bottle_pos := Vector2.ZERO
var fire_on := false
var fire_t := 0.0
var fire_at := Vector2.ZERO
var _fx: Node2D


func _ready() -> void:
	_fx = Node2D.new()
	_fx.top_level = true
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.draw.connect(_draw_fx)
	add_child(_fx)


func configure_rival(id: String, slot: int) -> void:
	rival = id
	home = slot
	r_cd = 0.48 * float(slot)


func spec() -> Dictionary:
	return KIND[rival]


# Busy with a turn: warning, attacking, or a hazard of its own still live.
func rival_is_active() -> bool:
	return r_mode == "warn" or r_mode == "attack" or knife_on or bottle_on or fire_on


# The Blocker's guard is up while he is on his feet and not mid-swing.
func guard_up() -> bool:
	return rival == "blocker" and guard_broken <= 0.0 and (r_mode == "wait" or r_mode == "warn") and not _status_busy()


# Guard break: three blocked hits in a row (each within GUARD_CHAIN of the last)
# knock the Blocker's guard open. He reels, and stays open for GUARD_BREAK.
const GUARD_HITS := 3
const GUARD_CHAIN := 1.2
const GUARD_BREAK := 1.3
var guard_broken := 0.0
var guard_break_flash := 0.0
var _blocks := 0
var _last_block := -99.0


# Called by demo when this hit was blocked. Returns true if it broke the guard.
func register_block() -> bool:
	if r_clock - _last_block < 0.08:
		return false   # same swing reported twice
	if r_clock - _last_block > GUARD_CHAIN:
		_blocks = 0
	_last_block = r_clock
	_blocks += 1
	if _blocks < GUARD_HITS:
		return false
	_blocks = 0
	guard_broken = GUARD_BREAK
	guard_break_flash = 0.3
	r_cd = maxf(r_cd, GUARD_BREAK)
	if r_mode == "warn":
		_recover()
	stagger(0.5, true)
	return true


func facing_dir() -> int:
	return 1 if flip_h else -1


func show_block() -> void:
	block_flash = 0.16


func clear_hazards() -> void:
	knife_on = false
	bottle_on = false
	fire_on = false
	if is_instance_valid(_fx):
		_fx.queue_redraw()


func _status_busy() -> bool:
	return is_shocked() or is_frozen() or is_rift_held() or is_legion_grabbed() \
		or (reaction != null and reaction.is_active()) or recovery_delay > 0.0 or stunned > 0.0 or down


func _set_pose(idx: int) -> void:
	texture = punch_sheet
	_use_layout(lay_punch)
	frame = clampi(idx, 0, 3)
	_sync_archetype_material()


func advance(dt: float, player: Vector2, goal: Vector2, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> bool:
	r_clock += dt
	r_cd -= dt
	block_flash = maxf(0.0, block_flash - dt)
	guard_broken = maxf(0.0, guard_broken - dt)
	guard_break_flash = maxf(0.0, guard_break_flash - dt)
	var hazard_hit := _step_hazards(dt, player, wall_bounds)
	if _status_busy():
		# Hit, knocked down, frozen, shocked or grabbed: the body attack stops
		# (a knife or fire already out keeps going).
		if r_mode == "warn" or r_mode == "attack" or r_mode == "winded":
			_recover()
		r_lift = 0.0
		var landed_base: bool = super.advance(dt, player, goal, wall_bounds, clamp_x)
		_fx.queue_redraw()
		return landed_base or hazard_hit
	modulate = Color("ffb347") if guard_break_flash > 0.0 else (Color("70caff") if block_flash > 0.0 else base_tint)
	if not get_meta("entered", true):
		# Walk in to a point inside the walls (an approach spot beside a player
		# at the wall can sit outside them, and a rival only fights once in).
		var inside := goal
		if wall_bounds.x > -1e8:
			inside.x = clampf(goal.x, wall_bounds.x + 16.0, wall_bounds.y - 16.0)
		walk_to(inside, dt)
		_fx.queue_redraw()
		return hazard_hit
	var hit := false
	match r_mode:
		"wait": _wait(dt, player, wall_bounds)
		"warn": _warn(dt, player)
		"attack": hit = _attack(dt, player, wall_bounds)
		"winded":
			_set_pose(0)
			r_time -= dt
			if r_time <= 0.0:
				_recover()
	offset = lay_punch[2] - Vector2(0, r_lift / maxf(0.1, absf(scale.y))) if texture == punch_sheet else offset
	_fx.queue_redraw()
	return hit or hazard_hit


func _wait(dt: float, player: Vector2, bounds: Vector2) -> void:
	var gap := player - position
	var side := 1 if gap.x >= 0.0 else -1
	var can_go: bool = r_cd <= 0.0 and host != null and host.has_method("rival_can_start") and host.rival_can_start(self)
	# The Blocker keeps facing his way, so you can cross behind his guard.
	if rival != "blocker" or absf(gap.x) > 150.0 or (can_go and r_cd < -2.0):
		flip_h = side > 0
	var target := player - Vector2(side * float(spec()["standoff"]), 0.0)
	if not can_go:
		target = player + Vector2(-side * (160.0 + 38.0 * home), 60.0 * sin(r_clock * 2.0 + home * 2.0))
	target = Vector2(clampf(target.x, bounds.x, bounds.y), clampf(target.y, STREET_Y.x, STREET_Y.y))
	var facing_ok := rival != "blocker" or (side > 0) == flip_h
	if can_go and absf(gap.y) < LANE_ALIGN and absf(gap.x) < float(spec()["range"]) and facing_ok:
		r_mode = "warn"
		r_time = float(spec()["warn"])
		r_target = player
		r_dir = side
		flip_h = side > 0
		r_from = position
		r_hit = false
		if host.has_method("rival_started"):
			host.rival_started(self)
		_set_pose(1)
	elif target.distance_to(position) > 3.0:
		var keep := walk_speed
		walk_speed = 104.0 if can_go else 52.0
		walk_to(target, dt)
		walk_speed = keep
	else:
		_set_pose(0)


func _warn(dt: float, player: Vector2) -> void:
	_set_pose(1)
	r_time -= dt
	if r_time <= 0.0:
		r_mode = "attack"
		r_time = 0.0
		match rival:
			"knife":
				knife_on = true
				knife_dir = r_dir
				knife_pos = position + Vector2(61.0 * r_dir, 0.0)
			"bottle":
				bottle_on = true
				bottle_t = 0.0
				bottle_pos = position


func _attack(dt: float, player: Vector2, bounds: Vector2) -> bool:
	r_time += dt
	var gap := player - position
	var hit := false
	match rival:
		"knife", "bottle":
			_set_pose(2 if r_time < 0.3 else 3)
			if r_time >= 0.36:
				_recover()
		"blocker":
			_set_pose(2)
			var fwd := gap.x * r_dir
			if not r_hit and absf(gap.y) < 22.0 and fwd >= 0.0 and fwd < BLOCKER_REACH:
				r_hit = true
				hit = true
				last_contact = "blocker"
			if r_time > BLOCKER_ACTIVE:
				_recover()
		"acrobat":
			_set_pose(2)
			var f := minf(1.0, r_time / LEAP_TIME)
			position = r_from.lerp(r_target, f)
			r_lift = sin(PI * f) * LEAP_PEAK
			if not r_hit and f > 0.56 and position.distance_to(player) < LEAP_HIT:
				r_hit = true
				hit = true
				last_contact = "acrobat"
			if f >= 1.0:
				r_lift = 0.0
				_recover()
		"charger":
			_set_pose(2)
			position.x += r_dir * RUSH_SPEED * dt
			gap = player - position
			if not r_hit and absf(gap.y) < RUSH_HIT.y and absf(gap.x) < RUSH_HIT.x:
				r_hit = true
				hit = true
				last_contact = "charger"
			if position.x <= bounds.x or position.x >= bounds.y:
				position.x = clampf(position.x, bounds.x, bounds.y)
				r_mode = "winded"          # stands winded: punish window
				r_time = WINDED
	return hit


func _recover() -> void:
	r_mode = "wait"
	r_cd = COOLDOWN
	r_time = 0.0
	r_lift = 0.0
	r_hit = false


func _step_hazards(dt: float, player: Vector2, bounds: Vector2) -> bool:
	var hit := false
	if knife_on:
		knife_pos.x += knife_dir * KNIFE_SPEED * dt
		if absf(knife_pos.x - player.x) < KNIFE_HIT.x + dt * 275.0 and absf(knife_pos.y - player.y) < KNIFE_HIT.y:
			hit = true
			last_contact = "knife"
			knife_on = false
		elif knife_pos.x < bounds.x - 480.0 or knife_pos.x > bounds.y + 480.0:
			knife_on = false
	if bottle_on:
		bottle_t += dt
		var f := minf(1.0, bottle_t / LOB_TIME)
		if f >= 1.0:
			bottle_on = false
			fire_on = true
			fire_t = FIRE_TIME
			fire_at = r_target
	if fire_on:
		fire_t -= dt
		if absf(player.x - fire_at.x) < FIRE_HALF.x and absf(player.y - fire_at.y) < FIRE_HALF.y:
			hit = true             # the host's hurt grace spaces the damage out
			last_contact = "fire"
		if fire_t <= 0.0:
			fire_on = false
	return hit


# Telegraphs and hazards, drawn in world space.
func _draw_fx() -> void:
	var sc := absf(scale.y) if scale.y != 0.0 else 1.0
	if r_mode == "warn":
		if rival == "knife" or rival == "charger":
			var end_x := position.x + float(r_dir) * 1400.0
			_fx.draw_line(position, Vector2(end_x, position.y), Color(1.0, 0.31, 0.19, 0.36), 16.0 * sc)
		elif rival == "acrobat" or rival == "bottle":
			_fx.draw_set_transform(r_target, 0.0, Vector2(1.0, 0.32))
			_fx.draw_arc(Vector2.ZERO, 58.0 * sc, 0.0, TAU, 36, Color("ffb63b"), 3.0)
			_fx.draw_set_transform(Vector2.ZERO)
		_fx.draw_string(ThemeDB.fallback_font, position - Vector2(4.0, 112.0 * sc), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("ffda56"))
	if bottle_on:
		var f := minf(1.0, bottle_t / LOB_TIME)
		_fx.draw_set_transform(r_target, 0.0, Vector2(1.0, 0.32))
		_fx.draw_arc(Vector2.ZERO, 58.0 * sc, 0.0, TAU, 36, Color("ffb63b"), 3.0)
		_fx.draw_set_transform(Vector2.ZERO)
		var b := r_from.lerp(r_target, f) - Vector2(0.0, (72.0 * (1.0 - f) + 110.0 * sin(PI * f)) * sc)
		_fx.draw_line(b, b + Vector2(13.0, -16.0) * sc, Color("160e22"), 7.0 * sc)
		_fx.draw_line(b, b + Vector2(13.0, -16.0) * sc, Color("59cb8c"), 4.0 * sc)
	if knife_on:
		var q := knife_pos - Vector2(0.0, 66.0 * sc)
		_fx.draw_line(q, q + Vector2(knife_dir * 20.0 * sc, 0.0), Color.WHITE, 3.0)
		_fx.draw_line(q, q - Vector2(knife_dir * 8.0 * sc, 0.0), Color("a66f45"), 4.0)
	if fire_on:
		# The brazier's own flames (props/ground_fire.png, cut from its fire
		# loop): two copies at the brazier's pixel scale, one mirrored and a
		# frame out of step, covering the patch. They rise in as the bottle
		# smashes and die down over the last 0.3 s.
		var age := FIRE_TIME - fire_t
		var grow := clampf(age / 0.15, 0.35, 1.0) * clampf(fire_t / 0.3, 0.0, 1.0)
		var px := GROUND_FIRE_SCALE * sc
		var fw := GROUND_FIRE_FRAME.x * px
		var fh := GROUND_FIRE_FRAME.y * px * grow
		var f := int(r_clock * GROUND_FIRE_FPS) % 4
		for side in [-1, 1]:
			var ff: int = (f + (2 if side > 0 else 0)) % 4
			var src := Rect2(Vector2(ff * GROUND_FIRE_FRAME.x, 0.0), GROUND_FIRE_FRAME)
			var cx: float = fire_at.x + float(side) * fw * 0.24
			var dst := Rect2(Vector2(cx - fw * 0.5, fire_at.y + 3.0 * sc - fh), Vector2(fw, fh))
			if side > 0:
				_fx.draw_set_transform(Vector2(2.0 * cx, 0.0), 0.0, Vector2(-1.0, 1.0))   # mirror about cx
			_fx.draw_texture_rect_region(GROUND_FIRE, dst, src, Color(1, 1, 1, clampf(fire_t / 0.3, 0.0, 1.0)))
			_fx.draw_set_transform(Vector2.ZERO)
