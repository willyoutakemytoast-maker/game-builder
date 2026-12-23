extends AnimatedSprite2D

signal summon_apex
signal sweep_started(stage_number: int)
signal sweep_active(stage_number: int, radius: float)

const HEIGHT_PX := 104.0
const TIMES := [0.0, 0.50, 0.60, 1.20]
const LINK_WINDOW := 0.38
const WALK_FPS := 7.0
const SUMMON_FPS := 15.0
const SUMMON_APEX_FRAME := 9 # 9 / 15.0 = 0.60 s
const SUMMON_APEX_TIME := float(SUMMON_APEX_FRAME) / SUMMON_FPS
const SUMMON_FRAME_COUNT := 12
const STANDING_HEIGHT := 104

@export var move_speed := Vector2(140.0, 90.0)
@export var strike_damage: Array = [1, 1, 2]
@export var strike_knockback: Array = [4.0, 4.0, 26.0]
@export var strike_stagger: Array = [0.24, 0.24, 0.40]

var stage := 0
var elapsed := 0.0
var window := 0.0
var queued := 0
var attack_was_down := false

var summon_elapsed := -1.0
var summon_apex_emitted := false
var walk_clock := 0.0

var beasts: Array[Sprite2D] = []
var clock := 0.0
var guard_delay := 0.0
var idle_hide_front_beast := false

func _init() -> void:
	sprite_frames = preload("res://Kyubi/Kyubi.tres")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -84)

func _ready() -> void:
	sprite_frames = preload("res://Kyubi/Kyubi.tres")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -84)
	animation = &"idle"
	frame = 0
	pause()
	make_beasts()
	sync_beasts()

func make_beasts() -> void:
	if not beasts.is_empty() or get_parent() == null:
		return
	var beast_tex: Texture2D = preload("res://Kyubi/Kyubi-Beasts.png")
	for i in 4:
		var fox := Sprite2D.new()
		fox.texture = beast_tex
		fox.hframes = 4
		fox.vframes = 2
		fox.centered = true
		fox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fox.show_behind_parent = false
		fox.visible = false
		get_parent().add_child(fox)
		get_parent().move_child(fox, get_index())
		beasts.append(fox)

func _exit_tree() -> void:
	for fox in beasts:
		if is_instance_valid(fox):
			fox.queue_free()
	beasts.clear()

func is_attacking() -> bool:
	return stage > 0

func is_summoning() -> bool:
	return summon_elapsed >= 0.0

func busy() -> bool:
	return stage > 0 or is_summoning()

func attack() -> void:
	if is_summoning():
		return
	if window > 0.0:
		begin(stage + 1)
	elif stage > 0:
		queued = mini(3 - stage, queued + 1)
	else:
		begin(1)

func begin(n: int) -> void:
	stage = n
	elapsed = 0.0
	window = 0.0
	animation = &"combo"
	pause()
	frame = 1
	sweep_started.emit(n)

func cancel() -> void:
	stage = 0
	elapsed = 0.0
	queued = 0
	window = 0.0
	if not is_summoning():
		animation = &"idle"
		frame = 0
		pause()

func cancel_combo() -> void:
	cancel()
	pass  # keep attack_was_down: a button still held after a cancel is not a new press

func cancel_summon() -> void:
	summon_elapsed = -1.0
	summon_apex_emitted = false
	if stage == 0:
		animation = &"idle"
		frame = 0
		pause()

func reset_state() -> void:
	cancel_combo()
	cancel_summon()
	walk_clock = 0.0
	guard_delay = 0.0
	idle_hide_front_beast = false
	animation = &"idle"
	frame = 0
	pause()
	sync_beasts()

func start_summon() -> void:
	cancel_combo()
	walk_clock = 0.0
	summon_elapsed = 0.0
	summon_apex_emitted = false
	animation = &"summon"
	pause()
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

func advance(dt: float) -> void:
	if stage == 0:
		return
	if window > 0.0:
		window -= dt
		if window <= 0.0:
			cancel()
		return
	elapsed += dt
	if elapsed >= TIMES[stage]:
		if stage == 3:
			cancel()
		elif queued > 0:
			queued -= 1
			begin(stage + 1)
		else:
			window = LINK_WINDOW
			elapsed = TIMES[stage]
	if stage > 0 and window == 0.0 and elapsed >= 0.08:
		sweep_active.emit(stage, HEIGHT_PX * stage * 0.5)

func step_combo(dt: float, down: bool, taps: int) -> void:
	if is_summoning():
		queued = 0
		attack_was_down = down
		return
	if down and not attack_was_down:
		taps = maxi(taps, 1)
	attack_was_down = down
	for _i in range(taps):
		attack()
	advance(dt)

func step_walk(dt: float, moving: bool) -> void:
	if busy():
		return
	if moving:
		walk_clock += dt
		animation = &"walk"
		frame = int(floor(walk_clock * WALK_FPS)) % 8
	else:
		walk_clock = 0.0
		animation = &"idle"
		frame = 0

func step_beasts(dt: float) -> void:
	clock += dt
	guard_delay = maxf(0.0, guard_delay - dt)
	sync_beasts()

func sync_beasts() -> void:
	if beasts.is_empty():
		make_beasts()
	if beasts.is_empty():
		return
	var count := maxi(2, stage + 1)
	for i in 4:
		var fox := beasts[i]
		if not is_instance_valid(fox):
			continue
		var show_this := (visible or idle_hide_front_beast) and i < count
		if idle_hide_front_beast and i == 0:
			show_this = false
		fox.visible = show_this
		if not fox.visible:
			continue
		var p := Vector2(-49.0, -67.0) if i == 1 else Vector2(46.0, -37.0)
		p += Vector2(3.0 * cos(clock * 4.0 + i), 4.0 * sin(clock * 5.0 + 3.0 * i))
		fox.frame = (int(clock * 8.0) + i * 2) % 4
		var left := i == 1
		fox.z_index = 0
		if stage > 0:
			var phase := elapsed / float(TIMES[stage])
			var angle := TAU * (phase * (2.0 if stage == 3 else 1.0) + float(i) / float(count))
			var radius := HEIGHT_PX * 0.5 * (stage - 1.0 + smoothstep(0.0, 0.08, elapsed))
			p = Vector2(radius * cos(angle), -48.0 + radius * 0.38 * sin(angle))
			fox.z_index = 1 if sin(angle) > 0.0 else 0
			left = sin(angle) > 0.0
			fox.frame = 6 if absf(sin(angle)) > 0.62 else 5
		elif i == 1 and guard_delay > 1.8:
			fox.frame = 5
			p = Vector2(-52.0, -50.0)
		fox.flip_h = left != flip_h
		fox.scale = scale
		fox.position = position + Vector2(-p.x if flip_h else p.x, p.y).round()

func guard_rear(enemy_side: int) -> bool:
	if guard_delay > 0.0 or busy() or enemy_side == (-1 if flip_h else 1):
		return false
	guard_delay = 2.0
	return true

func get_strike_damage(stage_number: int, fallback: int = 1) -> int:
	var idx := stage_number - 1
	if idx >= 0 and idx < strike_damage.size():
		return int(strike_damage[idx])
	return fallback

func get_strike_knockback(stage_number: int) -> float:
	var idx := stage_number - 1
	if idx >= 0 and idx < strike_knockback.size():
		return float(strike_knockback[idx])
	return 4.0

func get_strike_stagger(stage_number: int) -> float:
	var idx := stage_number - 1
	if idx >= 0 and idx < strike_stagger.size():
		return float(strike_stagger[idx])
	return 0.24

# Pose helpers for LISANDRO LEGION V2 special attack.
func apply_legion_pose(pose_frame: int, flip: bool) -> void:
	flip_h = flip
	if pose_frame <= 0:
		animation = &"idle"
		frame = 0
	else:
		animation = &"combo"
		frame = clampi(pose_frame, 0, 2)
	pause()
	sync_beasts()

func clear_legion_pose(flip: bool) -> void:
	flip_h = flip
	walk_clock = 0.0
	animation = &"idle"
	frame = 0
	pause()
	sync_beasts()
