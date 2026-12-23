extends AnimatedSprite2D

signal whip_hit(number: int)
signal summon_apex

const WALK_FPS := 7.0
const COMBO_FPS := 15.0
const SUMMON_FPS := 15.0
const COMBO_FRAME_COUNT := 16
const DAMAGE_FRAMES := [3, 6, 13] # zero-indexed: 1st horizontal swipe, 2nd reverse horizontal swipe, 3rd overhead downward slam
const LINK_BREAK_FRAMES := [5, 9] # natural chain pause boundaries between strike 1->2 and strike 2->3
const LINK_WINDOW := 0.25
const SUMMON_APEX_FRAME := 9 # 9 / 15.0 = 0.60 s
const SUMMON_APEX_TIME := float(SUMMON_APEX_FRAME) / SUMMON_FPS
const SUMMON_FRAME_COUNT := 12
const STANDING_HEIGHT := 95

@export var move_speed := Vector2(140.0, 90.0)
@export var whip_reach := 134.0
@export var lane_tolerance := 22.0
@export var strike_damage: Array = [1, 1, 2]
@export var strike_knockback: Array = [16.0, 20.0, 56.0]
@export var strike_stagger: Array = [0.24, 0.24, 0.40]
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
var walk_clock := 0.0
var null_rift_active := false

func _init() -> void:
	sprite_frames = preload("res://EVa/EVa.tres")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -84)

func _ready() -> void:
	sprite_frames = preload("res://EVa/EVa.tres")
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

func busy() -> bool:
	return is_attacking() or is_summoning() or null_rift_active

func is_casting_null_rift() -> bool:
	return null_rift_active

# EVa-Rift.png: three 128 x 112 cells, pivot (64, 112); centered -> offset (0, -56).
func apply_null_rift_pose(pose_index: int, facing_flip_h: bool) -> void:
	null_rift_active = true
	offset = Vector2(0, -56)
	flip_h = facing_flip_h
	animation = &"null_rift"
	frame = clampi(pose_index, 0, 2)

func clear_null_rift_pose(facing_flip_h: bool) -> void:
	null_rift_active = false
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
	if not is_summoning() and not null_rift_active:
		animation = &"idle"
		frame = 0

func cancel_summon() -> void:
	summon_elapsed = -1.0
	summon_apex_emitted = false
	if not is_attacking() and not null_rift_active:
		animation = &"idle"
		frame = 0

func reset_state() -> void:
	null_rift_active = false
	offset = Vector2(0, -84)
	cancel_combo()
	cancel_summon()
	walk_clock = 0.0
	animation = &"idle"
	frame = 0

func start_summon() -> void:
	cancel_combo()
	walk_clock = 0.0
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
	if is_summoning() or null_rift_active:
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
		if LINK_BREAK_FRAMES.has(combo_frame):
			combo_next_start = combo_frame
			if combo_queued == 0 and not (hold_chains and down):   # each hit needs its own press unless hold_chains
				combo_frame = -1
				combo_remaining = LINK_WINDOW
				animation = &"idle"
				frame = 0
				return
			combo_queued = maxi(0, combo_queued - 1)
		elif combo_frame >= COMBO_FRAME_COUNT:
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
		var hit_idx := DAMAGE_FRAMES.find(combo_frame)
		if hit_idx >= 0:
			whip_hit.emit(hit_idx + 1)

func step_walk(dt: float, moving: bool) -> void:
	if is_summoning() or is_attacking() or null_rift_active:
		return
	if moving:
		walk_clock += dt
		animation = &"walk"
		frame = int(floor(walk_clock * WALK_FPS)) % 8
	else:
		walk_clock = 0.0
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
	return 16.0

func get_strike_stagger(strike_number: int) -> float:
	var idx := strike_number - 1
	if idx >= 0 and idx < strike_stagger.size():
		return strike_stagger[idx]
	return 0.24

func targets_in_reach(enemies: Array) -> Array[Node2D]:
	var targets: Array[Node2D] = []
	var ref_node: Node2D = get_parent() as Node2D if get_parent() is Node2D else self
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy is Node2D:
			continue
		var delta_pos := ref_node.to_local(enemy.global_position)
		var forward := delta_pos.x * (-1.0 if flip_h else 1.0)
		if forward >= 0.0 and forward <= whip_reach and absf(delta_pos.y) <= lane_tolerance:
			if not targets.has(enemy):
				targets.append(enemy)
	return targets
