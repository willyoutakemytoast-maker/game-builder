extends Node2D

const EXA_CIRCLE := preload("res://exa/Circle.png")
# Exa • Crimson Mop Sweep support integration for Zone 1.
# Uses the existing support slot, pickup, HUD portrait/button, and silver coin toss.
# Sequence:
#   1. Player tosses the silver summon coin (with summon enemy-damage immunity).
#   2. A glowing red gemstone appears before Exa materializes.
#   3. Exa pushes her mop across all three lanes while her bucket follows behind her,
#      then keeps sweeping the lane of anyone she missed until the screen is clean
#      (up to 9 sweeps).
#   4. Purely-visual afterimages fade as she sprints and changes direction (never multiply damage).
#   5. Enemies are knocked down on contact (hit once per summon; respects boss/miniboss caps).

const MopFxScript := preload("res://exa/mop_fx.gd")
const PICKUP_TEX := preload("res://exa/pickup.png")
const ICON_TEX := preload("res://exa/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
@export var sweep_damage: int = 3
const HIT_REACH_FRONT := 78.0
const HIT_REACH_BACK := 58.0
const HIT_LANE_TOL := 44.0

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var mop_fx = null
var stored := false
var charges := 0

var _hit_enemy_ids: Dictionary = {}
var _enemies_hit_count := 0


func _ready() -> void:
	host = get_parent()
	pickup.texture = PICKUP_TEX
	pickup.hframes = 8
	pickup.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pickup.hide()
	add_child(pickup)

	portrait.texture = ICON_TEX
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.hide()
	add_child(portrait)

	mop_fx = MopFxScript.new()
	add_child(mop_fx)
	var depth_cb := Callable(host, "depth_scale") if host != null and host.has_method("depth_scale") else Callable()
	if host != null and host.has_node("Actors"):
		mop_fx.setup(host.get_node("Actors"), depth_cb)
	else:
		mop_fx.setup(self, depth_cb)
	mop_fx.sweep_step.connect(_on_sweep_step)
	mop_fx.next_lane_fn = Callable(self, "_next_lane")
	mop_fx.finished.connect(_on_sweep_finished)
	reset()


func _exit_tree() -> void:
	if mop_fx != null:
		mop_fx.cleanup()


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return mop_fx != null and mop_fx.is_active()


func can_activate() -> bool:
	return stored and not is_active() and host != null   # usable with no enemies on screen


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("EXA   •   TOSS" if not stored else ("EXA   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("EXA   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("EXA   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func clear_charges() -> void:
	charges = 0
	stored = false
	if not is_active():
		_sync_hud_text("SUPPORT   •   EMPTY")


func _sync_hud_text(text: String) -> void:
	if not is_equipped() or host == null or not is_instance_valid(host.support):
		return
	host.support.hint.text = text
	host.support.portrait.texture = portrait_texture
	host.support.portrait.visible = stored
	host.support.hint.modulate = Color("ff9ac2")


func begin_cast(_caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or mop_fx == null or host == null:
		return false
	var facing: int = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	var cam_left := 0.0
	if host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	_hit_enemy_ids.clear()
	_enemies_hit_count = 0
	var ok: bool = mop_fx.start(cam_left, facing)
	if ok and host.has_method("open_summon_gate"):
		# Rosa-style: Exa materialises out of a circle where her sweep begins.
		var start := Vector2(mop_fx.left_x + 20.0 if mop_fx.start_dir > 0 else mop_fx.right_x - 20.0, float(mop_fx.LANE_YS[0]))
		host.open_summon_gate(self, mop_fx.body_node, {
			"anchor": mop_fx.body_node.to_local(start), "circle": EXA_CIRCLE,
			"scale_mult": host.summon_kit_scale(start.y) / maxf(0.01, mop_fx.body_node.global_scale.x),
			"peak": 0.62, "close_at": 1.05,
		})
	if ok:
		_sync_hud_text("EXA   •   MOP SWEEP!")
	return ok


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if mop_fx != null:
		mop_fx.cancel()
	_hit_enemy_ids.clear()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_enemies_hit_count = 0


# After her three lanes, Exa keeps sweeping until the screen is clean: the y of
# the closest enemy on screen she hasn't hit yet, or NAN when there is none.
func _next_lane(from_y: float) -> float:
	if host == null:
		return NAN
	var best := NAN
	for e in host.enemies:
		if not is_instance_valid(e) or _hit_enemy_ids.has(e.get_instance_id()):
			continue
		if ("down" in e and bool(e.down)) or not e.get_meta("entered", true) or not e.is_visible_in_tree():
			continue
		if e.position.x < mop_fx.left_x - 20.0 or e.position.x > mop_fx.right_x + 20.0:
			continue
		if int(e.get_meta("life", 1)) <= 0:
			continue
		if is_nan(best) or absf(e.position.y - from_y) < absf(best - from_y):
			best = e.position.y
	return best


func _on_sweep_step(exa_pos: Vector2, sweep_dir: int) -> void:
	if host == null:
		return
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if sweep_dir < 0 else bounds.y

	for e in host.enemies.duplicate():
		if not is_instance_valid(e) or not host.enemies.has(e):
			continue
		if "down" in e and bool(e.down):
			continue
		var eid: int = e.get_instance_id()
		# Deduplicate strictly: afterimages are purely visual and never multiply damage!
		if _hit_enemy_ids.has(eid):
			continue
		var ep: Vector2 = e.position
		var along: float = (ep.x - exa_pos.x) * float(sweep_dir)
		var dy: float = absf(ep.y - exa_pos.y)
		if along < -HIT_REACH_BACK or along > HIT_REACH_FRONT or dy > HIT_LANE_TOL:
			continue

		_hit_enemy_ids[eid] = true
		if mop_fx != null and mop_fx.has_method("add_splash"):
			mop_fx.add_splash(e.global_position)
		_enemies_hit_count += 1

		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := maxi(1, sweep_damage)
		if CAPS.has(rank):
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			dmg = maxi(1, floori(max_hp * float(CAPS[rank])))

		if "camera_shake_time" in host:
			host.camera_shake_time = maxf(float(host.camera_shake_time), 0.12)
			host.camera_shake_amp = maxf(float(host.camera_shake_amp), 5.5)

		var aid: Variant = host.next_attack_id("exa_mop_%d" % _enemies_hit_count) if host.has_method("next_attack_id") else null
		var rx = e.get("reaction") if "reaction" in e else null

		if rx != null and rx.is_airborne():
			var ko: bool = host.hit_enemy(e, dmg, false)
			rx.mark_attack_applied(aid)
			rx.flash_timer = maxf(rx.flash_timer, 0.20)
			if ko:
				if "down" in e:
					e.down = true
				rx.defeated = true
			continue

		if host.has_method("apply_reaction_strike"):
			var can_kd: bool = (rank != "boss") and (rx == null or rx.profile == null or bool(rx.profile.knockdownable))
			var mode := "knockdown" if can_kd else "lean"
			var applied: bool = host.apply_reaction_strike(e, mode, sweep_dir, dmg, {
				"attack_id": aid,
				"wall": wall,
				"knockback": 48.0 if mode == "lean" else 0.0,
				"duration": 0.45 if rank == "miniboss" else (0.85 if mode == "knockdown" else 0.30),
				"fall_duration": 0.14,
				"lean_level": 1,
				"allow_grounded": true,
				"breaks_armor": true,
			})
			if applied and is_instance_valid(e) and rx != null:
				rx.flash_timer = maxf(rx.flash_timer, 0.20)
		elif host.has_method("hit_enemy"):
			if not host.hit_enemy(e, dmg) and e.has_method("knock_down"):
				e.knock_down(0.85, 0.14, sweep_dir)


func _on_sweep_finished() -> void:
	_hit_enemy_ids.clear()
	if is_equipped():
		_sync_hud_text(("EXA   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func advance(dt: float, pressed: bool) -> void:
	if (requested or (pressed and not previous)) and can_activate():
		host.activate_support()
	previous = pressed
	requested = false

	var tossing: bool = host.is_support_tossing() if host != null and host.has_method("is_support_tossing") else false
	if is_equipped() and host != null and is_instance_valid(host.support):
		host.support.hint.disabled = not can_activate() or tossing or is_active()
		host.support.portrait.texture = portrait_texture
		host.support.portrait.visible = stored
		host.support.hint.modulate = Color("ff9ac2")
		if not is_active() and not tossing:
			host.support.hint.text = ("EXA   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	if mop_fx != null and mop_fx.is_active():
		mop_fx.step(dt)


func advance_background(dt: float) -> void:
	if mop_fx != null and mop_fx.is_active():
		mop_fx.step(dt)
