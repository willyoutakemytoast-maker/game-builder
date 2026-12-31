extends "res://thug.gd"
# MENOGA, Gate Guardian of Tartarus: Level 1 boss (Zone 3).
#
# A Thug underneath, so player attacks, support casts, the boss damage cap
# (rank "boss", 5% per cast) and the HUD all treat her like any enemy. The game
# calls boss_step() for her instead of Thug.advance().
#
# Art, playback order, fps and events come from the handoff kit:
#   Menoga/art/*.png   five 896 x 576 sheets, 4 x 3 cells of 224 x 192, pivot (112,180)
#   Menoga/clips.json  clip -> sheet, fps, loop, frames, events (zero-based playback frames)
#   Menoga/rules.gd    poise chain, backhand timer, crash timing, ring and toss geometry
#   Menoga/rings.gd    Earthbreaker ground waves
# Sheets face LEFT; flip_h = true faces right.

const RulesScript := preload("res://Menoga/rules.gd")
const RingsScript := preload("res://Menoga/rings.gd")
const SHEETS := {
	"Movement": preload("res://Menoga/art/Movement.png"),
	"Combat": preload("res://Menoga/art/Combat.png"),
	"Rush": preload("res://Menoga/art/Rush.png"),
	"TossCry": preload("res://Menoga/art/TossCry.png"),
	"Reactions": preload("res://Menoga/art/Reactions.png"),
}
const CELL_OFFSET := Vector2(0, -84)
# Orc Toss: held hero's torso centre, left-facing, playback frames 1..7.
const TOSS_ATTACH := [Vector2(-54, -44), Vector2(-37, -100), Vector2(-6, -164), Vector2(0, -165),
	Vector2(0, -165), Vector2(25, -159), Vector2(25, -159)]

# --- Stats on the game's scale (player 6 HP, Heavy Thug 6, IRON JAW 18)
const BASE_LIFE := 90                 # level 1 final boss: was 60, too quick to melt
const EXTRA_PLAYER_LIFE := 0.65
const DMG_PUNCH := 1
const DMG_HAMMER := 2
const DMG_RUSH := 2
const DMG_QUAKE := 2
const DMG_TOSS := 2
const DMG_BACKHAND := 1
const PHASE2_AT := 0.70
const PHASE3_AT := 0.35
const WALK_SPEED := 82.0
const RUSH_SPEED := 450.0
const LANE_TOL := 22.0
const CRASH_TIME := 0.30
const WAR_CRY_COOLDOWN := 16.0
# Poise (the design's "high stagger resistance"): she walks through light hits
# with a hit flash; at most one flinch every POISE_TIME, and only standing
# idle - never mid-walk or in her recovery stance (the player's punish window).
# The 8-hit chain still staggers her (rules.light_hit).
const POISE_TIME := 1.4
# Dodging her lane up close gets answered with the Earthbreaker (all lanes).
const LANE_DODGE_TIME := 0.7
const LANE_DODGE_RANGE := 170.0
# Lunges glide instead of teleporting.
const LUNGE_SPEED := 160.0
# Turning: only once the player is clearly past her centre.
const TURN_DEADZONE := 18.0
const PHASE3_ATTACK_SPEED := 1.25

signal defeated_down

static var _clips: Dictionary = {}

const LOCK_LIMIT := 3.0
var locked_for := 0.0
var host: Node = null
var rules = RulesScript.new()
var phase := 1
var state := "idle"
var st := 0.0                 # seconds in the current state
var cooldown := 1.0
var flags := {}
var clip := ""
var clip_t := 0.0
var clip_idx := 0
var clip_done := false
var rush_dir := -1
var rush_leg := 0
var rush_hit_player := false
var stun_left := 0.0
var approach_time := 0.0
var flash := 0.0
var war_cry_cd := 0.0
var pending := ""             # queued phase move: "phase2" (war cry) / "phase3" (berserk)
var holding_player := false
var is_dead := false
var cast_serial := 0
var _ring_hits := {}
var intro_extras: Array = []
var _intro_held: Sprite2D = null
var _intro_flung: Sprite2D = null
var _intro_fling_v := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var poise_t := 0.0
var lane_dodge_t := 0.0
var lunge_left := 0.0
var quake_cd := 0.0
var fx_top: Node2D = null
var active_rings: Array = []


func _init() -> void:
	if _clips.is_empty():
		_clips = JSON.parse_string(FileAccess.get_file_as_string("res://Menoga/clips.json"))
	var p := EnemyReactionProfile.new()
	p.base_offset = CELL_OFFSET
	p.lean_texture = SHEETS["Reactions"]
	p.lean_hframes = 4
	p.lean_vframes = 3
	p.lean_offset = CELL_OFFSET
	p.lean_frames = [0, 3]
	p.launchable = false
	p.knockdownable = false
	p.ground_texture = SHEETS["Reactions"]
	p.ground_hframes = 4
	p.ground_vframes = 3
	p.ground_offset = CELL_OFFSET
	p.kneel_frame = 10
	p.prone_frame = 11
	p.shadow_radius = Vector2(42.0, 7.0)
	set_reaction_profile(p)
	walk_speed = WALK_SPEED
	visual_scale = Vector2.ONE
	knockback_mult = 0.0
	base_tint = Color.WHITE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 4242
	play("guard")


func is_boss_body() -> bool:
	return true


func setup(game: Node, players: int = 1) -> void:
	# Hit body for the heroes' reach rule (demo.enemy_body_half): half the
	# standing silhouette in art px, measured like the thug's 36. Menoga is wider.
	set_meta("body_half", 53.0)
	host = game
	var life := int(round(BASE_LIFE * (1.0 + EXTRA_PLAYER_LIFE * maxf(0.0, float(players - 1)))))
	set_meta("base_life", life)
	set_meta("rank", "boss")
	set_meta("boss_name", "MENOGA")
	set_meta("tough", true)
	set_meta("archetype", "boss")


func _ready() -> void:
	fx_top = MenogaFx.new()
	fx_top.boss = self
	fx_top.z_as_relative = false
	fx_top.z_index = 20
	get_parent().add_child.call_deferred(fx_top)


func _exit_tree() -> void:
	if is_instance_valid(fx_top):
		fx_top.queue_free()
	for r in active_rings:
		if is_instance_valid(r):
			r.queue_free()
	active_rings.clear()
	super._exit_tree()


# ------------------------------------------------------------ clip player

func play(name: String) -> void:
	clip = name
	clip_t = 0.0
	clip_idx = 0
	clip_done = false
	_show_clip_frame()


func _clip_data() -> Dictionary:
	return _clips[clip]


func _show_clip_frame() -> void:
	var d := _clip_data()
	texture = SHEETS[str(d["sheet"])]
	hframes = 4
	vframes = 3
	offset = CELL_OFFSET
	rotation = 0.0
	var frames: Array = d["frames"]
	frame = int(frames[clampi(clip_idx, 0, frames.size() - 1)])


# Advance the clip; returns the events crossed this step (each once, even on skips).
func step_clip(dt: float, entry: bool = false) -> Array:
	var d := _clip_data()
	var frames: Array = d["frames"]
	var events: Dictionary = d["events"]
	var out: Array = []
	if entry and events.has("0"):
		out.append(events["0"])
	if clip_done:
		return out
	var prev := clip_idx
	if berserk() and clip in ["savage_combo", "backhand", "orc_toss", "earthbreaker", "rush_start", "turn"]:
		dt *= PHASE3_ATTACK_SPEED
	clip_t += dt
	var idx := floori(clip_t * float(d["fps"]))
	if bool(d["loop"]):
		clip_idx = idx % frames.size()
	else:
		if idx >= frames.size():
			idx = frames.size() - 1
			clip_done = clip_t * float(d["fps"]) >= float(frames.size())
		clip_idx = idx
		for i in range(prev + 1, idx + 1):
			if events.has(str(i)):
				out.append(events[str(i)])
	_show_clip_frame()
	return out


func clip_seconds(name: String) -> float:
	var d: Dictionary = _clips[name]
	return float((d["frames"] as Array).size()) / float(d["fps"])


# ------------------------------------------------ Thug visual overrides

func _sync_archetype_material() -> void:
	material = null


func guard() -> void:
	if clip != "guard":
		play("guard")


func show_hurt(_index: int) -> void:
	if clip != "lean":
		play("lean")


func _show_legion_panic() -> void:
	if clip != "stagger":
		play("stagger")


# Reuse walk for lane travel; the stride follows the distance moved.
func walk_to(goal: Vector2, dt: float) -> void:
	var before := position
	position = position.move_toward(goal, walk_speed * (1.25 if phase >= 3 else 1.0) * dt)
	var d := before.distance_to(position)
	if d < 0.001:
		if clip != "guard":
			play("guard")
		step_clip(dt)
		return
	if clip != "walk":
		play("walk")
	var stride := WALK_SPEED / 10.0
	travel = fmod(travel + d, stride * 8.0)
	clip_idx = floori(travel / stride) % 8
	_show_clip_frame()


func facing() -> int:
	return 1 if flip_h else -1


func face_player(p: Vector2) -> void:
	# Turn only once the player is clearly past her centre (no flip-flop when
	# they stand right above or below her).
	var dx := p.x - position.x
	if absf(dx) > TURN_DEADZONE:
		flip_h = dx > 0.0


func life_ratio() -> float:
	return float(get_meta("life", 0)) / maxf(1.0, float(get_meta("max_life", 1)))


func berserk() -> bool:
	return phase >= 3


func recovery_time() -> float:
	return 1.1 if phase == 1 else (0.75 if phase == 2 else 0.45)


# ----------------------------------------------- hits: lean, stagger, no launch

func _busy() -> bool:
	return state in ["combo", "rush_start", "charge", "turn", "backhand", "quake", "toss", "war_cry", "berserk"]


func has_super_armor() -> bool:
	return _busy() or state == "intro"


func _take_hit(attacker_facing: int, attack_id: Variant) -> bool:
	if reaction != null:
		reaction.mark_attack_applied(attack_id)
	if is_dead:
		return false
	flash = 0.08
	# Crash stun keeps its timer whatever hits land; intro and phase moves can't be broken.
	if state in ["intro", "crash", "dizzy", "berserk", "war_cry"]:
		return true
	var result: String = rules.light_hit()
	if result == "stagger":
		_release_player()
		flip_h = attacker_facing < 0
		_enter("stagger")
		play("stagger")
	elif not _busy() and state != "stagger" and state != "rest" and poise_t <= 0.0 and not _walking():
		poise_t = POISE_TIME
		_enter("lean")
		play("lean")
	return true


func _walking() -> bool:
	return state == "idle" and clip == "walk"


func apply_lean(_level: int, attacker_facing: int, _duration: float = 0.34, attack_id: Variant = null, _breaks_armor: bool = false) -> bool:
	return _take_hit(attacker_facing, attack_id)


func apply_launch(attacker_facing: int, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if is_ko:
		begin_knockdown()
		return true
	return _take_hit(attacker_facing, attack_id)   # launches are ignored


func apply_knockdown(attacker_facing: int, _duration: float = 0.78, _fall_duration: float = 0.16, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if is_ko:
		begin_knockdown()
		return true
	return _take_hit(attacker_facing, attack_id)


func apply_stomp(_attacker_facing: int, _is_ko: bool = false, _attack_id: Variant = null) -> bool:
	return false


func knock_down(_duration: float = KNOCKDOWN_TIME, _fall_duration: float = 0.0, attacker_facing: int = 0) -> void:
	_take_hit(attacker_facing, null)


func stagger(_duration: float, _breaks_armor: bool = false) -> void:
	_take_hit(-facing(), null)


func apply_shock(_facing_right: bool = false, _reduced_flash: bool = false) -> bool:
	_take_hit(-facing(), null)
	return false


func queue_post_shock_knockdown(_f: int, _d: float = 0.85, _fd: float = 0.16, is_ko: bool = false, _aid: Variant = null) -> void:
	if is_ko:
		begin_knockdown()


# Support holds and freezes work on her, but briefly.
func apply_freeze(source_id: String, duration: float) -> void:
	_release_player()
	super.apply_freeze(source_id, minf(duration, 1.0))


func apply_rift_hold(source_id: String, duration: float = RIFT_HOLD_SAFETY) -> void:
	_release_player()
	super.apply_rift_hold(source_id, minf(duration, 1.2))


func apply_legion_grab(source_id: String, duration: float = LEGION_GRAB_SAFETY) -> void:
	_release_player()
	super.apply_legion_grab(source_id, minf(duration, 1.2))


# ------------------------------------------------------------- defeat

func begin_knockdown(_lying: bool = false) -> void:
	if is_dead:
		return
	is_dead = true
	down = true
	clear_all_freezes()
	clear_all_rift_holds()
	clear_all_legion_grabs()
	_release_player()
	state = "dead"
	modulate = Color.WHITE
	play("defeat")
	defeated_down.emit()


# Holds the last defeat pose in front of the gate; never removed as a corpse.
func advance_knockdown(dt: float, _wall_bounds: Vector2 = Vector2(-1e9, 1e9), _clamp_x: bool = false) -> bool:
	_step_rings(dt)
	step_clip(dt)
	modulate = Color(1.6, 1.6, 1.6) if not clip_done and fmod(clip_t, 0.16) < 0.08 else Color.WHITE
	return false


# ------------------------------------------------------------- intro
# Thugs panic and run; she walks in, grabs one by the vest and throws it off
# screen, roars at the player, then drops into her guard.

func start_intro(extras: Array) -> void:
	intro_extras = extras
	flip_h = false
	_enter("intro")
	play("walk")


func intro_active() -> bool:
	return state == "intro"


func skip_intro() -> void:
	if state != "intro":
		return
	for x in intro_extras:
		if is_instance_valid(x):
			x.queue_free()
	intro_extras.clear()
	for x in [_intro_held, _intro_flung]:
		if is_instance_valid(x):
			x.queue_free()
	_intro_held = null
	_intro_flung = null
	position.x = 2300.0
	_enter("idle")
	play("guard")
	cooldown = 0.8


func intro_card_alpha() -> float:
	if state != "intro" or not flags.has("roar_t"):
		return 0.0
	return clampf((st - float(flags["roar_t"])) / 0.3, 0.0, 1.0)


func _step_intro(dt: float) -> void:
	const STOP_X := 2300.0
	for x in intro_extras:
		if not is_instance_valid(x) or x == _intro_held or x == _intro_flung:
			continue
		if st < 0.7:
			x.show_hurt(int(st * 6.0) % 2)
		else:
			x.flip_h = true
			x.walk_speed = 190.0
			x.walk_to(Vector2(x.position.x + 400.0, x.position.y), dt)
			if x.position.x > 2720.0:
				x.queue_free()
	if is_instance_valid(_intro_flung):
		_intro_fling_v.y += 900.0 * dt
		_intro_flung.position += _intro_fling_v * dt
		_intro_flung.rotation += 9.0 * dt
		if _intro_flung.position.x > 2760.0 or _intro_flung.position.y > 700.0:
			_intro_flung.queue_free()
			_intro_flung = null
	var sub: String = str(flags.get("sub", "wait"))
	match sub:
		"wait":
			if clip != "guard":
				play("guard")
			step_clip(dt)
			if st >= 0.9:
				flags["sub"] = "walk"
		"walk":
			walk_speed = WALK_SPEED * 1.6
			walk_to(Vector2(STOP_X, position.y), dt)
			walk_speed = WALK_SPEED
			for x in intro_extras:
				if is_instance_valid(x) and x != _intro_flung and not flags.has("tossed") and absf(x.position.x - position.x) < 44.0:
					_intro_held = x
					flags["sub"] = "toss"
					play("orc_toss")
					break
			if position.x <= STOP_X + 1.0 and flags.get("sub") == "walk":
				flags["sub"] = "roar"
		"toss":
			for ev in step_clip(dt):
				if ev == "release" and is_instance_valid(_intro_held):
					_intro_flung = _intro_held
					_intro_held = null
					_intro_fling_v = Vector2(520.0, -420.0)
					flags["tossed"] = true
					if host != null:
						host.boss_shake(0.12, 4.0)
			if is_instance_valid(_intro_held) and clip_idx >= 1 and clip_idx <= 7:
				_intro_held.position = position + _attach(clip_idx) + Vector2(0, 40)
				_intro_held.show_hurt(1)
			if clip_done:
				flags["sub"] = "walk" if position.x > STOP_X + 1.0 else "roar"
				if flags["sub"] == "walk":
					play("walk")
		"roar":
			if not flags.has("roar_t"):
				flags["roar_t"] = st
				play("war_cry")
				if host != null:
					host.boss_shake(0.4, 4.0)
			step_clip(dt)
			if clip_done and st - float(flags["roar_t"]) > 1.6:
				for x in intro_extras:
					if is_instance_valid(x):
						x.queue_free()
				intro_extras.clear()
				_enter("idle")
				play("guard")
				cooldown = 0.6


func _attach(playback_idx: int) -> Vector2:
	var a: Vector2 = TOSS_ATTACH[clampi(playback_idx - 1, 0, TOSS_ATTACH.size() - 1)]
	return Vector2(-a.x if flip_h else a.x, a.y)


# ------------------------------------------------------------- brain

func _enter(s: String) -> void:
	state = s
	st = 0.0
	flags.clear()
	if s == "quake":
		quake_cd = float(QUAKE_COOLDOWN[clampi(phase - 1, 0, 2)])


func boss_step(dt: float, player: Vector2, bounds: Vector2) -> void:
	flash = maxf(0.0, flash - dt)
	war_cry_cd = maxf(0.0, war_cry_cd - dt)
	poise_t = maxf(0.0, poise_t - dt)
	quake_cd = maxf(0.0, quake_cd - dt)
	if lunge_left > 0.0 and not is_dead:
		var step_px := minf(lunge_left, LUNGE_SPEED * dt)
		lunge_left -= step_px
		position.x = clampf(position.x + float(facing()) * step_px, bounds.x, bounds.y)
	_step_rings(dt)
	if is_dead:
		return
	st += dt
	if state == "intro":
		_step_intro(dt)
		_apply_tint()
		return
	# Safety net: no special holds a boss longer than LOCK_LIMIT in a row. If
	# something ever leaves a hold stuck, drop it so the fight can't freeze.
	if is_locked():
		locked_for += dt
		if locked_for > LOCK_LIMIT:
			clear_all_locks()
			locked_for = 0.0
	else:
		locked_for = 0.0
	if is_locked():
		_release_player()
		advance(dt, position, position, bounds, true)
		if not is_locked():
			_enter("idle")
			play("guard")
			cooldown = 0.4
		return
	var gap := player - position
	var behind := gap.x * float(facing()) < 0.0 and absf(gap.x) < 96.0 and absf(gap.y) < 30.0
	# Dodging her lane up close (during her attacks too) builds toward an
	# Earthbreaker answer; it fades while the player stands in front of her.
	if absf(gap.x) < LANE_DODGE_RANGE and absf(gap.y) >= LANE_TOL:
		lane_dodge_t += dt
	else:
		lane_dodge_t = maxf(0.0, lane_dodge_t - dt * 0.5)
	rules.tick(dt, behind)
	_check_phase()
	match state:
		"idle":
			_step_idle(dt, player, bounds)
		"lean":
			step_clip(dt)
			if clip_done:
				_enter("idle")
				play("guard")
				cooldown = maxf(cooldown, 0.35)
		"stagger":
			step_clip(dt)
			if clip_done:
				_enter("idle")
				play("guard")
				cooldown = 0.35
		"combo":
			_step_combo(dt, player, bounds)
		"quake":
			_step_quake(dt)
		"backhand":
			_step_backhand(dt, player)
		"rush_start":
			step_clip(dt)
			if fmod(st, 0.22) < dt and host != null:
				host.boss_dust(position, -rush_dir)
			if clip_done:
				flip_h = rush_dir > 0
				_enter("charge")
				play("charge")
		"charge":
			_step_charge(dt, player, bounds)
		"turn":
			for ev in step_clip(dt):
				if ev == "reverse":
					rush_dir = -rush_dir
					flip_h = rush_dir > 0
			if clip_done:
				_enter("charge")
				play("charge")
		"crash":
			step_clip(dt)
			stun_left -= dt
			if st >= CRASH_TIME:
				_enter("dizzy")
				play("dizzy")
		"dizzy":
			step_clip(dt)
			stun_left -= dt
			if stun_left <= 0.0:
				_enter("recover")
				play("recover")
		"recover":
			step_clip(dt)
			if clip_done:
				_rest()
		"toss":
			_step_toss(dt, player)
		"war_cry":
			for ev in step_clip(dt):
				if ev == "summon" and host != null:
					var want: int = rules.spawn_count(host.boss_add_count())
					if want > 0:
						host.boss_summon_adds(want)
			if st < dt * 1.5 and host != null:
				host.boss_shake(0.45, 5.0)
				host.boss_roar_push(position)
			if clip_done:
				_rest(0.35)
		"berserk":
			for ev in step_clip(dt):
				if ev == "enrage" and host != null:
					host.boss_shake(0.5, 7.0)
					host.boss_roar_push(position)
			if clip_done:
				_rest(0.3)
		"rest":
			if clip != "guard":
				play("guard")
			step_clip(dt)
			if st >= float(flags.get("dur", recovery_time())):
				_enter("idle")
	position.x = clampf(position.x, bounds.x, bounds.y)
	position.y = clampf(position.y, float(host.STREET_TOP_Y) if host != null and "STREET_TOP_Y" in host else 373.0, 520.0)
	_apply_tint()


func _rest(dur: float = -1.0) -> void:
	_enter("rest")
	flags["dur"] = recovery_time() if dur < 0.0 else dur
	play("guard")


func _apply_tint() -> void:
	if is_frozen():
		return
	var c := Color.WHITE
	if berserk():
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
		c = Color(1.0 + 0.16 * pulse, 0.93 - 0.08 * pulse, 0.9 - 0.08 * pulse)
	if flash > 0.0:
		c = Color(1.7, 1.7, 1.7)
	modulate = c


func _check_phase() -> void:
	var r := life_ratio()
	if phase == 1 and r <= PHASE2_AT:
		phase = 2
		pending = "phase2"
	elif phase == 2 and r <= PHASE3_AT:
		phase = 3
		pending = "phase3"


func _player_free() -> bool:
	return host != null and host.boss_player_hittable()


func _step_idle(dt: float, player: Vector2, bounds: Vector2) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	var gap := player - position
	var adx := absf(gap.x)
	var ady := absf(gap.y)
	if pending != "" and cooldown <= 0.3:
		var kind := pending
		pending = ""
		if kind == "phase3":
			_enter("berserk")
			play("berserk")
		else:
			_enter("war_cry")
			play("war_cry")
			war_cry_cd = WAR_CRY_COOLDOWN
		return
	if cooldown <= 0.0:
		if lane_dodge_t >= LANE_DODGE_TIME and quake_cd <= 0.0:
			lane_dodge_t = 0.0
			face_player(player)
			_enter("quake")
			play("earthbreaker")
			return
		if rules.consume_backhand():
			_enter("backhand")
			play("backhand")
			return
		face_player(player)
		if phase >= 2 and war_cry_cd <= 0.0 and host != null and host.boss_add_count() == 0 and rng.randf() < 0.3:
			war_cry_cd = WAR_CRY_COOLDOWN
			_enter("war_cry")
			play("war_cry")
			return
		if ady < LANE_TOL and adx < 80.0:
			if phase >= 2 and rng.randf() < 0.38:
				_enter("toss")
				play("orc_toss")
			else:
				_enter("combo")
				play("savage_combo")
			return
		if ady < 26.0 and adx > 210.0 and rng.randf() < 0.75:
			_start_rush(player)
			return
		# Mid range: a short rush now and then, so backing off isn't safe either.
		if ady < 26.0 and adx > 120.0 and rng.randf() < 0.6 * dt:
			_start_rush(player)
			return
		if phase >= 2 and adx < 240.0 and quake_cd <= 0.0 and rng.randf() < 0.9 * dt:
			_enter("quake")
			play("earthbreaker")
			return
		approach_time += dt
		if approach_time > 3.0:
			approach_time = 0.0
			if ady < 30.0:
				_start_rush(player)
			elif phase >= 2:
				_enter("quake")
				play("earthbreaker")
			return
	var side := -1.0 if gap.x > 0.0 else 1.0
	var goal := Vector2(player.x + side * 60.0, player.y)
	if adx > 260.0:
		goal.x = position.x + signf(gap.x) * 80.0   # line up the lane before closing in
	goal.x = clampf(goal.x, bounds.x, bounds.y)
	face_player(player)
	walk_to(goal, dt)


func _strike(player: Vector2, reach: float, dmg: int, kind: String, lunge: float, bounds: Vector2) -> void:
	lunge_left += lunge                     # glides over the next frames
	var gap := player - position
	var fwd := gap.x * float(facing())
	if fwd >= -12.0 and fwd <= reach and absf(gap.y) < LANE_TOL and host != null:
		host.boss_hit_player(dmg, position.x, kind)


# --- Savage Combo: jab (2), cross (4), hammer fist (10, knocks down)
func _step_combo(dt: float, player: Vector2, bounds: Vector2) -> void:
	for ev in step_clip(dt):
		match ev:
			"jab":
				_strike(player, 92.0, DMG_PUNCH, "jab", 8.0, bounds)
				if _dodged_lane(player):
					return
			"cross":
				_strike(player, 96.0, DMG_PUNCH, "cross", 8.0, bounds)
				if _dodged_lane(player):
					return
			"hammer":
				if host != null:
					host.boss_shake(0.12, 5.0)
				_strike(player, 84.0, DMG_HAMMER, "hammer", 4.0, bounds)
	if clip_done:
		_rest()


# --- Earthbreaker: stationary ground waves from the impact point
# The player stepped out of her lane mid-combo but stayed close: she reads it
# and cancels the rest of the combo into the Earthbreaker (all lanes).
const COMBO_CANCEL_CHANCE := [0.3, 0.5, 0.65]
# The Earthbreaker can be outrun (0.7 s wind-up, 480 px reach) but not dodged
# by a lane step, so ration it: at most once per QUAKE_COOLDOWN.
const QUAKE_COOLDOWN := [4.5, 4.5, 3.0]


func _dodged_lane(player: Vector2) -> bool:
	var gap := player - position
	if absf(gap.y) < LANE_TOL or absf(gap.x) > LANE_DODGE_RANGE or quake_cd > 0.0:
		return false
	if rng.randf() >= float(COMBO_CANCEL_CHANCE[clampi(phase - 1, 0, 2)]):
		return false
	lunge_left = 0.0
	face_player(player)
	_enter("quake")
	play("earthbreaker")
	return true


func _step_quake(dt: float) -> void:
	for ev in step_clip(dt):
		if ev == "start_rings":
			_spawn_rings()
	if clip_done:
		_rest(recovery_time() + 0.15)


func _spawn_rings() -> void:
	if host == null:
		return
	cast_serial += 1
	var rings: Node2D = RingsScript.new()
	rings.z_index = -1
	rings.position = position + Vector2(float(facing()) * 34.0, 0.0)
	rings.set_meta("cast", cast_serial)
	rings.wave.connect(_on_ring_wave.bind(rings))
	host.add_child(rings)
	rings.set_physics_process(false)   # stepped by boss_step, like every other kit
	rings.start(3 if berserk() else 1)
	active_rings.append(rings)
	host.boss_shake(0.18, 7.0)


func _step_rings(dt: float) -> void:
	for r in active_rings.duplicate():
		if not is_instance_valid(r):
			active_rings.erase(r)
			continue
		r._physics_process(dt)
		if r.age < 0.0:
			active_rings.erase(r)
			r.queue_free()


func _on_ring_wave(index: int, radius: float, rings: Node2D) -> void:
	if host == null or not is_instance_valid(rings):
		return
	var key := "%d:%d" % [int(rings.get_meta("cast")), index]
	if _ring_hits.has(key):
		return
	if rules.ring_hit(host.feet - rings.position, radius) and _player_free():
		_ring_hits[key] = true
		host.boss_hit_player(DMG_QUAKE, rings.position.x, "earthbreaker")


# --- Spinning Backhand: after one second behind her
func _step_backhand(dt: float, player: Vector2) -> void:
	for ev in step_clip(dt):
		if ev == "sweep":
			var gap := player - position
			if absf(gap.x) < 100.0 and absf(gap.y) < 30.0 and host != null:
				host.boss_hit_player(DMG_BACKHAND, position.x, "backhand")
	if clip_idx >= 3 and not flags.has("turned"):
		flags["turned"] = true
		face_player(player)
	if clip_done:
		_rest()


# --- Bull Rush
func _start_rush(player: Vector2) -> void:
	face_player(player)
	rush_dir = facing()
	rush_leg = 1
	rush_hit_player = false
	approach_time = 0.0
	_enter("rush_start")
	play("rush_start")


func _step_charge(dt: float, player: Vector2, bounds: Vector2) -> void:
	step_clip(dt)
	position.x += float(rush_dir) * RUSH_SPEED * (1.1 if berserk() else 1.0) * dt
	var gap := player - position
	if not rush_hit_player and absf(gap.x) < 48.0 and absf(gap.y) < 24.0 and _player_free():
		rush_hit_player = true
		host.boss_hit_player(DMG_RUSH, position.x - float(rush_dir) * 60.0, "bull_rush")
	var wall := bounds.y if rush_dir > 0 else bounds.x
	if (rush_dir > 0 and position.x >= wall) or (rush_dir < 0 and position.x <= wall):
		position.x = wall
		if rush_hit_player:
			_rest(recovery_time() + 0.2)      # hit someone: skid to a stop, no crash
			return
		var secs: float = rules.crash_seconds(phase, rush_leg)
		if secs <= 0.0:
			rush_leg += 1
			_enter("turn")
			play("turn")
			return
		stun_left = secs
		if host != null:
			host.boss_shake(0.3, 9.0)
			host.boss_crash_fx(position, rush_dir)
		_enter("crash")
		play("wall_crash")
		flip_h = rush_dir > 0


func stunned_stars() -> bool:
	return state == "dizzy" or state == "crash"


# --- Orc Toss: grab on 1, carry, release on 8
func _step_toss(dt: float, player: Vector2) -> void:
	for ev in step_clip(dt):
		if ev == "grab":
			var gap := player - position
			var fwd := gap.x * float(facing())
			if fwd >= -10.0 and fwd < 80.0 and absf(gap.y) < 22.0 and host != null and host.boss_try_grab(self):
				holding_player = true
			else:
				_rest(recovery_time() + 0.5)   # missed: abort, long punish window
				return
		elif ev == "release":
			if holding_player and host != null:
				holding_player = false
				host.boss_throw_player(facing(), DMG_TOSS)
	if holding_player and host != null and clip_idx >= 1 and clip_idx <= 7:
		host.boss_hold_frame(self, clip_idx, _attach(clip_idx))
	if clip_done:
		_release_player()
		_rest()


func _release_player() -> void:
	if holding_player and host != null:
		host.boss_release_player()
	holding_player = false


func roaring() -> bool:
	return state == "war_cry" or state == "berserk"


# ------------------------------------------------------------- FX overlay

class MenogaFx extends Node2D:
	var boss: Sprite2D = null
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		if not is_instance_valid(boss):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(boss) or boss.is_dead:
			return
		var p: Vector2 = boss.position
		var sc: float = boss.scale.y
		if boss.stunned_stars():
			var head := p + Vector2(0, -150 * sc)
			for i in 4:
				var ang := _t * 5.0 + float(i) * TAU / 4.0
				_star(head + Vector2(cos(ang) * 26.0, sin(ang) * 7.0), 5.0, Color(1.0, 0.92, 0.3))
		if boss.berserk():
			var pulse := 0.5 + 0.5 * sin(_t * 8.0)
			draw_set_transform(p, 0.0, Vector2(1.0, 0.25))
			draw_arc(Vector2.ZERO, 46.0 * sc, 0.0, TAU, 48, Color(1.0, 0.12, 0.05, 0.35 + 0.25 * pulse), 4.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + TAU * float(i) / 10.0
			var rr := r if i % 2 == 0 else r * 0.45
			pts.append(c + Vector2(cos(a) * rr, sin(a) * rr))
		draw_colored_polygon(pts, col)
