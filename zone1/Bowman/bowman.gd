extends AnimatedSprite2D

signal dagger_fire(strike_number: int)
signal summon_apex

const DAGGER_TEXTURE := preload("res://Bowman/Bowman-Dagger.png")
# Walk: one frame per 22 px traveled (the pre-Dec 31 Credits cadence; Credits now uses 11.6).
const WALK_STRIDE := 22.0
const COMBO_FPS := 12.0
const SUMMON_FPS := 15.0
const FIRE_FRAMES := [2, 5, 9] # zero-indexed: right wing (1 dagger), left wing (1 dagger), both wings (3-dagger spread)
const LINK_WINDOW := 0.25
const SUMMON_APEX_FRAME := 9 # 9 / 15.0 = 0.60 s
const SUMMON_APEX_TIME := float(SUMMON_APEX_FRAME) / SUMMON_FPS
const SUMMON_FRAME_COUNT := 12
const STANDING_HEIGHT := 108

@export var dagger_speed := 520.0
@export var dagger_range := 420.0
@export var dagger_hit_radius := 24.0
@export var lane_tolerance := 20.0
@export var spread_lane_speed := 95.0
@export var strike_damage: Array = [1, 1, 1]
@export var strike_knockback: Array = [12.0, 14.0, 22.0]
@export var strike_stagger: Array = [0.22, 0.24, 0.30]
@export var combo_recovery := 0.08

var combo_frame := -1
var combo_next_start := 0
var combo_remaining := 0.0
var combo_queued := 0
var hold_chains := false   # demo.COMBO_HOLD_CHAINS: true lets a held button chain the combo (old feel)
var combo_was_down := false
var recovery_remaining := 0.0

var summon_elapsed := -1.0
var summon_apex_emitted := false
var walk_travel := 0.0
var holy_light_active := false

func _init() -> void:
	sprite_frames = preload("res://Bowman/Bowman.tres")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -84)

func _ready() -> void:
	sprite_frames = preload("res://Bowman/Bowman.tres")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -84)
	animation = &"idle"
	frame = 0
	pause()

func is_attacking() -> bool:
	return combo_frame >= 0

func is_in_recovery() -> bool:
	return recovery_remaining > 0.0

func is_summoning() -> bool:
	return summon_elapsed >= 0.0

func is_casting_holy_light() -> bool:
	return holy_light_active

func apply_holy_light_pose(pose_index: int, facing_flip_h: bool) -> void:
	holy_light_active = true
	# Bowman-Bible.png cells are 160x128 with foot anchor (80, 128); centered=true -> offset (0, -64).
	offset = Vector2(0, -64)
	flip_h = facing_flip_h
	animation = &"holy_light"
	frame = clampi(pose_index, 0, 5)

func clear_holy_light_pose(facing_flip_h: bool) -> void:
	holy_light_active = false
	offset = Vector2(0, -84)
	flip_h = facing_flip_h
	if not is_attacking() and not is_summoning():
		animation = &"idle"
		frame = 0

func cancel_combo() -> void:
	combo_frame = -1
	combo_next_start = 0
	combo_remaining = 0.0
	combo_queued = 0
	pass  # keep combo_was_down: a button still held after a cancel is not a new press
	recovery_remaining = 0.0
	if not is_summoning() and not is_casting_holy_light():
		animation = &"idle"
		frame = 0

func cancel_summon() -> void:
	summon_elapsed = -1.0
	summon_apex_emitted = false
	if not is_attacking() and not is_casting_holy_light():
		animation = &"idle"
		frame = 0

func reset_state() -> void:
	holy_light_active = false
	offset = Vector2(0, -84)
	cancel_combo()
	cancel_summon()
	walk_travel = 0.0
	animation = &"idle"
	frame = 0

func start_summon() -> void:
	cancel_combo()
	walk_travel = 0.0
	summon_elapsed = 0.0
	summon_apex_emitted = false
	animation = &"summon"
	frame = 0

func step_summon(dt: float) -> void:
	if summon_elapsed < 0.0:
		return
	summon_elapsed += dt
	var next_frame := int(floor(summon_elapsed * SUMMON_FPS + 0.000001))
	if not summon_apex_emitted and (summon_elapsed + 0.000001 >= SUMMON_APEX_TIME or next_frame >= SUMMON_APEX_FRAME):
		summon_apex_emitted = true
		animation = &"summon"
		frame = mini(next_frame, SUMMON_FRAME_COUNT - 1)
		summon_apex.emit()
	if next_frame >= SUMMON_FRAME_COUNT:
		summon_elapsed = -1.0
		summon_apex_emitted = false
		animation = &"idle"
		frame = 0
		return
	animation = &"summon"
	frame = next_frame

func step_combo(dt: float, down: bool, taps: int) -> void:
	if is_summoning() or is_casting_holy_light():
		combo_queued = 0
		combo_was_down = down   # remember the held button through the summon
		return
	if down and not combo_was_down:
		taps = maxi(taps, 1)
	combo_was_down = down
	combo_queued = mini(combo_queued + taps, 3)

	if recovery_remaining > 0.0:
		recovery_remaining = maxf(0.0, recovery_remaining - dt)
		if recovery_remaining > 0.0:
			return

	combo_remaining -= dt
	if combo_frame < 0:
		if combo_remaining <= 0.0:
			combo_next_start = 0
		if combo_queued == 0 and not (hold_chains and down):   # each hit needs its own press unless hold_chains
			return
		combo_frame = combo_next_start
		combo_queued = maxi(0, combo_queued - 1)
		combo_remaining = 1.0 / COMBO_FPS
		animation = &"combo"
		frame = combo_frame
		return

	while combo_remaining <= 0.000001:
		combo_frame += 1
		if combo_frame == 4 or combo_frame == 7:
			combo_next_start = combo_frame
			if combo_queued == 0 and not (hold_chains and down):   # each hit needs its own press unless hold_chains
				combo_frame = -1
				combo_remaining = LINK_WINDOW
				animation = &"idle"
				frame = 0
				return
			combo_queued = maxi(0, combo_queued - 1)
		elif combo_frame >= 12:
			combo_next_start = 0
			combo_frame = -1
			combo_remaining = 0.0
			recovery_remaining = maxf(0.0, combo_recovery)
			animation = &"idle"
			frame = 0
			return
		combo_remaining += 1.0 / COMBO_FPS
		animation = &"combo"
		frame = combo_frame
		var fire_idx := FIRE_FRAMES.find(combo_frame)
		if fire_idx >= 0:
			dagger_fire.emit(fire_idx + 1)

func step_walk(_dt: float, moving: bool, distance: float = 0.0) -> void:
	if is_summoning() or is_attacking() or is_casting_holy_light():
		# Movement is locked during attacks/summons, so restart the stride like Enter2Credits does when stopped.
		walk_travel = 0.0
		return
	if moving:
		walk_travel += distance
		animation = &"walk"
		frame = int(walk_travel / WALK_STRIDE) % 8
	else:
		walk_travel = 0.0
		animation = &"idle"
		frame = 0

func get_strike_damage(strike_number: int, fallback: int = 1) -> int:
	var idx := strike_number - 1
	if idx >= 0 and idx < strike_damage.size():
		return strike_damage[idx]
	return fallback

func get_strike_knockback(strike_number: int) -> float:
	var idx := strike_number - 1
	if idx >= 0 and idx < strike_knockback.size():
		return strike_knockback[idx]
	return 14.0

func get_strike_stagger(strike_number: int) -> float:
	var idx := strike_number - 1
	if idx >= 0 and idx < strike_stagger.size():
		return strike_stagger[idx]
	return 0.24

func build_volley(strike_number: int, origin: Vector2, facing: int, depth_s: float) -> Array[Dictionary]:
	var volley: Array[Dictionary] = []
	var dir := -1 if facing < 0 else 1
	var dmg := get_strike_damage(strike_number, 1)
	var kb := get_strike_knockback(strike_number)
	var stag := get_strike_stagger(strike_number)
	if strike_number == 1:
		# Hit 1: right wing sweeps forward to launch 1 feather dagger
		volley.append({
			"pos": origin + Vector2(dir * 34.0 * depth_s, 0.0),
			"vel": Vector2(dir * dagger_speed, 0.0),
			"facing": dir,
			"visual_y": -56.0,
			"damage": dmg,
			"knockback": kb,
			"stagger": stag,
			"max_range": dagger_range,
			"hit_radius": dagger_hit_radius,
			"lane_tolerance": lane_tolerance,
			"wing": "right",
		})
	elif strike_number == 2:
		# Hit 2: left wing sweeps forward to launch 1 feather dagger
		volley.append({
			"pos": origin + Vector2(dir * 36.0 * depth_s, 0.0),
			"vel": Vector2(dir * dagger_speed, 0.0),
			"facing": dir,
			"visual_y": -48.0,
			"damage": dmg,
			"knockback": kb,
			"stagger": stag,
			"max_range": dagger_range,
			"hit_radius": dagger_hit_radius,
			"lane_tolerance": lane_tolerance,
			"wing": "left",
		})
	else:
		# Hit 3: both wings thrust forward to launch a 3-dagger spread
		var spread_specs := [
			[0.0, 1.0, -52.0, "center"],
			[-spread_lane_speed, 0.96, -60.0, "upper"],
			[spread_lane_speed, 0.96, -44.0, "lower"],
		]
		for spec in spread_specs:
			volley.append({
				"pos": origin + Vector2(dir * 38.0 * depth_s, 0.0),
				"vel": Vector2(dir * dagger_speed * float(spec[1]), float(spec[0])),
				"facing": dir,
				"visual_y": float(spec[2]),
				"damage": dmg,
				"knockback": kb,
				"stagger": stag,
				"max_range": dagger_range,
				"hit_radius": dagger_hit_radius,
				"lane_tolerance": lane_tolerance,
				"wing": String(spec[3]),
			})
	return volley
