extends Node2D

var follow_step := 2240.0
var feet := Vector2(152,397)
var hero := Sprite2D.new()
var actor := Node2D.new()

# Four waves along zone 1. camera is the locked left edge.
# Each thug is [x, y, life, tough].
# lanes: 0 is back by the shops, 1 is the middle, 2 is the front by the curb.
var waves := [
	{"trigger": 360.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0, "pattern": "wave1",
		"thugs": [[620.0, 0, 3, false], [740.0, 2, 3, false], [860.0, 1, 3, false]]},
	{"trigger": 980.0, "camera": 420.0, "min_x": 474.0, "max_x": 1320.0, "pattern": "wave2",
		"thugs": [[1080.0, 0, 3, false], [1240.0, 2, 3, false]]},
	{"trigger": 1450.0, "camera": 860.0, "min_x": 914.0, "max_x": 1760.0, "pattern": "wave2",
		"thugs": [[1520.0, 0, 3, false], [1630.0, 2, 6, true], [1740.0, 1, 3, false]]},
	{"trigger": 1880.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2186.0, "pattern": "final",
		"thugs": [[1960.0, 0, 3, false], [2040.0, 2, 6, true], [2110.0, 1, 3, false], [2170.0, 2, 3, false]]},
]
var wave_kills := 0
var behind_spawned := false
var sides_spawned := false
var specials_spawned := false
var next_lane := 0
var wave_index := 0
var wave_active := false

func _ready() -> void:
	$Actors.add_child(actor)
	var shadow := Polygon2D.new()
	for i in 24:
		shadow.polygon = shadow.polygon + PackedVector2Array([Vector2.from_angle(TAU*i/24)*Vector2(38,6)])
	shadow.color = Color(0.025,0.02,0.08,0.58)
	actor.add_child(shadow)
	hero.texture = preload("street/panda.png")
	hero.position.y = -52
	actor.add_child(hero)
	_build_yoyo()
	combo_label = Label.new()
	combo_label.offset_left = 300.0
	combo_label.offset_right = 600.0
	combo_label.offset_top = 10.0
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$HUD.add_child(combo_label)
	refresh()

func _process(delta: float) -> void:
	follow_step = 380 * delta
	var move := read_move()
	if move.x != 0:
		hero.flip_h = move.x < 0
	feet += move * Vector2(260,145) * delta
	if reset_pressed():
		reset_zone()
	refresh()

	fight(delta, attack_pressed())

# --- Input: keyboard (WASD / arrows, J / Space, R) and any connected pad
# (left stick with a radial dead zone, D-pad, south face button A / Cross, Start).
static func apply_dead_zone(v: Vector2, dead_zone: float) -> Vector2:
	var length := v.length()
	if length <= dead_zone:
		return Vector2.ZERO
	return v / length * minf((length - dead_zone) / (1.0 - dead_zone), 1.0)

func read_move() -> Vector2:
	var move := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	for pad in Input.get_connected_joypads():
		move += apply_dead_zone(Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)), STICK_DEAD_ZONE)
		move += Vector2(
			int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT)),
			int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP)))
	return move.limit_length()

func attack_pressed() -> bool:
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J):
		return true
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_A):
			return true
	return false

func reset_pressed() -> bool:
	if Input.is_key_pressed(KEY_R):
		return true
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_START):
			return true
	return false

# Full restart used by R / Start and by zero health.
func reset_zone() -> void:
	reset_wave()
	feet = Vector2(152,397)
	hero.flip_h = false
	place_yoyo()

func refresh() -> void:
	if wave_active and enemies.is_empty():
		wave_active = false
		wave_index += 1
	if not wave_active and wave_index < waves.size() and feet.x >= waves[wave_index].trigger:
		start_wave()
	if wave_active:
		var wave: Dictionary = waves[wave_index]
		feet.x = clampf(feet.x, wave.min_x, wave.max_x)
	feet.x = clampf(feet.x,54,2186)
	feet.y = clampf(feet.y,373,520)
	actor.position = feet.round()
	var left := clampf(actor.position.x-410,0,1280)
	if wave_active:
		left = waves[wave_index].camera
	if feet.x == 152 and wave_index == 0 and not wave_active:
		left = 0
	else:
		left = move_toward($Camera.position.x-480,left,ceilf(follow_step))
	$Camera.position.x = left+480
	$Street.set_view(left)
	place_yoyo()
	if wave_active:
		$HUD/Status.text = "HP %d    /    WAVE %d    /    THUGS %d     •     J  YO-YO" % [hp, wave_index+1, enemies.size()]
	elif wave_index >= waves.size():
		$HUD/Status.text = "CLEAR   /   ZONE 02   >"
		if feet.x >= 2180 and not reached:
			reached = true
			zone_two_requested.emit()
	else:
		$HUD/Status.text = "MOVE   WASD   /   ARROWS                >"

signal zone_two_requested
var enemies: Array[Sprite2D] = []
var reached := false
var hp := 6
var cooldown := 0.0
var hurt := 0.0
var yoyo_string: Line2D
var yoyo_disc: Polygon2D
var combo_label: Label

# --- Yo-yo combo tuning. Index 1..3 is the combo stage; index 0 is unused.
const SWING_TIME := 0.29      # stages 1 and 2 (the original swing length)
const FINISH_TIME := 0.36     # stage 3 finisher winds out a little longer
const PEAK_AT := 0.17         # cooldown value at which the yo-yo is fully out
const CHAIN_WINDOW := 0.85    # chain expires this long after the last connected hit (< 1 s)
const BUFFER_TIME := 0.3      # a tap during a swing is remembered this long
const KNOCKBACK := [0.0, 16.0, 16.0, 46.0]   # px pushed in the throw direction
const KNOCK_TIME := [0.0, 0.14, 0.14, 0.22]  # knockback is spread over this time
const HITSTUN := [0.0, 0.36, 0.36, 0.6]
const FLINCH_TIME := [0.0, 0.3, 0.3, 0.5]
const FLASH_COLOR := [Color.WHITE, Color.ORANGE_RED, Color(1.0, 0.35, 0.6), Color(1.0, 0.95, 0.3)]
const YOYO_COLOR := [Color(0.1, 0.08, 0.12), Color(0.1, 0.08, 0.12), Color(0.12, 0.2, 0.55), Color(1.0, 0.8, 0.2)]
const HURT_TIME := 0.88       # total invulnerability after the player is hit
const STAGGER_TIME := 0.24    # first part of HURT_TIME: recoil, no attacking
const STICK_DEAD_ZONE := 0.25

# combo_step: 0 idle, 1..3 = stage of the last connected strike. Misses never raise it.
var combo_step := 0
var combo_timer := 0.0
var swing_stage := 0          # stage of the swing in flight, 0 when none
var swing_len := SWING_TIME
var swing_id := 0
var swing_hits := 0
var swing_open := false       # the swing can still connect (yo-yo travelling out)
var attack_held := false
var attack_buffer := 0.0
var hurt_dir := 0.0

func _build_yoyo() -> void:
	yoyo_string = Line2D.new()
	yoyo_string.width = 2.0
	yoyo_string.default_color = Color(0.96, 0.91, 0.82)
	yoyo_string.z_index = 8
	actor.add_child(yoyo_string)
	yoyo_disc = Polygon2D.new()
	var points := PackedVector2Array()
	for i in 12:
		points.append(Vector2.from_angle(TAU * float(i) / 12.0) * 6.0)
	yoyo_disc.polygon = points
	yoyo_disc.color = Color(0.1, 0.08, 0.12)
	yoyo_disc.z_index = 9
	actor.add_child(yoyo_disc)

func yoyo_reach() -> float:
	if cooldown > PEAK_AT:
		return lerpf(24.0, 92.0, clampf((swing_len - cooldown) / (swing_len - PEAK_AT), 0.0, 1.0))
	if cooldown > 0.0:
		return lerpf(92.0, 24.0, clampf((PEAK_AT - cooldown) / PEAK_AT, 0.0, 1.0))
	return 24.0

func hand_point() -> Vector2:
	var facing := -1.0 if hero.flip_h else 1.0
	# panda.png fist is left of the sprite center, about (22, 64) in the 108px image.
	# flip_h mirrors that fist, so multiply x by facing.
	return hero.position + Vector2(-32.0 * facing, 10.0)

func place_yoyo() -> void:
	if yoyo_disc == null:
		return
	var facing := -1.0 if hero.flip_h else 1.0
	var hand := hand_point()
	var thrown := clampf((yoyo_reach() - 24.0) / 68.0, 0.0, 1.0)
	var tip := hand + Vector2(facing * 84.0 * thrown, 0.0)
	yoyo_string.points = PackedVector2Array([hand, tip])
	yoyo_disc.position = tip
	var stage := swing_stage if cooldown > 0.0 else 0
	yoyo_disc.color = YOYO_COLOR[stage]
	yoyo_disc.scale = Vector2.ONE * (1.6 if stage == 3 else 1.0)
	yoyo_string.width = 3.0 if stage == 3 else 2.0

func reset_wave() -> void:
	for e in enemies:
		e.queue_free()
	enemies.clear()
	wave_index = 0
	wave_active = false
	wave_kills = 0
	behind_spawned = false
	sides_spawned = false
	specials_spawned = false
	next_lane = 0
	reached = false
	hp = 6
	cooldown = 0
	hurt = 0
	combo_step = 0
	combo_timer = 0.0
	swing_stage = 0
	swing_len = SWING_TIME
	swing_id = 0
	swing_hits = 0
	swing_open = false
	attack_held = false
	attack_buffer = 0.0
	hurt_dir = 0.0
	hero.position = Vector2(0, -52)
	hero.rotation = 0.0
	hero.modulate = Color.WHITE
	place_yoyo()
	update_combo_hud()

func lane_y(_x: float, lane: int) -> float:
	# Same three lanes across the zone, including the left stretch.
	return lerpf(384.0, 510.0, float(lane) / 2.0)

func take_lane() -> int:
	var lane := next_lane
	next_lane = (next_lane + 1) % 3
	return lane

func offscreen_x(from_left: bool, slot: int) -> float:
	var left: float = waves[wave_index].camera
	if from_left:
		return left - 80.0 - slot * 54.0
	return left + 960.0 + 80.0 + slot * 54.0

func add_thug(x: float, lane: int, life: int, tough: bool) -> void:
	var e := Sprite2D.new()
	e.texture = preload("street/thug.png")
	e.offset.y = -49
	e.position = Vector2(x, lane_y(x, lane))
	e.set_meta("life", life)
	e.set_meta("delay", 0.0)
	e.set_meta("tough", tough)
	e.set_meta("lane", lane)
	e.set_meta("hit_swing", -1)
	e.set_meta("kb", 0.0)
	e.set_meta("kb_rate", 0.0)
	e.set_meta("kb_dir", 0.0)
	e.set_meta("flinch", 0.0)
	e.set_meta("flinch_max", 1.0)
	e.set_meta("hit_stage", 0)
	var base := Color(1.0, 0.55, 0.42) if tough else Color.WHITE
	e.set_meta("base", base)
	e.modulate = base
	$Actors.add_child(e)
	enemies.append(e)

func start_wave() -> void:
	wave_active = true
	wave_kills = 0
	behind_spawned = false
	sides_spawned = false
	specials_spawned = false
	next_lane = 0
	var wave: Dictionary = waves[wave_index]
	var slot := 0
	for spec in wave.thugs:
		add_thug(offscreen_x(false, slot), take_lane(), spec[2], spec[3])
		slot += 1

func spawn_behind() -> void:
	behind_spawned = true
	var facing := -1 if hero.flip_h else 1
	var from_left := facing > 0
	for i in 3:
		add_thug(offscreen_x(from_left, i), take_lane(), 3, false)

func spawn_both_sides() -> void:
	sides_spawned = true
	add_thug(offscreen_x(true, 0), take_lane(), 3, false)
	add_thug(offscreen_x(true, 1), take_lane(), 3, false)
	add_thug(offscreen_x(false, 0), take_lane(), 3, false)

func spawn_specials() -> void:
	specials_spawned = true
	var lanes := [0, 1, 2]
	lanes.shuffle()
	for i in 3:
		var from_left := i == 0
		add_thug(offscreen_x(from_left, i), lanes[i], 6, true)

func note_kill(tough: bool) -> void:
	wave_kills += 1
	var pattern: String = waves[wave_index].pattern
	if pattern == "wave1" and wave_kills == 1 and not behind_spawned:
		spawn_behind()
	elif pattern == "wave2":
		if wave_kills == 1 and not behind_spawned:
			spawn_behind()
		elif behind_spawned and not sides_spawned and enemies.size() == 2:
			spawn_both_sides()
	elif pattern == "final" and tough and not specials_spawned:
		spawn_specials()

func fight(dt: float, attack: bool) -> void:
	cooldown = maxf(cooldown - dt, 0.0)
	hurt = maxf(hurt - dt, 0.0)
	attack_buffer = maxf(attack_buffer - dt, 0.0)
	combo_timer = maxf(combo_timer - dt, 0.0)
	var staggered := hurt > HURT_TIME - STAGGER_TIME
	var tapped := attack and not attack_held
	attack_held = attack
	if tapped and not staggered:
		attack_buffer = BUFFER_TIME
	# The hit window closes when the yo-yo is fully out. A swing that hit nothing breaks the chain.
	if swing_open and cooldown <= PEAK_AT:
		swing_open = false
		if swing_hits == 0:
			combo_step = 0
			combo_timer = 0.0
	if cooldown <= 0.0:
		swing_stage = 0
	if combo_step > 0 and combo_timer <= 0.0 and not swing_open:
		combo_step = 0
	# Holding attack chains; a tap (even slightly early) is buffered until the swing ends.
	if cooldown <= 0.0 and not staggered and (attack or attack_buffer > 0.0):
		attack_buffer = 0.0
		swing_id += 1
		swing_stage = combo_step % 3 + 1
		swing_len = FINISH_TIME if swing_stage == 3 else SWING_TIME
		cooldown = swing_len
		swing_hits = 0
		swing_open = true
	var facing := -1 if hero.flip_h else 1
	_pose_hero(facing, staggered)
	var push_min := 54.0
	var push_max := 2186.0
	if wave_active:
		push_min = waves[wave_index].min_x
		push_max = waves[wave_index].max_x
	for e in enemies.duplicate():
		var gap: Vector2 = e.position-feet
		var side := 1 if gap.x >= 0 else -1
		e.flip_h = side < 0
		var delay: float = e.get_meta("delay") - dt
		var kb: float = e.get_meta("kb")
		var kb_rate: float = e.get_meta("kb_rate")
		var flinch: float = maxf(e.get_meta("flinch") - dt, 0.0)
		e.offset.x = 0
		e.rotation = 0.0
		# Same target window as before: same lane (|dy| < 30), in front, within 99 px.
		if swing_open and e.get_meta("hit_swing") != swing_id and absf(gap.y)<30 and gap.x*facing >= -10 and gap.x*facing<99:
			e.set_meta("hit_swing", swing_id)
			swing_hits += 1
			if swing_hits == 1:
				combo_step = swing_stage
				combo_timer = CHAIN_WINDOW
			var life: int = e.get_meta("life") - 1
			if life <= 0:
				var was_tough: bool = e.get_meta("tough")
				enemies.erase(e)
				e.queue_free()
				note_kill(was_tough)
				continue
			e.set_meta("life",life)
			kb = facing * KNOCKBACK[swing_stage]
			kb_rate = absf(kb) / KNOCK_TIME[swing_stage]
			e.set_meta("kb_dir", float(facing))
			e.set_meta("hit_stage", swing_stage)
			delay = HITSTUN[swing_stage]
			flinch = FLINCH_TIME[swing_stage]
			e.set_meta("flinch_max", flinch)
		elif delay <= 0:
			e.position = e.position.move_toward(feet+Vector2(side*56,0),dt*94)
			if absf(gap.x)<64 and absf(gap.y)<18 and hurt<=0:
				hp -= 1
				hurt = HURT_TIME
				hurt_dir = -float(side)
				delay = 1.05
				_interrupt_combo()
				if hp <= 0:
					reset_zone()
					refresh()
					return
				_pose_hero(facing, true)
		elif delay > 0.88:
			e.offset.x = -side*14
		# Knockback travels over KNOCK_TIME instead of snapping, inside the encounter bounds.
		if kb != 0.0:
			var step: float = signf(kb) * minf(absf(kb), kb_rate * dt)
			e.position.x = clampf(e.position.x + step, push_min, push_max)
			kb -= step
			if absf(kb) < 0.001:
				kb = 0.0
		_pose_thug(e, flinch)
		e.position.y = lane_y(e.position.x, e.get_meta("lane"))
		e.set_meta("delay",delay)
		e.set_meta("kb", kb)
		e.set_meta("kb_rate", kb_rate)
		e.set_meta("flinch", flinch)
	separate_thugs()
	place_yoyo()
	update_combo_hud()

func _interrupt_combo() -> void:
	cooldown = 0.0
	swing_open = false
	swing_stage = 0
	swing_hits = 0
	combo_step = 0
	combo_timer = 0.0
	attack_buffer = 0.0

func _pose_hero(facing: int, staggered: bool) -> void:
	hero.position = Vector2(0, -52)
	hero.rotation = 0.0
	hero.modulate = Color.WHITE
	if staggered:
		# Recoil away from the thug that landed the hit.
		hero.position.x = hurt_dir * 12.0
		hero.rotation = hurt_dir * 0.14
		hero.modulate = Color.SALMON
	elif hurt > 0.0:
		# Invulnerable: blink until hurt runs out, then back to normal.
		hero.modulate = Color(1, 1, 1, 0.4 if fmod(hurt, 0.12) < 0.06 else 1.0)
	if not staggered and swing_stage > 0 and cooldown > PEAK_AT:
		hero.position.x = facing * (24.0 if swing_stage == 3 else 15.0)
		if swing_stage == 3:
			hero.rotation = facing * 0.08

func _pose_thug(e: Sprite2D, flinch: float) -> void:
	var base: Color = e.get_meta("base")
	if flinch <= 0.0:
		e.modulate = base
		return
	var t: float = flinch / float(e.get_meta("flinch_max"))
	var stage: int = e.get_meta("hit_stage")
	var dir: float = e.get_meta("kb_dir")
	# Flash toward the hit colour (blinking for the finisher) and lean away from the yo-yo.
	var glow := t
	if stage == 3 and fmod(flinch, 0.1) < 0.05:
		glow = 1.0
	e.modulate = base.lerp(FLASH_COLOR[stage], glow)
	e.offset.x += dir * (12.0 if stage == 3 else 7.0) * t
	e.rotation = dir * (0.3 if stage == 3 else 0.14) * t

func update_combo_hud() -> void:
	if combo_label == null:
		return
	match combo_step:
		1:
			combo_label.text = "HIT 1   [ 1 - . - . ]"
		2:
			combo_label.text = "HIT 2   [ 1 - 2 - . ]"
		3:
			combo_label.text = "FINISHER!   [ 1 - 2 - 3 ]"
		_:
			combo_label.text = ""
	combo_label.add_theme_color_override("font_color", FLASH_COLOR[combo_step] if combo_step > 0 else Color.WHITE)

func separate_thugs() -> void:
	for i in enemies.size():
		for j in range(i + 1, enemies.size()):
			var a: Sprite2D = enemies[i]
			var b: Sprite2D = enemies[j]
			if absf(a.position.y - b.position.y) > 26.0:
				continue
			var dx: float = a.position.x - b.position.x
			if absf(dx) >= 86.0:
				continue
			var dir := 1.0 if dx >= 0.0 else -1.0
			if absf(dx) < 1.0:
				dir = 1.0 if i % 2 == 0 else -1.0
			a.position.x += dir * 3.0
			b.position.x -= dir * 3.0
