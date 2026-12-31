extends "res://thug.gd"
# AXEL GRAVES, "Breaker": Level 1 mini-boss (Zone 2, wave 6), in IRON JAW's slot.
#
# A Thug underneath (rank "miniboss": 15% support cap, mini-boss bar), driven
# by boss_step() like Menoga. Art and timing come from the Breaker kit:
# Breaker.tres (frames per clip), clips.json (fps, loop, zero-based events with
# proposed damage), art/impact.png, art/oil_barrel.png, art/wooden_crate.png.
# Faces LEFT; flip_h = true faces right.
#
# Moves: Steel Knuckles (jab 1, cross 1, heavy 2), Shoulder Check (charge 3,
# one hit per target, stops on "stop"), Concrete Crusher (oval shockwave 3,
# chained after the Shoulder Check in rage), Barrel / Crate Toss (picks up a
# real street prop and throws it, 2), Headbutt (grab on contact, 2).
# At half HP he sheds the vest: rage clips, 25% faster. KO drops a lucky crate.

const FRAMES := preload("res://Breaker/Breaker.tres")
const IMPACT_TEX := preload("res://Breaker/art/impact.png")
const BARREL_TEX := preload("res://Breaker/art/oil_barrel.png")
const CRATE_TEX := preload("res://Breaker/art/wooden_crate.png")
const PropScript := preload("res://zone2/prop.gd")
const CELL_OFFSET := Vector2(0, -82)

const BASE_LIFE := 36   # was 24: two specials and a support could end him before his moves showed
const WALK_SPEED := 70.0
const RUN_SPEED := 150.0
const CHARGE_SPEED := 430.0
const LANE_TOL := 22.0
const POISE_MAX := 8
const POISE_IMMUNE := 3.0
const LAUNCH_IMMUNE := 2.0

static var _clips: Dictionary = {}

const LOCK_LIMIT := 3.0
var locked_for := 0.0
var host: Node = null
var rage := false
var state := "idle"
var st := 0.0
var cooldown := 1.2
var flags := {}
var clip := ""
var clip_t := 0.0
var clip_idx := 0
var clip_done := false
var chain := 0
var chain_left := 0.0
var poise_immune := 0.0
var launch_immune := 0.0
var flash := 0.0
var is_dead := false
var holding_player := false
var target_prop: Node2D = null
var charge_hit := false
var _air_t := 0.0
var _air_dir := 1
var _air_from := 0.0
var rng := RandomNumberGenerator.new()
var fx_nodes: Array = []


func _init() -> void:
	if _clips.is_empty():
		_clips = JSON.parse_string(FileAccess.get_file_as_string("res://Breaker/clips.json"))
	var p := EnemyReactionProfile.new()
	p.base_offset = CELL_OFFSET
	p.launchable = false
	p.knockdownable = false
	p.shadow_radius = Vector2(36.0, 6.0)
	set_reaction_profile(p)
	walk_speed = WALK_SPEED
	visual_scale = Vector2.ONE
	knockback_mult = 0.5
	base_tint = Color.WHITE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 1717
	play("guard")


func is_boss_body() -> bool:
	return true


func setup(game: Node, players: int = 1) -> void:
	# Hit body for the heroes' reach rule (demo.enemy_body_half): half the
	# standing silhouette in art px, measured like the thug's 36. Axel is wider.
	set_meta("body_half", 46.0)
	host = game
	var life := int(round(BASE_LIFE * (1.0 + 0.65 * maxf(0.0, float(players - 1)))))
	set_meta("base_life", life)
	set_meta("rank", "miniboss")
	set_meta("boss_name", "AXEL GRAVES")
	set_meta("tough", true)
	set_meta("archetype", "breaker")
	set_meta("no_drop_roll", true)     # his lucky crate is the reward


func _exit_tree() -> void:
	for n in fx_nodes:
		if is_instance_valid(n):
			n.queue_free()
	fx_nodes.clear()
	super._exit_tree()


# ------------------------------------------------------------ clip player

func _full(name: String) -> String:
	var pre := "rage_" if rage else "vest_"
	if name == "defeat":
		pre = "rage_"
	return pre + name


func play(name: String) -> void:
	clip = _full(name)
	clip_t = 0.0
	clip_idx = 0
	clip_done = false
	_show()


func _show() -> void:
	var tex: Texture2D = FRAMES.get_frame_texture(clip, clampi(clip_idx, 0, FRAMES.get_frame_count(clip) - 1))
	texture = tex
	hframes = 1
	vframes = 1
	frame = 0
	offset = CELL_OFFSET
	rotation = 0.0


# Advance; returns events crossed this step, each once.
func step_clip(dt: float) -> Array:
	var d: Dictionary = _clips[clip]
	var count := FRAMES.get_frame_count(clip)
	var events: Dictionary = d["events"]
	var out: Array = []
	if clip_done:
		return out
	var prev := clip_idx
	clip_t += dt
	var idx := floori(clip_t * float(d["fps"]))
	if bool(d["loop"]):
		clip_idx = idx % count
	else:
		if idx >= count:
			idx = count - 1
			clip_done = clip_t * float(d["fps"]) >= float(count)
		clip_idx = idx
		for i in range(prev + 1, idx + 1):
			if events.has(str(i)):
				out.append(str(events[str(i)]))
	_show()
	return out


static func event_damage(ev: String) -> int:
	var parts := ev.split("_")
	return int(parts[parts.size() - 1]) if parts.size() > 1 and parts[parts.size() - 1].is_valid_int() else 0


static func event_name(ev: String) -> String:
	var parts := ev.split("_")
	if parts.size() > 1 and parts[parts.size() - 1].is_valid_int():
		parts.resize(parts.size() - 1)
	return "_".join(parts)


# ------------------------------------------------ Thug visual overrides

func _sync_archetype_material() -> void:
	material = null


func guard() -> void:
	if not clip.ends_with("guard"):
		play("guard")


func show_hurt(_index: int) -> void:
	if not clip.ends_with("hit"):
		play("hit")


func _show_legion_panic() -> void:
	if not clip.ends_with("stagger"):
		play("stagger")


func walk_to(goal: Vector2, dt: float) -> void:
	var before := position
	var run := position.distance_to(goal) > 260.0
	var spd := (RUN_SPEED if run else WALK_SPEED) * (1.25 if rage else 1.0)
	position = position.move_toward(goal, spd * dt)
	if before.distance_to(position) < 0.001:
		if not clip.ends_with("guard"):
			play("guard")
		step_clip(dt)
		return
	var want := "run" if run else "walk"
	if not clip.ends_with(want):
		play(want)
	step_clip(dt)


func facing() -> int:
	return 1 if flip_h else -1


func face_to(x: float) -> void:
	flip_h = x > position.x


func life_ratio() -> float:
	return float(get_meta("life", 0)) / maxf(1.0, float(get_meta("max_life", 1)))


func recovery_time() -> float:
	return 0.7 if rage else 1.0


# ----------------------------------------------- hits

func _busy() -> bool:
	return state in ["knuckles", "charge", "crusher", "toss", "headbutt", "shed"]


func has_super_armor() -> bool:
	return _busy()


func _light_hit(attacker_facing: int, attack_id: Variant) -> bool:
	if reaction != null:
		reaction.mark_attack_applied(attack_id)
	if is_dead:
		return false
	flash = 0.08
	if state in ["shed", "launch", "land", "shock"]:
		return true
	if str(attack_id).begins_with("hydrant"):
		_interrupt("stagger", attacker_facing)
		return true
	if poise_immune <= 0.0:
		chain += 1
		chain_left = 0.8
		if chain >= POISE_MAX:
			chain = 0
			poise_immune = POISE_IMMUNE
			_interrupt("stagger", attacker_facing)
			return true
	if not _busy() and state != "stagger":
		_interrupt("hit", attacker_facing)
	return true


func _interrupt(s: String, attacker_facing: int) -> void:
	_release_player()
	_drop_target()
	flip_h = attacker_facing < 0
	_enter(s)
	play(s)


func apply_lean(_level: int, attacker_facing: int, _duration: float = 0.34, attack_id: Variant = null, _breaks_armor: bool = false) -> bool:
	return _light_hit(attacker_facing, attack_id)


# Finishers can launch him (unlike Menoga), but not while he's mid-attack or again for 2 s.
func apply_launch(attacker_facing: int, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if reaction != null:
		reaction.mark_attack_applied(attack_id)
	if is_ko:
		begin_knockdown()
		return true
	if _busy() or launch_immune > 0.0 or state in ["launch", "land", "shed"]:
		return _light_hit(attacker_facing, attack_id)
	flash = 0.08
	launch_immune = LAUNCH_IMMUNE
	_release_player()
	_drop_target()
	_air_t = 0.0
	_air_dir = attacker_facing
	_air_from = position.x
	flip_h = attacker_facing < 0
	_enter("launch")
	play("launch")
	return true


func apply_knockdown(attacker_facing: int, _duration: float = 0.78, _fall_duration: float = 0.16, is_ko: bool = false, attack_id: Variant = null) -> bool:
	return apply_launch(attacker_facing, is_ko, attack_id)


func apply_stomp(_attacker_facing: int, _is_ko: bool = false, _attack_id: Variant = null) -> bool:
	return false


func knock_down(_duration: float = KNOCKDOWN_TIME, _fall_duration: float = 0.0, attacker_facing: int = 0) -> void:
	apply_launch(attacker_facing, false, null)


func stagger(_duration: float, _breaks_armor: bool = false) -> void:
	_light_hit(-facing(), null)


# Fusebox: shock pose loop for a second (the game draws the arcs).
func apply_shock(_facing_right: bool = false, _reduced_flash: bool = false) -> bool:
	if is_dead or state == "shed":
		return false
	_release_player()
	_drop_target()
	_enter("shock")
	play("shock")
	return false


func queue_post_shock_knockdown(_f: int, _d: float = 0.85, _fd: float = 0.16, is_ko: bool = false, _aid: Variant = null) -> void:
	if is_ko:
		begin_knockdown()


func apply_freeze(source_id: String, duration: float) -> void:
	_release_player()
	super.apply_freeze(source_id, minf(duration, 1.5))


func apply_rift_hold(source_id: String, duration: float = RIFT_HOLD_SAFETY) -> void:
	_release_player()
	super.apply_rift_hold(source_id, minf(duration, 1.8))


func apply_legion_grab(source_id: String, duration: float = LEGION_GRAB_SAFETY) -> void:
	_release_player()
	super.apply_legion_grab(source_id, minf(duration, 1.8))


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
	_drop_target()
	state = "dead"
	modulate = Color.WHITE
	play("defeat")


# Plays rage_defeat once, drops the lucky crate on its event, then holds and fades.
func advance_knockdown(dt: float, _wall_bounds: Vector2 = Vector2(-1e9, 1e9), _clamp_x: bool = false) -> bool:
	_step_fx(dt)
	for ev in step_clip(dt):
		if ev == "lucky_crate" and host != null:
			host.breaker_drop_lucky_crate(position + Vector2(float(facing()) * 50.0, 0.0))
	if not clip_done:
		modulate = Color(1.6, 1.6, 1.6) if fmod(clip_t, 0.16) < 0.08 else Color.WHITE
		return false
	modulate = Color.WHITE
	flags["fade"] = float(flags.get("fade", 0.0)) + dt
	modulate.a = clampf(1.0 - (float(flags["fade"]) - 1.5) / 0.8, 0.0, 1.0)
	return modulate.a <= 0.0 and fx_nodes.is_empty()


# ------------------------------------------------------------- brain

func _enter(s: String) -> void:
	state = s
	st = 0.0
	flags.clear()


func _rest(dur: float = -1.0) -> void:
	_enter("rest")
	flags["dur"] = recovery_time() if dur < 0.0 else dur
	play("guard")


func boss_step(dt: float, player: Vector2, bounds: Vector2) -> void:
	flash = maxf(0.0, flash - dt)
	poise_immune = maxf(0.0, poise_immune - dt)
	launch_immune = maxf(0.0, launch_immune - dt)
	chain_left = maxf(0.0, chain_left - dt)
	if chain_left <= 0.0:
		chain = 0
	_step_fx(dt)
	if is_dead:
		return
	st += dt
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
		_drop_target()
		advance(dt, position, position, bounds, true)
		if not is_locked():
			_enter("idle")
			play("guard")
			cooldown = 0.4
		return
	if not rage and life_ratio() <= 0.5 and state in ["idle", "rest", "hit"]:
		_release_player()
		_drop_target()
		_enter("shed")
		play("shed_vest")
	match state:
		"idle":
			_step_idle(dt, player, bounds)
		"rest":
			if not clip.ends_with("guard"):
				play("guard")
			step_clip(dt)
			if st >= float(flags.get("dur", recovery_time())):
				_enter("idle")
		"hit", "stagger":
			step_clip(dt)
			if clip_done:
				_enter("idle")
				cooldown = 0.3
		"shock":
			step_clip(dt)
			if st >= 1.0:
				_rest(0.3)
		"launch":
			_step_launch(dt, bounds)
		"land":
			step_clip(dt)
			if clip_done:
				_rest(0.4)
		"shed":
			for ev in step_clip(dt):
				if ev == "phase_two":
					rage = true
					if host != null:
						host.boss_shake(0.35, 6.0)
			if clip_done:
				rage = true
				_rest(0.3)
		"knuckles":
			_step_knuckles(dt, player, bounds)
		"charge":
			_step_charge(dt, player, bounds)
		"crusher":
			_step_crusher(dt, player)
		"toss":
			_step_toss(dt, player, bounds)
		"fetch":
			_step_fetch(dt, player, bounds)
		"headbutt":
			_step_headbutt(dt, player)
	position.x = clampf(position.x, bounds.x, bounds.y)
	position.y = clampf(position.y, float(host.STREET_TOP_Y) if host != null and "STREET_TOP_Y" in host else 373.0, 520.0)
	modulate = Color(1.7, 1.7, 1.7) if flash > 0.0 else base_tint


func _step_idle(dt: float, player: Vector2, bounds: Vector2) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	var gap := player - position
	var adx := absf(gap.x)
	var ady := absf(gap.y)
	face_to(player.x)
	if cooldown <= 0.0:
		if ady < LANE_TOL and adx < 80.0:
			if rng.randf() < 0.35:
				_enter("headbutt")
				play("headbutt")
			else:
				_enter("knuckles")
				play("steel_knuckles")
			return
		if ady < 26.0 and adx > 170.0 and rng.randf() < 0.55:
			_enter("charge")
			play("shoulder_check")
			charge_hit = false
			return
		if rage and adx < 150.0 and ady < 50.0 and rng.randf() < 0.5:
			_enter("crusher")
			play("concrete_crusher")
			return
		if host != null and rng.randf() < 0.45:
			var p: Node2D = host.breaker_find_prop(position, 300.0)
			if p != null:
				target_prop = p
				_enter("fetch")
				return
		flags["wait"] = float(flags.get("wait", 0.0)) + dt
		if float(flags["wait"]) > 2.5 and ady < 30.0:
			_enter("charge")
			play("shoulder_check")
			charge_hit = false
			return
	var side := -1.0 if gap.x > 0.0 else 1.0
	var goal := Vector2(clampf(player.x + side * 62.0, bounds.x, bounds.y), player.y)
	walk_to(goal, dt)
	face_to(player.x)


# --- Steel Knuckles: jab, cross, heavy (knockdown)
func _step_knuckles(dt: float, player: Vector2, bounds: Vector2) -> void:
	for ev in step_clip(dt):
		var dmg := event_damage(ev)
		match event_name(ev):
			"jab":
				_strike(player, 90.0, dmg, "jab", 6.0, bounds)
			"cross":
				_strike(player, 94.0, dmg, "cross", 6.0, bounds)
			"heavy":
				if host != null:
					host.boss_shake(0.12, 5.0)
				_strike(player, 92.0, dmg, "hammer", 6.0, bounds)
	if clip_done:
		_rest()


func _strike(player: Vector2, reach: float, dmg: int, kind: String, lunge: float, bounds: Vector2) -> void:
	position.x = clampf(position.x + float(facing()) * lunge, bounds.x, bounds.y)
	var gap := player - position
	var fwd := gap.x * float(facing())
	if fwd >= -12.0 and fwd <= reach and absf(gap.y) < LANE_TOL and host != null:
		host.boss_hit_player(dmg, position.x, kind)


# --- Shoulder Check: charge hit from "charge" to "stop", once per target
func _step_charge(dt: float, player: Vector2, bounds: Vector2) -> void:
	for ev in step_clip(dt):
		var n := event_name(ev)
		if n == "charge":
			flags["active"] = true
			flags["dmg"] = event_damage(ev)
		elif n == "stop":
			flags["active"] = false
	if bool(flags.get("active", false)):
		position.x = clampf(position.x + float(facing()) * CHARGE_SPEED * (1.15 if rage else 1.0) * dt, bounds.x, bounds.y)
		var gap := player - position
		if not charge_hit and absf(gap.x) < 50.0 and absf(gap.y) < 24.0 and host != null and host.boss_player_hittable():
			charge_hit = true
			host.boss_hit_player(int(flags.get("dmg", 3)), position.x - float(facing()) * 60.0, "bull_rush")
	if clip_done:
		if rage:
			face_to(player.x)
			_enter("crusher")
			play("concrete_crusher")
		else:
			_rest()


# --- Concrete Crusher: impact 44 px forward, oval shockwave
func _step_crusher(dt: float, player: Vector2) -> void:
	for ev in step_clip(dt):
		if event_name(ev) == "shockwave":
			var at := position + Vector2(float(facing()) * 44.0, 0.0)
			_spawn_impact(at)
			if host != null:
				host.boss_shake(0.25, 8.0)
				var d := Vector2((player.x - at.x) / 110.0, (player.y - at.y) / 34.0)
				if d.length() <= 1.0:
					host.boss_hit_player(event_damage(ev), at.x, "earthbreaker")
	if clip_done:
		_rest(recovery_time() + 0.2)


# --- Barrel / Crate Toss: walk to a real prop, lift it (prop removed), throw it
func _step_fetch(dt: float, player: Vector2, bounds: Vector2) -> void:
	if not is_instance_valid(target_prop) or not target_prop.intact or st > 4.0:
		_drop_target()
		_enter("idle")
		cooldown = 0.3
		return
	var side := -1.0 if player.x > target_prop.position.x else 1.0     # stand on the far side, facing the player
	var goal := Vector2(clampf(target_prop.position.x + side * 40.0, bounds.x, bounds.y), target_prop.position.y)
	walk_to(goal, dt)
	if position.distance_to(goal) < 4.0:
		face_to(target_prop.position.x)
		var kind: String = str(target_prop.kind)
		flags["kind"] = kind
		_enter("toss")
		flags["kind"] = kind
		play("toss_barrel" if kind == "barrel" else "toss_crate")


func _step_toss(dt: float, player: Vector2, _bounds: Vector2) -> void:
	for ev in step_clip(dt):
		var n := event_name(ev)
		if n == "lift":
			if is_instance_valid(target_prop) and target_prop.intact and host != null:
				host.breaker_lift_prop(target_prop)
				target_prop = null
				flags["holding"] = true
			else:
				_drop_target()
				_rest(0.5)          # someone broke it first
				return
		elif n == "throw" and bool(flags.get("holding", false)):
			flags["holding"] = false
			face_to(player.x)
			_spawn_throw(str(flags.get("kind", "crate")), event_damage(ev))
	if st > 0.25 and st < 0.6:
		face_to(player.x)
	if clip_done:
		_rest()


func _drop_target() -> void:
	target_prop = null


# --- Headbutt: grab on contact only, headbutt, release
func _step_headbutt(dt: float, player: Vector2) -> void:
	for ev in step_clip(dt):
		var n := event_name(ev)
		if n == "grab":
			var gap := player - position
			var fwd := gap.x * float(facing())
			if fwd >= -8.0 and fwd < 72.0 and absf(gap.y) < 20.0 and host != null and host.boss_grab_front(self):
				holding_player = true
			else:
				_rest(recovery_time() + 0.4)      # missed: cancel
				return
		elif n == "headbutt" and holding_player and host != null:
			host.boss_shake(0.15, 6.0)
			flags["butt"] = event_damage(ev)
		elif n == "release" and holding_player and host != null:
			holding_player = false
			host.boss_release_front(int(flags.get("butt", 2)), position.x)
	if holding_player and host != null:
		host.boss_hold_front(self)
	if clip_done:
		_release_player()
		_rest()


func _release_player() -> void:
	if holding_player and host != null:
		host.boss_release_player()
	holding_player = false


# --- Launch: game supplies the arc, hold the last frame until floor contact, then land
func _step_launch(dt: float, bounds: Vector2) -> void:
	_air_t += dt
	const DUR := 0.62
	var u := clampf(_air_t / DUR, 0.0, 1.0)
	position.x = clampf(_air_from + float(_air_dir) * 70.0 * u, bounds.x, bounds.y)
	step_clip(dt)
	offset = CELL_OFFSET - Vector2(0.0, 4.0 * 70.0 * u * (1.0 - u) / maxf(0.2, scale.y))
	if u >= 1.0:
		offset = CELL_OFFSET
		if host != null:
			host.boss_shake(0.15, 5.0)
		_enter("land")
		play("land")


# ---------------------------------------------------------------- FX

func _spawn_impact(at: Vector2) -> void:
	if host == null:
		return
	var s := Sprite2D.new()
	s.texture = IMPACT_TEX
	s.hframes = 4
	s.vframes = 2
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = at
	s.scale = scale
	s.z_index = -1
	s.set_meta("fx", "impact")
	s.set_meta("t", 0.0)
	host.add_child(s)
	fx_nodes.append(s)


# Thrown prop: starts at the hands (68 forward, 100 up), arcs down along his lane.
func _spawn_throw(kind: String, dmg: int) -> void:
	if host == null:
		return
	var s := Sprite2D.new()
	var barrel := kind == "barrel"
	s.texture = BARREL_TEX if barrel else CRATE_TEX
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var size := Vector2(38, 56) if barrel else Vector2(38, 38)
	s.scale = Vector2(size.x / float(s.texture.get_width()), size.y / float(s.texture.get_height()))
	s.rotation = PI * 0.5 * float(facing()) if barrel else 0.0
	var sc := scale.y
	s.position = position + Vector2(float(facing()) * 68.0 * sc, -100.0 * sc)
	s.set_meta("fx", "throw")
	s.set_meta("kind", kind)
	s.set_meta("ground_y", position.y)
	s.set_meta("height", 100.0 * sc)
	s.set_meta("vy", -140.0)
	s.set_meta("vx", 380.0 * float(facing()))
	s.set_meta("dmg", dmg)
	s.set_meta("hit", false)
	host.add_child(s)
	fx_nodes.append(s)


func _step_fx(dt: float) -> void:
	for s in fx_nodes.duplicate():
		if not is_instance_valid(s):
			fx_nodes.erase(s)
			continue
		var kind: String = str(s.get_meta("fx"))
		if kind == "impact":
			var t: float = float(s.get_meta("t")) + dt
			s.set_meta("t", t)
			var f := floori(t * 16.0)
			if f >= 8:
				fx_nodes.erase(s)
				s.queue_free()
			else:
				s.frame = f
		elif kind == "throw":
			var vy: float = float(s.get_meta("vy")) + 900.0 * dt
			var h: float = float(s.get_meta("height")) - vy * dt
			s.set_meta("vy", vy)
			s.set_meta("height", h)
			var gy: float = s.get_meta("ground_y")
			s.position = Vector2(s.position.x + float(s.get_meta("vx")) * dt, gy - maxf(h, 0.0))
			if str(s.get_meta("kind")) != "barrel":
				s.rotation += 6.0 * dt * signf(float(s.get_meta("vx")))
			var hit_now := false
			if host != null and not bool(s.get_meta("hit")):
				var gap: Vector2 = host.feet - Vector2(s.position.x, gy)
				if absf(gap.x) < 30.0 and absf(gap.y) < 22.0 and h < 120.0 and host.boss_player_hittable():
					s.set_meta("hit", true)
					hit_now = true
					host.boss_hit_player(int(s.get_meta("dmg")), s.position.x - float(s.get_meta("vx")) * 0.1, "backhand")
			var bounds: Vector2 = host.wave_bounds() if host != null else Vector2(-1e9, 1e9)
			if h <= 0.0 or hit_now or s.position.x < bounds.x - 40.0 or s.position.x > bounds.y + 40.0:
				if host != null:
					host.breaker_shatter(str(s.get_meta("kind")), Vector2(s.position.x, gy))
				fx_nodes.erase(s)
				s.queue_free()
