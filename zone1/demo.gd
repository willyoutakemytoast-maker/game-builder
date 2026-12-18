extends Node2D

# Scale ground travel only. Walk cycles use distance; combat uses real time.
const WALK_PACE := 0.85
const PLAYER_SPEED := Vector2(260, 145) * WALK_PACE
var follow_step := 2240.0
var feet := Vector2(152,397)
var hero := Sprite2D.new()
var actor := Node2D.new()
var toss := preload("res://coin/toss.gd").new()
var support := preload("res://rosa/support.gd").new()
var equipped_support: Node = null
var _pending_support_action: Callable = Callable()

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
	silver.contact.connect(silver_hit)
	add_child(support)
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
	actor.add_child(toss)
	toss.apex.connect(_on_support_coin_apex)
	equip_support(support)
	support_drop_pool = [support]
	support_rng.randomize()
	refresh()

func _exit_tree() -> void:
	cancel_support_toss()

func equip_support(next_support: Node) -> void:
	cancel_support_toss()
	equipped_support = next_support

func cancel_support_toss() -> void:
	_pending_support_action = Callable()
	toss.cancel()

func activate_support(trigger_callback: Callable = Callable()) -> bool:
	if toss.elapsed >= 0.0 or special_wind > 0.0:
		return false
	var callback := trigger_callback
	if not callback.is_valid():
		if equipped_support == null:
			return false
		if equipped_support.has_method("can_activate") and not equipped_support.can_activate():
			return false
		if not equipped_support.has_method("begin_cast"):
			return false
		if equipped_support.has_method("consume_charge"):
			equipped_support.consume_charge()
		callback = Callable(equipped_support, "begin_cast")
	_pending_support_action = callback
	silver.cancel()
	yo_taps = 0
	bonk_tapped = false
	toss.start(hero)
	return true

func _on_support_coin_apex() -> void:
	var action := _pending_support_action
	_pending_support_action = Callable()
	if action.is_valid():
		action.call()

# Support pickups drop from defeated enemies. Every entry is a support character
# node; add future supports here and they drop through the same logic.
const SUPPORT_DROP_CHANCE := 0.10
const SUPPORT_DROP_FALL := 0.65
const STREET_MIN_X := 54.0
const STREET_MAX_X := 2186.0
const STREET_TOP_Y := 373.0
const STREET_BOTTOM_Y := 520.0
var support_drop_pool: Array = []
var support_drops: Array[Sprite2D] = []
var support_rng := RandomNumberGenerator.new()

func support_drop_bounds() -> Rect2:
	# While a wave locks the camera the player cannot leave the wave's walls.
	var min_x := STREET_MIN_X
	var max_x := STREET_MAX_X
	if wave_active and wave_index < waves.size():
		min_x = maxf(min_x, waves[wave_index].min_x)
		max_x = minf(max_x, waves[wave_index].max_x)
	return Rect2(min_x, STREET_TOP_Y, max_x - min_x, STREET_BOTTOM_Y - STREET_TOP_Y)

func clamp_support_drop(at: Vector2) -> Vector2:
	var bounds := support_drop_bounds()
	return Vector2(clampf(at.x, bounds.position.x, bounds.end.x), clampf(at.y, bounds.position.y, bounds.end.y))

# Roll the 10% chance for one defeated enemy. Returns the drop or null.
func roll_support_drop(at: Vector2) -> Sprite2D:
	if support_drop_pool.is_empty():
		return null
	if support_rng.randf() >= SUPPORT_DROP_CHANCE:
		return null
	var who = support_drop_pool[support_rng.randi_range(0, support_drop_pool.size() - 1)]
	return spawn_support_drop(at, who)

func spawn_support_drop(at: Vector2, who) -> Sprite2D:
	var spot := clamp_support_drop(at)
	var drop := Sprite2D.new()
	if who != null and "pickup" in who and who.pickup is Sprite2D and who.pickup.texture != null:
		drop.texture = who.pickup.texture
		drop.hframes = who.pickup.hframes
	else:
		drop.texture = preload("res://rosa/pickup.png")
		drop.hframes = 8
	drop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drop.set_meta("support", who)
	drop.set_meta("ground", spot)
	drop.set_meta("age", 0.0)
	drop.position = spot
	$Actors.add_child(drop)
	support_drops.append(drop)
	place_support_drop(drop)
	return drop

func place_support_drop(drop: Sprite2D) -> void:
	var spot: Vector2 = drop.get_meta("ground")
	var age: float = drop.get_meta("age")
	# Same fall-in as Rosa's original pickup, then a gentle bob.
	var lift := 24.0 + roundf(136.0 * pow(maxf(0.0, 1.0 - age / SUPPORT_DROP_FALL), 2.0))
	if age > SUPPORT_DROP_FALL:
		lift += roundf(3.0 * sin((age - SUPPORT_DROP_FALL) * 5.0))
	drop.frame = int(age * 10.0) % drop.hframes
	drop.position = spot - Vector2(0, lift)
	apply_depth_scale(drop, spot.y)

func step_support_drops(dt: float) -> void:
	for drop in support_drops.duplicate():
		if not is_instance_valid(drop):
			support_drops.erase(drop)
			continue
		drop.set_meta("age", float(drop.get_meta("age")) + dt)
		place_support_drop(drop)
		var spot: Vector2 = drop.get_meta("ground")
		# Never collect mid coin toss, so a pickup can't cancel or swap during the toss.
		if toss.elapsed < 0.0 and drop.get_meta("age") >= SUPPORT_DROP_FALL and absf(feet.x - spot.x) < 36.0 and absf(feet.y - spot.y) < 34.0:
			collect_support_drop(drop)

# One support slot: picking up a different support replaces the equipped one,
# clearing the old support's unused charges and giving the new one 1 charge.
# Picking up the same support again adds a charge.
func collect_support_drop(drop: Sprite2D) -> void:
	var who = drop.get_meta("support")
	support_drops.erase(drop)
	drop.queue_free()
	if who == null or not is_instance_valid(who):
		return
	var previous = equipped_support
	if previous != null and is_instance_valid(previous) and previous != who:
		clear_support_charges(previous)
		set_support_charges(who, 1)
		equip_support(who)
		refresh_support_hud()
		return
	grant_support_charge(who)
	if equipped_support == null:
		equip_support(who)
	refresh_support_hud()

func grant_support_charge(who) -> void:
	if who.has_method("grant_charge"):
		who.grant_charge()
	elif "charges" in who:
		who.charges = int(who.charges) + 1
		if "stored" in who:
			who.stored = true

func set_support_charges(who, count: int) -> void:
	if who.has_method("set_charges"):
		who.set_charges(count)
		return
	if "charges" in who:
		who.charges = count
	if "stored" in who:
		who.stored = count > 0

func clear_support_charges(who) -> void:
	if who == null or not is_instance_valid(who):
		return
	if who.has_method("clear_charges"):
		who.clear_charges()
		return
	set_support_charges(who, 0)

# Rosa owns the shared Support portrait/button, so mirror the equipped support there.
func refresh_support_hud() -> void:
	if not is_instance_valid(support):
		return
	var who = equipped_support
	if who == support or who == null:
		support.portrait.texture = support.portrait_texture
		support.portrait.visible = support.charges > 0
		return
	var charged := support_has_charge(who)
	support.portrait.visible = charged
	if who != null and is_instance_valid(who) and "portrait" in who and who.portrait is Sprite2D and who.portrait.texture != null:
		support.portrait.texture = who.portrait.texture
	support.hint.text = "SUPPORT   •   E / RT" if charged else "SUPPORT   •   EMPTY"
	var ready: bool = who != null and is_instance_valid(who) and who.has_method("can_activate") and who.can_activate()
	support.hint.disabled = not ready or toss.elapsed >= 0.0

func support_has_charge(who) -> bool:
	if who == null or not is_instance_valid(who):
		return false
	if "charges" in who:
		return who.charges > 0
	if "stored" in who:
		return who.stored
	return who.has_method("can_activate") and who.can_activate()

func clear_support_drops() -> void:
	for drop in support_drops:
		if is_instance_valid(drop):
			drop.queue_free()
	support_drops.clear()

func step_support(dt: float, pressed: bool) -> void:
	if equipped_support != null and equipped_support.has_method("advance"):
		equipped_support.advance(dt, pressed)
	else:
		if pressed:
			activate_support()
		toss.step(dt)
	# A support replaced mid-summon keeps playing its cast and burns off screen-side.
	for who in support_drop_pool:
		if who != equipped_support and is_instance_valid(who) and who.has_method("advance_background"):
			who.advance_background(dt)

# A complete tap can arrive between display updates. Ignore key repeat.
var yo_taps := 0
var bonk_tapped := false
var restart_tapped := false
var support_tapped := false

func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or $HUD/Display.tuning:
		return
	if event.is_action_pressed("support_summon"):
		support_tapped = true
	if event is InputEventKey:
		if event.keycode in [KEY_J, KEY_SPACE]:
			yo_taps += 1
		elif event.keycode == KEY_K:
			bonk_tapped = true
		elif event.keycode == KEY_R:
			restart_tapped = true
	elif event is InputEventJoypadButton:
		if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]:
			yo_taps += 1
		elif event.button_index == JOY_BUTTON_Y:
			bonk_tapped = true

func _process(delta: float) -> void:
	if $HUD/Display.tuning:
		yo_taps = 0
		bonk_tapped = false
		restart_tapped = false
		support_tapped = false
		return
	follow_step = 380 * delta
	var move := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	move += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var yo := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J)
	var bonk := Input.is_key_pressed(KEY_K)
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_X):
			yo = true
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_Y):
			bonk = true
	var support_pressed := support_tapped or Input.is_action_pressed("support_summon")
	support_tapped = false
	var tossing := toss.elapsed >= 0.0
	var swinging := special_wind > 0.0 or silver.frame >= 0
	var starting_bonk := (bonk_tapped or (bonk and not bonk_held)) and bonk_ready
	if tossing or swinging or yo_taps > 0 or yo or starting_bonk:
		step = Vector2.ZERO
	else:
		if move.x != 0:
			hero.flip_h = move.x < 0
		step = move.limit_length() * PLAYER_SPEED * delta
		feet += step
	if restart_tapped or Input.is_key_pressed(KEY_R):
		reset_wave()
		feet = Vector2(152,397)
		hero.flip_h = false
		refresh()
		return
	refresh()
	step_support(delta, support_pressed)
	step_support_drops(delta)
	fight(delta, yo, bonk)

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
	apply_depth_scale(actor, feet.y)
	var left := clampf(actor.position.x-410,0,1280)
	if wave_active:
		left = waves[wave_index].camera
	if feet.x == 152 and wave_index == 0 and not wave_active:
		left = 0
	else:
		left = move_toward($Camera.position.x-480,left,ceilf(follow_step))
	$Camera.position.x = left+480
	$Street.set_view(left)
	if wave_index >= waves.size() and feet.x >= 2180 and not reached:
		reached = true
		zone_two_requested.emit()

signal zone_two_requested
const Thug := preload("res://thug.gd")
var enemies: Array[Thug] = []
var reached := false
const MAX_HP := 6
# Playtest adjustments last through R, but never change the saved defaults.
const DEFAULT_DAMAGE := {"yoyo": 1, "bonk": 2, "enemy": 1}
var damage := DEFAULT_DAMAGE.duplicate()
var hp := MAX_HP
var silver := preload("res://silver_combo.gd").new()
var hurt := 0.0
# The same stock lasts across all waves until the player loses a life.
const MAX_BONKS := 3
var bonk_charges := MAX_BONKS
var bonk_held := false
var bonk_ready: bool:
	get: return bonk_charges > 0 and special_wind <= 0.0 and not enemies.is_empty() and wave_index < waves.size()
var special_wind := 0.0
var special_hit_done := false
const SPECIAL_WIND := 0.72
const SPECIAL_HIT_T := 0.48

# The original guard is also used for the HUD portrait.
const THROW_SHEET := preload("street/panda_throw.png")
const WALK_SHEET := preload("street/panda_walk.png")
const BONK_SHEET := preload("street/panda_bonk.png")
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
	hero.position = Vector2(0, -60 if sheet == BONK_SHEET else -52)

func guard_pose() -> void:
	use_sheet(THROW_SHEET, 3, 4)
	hero.frame = 0

func update_bonk_pose() -> void:
	use_sheet(BONK_SHEET, 3, 4)
	var t := 1.0 - special_wind / SPECIAL_WIND
	hero.frame = clampi(floori(t * 12.0), 0, 11)


func update_pose() -> void:
	if special_wind > 0.0:
		update_bonk_pose()
		return
	if silver.frame >= 0:
		use_sheet(silver.SHEET, 4, 6)
		# Pivot (80, 180) in a centered 320 x 192 cell, mirrored about feet.
		hero.position = Vector2(-80 if hero.flip_h else 80, -84)
		hero.frame = silver.frame
		return
	if step.length() <= 0.001:
		walk_travel = 0.0
		guard_pose()
		return
	use_sheet(WALK_SHEET, 4, 2)
	walk_travel += step.length()
	hero.frame = int(walk_travel / WALK_STRIDE) % 8

func reset_wave() -> void:
	if is_instance_valid(support):
		support.reset()
	if equipped_support != null and equipped_support != support and is_instance_valid(equipped_support) and equipped_support.has_method("reset"):
		equipped_support.reset()
	for e in enemies:
		e.queue_free()
	enemies.clear()
	clear_support_drops()
	wave_index = 0
	wave_active = false
	wave_kills = 0
	behind_spawned = false
	sides_spawned = false
	specials_spawned = false
	next_lane = 0
	reached = false
	bonk_held = false
	walk_travel = 0.0
	start_life(0.0)

func defeat() -> void:
	# Preserve the fight and held input: require a fresh press after respawn.
	start_life(1.25)

func start_life(recovery: float) -> void:
	hp = MAX_HP
	bonk_charges = MAX_BONKS
	hurt = recovery
	cancel_support_toss()
	silver.cancel()
	yo_taps = 0
	bonk_tapped = false
	restart_tapped = false
	support_tapped = false
	special_wind = 0.0
	special_hit_done = false
	hero.modulate = Color.WHITE
	guard_pose()

func lane_y(_x: float, lane: int) -> float:
	# Same three lanes across the zone, including the left stretch.
	return lerpf(384.0, 510.0, float(lane) / 2.0)

func depth_scale(y: float) -> float:
	# Smaller than the old 1.0 sprite. Front of the street (bottom) is larger.
	var t := clampf(inverse_lerp(373.0, 520.0, y), 0.0, 1.0)
	return lerpf(0.68, 0.86, t)

func apply_depth_scale(node: Node2D, y: float) -> void:
	var s := depth_scale(y)
	node.scale = Vector2(s, s)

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
	var e := Thug.new()
	e.walk_speed *= WALK_PACE
	e.position = Vector2(x, lane_y(x, lane))
	e.flip_h = x < feet.x
	# Offset the initial step so a group doesn't march in lockstep.
	e.travel = lane * 3 * Thug.STRIDE
	e.set_meta("life", life)
	e.set_meta("max_life", life)
	e.set_meta("tough", tough)
	e.set_meta("lane", lane)
	e.base_tint = Color(1.0, 0.55, 0.42) if tough else Color.WHITE
	e.modulate = e.base_tint
	$Actors.add_child(e)
	enemies.append(e)
	apply_depth_scale(e, e.position.y)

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

# Return true if the target was defeated, including overkill from tuned hits.
func hit_enemy(e: Sprite2D, amount: int) -> bool:
	var life: int = e.get_meta("life") - amount
	if life > 0:
		e.set_meta("life", life)
		return false
	var drop_at := e.position
	enemies.erase(e)
	e.queue_free()
	note_kill(e.get_meta("tough"))
	roll_support_drop(drop_at)
	return true

func bonk_burst(push_min: float, push_max: float) -> void:
	for e in enemies.duplicate():
		var gap: Vector2 = e.position - feet
		if absf(gap.x) > 150.0 or absf(gap.y) > 88.0:
			continue
		var side := 1 if gap.x >= 0.0 else -1
		if hit_enemy(e, damage.bonk):
			continue
		e.position.x = clampf(e.position.x + side * 48.0, push_min, push_max)
		e.stagger(0.34)


# Mid range: two character spaces. Enter2Credits' guard pose is 75 px wide
# in the source art, so each contact reaches 2 x 75 = 150 px from the feet
# pivot, scaled with depth like the sprites. The Silver art is shortened to
# the same 150 px, so the disc, slash trail and slam burst end at the hit range.
const CHARACTER_WIDTH := 75.0
const YOYO_SPACES := 2.0
const YOYO_REACH := CHARACTER_WIDTH * YOYO_SPACES
const REACH := [YOYO_REACH, YOYO_REACH, YOYO_REACH]
# The sweep covers a broader strip than the straight shot.
const DEPTH := [30.0, 46.0, 34.0]
const PUSH := [14.0, 18.0, 52.0]
const STAGGER := [0.23, 0.27, 0.38]

func silver_hit(stage: int) -> void:
	var facing := -1 if hero.flip_h else 1
	var reach: float = REACH[stage] * depth_scale(feet.y)
	var wall: float = 54.0 if facing < 0 else 2186.0
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	for e in enemies.duplicate():
		var gap: Vector2 = e.position - feet
		var ahead := gap.x * facing
		if ahead < 0.0 or ahead > reach or absf(gap.y) >= DEPTH[stage]:
			continue
		if hit_enemy(e, damage.yoyo):
			continue
		# A still-entering thug outside the wall must not teleport inward.
		var space := maxf(0.0, (wall - e.position.x) * facing)
		e.position.x += facing * minf(PUSH[stage], space)
		e.stagger(STAGGER[stage])

func fight(dt: float, attack: bool, special_press: bool = false) -> void:
	hurt -= dt
	if toss.elapsed >= 0.0:
		attack = false
		special_press = false
		yo_taps = 0
		bonk_tapped = false
	var pressed := bonk_tapped or (special_press and not bonk_held)
	bonk_held = special_press
	bonk_tapped = false
	if special_wind > 0.0:
		special_wind -= dt
	if pressed and bonk_ready:
		silver.cancel()
		bonk_charges -= 1
		special_wind = SPECIAL_WIND
		special_hit_done = false
	if special_wind <= 0.0:
		silver.advance(dt, attack, yo_taps)
	yo_taps = 0
	update_pose()
	hero.modulate = Color.SALMON if hurt > 0.64 and special_wind <= 0.0 else Color.WHITE
	var push_min := 54.0
	var push_max := 2186.0
	if wave_active:
		push_min = waves[wave_index].min_x
		push_max = waves[wave_index].max_x
	var bonk_t := 1.0 - special_wind / SPECIAL_WIND
	if special_wind > 0.0 and not special_hit_done and bonk_t >= SPECIAL_HIT_T:
		special_hit_done = true
		bonk_burst(push_min, push_max)
	for e in enemies.duplicate():
		var gap: Vector2 = e.position-feet
		var side := 1 if gap.x >= 0 else -1
		var contact: bool = e.advance(dt, feet, approach_spot(e, side))
		apply_depth_scale(e, e.position.y)
		if contact and hurt <= 0.0:
			hp -= damage.enemy
			hurt = 0.88
			if hp <= 0:
				defeat()
				refresh()
				return

# Spawn lanes are entry points, not rails. The front thug on each side
# closes to punching distance; the others follow in staggered positions.
func approach_spot(e: Thug, side: int) -> Vector2:
	var rank := 0
	for other in enemies:
		if other == e or (other.position.x < feet.x) != (side < 0):
			continue
		var ahead := (e.position.x - other.position.x) * side
		if ahead > 0.0 or (ahead == 0.0 and other.get_index() < e.get_index()):
			rank += 1
	var y := feet.y
	if rank > 0:
		y += 36.0 if rank % 2 == 1 else -36.0
	return Vector2(feet.x + side * (54 + 54 * rank), clampf(y, 373, 520))
