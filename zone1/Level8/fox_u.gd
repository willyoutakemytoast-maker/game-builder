extends Node2D
# Level 8 · The Last Batch: Fox U, the final boss (Level 8 kit, tour.gd).
# He can't be hurt; he has to be fed. The loop, per form (Hangry, Hungry,
# Snackish, then Satisfied):
#   1. He raises his paws and summons three Overbaked together, one per lane
#      (they rise for 0.98 s, then fight; 2 HP; slam or spit chocolate).
#   2. He crouches and jumps in place. His landing sends a shockwave ring
#      along the floor: a hero inside it is locked for 0.72 s (no damage).
#      The ring is marked on the floor from the crouch, so stand outside it.
#   3. Each Overbaked drops a perfect muffin. Walk over it to carry it, press
#      the support button, and the hero throws it the next time he rests:
#      the throw always lands. Three muffins eaten = the next form.
#   4. After the ninth he yawns, sits and curls up asleep: the level is won.
# Sword hits never touch him (he isn't in the enemy list). The host (demo.gd)
# owns the hero, the support button and the boss wave walls.

signal finished

const SHEET := preload("res://Level8/boss/fox_u.png")
# Kane's point command (Mark approved): one pose per form, 4 x 384x336, same pivot and
# sole. Held for the first 0.98 s of each summon while the three Overbaked rise.
const COMMAND := preload("res://Level8/boss/fox_u_command.png")
const POINT_TIME := 0.98
# While he points, the summon star and sparks start on the pointing paw's pad.
const PAW_POINT := [Vector2(-132, -200), Vector2(-98, -149), Vector2(-54, -97)]      # 4 x 4 cells of 384 x 336, pivot (192, 320)
const MUFFIN := preload("res://Level8/boss/perfect_muffin.png")   # 36 x 36, pivot (18, 18)
const FOX_X := 2280.0
const FOX_Y := 424.0
const FORMS := ["HANGRY", "HUNGRY", "SNACKISH", "SATISFIED"]
const LANES := [399.0, 450.0, 503.0]
const LAND_R := 330.0          # the landing ring along the floor (x radius; y radius a third)
const LOCK := 0.72
const FLIGHT := 0.83
const MOUTH := [Vector2(-16, -208), Vector2(-13, -155), Vector2(-10, -104)]
const PAW_Y := [225.0, 164.0, 116.0]
# Summon star and sparks start on the pad of the raised paw in each form's summon
# pose (Game Builder measured the opaque pad pixels): HANGRY cell (96,95),
# HUNGRY (117,176), SNACKISH (152,230) from pivot (192,320).
const PAW := [Vector2(-96, -225), Vector2(-75, -144), Vector2(-40, -90)]
const JUMP_H := [63.0, 100.0, 110.0]
const SHADOW := [116.0, 87.0, 58.0, 34.0]

var game: Node = null
var sprite: Sprite2D
var floor_fx: Node2D           # under the fighters (a child of the street)
var top_fx: Node2D             # over the fighters
var state := ""
var timer := 0.0
var elapsed := 0.0
var phase := 0
var fed := 0
var clock := 0.0
var adds: Array = []           # [enemy, last position]
var drops: Array = []          # Sprite2D muffins on the floor
var carrying := false
var request := false
var flight := 0.0
var release := 0.0            # the throw's wind-up: the muffin is still in the hand
var last_release_wait := 0.0  # for checks: how long the last muffin stayed in the hand
var origin := Vector2.ZERO
var ending := 0.0
var ring_t := -1.0             # the landing burst
var locks := 0                 # heroes caught by a landing (for checks)
var dodges := 0


func _ready() -> void:
	position = Vector2(FOX_X, FOX_Y)
	sprite = Sprite2D.new()
	sprite.texture = SHEET
	sprite.hframes = 4
	sprite.vframes = 4
	sprite.offset = Vector2(0, -152)   # centred: half the 384 x 336 cell minus the foot pivot
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	top_fx = Node2D.new()
	top_fx.z_as_relative = false
	top_fx.z_index = 4
	top_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_fx.draw.connect(_draw_top)
	add_child(top_fx)
	reset()


func attach_floor(parent: Node) -> void:
	floor_fx = Node2D.new()
	floor_fx.draw.connect(_draw_floor)
	parent.add_child(floor_fx)


func reset() -> void:
	state = ""
	phase = 0
	fed = 0
	timer = 0.0
	elapsed = 0.0
	ending = 0.0
	flight = 0.0
	release = 0.0
	carrying = false
	request = false
	ring_t = -1.0
	adds.clear()
	for d in drops:
		if is_instance_valid(d):
			d.queue_free()
	drops.clear()
	visible = false
	if is_instance_valid(floor_fx):
		floor_fx.queue_redraw()


func active() -> bool:
	return state != "" and state != "done"


func asleep() -> bool:
	return state == "sleep" or state == "done"


func begin() -> void:
	reset()
	visible = true
	_set_state("arrive", 1.9)


func form_name() -> String:
	return FORMS[clampi(phase, 0, 3)]


func _set_state(s: String, t: float) -> void:
	state = s
	timer = t
	elapsed = 0.0


# One summon per form: three Overbaked at once, one per lane.
func _call_batch() -> void:
	for lane in 3:
		var at := Vector2(2100.0 - 138.0 * lane, LANES[lane])
		var e = game.spawn_overbaked(at)
		if e != null:
			adds.append([e, at])
	_set_state("summon", 1.66)


func _hero_free() -> bool:
	return game.stun_t <= 0.0 and game.hurt <= 0.0 and not game.player_attacking() and game.player_launch_time <= 0.0 and not game.soul_returning()


func in_ring(p: Vector2) -> bool:
	var d := Vector2((p.x - FOX_X) / LAND_R, (p.y - FOX_Y) / (LAND_R / 3.0))
	return d.length() < 1.0


func _land() -> void:
	ring_t = 0.0
	game.camera_shake_time = maxf(game.camera_shake_time, 0.16)
	game.camera_shake_amp = maxf(game.camera_shake_amp, 6.0)
	if in_ring(game.feet) and not game.soul_returning():
		game.stun_t = maxf(game.stun_t, LOCK)
		game.break_player_combo()
		locks += 1
	else:
		dodges += 1
	_set_state("rest", 2.65 - 0.32 * phase)


func step(dt: float) -> void:
	clock += dt
	if ring_t >= 0.0:
		ring_t += dt
		if ring_t > 0.45:
			ring_t = -1.0
	if state == "" or state == "done":
		return
	_step_adds()
	_step_drops()
	if ending > 0.0:
		ending += dt
		if ending >= 2.8 and state == "sleep":
			state = "done"
			finished.emit()
		_redraw()
		return
	elapsed += dt
	timer -= dt
	if release > 0.0:
		# The hand opens on the throw's third frame; then the muffin flies.
		release = maxf(0.0, release - dt)
		last_release_wait += dt
		if release <= 0.0:
			var face := 1.0 if game.feet.x < FOX_X else -1.0
			origin = game.feet + game.hero_toss_hand(face)
			flight = FLIGHT
		_redraw()
		return
	if flight > 0.0:
		flight = maxf(0.0, flight - dt)
		if flight <= 0.0:
			fed += 1
			if is_instance_valid(game.fx):
				game.fx.sparks(position + MOUTH[mini(phase, 2)], Color("ffc563"), true)
			_set_state("eat", 0.62)
			if fed == 9:
				for a in adds:
					if is_instance_valid(a[0]) and game.enemies.has(a[0]):
						game.hit_enemy(a[0], 99)
				adds.clear()
				game.stun_t = 0.0
		_redraw()
		return
	if timer <= 0.0:
		match state:
			"arrive", "shift":
				_call_batch()
			"summon", "call":
				_set_state("warn", 0.85)
			"warn":
				_set_state("air", 0.82)
			"air":
				_land()
			"rest":
				_set_state("call", 0.8)
			"catch":
				_set_state("rest", 0.5)
			"eat":
				if fed % 3 == 0:
					phase += 1
					if phase == 3:
						ending = 0.001
						_set_state("sleep", 99.0)
					else:
						_set_state("shift", 0.82)
				else:
					_set_state("call", 0.82)
	# The throw: queued with the support button, released when he rests.
	if state == "rest" and request and carrying and _hero_free():
		request = false
		carrying = false
		release = game.TOSS_RELEASE
		last_release_wait = 0.0
		game.hurt = maxf(game.hurt, 0.53)
		game.play_muffin_toss()
		_set_state("catch", 1.1)
	_redraw()


# An Overbaked that has gone (beaten) leaves a perfect muffin where it fell.
func _step_adds() -> void:
	for a in adds.duplicate():
		var e = a[0]
		if is_instance_valid(e) and game.enemies.has(e):
			a[1] = e.position
			continue
		adds.erase(a)
		var b: Vector2 = game.wave_bounds()
		var at := Vector2(clampf(a[1].x, b.x + 20.0, b.y - 20.0), clampf(a[1].y, LANES[0], LANES[2]))
		var m := Sprite2D.new()
		m.texture = MUFFIN
		m.offset = Vector2(0, -18)
		m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m.position = at
		get_parent().add_child(m)
		drops.append(m)


func _step_drops() -> void:
	for d in drops:
		if is_instance_valid(d):
			d.offset.y = -18.0 - absf(sin(clock * 4.0 + d.position.x)) * 4.0
	if carrying or flight > 0.0 or game.soul_returning():
		return
	for d in drops.duplicate():
		if is_instance_valid(d) and absf(d.position.x - game.feet.x) < 34.0 and absf(d.position.y - game.feet.y) < 22.0:
			carrying = true
			drops.erase(d)
			d.queue_free()
			return


# The support button while carrying a muffin.
func queue_throw() -> bool:
	if not carrying:
		return false
	request = true
	return true


func _frame() -> int:
	var f := mini(phase, 3) * 4
	match state:
		"warn", "rest":
			f += 1
		"air":
			if phase == 0:
				f += 2
		"eat":
			f += 3
		"sleep", "done":
			f = 12 + (0 if ending < 0.46 else (1 if ending < 1.26 else (2 if ending < 2.18 else 3)))
	return f


func pointing() -> bool:
	return state == "summon" and elapsed < POINT_TIME and phase <= 2


func _redraw() -> void:
	if pointing():
		if sprite.texture != COMMAND:
			sprite.texture = COMMAND
			sprite.hframes = 4
			sprite.vframes = 1
		sprite.frame = mini(phase, 2)
	else:
		if sprite.texture != SHEET:
			sprite.texture = SHEET
			sprite.hframes = 4
			sprite.vframes = 4
		sprite.frame = _frame()
	var rise := 0.0
	if state == "arrive":
		rise = sin(minf(elapsed / 0.75, 1.0) * PI) * 48.0
		sprite.visible = elapsed >= 0.55
	else:
		sprite.visible = true
	if state == "air":
		rise = sin(PI * elapsed / 0.82) * JUMP_H[mini(phase, 2)]
	var bob := 1.0 if state in ["eat", "sleep", "call"] and sin(clock * 4.0) > 0.0 else 0.0
	sprite.position = Vector2(0, -rise - bob)
	top_fx.queue_redraw()
	if is_instance_valid(floor_fx):
		floor_fx.queue_redraw()


# Kane's landing art: ring (centreline 330x110), rays and shadow. Smaller
# rings (shrinking marker, landing burst, summon circles) are the same ring
# scaled to their radius.
const LANDING_RING := preload("res://Level8/fx/fox_u_landing_ring.png")     # 4 x 681x241, anchor (340,120)
const LANDING_RAYS := preload("res://Level8/fx/fox_u_landing_rays.png")     # 4 x 681x241
const LANDING_SHADOW := preload("res://Level8/fx/fox_u_landing_shadow.png") # 128x48, radii 58x18


func _ring(c: CanvasItem, at: Vector2, r: float, col: Color, _w: float = 2.0) -> void:
	if r <= 0.5:
		return
	var k := r / LAND_R
	var f := int(clock * 8.0) % 4
	c.draw_texture_rect_region(LANDING_RING, Rect2(at - Vector2(340, 120) * k, Vector2(681, 241) * k), Rect2(f * 681, 0, 681, 241), Color(1, 1, 1, col.a))


func _draw_floor() -> void:
	if not visible:
		return
	var c := floor_fx
	var at := Vector2(FOX_X, FOX_Y)
	# His shadow.
	var sr: float = SHADOW[mini(phase, 3)]
	c.draw_texture_rect(LANDING_SHADOW, Rect2(at - Vector2(64.0 * sr / 58.0, 24.0 * sr * 0.25 / 18.0), Vector2(128.0 * sr / 58.0, 48.0 * sr * 0.25 / 18.0)), false)
	# The landing ring, marked from the crouch: stand outside it.
	if state == "warn" or state == "air":
		var u := clampf((elapsed + (0.0 if state == "warn" else 0.85)) / 1.67, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(clock * (10.0 + 14.0 * u))
		var rf := int(clock * 8.0) % 4
		c.draw_texture_rect_region(LANDING_RAYS, Rect2(at - Vector2(340, 120), Vector2(681, 241)), Rect2(rf * 681, 0, 681, 241), Color(1, 1, 1, 0.5 + 0.5 * u))
		_ring(c, at, LAND_R, Color(1.0, 0.26, 0.36, 0.45 + 0.45 * pulse), 2.0)
		_ring(c, at, LAND_R * (1.0 - u * 0.9), Color(1.0, 0.77, 0.39, 0.6), 1.0)
	if ring_t >= 0.0:
		var r := LAND_R * minf(1.0, ring_t / 0.3)
		_ring(c, at, r, Color(1.0, 0.77, 0.39, 1.0 - ring_t / 0.45), 3.0)
		_ring(c, at, r * 0.8, Color(1.0, 0.94, 0.74, 0.8 - ring_t / 0.6), 1.5)
	# Summon circles under each Overbaked as it rises.
	for a in adds:
		var e = a[0]
		if not is_instance_valid(e) or float(e.get("summon_t")) <= 0.0:
			continue
		var u2 := 1.0 - float(e.get("summon_t")) / 0.98
		_ring(c, e.position, clampf(u2 * 184.0, 0.0, 60.0), Color("ff435d"), 2.0)
		if u2 > 0.15:
			_ring(c, e.position, clampf((u2 - 0.15) * 164.0, 0.0, 48.0), Color("ffc563"), 2.0)


func _star(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	for j in 8:
		var a := j * PI / 4.0
		var l := r if j % 2 == 0 else r * 0.54
		c.draw_line(p, p + Vector2(cos(a), sin(a)) * l, col, 2.0)


func _draw_top() -> void:
	if not visible:
		return
	var c := top_fx
	var paw: Vector2 = PAW_POINT[mini(phase, 2)] if pointing() else PAW[mini(phase, 2)]   # on the real paw pad
	if state == "summon":
		_star(c, paw, 11.0 + 5.0 * sin(clock * 19.0), Color("ffc563"))
	# Summon sparks flying from his paw to each new Overbaked.
	for a in adds:
		var e = a[0]
		if not is_instance_valid(e) or float(e.get("summon_t")) <= 0.0:
			continue
		var u := 1.0 - float(e.get("summon_t")) / 0.98
		if u < 0.39:
			var p := (position + paw).lerp(e.position + Vector2(0, -40), u / 0.39) - position
			_star(c, p, 10.0, Color("ffc563"))
	if state == "shift" or state == "eat":
		for i in 9:
			var r: float = [123.0, 101.0, 80.0, 53.0][mini(phase, 3)]
			var h: float = [261.0, 200.0, 132.0, 68.0][mini(phase, 3)]
			_star(c, Vector2(sin(i * 2.4 + clock) * r, -12.0 - fmod(clock * 75.0 + i * 29.0, h)), 4.0, Color("ffc563"))
	if flight > 0.0:
		# The perfect muffin on its arc into his mouth.
		var u2 := 1.0 - flight / FLIGHT
		var aim: Vector2 = position + MOUTH[mini(phase, 2)]
		var p2 := origin.lerp(aim, u2) - Vector2(0, sin(u2 * PI) * 90.0) - position
		c.draw_set_transform(p2, u2 * TAU * 1.5)
		c.draw_texture(MUFFIN, Vector2(-18, -18))
		c.draw_set_transform(Vector2.ZERO)
	if (state == "sleep" or state == "done") and ending > 2.2:
		for i in 3:
			var t := fmod(ending * 26.0 + i * 18.0, 54.0)
			c.draw_string(ThemeDB.fallback_font, Vector2(31.0 + t * 0.32, -40.0 - t), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 16 + i * 2, Color("fff0bd"))
	# The fight's own HUD line, top centre of the view: form and muffins eaten.
	var cam: Vector2 = game.get_node("Camera").position
	var top := Vector2(cam.x - 480.0, 0.0) - position
	var label := "FOX U  %s   " % form_name()
	c.draw_rect(Rect2(top + Vector2(330, 50), Vector2(300, 26)), Color(0.09, 0.05, 0.13, 0.85))
	c.draw_string(ThemeDB.fallback_font, top + Vector2(342, 68), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffc563"))
	for i in 9:
		var mp := top + Vector2(470 + i * 17, 56)
		if i < fed:
			c.draw_texture_rect(MUFFIN, Rect2(mp, Vector2(14, 14)), false)
		else:
			c.draw_rect(Rect2(mp + Vector2(3, 3), Vector2(8, 8)), Color(1, 1, 1, 0.18))
	if carrying:
		var hp: Vector2 = game.feet - position + Vector2(0, -150)
		c.draw_texture(MUFFIN, hp - Vector2(18, 18 + absf(sin(clock * 5.0)) * 3.0))
		if state != "rest":
			c.draw_string(ThemeDB.fallback_font, hp + Vector2(-30, -26), "THROW WHEN HE RESTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fff0bd"))
