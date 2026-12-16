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
	# One centered cell contains the fighter, cord and disc, all mirrored together.
	hero.texture = THROW_SHEET
	hero.hframes = 3
	hero.vframes = 4
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.position.y = -52
	actor.add_child(hero)
	refresh()

func _process(delta: float) -> void:
	follow_step = 380 * delta
	var move := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	move += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if move.x != 0:
		hero.flip_h = move.x < 0
	step = move.limit_length() * Vector2(260,145) * delta
	feet += step
	if Input.is_key_pressed(KEY_R):
		reset_wave()
		feet = Vector2(152,397)
		hero.flip_h = false
		refresh()
		return
	refresh()

	fight(delta, Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J))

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

# Play one throw on the existing attack clock. Frame 7 is full extension.
const THROW_DURATION := 0.29
const RETURN_DURATION := 0.17
const THROW_SHEET := preload("street/panda_throw.png")
const WALK_SHEET := preload("street/panda_walk.png")
const WALK_STRIDE := 22.0
var step := Vector2.ZERO
var walk_travel := 0.0

func use_sheet(sheet: Texture2D, columns: int, rows: int) -> void:
	if hero.texture == sheet:
		return
	hero.texture = sheet
	hero.hframes = columns
	hero.vframes = rows
	hero.frame = 0

func update_throw_pose() -> void:
	use_sheet(THROW_SHEET, 3, 4)
	if cooldown <= 0.0:
		hero.frame = 0
	elif cooldown > RETURN_DURATION:
		var outward := (THROW_DURATION - cooldown) / (THROW_DURATION - RETURN_DURATION)
		hero.frame = clampi(floori(6.0 * outward), 0, 5)
	else:
		var returning := 1.0 - cooldown / RETURN_DURATION
		hero.frame = 6 + clampi(floori(6.0 * returning), 0, 5)

func update_pose() -> void:
	if cooldown > 0.0:
		update_throw_pose()
		return
	if step.length() <= 0.001:
		walk_travel = 0.0
		update_throw_pose()
		return
	use_sheet(WALK_SHEET, 4, 2)
	walk_travel += step.length()
	hero.frame = int(walk_travel / WALK_STRIDE) % 8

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
	hero.modulate = Color.WHITE
	walk_travel = 0.0
	update_throw_pose()

func defeat() -> void:
	if not wave_active:
		reset_wave()
		feet = Vector2(152, 397)
		hero.flip_h = false
		return
	var wave := wave_index
	for e in enemies:
		e.queue_free()
	enemies.clear()
	wave_index = wave
	hp = 6
	cooldown = 0
	hurt = 0
	hero.modulate = Color.WHITE
	walk_travel = 0.0
	update_throw_pose()
	start_wave()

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
	cooldown -= dt
	hurt -= dt
	var strike := attack and cooldown <= 0
	if strike:
		cooldown = THROW_DURATION
	var facing := -1 if hero.flip_h else 1
	update_pose()
	hero.modulate = Color.SALMON if hurt > 0.64 else Color.WHITE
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
		var base: Color = e.get_meta("base")
		e.modulate = base
		e.offset.x = 0
		if strike and absf(gap.y)<30 and gap.x*facing >= -10 and gap.x*facing<99:
			var life: int = e.get_meta("life") - 1
			if life == 0:
				var was_tough: bool = e.get_meta("tough")
				enemies.erase(e)
				e.queue_free()
				note_kill(was_tough)
				continue
			e.set_meta("life",life)
			e.position.x = clampf(e.position.x+side*26, push_min, push_max)
			delay = 0.23
			e.modulate = Color.ORANGE_RED
		elif delay <= 0:
			e.position = e.position.move_toward(feet+Vector2(side*56,0),dt*94)
			if absf(gap.x)<64 and absf(gap.y)<18 and hurt<=0:
				hp -= 1
				hurt = 0.88
				delay = 1.05
				if hp <= 0:
					defeat()
					refresh()
					return
		elif delay > 0.88:
			e.offset.x = -side*14
		e.position.y = lane_y(e.position.x, e.get_meta("lane"))
		e.set_meta("delay",delay)
	separate_thugs()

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
