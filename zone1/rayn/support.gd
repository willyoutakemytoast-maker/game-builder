extends Node2D

const RAYN_CIRCLE := preload("res://rayn/Circle.png")
# Rayn Taranis • Electric Summon support integration for Zone 1 (Official Rayn-Electric-Kit).
# Wraps verbatim res://rayn/rayn.gd timing & target signals with Rayn-Cast.png,
# Rayn-Electric-Circle.png, Rayn-Dagger.png, and Storm.png.

const RaynSkillScript := preload("res://rayn/rayn.gd")
const StormFxScript := preload("res://rayn/storm_fx.gd")
const PICKUP_TEX := preload("res://rayn/pickup.png")
const ICON_TEX := preload("res://rayn/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
@export var strike_damage: int = 4

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var skill: Node = null
var storm_fx = null
var stored := false
var charges := 0

var _facing := 1
var _struck_ids: Dictionary = {}
var _daggers_summoned := 0
var _daggers_stunned := 0
var _lightning_struck := 0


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

	# Embed verbatim official rayn.gd skill controller; disable auto physics_process AFTER add_child.
	skill = RaynSkillScript.new()
	skill.pose.connect(_on_pose)
	skill.clouds.connect(_on_clouds)
	skill.summon_dagger.connect(_on_summon_dagger)
	skill.drop_dagger.connect(_on_drop_dagger)
	skill.stun.connect(_on_stun)
	skill.strike.connect(_on_strike)
	skill.finished.connect(_on_finished)
	add_child(skill)
	skill.set_physics_process(false)

	storm_fx = StormFxScript.new()
	add_child(storm_fx)
	var cam_cb := func() -> Vector2:
		if host != null and host.has_node("Camera"):
			return Vector2(host.get_node("Camera").position) - Vector2(480.0, 270.0)
		return Vector2.ZERO
	if host != null and host.has_node("Actors"):
		storm_fx.setup(host, host.get_node("Actors"), cam_cb)
	else:
		storm_fx.setup(host, self, cam_cb)
	reset()


func _exit_tree() -> void:
	if storm_fx != null:
		storm_fx.cleanup()


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return skill != null and float(skill.elapsed) >= 0.0


# Living visible enemies sorted left to right (excluding players per README.md).
func _collect_target_enemies(origin: Vector2 = Vector2.ZERO) -> Array:
	var out: Array = []
	if host == null:
		return out
	var ref_origin: Vector2 = origin if origin != Vector2.ZERO else (Vector2(host.feet) if "feet" in host else Vector2.ZERO)
	var visible_enemies: Array = []
	if host.has_method("get_bonk_rain_target_enemies"):
		visible_enemies = host.get_bonk_rain_target_enemies(ref_origin)
	var pool: Array = visible_enemies if not visible_enemies.is_empty() else host.enemies
	for e in pool:
		if not is_instance_valid(e) or not host.enemies.has(e):
			continue
		if "down" in e and bool(e.down):
			continue
		if not out.has(e):
			out.append(e)
	out.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.x < b.global_position.x
	)
	return out


func can_activate() -> bool:
	return stored and not is_active()   # usable with no enemies on screen


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("RAYN   •   TOSS" if not stored else ("RAYN   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("RAYN   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("RAYN   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("8fd8ff")


func _compute_anchor(origin: Vector2, facing: int) -> Dictionary:
	var cam_left := 0.0
	if host != null and host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var min_x := maxf(bounds.x + 36.0, cam_left + 84.0)
	var max_x := minf(bounds.y - 36.0, cam_left + 876.0)
	var rx := clampf(origin.x + float(facing) * 96.0, min_x, max_x)
	var ry := clampf(origin.y - 6.0, 386.0, 496.0)
	if host != null and host.has_method("summon_point"):
		# Rosa-style: Rayn rises out of his circle beside the player.
		var spot: Vector2 = host.summon_point()
		rx = spot.x
		ry = spot.y
	var dscale: float = float(host.depth_scale(ry)) if host != null and host.has_method("depth_scale") else 0.78
	return {
		"anchor": Vector2(rx, ry),
		"depth_scale": dscale,
	}


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or skill == null or storm_fx == null or host == null:
		return false
	var origin: Vector2 = caster_origin if caster_origin is Vector2 else (Vector2(host.feet) if "feet" in host else Vector2(340.0, 438.0))
	var facing: int = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	var targets := _collect_target_enemies(origin)
	# Nothing on screen is fine: the cast still plays.

	_facing = facing
	_struck_ids.clear()
	_daggers_summoned = 0
	_daggers_stunned = 0
	_lightning_struck = 0

	var layout := _compute_anchor(origin, _facing)
	storm_fx.own_circle = not host.has_method("open_summon_gate")
	storm_fx.start(layout["anchor"], _facing, float(layout["depth_scale"]))
	if host.has_method("open_summon_gate"):
		host.open_summon_gate(self, storm_fx.rayn_sprite, {"width": 128.0, "circle": RAYN_CIRCLE, "peak": 0.3, "close_at": 5.05})
	if not skill.cast(targets):
		storm_fx.cancel()
		return false
	_sync_hud_text("RAYN   •   THUNDERCLOUDS")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if skill != null and float(skill.elapsed) >= 0.0:
		skill.cancel()
	if storm_fx != null:
		storm_fx.cancel()
	_struck_ids.clear()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_daggers_summoned = 0
	_daggers_stunned = 0
	_lightning_struck = 0


func _on_pose(frame_idx: int) -> void:
	if storm_fx != null:
		storm_fx.on_pose(frame_idx)
	if frame_idx == 5:
		_sync_hud_text("RAYN   •   STORM CLEAR")


func _on_clouds() -> void:
	if storm_fx != null:
		storm_fx.on_clouds()
	_sync_hud_text("RAYN   •   THUNDERCLOUDS")


func _on_summon_dagger(enemy: Node2D) -> void:
	_daggers_summoned += 1
	if storm_fx != null:
		storm_fx.on_summon_dagger(enemy)
	_sync_hud_text("RAYN   •   DAGGER RAIN")


func _on_drop_dagger(enemy: Node2D, duration: float) -> void:
	if storm_fx != null:
		storm_fx.on_drop_dagger(enemy, duration)


func _on_stun(enemy: Node2D, duration: float) -> void:
	if not is_instance_valid(enemy) or host == null or not host.enemies.has(enemy):
		return
	if "down" in enemy and bool(enemy.down):
		return
	_daggers_stunned += 1
	if storm_fx != null:
		storm_fx.on_stun(enemy)
	# Pin & stun enemy in place until lightning strikes (breaking Heavy armor; damage applied once on strike!)
	var stun_dur := maxf(0.55, duration)
	if enemy.has_method("apply_lean"):
		var ok: bool = enemy.apply_lean(0, _facing, stun_dur, host.next_attack_id("rayn_pin"), true)
		if not ok and enemy.has_method("stagger"):
			enemy.stagger(stun_dur, true)
	elif enemy.has_method("stagger"):
		enemy.stagger(stun_dur, true)


func _on_strike(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or host == null or not host.enemies.has(enemy):
		return
	if "down" in enemy and bool(enemy.down):
		return
	var eid := enemy.get_instance_id()
	if _struck_ids.has(eid):
		return
	_struck_ids[eid] = true
	_lightning_struck += 1

	if storm_fx != null:
		storm_fx.on_strike(enemy)
	_sync_hud_text("RAYN   •   LIGHTNING STRIKE")

	if "camera_shake_time" in host:
		host.camera_shake_time = maxf(float(host.camera_shake_time), 0.28)
		host.camera_shake_amp = maxf(float(host.camera_shake_amp), 9.0)

	# Respect boss (5%) and miniboss (15%) resistance caps, apply damage ONCE, shock flash & knock down!
	var rank: String = str(enemy.get_meta("rank", "normal"))
	var dmg := maxi(1, strike_damage)
	if CAPS.has(rank):
		var max_hp := float(enemy.get_meta("max_hp", enemy.get_meta("max_life", enemy.get_meta("life", 1))))
		dmg = maxi(1, floori(max_hp * float(CAPS[rank])))

	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if _facing < 0 else bounds.y
	var aid: Variant = host.next_attack_id("rayn_strike") if host.has_method("next_attack_id") else null
	var rx = enemy.get("reaction") if "reaction" in enemy else null

	# Shared Outer-Gold electrical shock template: 0.55s White Skeleton -> Black -> White Skeleton + Gold Arcs,
	# then knock down / collapse cleanly on finish!
	if rx != null and rx.is_airborne():
		var ko: bool = host.hit_enemy(enemy, dmg, false)
		rx.mark_attack_applied(aid)
		rx.flash_timer = maxf(rx.flash_timer, 0.28)
		if ko:
			if "down" in enemy:
				enemy.down = true
			rx.defeated = true
		return

	if enemy.has_method("apply_shock") and host.has_method("hit_enemy"):
		var ko: bool = host.hit_enemy(enemy, dmg, false)
		if rx != null:
			rx.reset(false)
		var shocked: bool = enemy.apply_shock(_facing > 0)
		var can_kd: bool = (rank != "boss") and (rx == null or rx.profile == null or bool(rx.profile.knockdownable))
		var kd_dur := 0.45 if rank == "miniboss" else 0.85
		if shocked:
			if can_kd or ko:
				enemy.queue_post_shock_knockdown(_facing, kd_dur, 0.16, ko, aid)
			return
		# Fallback if shock was suppressed (e.g. already shocked)
		if ko:
			if enemy.has_method("begin_knockdown"):
				enemy.begin_knockdown(false)
		elif can_kd and enemy.has_method("apply_knockdown"):
			enemy.apply_knockdown(_facing, kd_dur, 0.16, false, aid)
		return

	if host.has_method("apply_reaction_strike"):
		var can_kd: bool = (rank != "boss") and (rx == null or rx.profile == null or bool(rx.profile.knockdownable))
		var mode := "knockdown" if can_kd else "lean"
		var applied: bool = host.apply_reaction_strike(enemy, mode, _facing, dmg, {
			"attack_id": aid,
			"wall": wall,
			"duration": 0.45 if rank == "miniboss" else (0.85 if mode == "knockdown" else 0.32),
			"fall_duration": 0.16,
			"lean_level": 1,
			"allow_grounded": true,
			"breaks_armor": true,
		})
		if applied and is_instance_valid(enemy) and rx != null:
			rx.flash_timer = maxf(rx.flash_timer, 0.28)
	elif host.has_method("hit_enemy"):
		if not host.hit_enemy(enemy, dmg) and enemy.has_method("knock_down"):
			enemy.knock_down(0.85, 0.16, _facing)


func _on_finished() -> void:
	if storm_fx != null:
		storm_fx.cancel()
	_struck_ids.clear()
	if is_equipped():
		_sync_hud_text(("RAYN   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func _step_skill(dt: float) -> void:
	if not is_active():
		return
	skill._physics_process(dt)
	if is_active() and storm_fx != null:
		storm_fx.sync_elapsed(float(skill.elapsed), dt)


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
		host.support.hint.modulate = Color("8fd8ff")
		if not is_active() and not tossing:
			host.support.hint.text = ("RAYN   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
