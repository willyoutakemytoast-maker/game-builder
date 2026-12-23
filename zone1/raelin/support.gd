extends Node2D

const RAELIN_CIRCLE := preload("res://raelin/Circle.png")
# Raelin Scarlet-Fire • Nine-Tail Stomp support integration for Zone 1.
# Wraps the official res://raelin/stomp.gd selector & res://raelin/Raelin-Stomp.png atlas
# with Zone 1's support pickup, HUD portrait/button, silver coin toss, friendly fire,
# boss resistance rules, and camera shake.

const StompSkillScript := preload("res://raelin/stomp.gd")
const StompFxScript := preload("res://raelin/stomp_fx.gd")
const PICKUP_TEX := preload("res://raelin/pickup.png")
const ICON_TEX := preload("res://raelin/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
@export var enemy_damage: int = 5
@export var friendly_fire_damage: int = 2

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var stomp: Node = null
var stomp_fx = null
var stored := false
var charges := 0

var _facing := 1
var _impact_camera_fired := false
var _last_enemies_hit := 0
var _last_player_hit := false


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

	# Embed the verbatim official stomp.gd skill node (stepped deterministically by support.gd).
	stomp = StompSkillScript.new()
	stomp.radii = Vector2(325.0, 84.0)
	stomp.enemy_damage = enemy_damage
	stomp.player_damage = friendly_fire_damage
	stomp.warning.connect(_on_stomp_warning)
	stomp.impact.connect(_on_stomp_impact)
	stomp.finished.connect(_on_stomp_finished)
	add_child(stomp)
	# Must be called AFTER add_child() because NOTIFICATION_READY re-enables physics_process.
	stomp.set_physics_process(false)

	stomp_fx = StompFxScript.new()
	add_child(stomp_fx)
	if host != null and host.has_node("Actors"):
		stomp_fx.setup(host.get_node("Actors"))
	else:
		stomp_fx.setup(self)
	reset()


func _exit_tree() -> void:
	if stomp_fx != null:
		stomp_fx.cleanup()


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return stomp != null and float(stomp.elapsed) >= 0.0


func can_activate() -> bool:
	return stored and not is_active() and host != null   # usable with no enemies on screen


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("RAELIN   •   TOSS" if not stored else ("RAELIN   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("RAELIN   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("RAELIN   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("ff8a7a")


func _compute_landing_point(origin: Vector2, facing: int) -> Vector2:
	var cam_left := 0.0
	if host != null and host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	# Demo uses (526, 438) in a 960x540 view; place impact point ahead of summoner,
	# clamped so both the 325x84 warning ring and giant Raelin stay cleanly in view.
	var min_x := maxf(bounds.x + 120.0, cam_left + 260.0)
	var max_x := minf(bounds.y - 120.0, cam_left + 700.0)
	var target_x := clampf(origin.x + float(facing) * 126.0, min_x, max_x)
	var target_y := clampf(origin.y, 418.0, 466.0)
	return Vector2(target_x, target_y)


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or stomp == null or stomp_fx == null or host == null:
		return false
	var origin: Vector2 = caster_origin if caster_origin is Vector2 else (Vector2(host.feet) if "feet" in host else Vector2(400.0, 438.0))
	var facing: int = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	_facing = facing
	_impact_camera_fired = false
	_last_enemies_hit = 0
	_last_player_hit = false

	stomp.enemy_damage = enemy_damage
	stomp.player_damage = friendly_fire_damage
	var landing := _compute_landing_point(origin, _facing)
	# Raelin's special: she rises out of a Rosa-style circle at a third of her
	# size, grows into a giant and stomps everyone in her strike ring.
	stomp_fx.full_s = stomp_fx.FULL_SCALE
	stomp_fx.start_s = stomp_fx.START_SCALE
	var rosa_style: bool = host.has_method("open_summon_gate")
	stomp_fx.own_circle = not rosa_style
	if not stomp.cast(landing):
		return false
	stomp_fx.start(landing, stomp.radii, _facing)
	if rosa_style:
		var spot: Vector2 = stomp_fx.get_stand_anchor()
		host.open_summon_gate(self, stomp_fx.body_node, {
			"anchor": stomp_fx.body_node.to_local(spot),
			"scale_mult": host.summon_kit_scale(spot.y) / maxf(0.01, stomp_fx.body_node.global_scale.x),
			"circle": RAELIN_CIRCLE, "close_at": 1.6,
		})
	_sync_hud_text("RAELIN   •   CLEAR THE RING!")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if stomp != null and float(stomp.elapsed) >= 0.0:
		stomp.cancel()
	if stomp_fx != null:
		stomp_fx.cancel()
	_impact_camera_fired = false


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_last_enemies_hit = 0
	_last_player_hit = false


func _is_actor_on_camera(node: Node2D) -> bool:
	if host == null or not host.has_method("bonk_rain_screen_rect"):
		return true
	var view: Rect2 = host.bonk_rain_screen_rect()
	if view.has_point(node.global_position):
		return true
	if node is Sprite2D and host.has_method("bonk_rain_enemy_on_screen"):
		return host.bonk_rain_enemy_on_screen(node, view)
	return false


func _on_stomp_warning(warn_center: Vector2, warn_radii: Vector2) -> void:
	if stomp_fx != null:
		stomp_fx.show_warning(warn_center, warn_radii)
	_sync_hud_text("RAELIN   •   CLEAR THE RING!")


func _on_stomp_impact(target: Node2D, raw_damage: int) -> void:
	if host == null or not is_instance_valid(target):
		return
	var impact_center: Vector2 = stomp.center
	if not _impact_camera_fired:
		_impact_camera_fired = true
		if stomp_fx != null:
			stomp_fx.trigger_impact()
		if "camera_shake_time" in host:
			host.camera_shake_time = maxf(float(host.camera_shake_time), 0.34)
			host.camera_shake_amp = maxf(float(host.camera_shake_amp), 11.0)

	# Filter off-camera actors per README.md
	if not _is_actor_on_camera(target):
		return

	# Friendly fire on players (including the summoner!)
	if target.is_in_group(&"players"):
		_last_player_hit = true
		if target == host.actor and host.has_method("apply_raelin_friendly_fire"):
			host.apply_raelin_friendly_fire(impact_center, raw_damage)
		elif target.has_method("apply_raelin_friendly_fire"):
			target.apply_raelin_friendly_fire(impact_center, raw_damage)
		return

	# Enemies inside the 325x84 ellipse (filter dead actors, apply boss caps, knockback away from foot)
	if not target.is_in_group(&"enemies") or not host.enemies.has(target):
		return
	if "down" in target and bool(target.down):
		return

	var rank: String = str(target.get_meta("rank", "normal"))
	var dmg := maxi(1, raw_damage)
	if CAPS.has(rank):
		var max_hp := float(target.get_meta("max_hp", target.get_meta("max_life", target.get_meta("life", 1))))
		dmg = maxi(1, floori(max_hp * float(CAPS[rank])))

	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var ep: Vector2 = target.global_position
	var push_dir: int = (1 if ep.x >= impact_center.x else -1) if absf(ep.x - impact_center.x) >= 1.0 else _facing
	var wall: float = bounds.x if push_dir < 0 else bounds.y
	var aid: Variant = host.next_attack_id("raelin_stomp") if host.has_method("next_attack_id") else null
	var rx = target.get("reaction") if "reaction" in target else null

	if rx != null and rx.is_airborne():
		var ko: bool = host.hit_enemy(target, dmg, false)
		rx.mark_attack_applied(aid)
		rx.flash_timer = maxf(rx.flash_timer, 0.24)
		if ko:
			if "down" in target:
				target.down = true
			rx.defeated = true
		_last_enemies_hit += 1
		return

	if host.has_method("apply_reaction_strike"):
		var can_launch: bool = (rank != "boss") and (rx == null or rx.profile == null or bool(rx.profile.launchable))
		var mode := "launch" if can_launch else "lean"
		var applied: bool = host.apply_reaction_strike(target, mode, push_dir, dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": 72.0 if mode == "lean" else 0.0,
			"lean_level": 1,
			"duration": 0.36,
			"allow_grounded": true,
			"breaks_armor": true,
		})
		if applied:
			_last_enemies_hit += 1
			if is_instance_valid(target) and rx != null:
				rx.flash_timer = maxf(rx.flash_timer, 0.24)
	elif host.has_method("hit_enemy"):
		_last_enemies_hit += 1
		if not host.hit_enemy(target, dmg) and target.has_method("stagger"):
			target.stagger(0.45, true)


func _on_stomp_finished() -> void:
	if stomp_fx != null:
		stomp_fx.cancel()
	if is_equipped():
		_sync_hud_text(("RAELIN   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func _step_stomp(dt: float) -> void:
	if not is_active():
		return
	var prev_elapsed: float = float(stomp.elapsed)
	stomp._physics_process(dt)
	if is_active() and stomp_fx != null:
		# Ensure stomp impact VFX + camera shake fire even if every actor escaped the ring!
		if prev_elapsed < StompFxScript.STOMP_AT and float(stomp.elapsed) >= StompFxScript.STOMP_AT:
			stomp_fx.trigger_impact()
			if not _impact_camera_fired and host != null and "camera_shake_time" in host:
				_impact_camera_fired = true
				host.camera_shake_time = maxf(float(host.camera_shake_time), 0.34)
				host.camera_shake_amp = maxf(float(host.camera_shake_amp), 11.0)
		stomp_fx.sync_elapsed(float(stomp.elapsed))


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
		host.support.hint.modulate = Color("ff8a7a")
		if not is_active() and not tossing:
			host.support.hint.text = ("RAELIN   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_stomp(dt)


func advance_background(dt: float) -> void:
	_step_stomp(dt)
