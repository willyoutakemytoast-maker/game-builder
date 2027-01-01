extends Node2D
# Ember Shade • Tea Service support integration (Ember-Shade-Kit).
# Wraps res://embershade/ember.gd (six telegraphed bombs from the tea trolley) with Zone 1's
# support pickup, HUD portrait/button, silver coin toss, per-cast boss caps and camera shake.
# The kit's bombs hurt allies too: the player is protected from enemy contact while the volley
# runs (like every support) but a bomb landing on their feet still costs 1 HP, so dodge the rings.

const EmberSkillScript := preload("res://embershade/ember.gd")
const PICKUP_TEX := preload("res://embershade/pickup.png")
const ICON_TEX := preload("res://embershade/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
const BASE_Y := 438.0  # Ember's feet, middle-back lane like the other summons
const CIRCLE_SHIFT := 33.0  # ember.gd draws Circle.png 33 px right of Ember's feet
@export var enemy_damage: int = 2     # kit default 35 of 100 HP -> thugs have 3-6 HP here
@export var friendly_damage: int = 1  # kit default 12 of 100 HP -> player has 6 HP
# Tuned up from the kit's 6 throws / 86 x 35 blast: at kit values a volley hit 1.6 of 6 enemies.
# 8 throws at 1.75x blast puts Ember mid-pack (about 21 damage, 5 of 6 enemies hit, 3.5 kills).
@export var throws: int = 8
@export var blast_radius := Vector2(150.0, 61.0)  # kit default 86 x 35

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var skill: Node2D = null
var stored := false
var charges := 0

var _hits_landed := 0
var _friendly_hits := 0
var _boss_damage_dealt: Dictionary = {}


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

	skill = EmberSkillScript.new()
	skill.z_as_relative = false
	skill.z_index = 20
	skill.hit.connect(_on_hit)
	skill.finished.connect(_on_finished)
	if host != null and host.has_node("Actors"):
		host.get_node("Actors").add_child(skill)
	else:
		add_child(skill)
	# Must be called AFTER add_child() because NOTIFICATION_READY re-enables _process.
	skill.set_process(false)
	reset()


func _exit_tree() -> void:
	if is_instance_valid(skill):
		skill.cancel()
		skill.queue_free()
	skill = null


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return is_instance_valid(skill) and float(skill.clock) >= 0.0


func _collect_target_enemies() -> Array:
	var out: Array = []
	if host == null:
		return out
	for e in host.enemies:
		if not is_instance_valid(e) or not e.is_in_group(&"enemies"):
			continue
		if "down" in e and bool(e.down):
			continue
		out.append(e)
	return out


func can_activate() -> bool:
	return stored and not is_active()   # usable with no enemies on screen


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("EMBER SHADE   •   TOSS" if not stored else ("EMBER SHADE   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("EMBER SHADE   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("EMBER SHADE   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.portrait.visible = stored or is_active()
	host.support.hint.modulate = Color("ff9a4a")


func begin_cast(_caster_origin: Variant = null, _caster_facing: int = 0) -> bool:
	if is_active() or not is_instance_valid(skill) or host == null:
		return false
	_hits_landed = 0
	_friendly_hits = 0
	_boss_damage_dealt.clear()
	# The kit works in stage coordinates: anchor it to the left edge of the camera view.
	var cam_left := 0.0
	if host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var top: float = float(host.STREET_TOP_Y) if "STREET_TOP_Y" in host else 373.0
	var bottom: float = float(host.STREET_BOTTOM_Y) if "STREET_BOTTOM_Y" in host else 520.0
	var x0 := maxf(bounds.x, cam_left + 30.0)
	var x1 := minf(bounds.y, cam_left + 930.0)
	if x1 - x0 < 240.0:
		# Camera still scrolling toward the fight: centre the bomb area on the player instead.
		var px: float = float(host.feet.x) if "feet" in host else (bounds.x + bounds.y) * 0.5
		x0 = clampf(px - 450.0, bounds.x, maxf(bounds.x, bounds.y - 900.0))
		x1 = minf(bounds.y, x0 + 900.0)
		cam_left = x0 - 30.0
	skill.position = Vector2(cam_left, 0.0)
	skill.street = Rect2(x0 - cam_left, top, maxf(1.0, x1 - x0), bottom - top)
	skill.base = Vector2(clampf(x0 - cam_left + 85.0, 85.0, 300.0), BASE_Y)
	skill.figure_scale = host.depth_scale(BASE_Y) if host.has_method("depth_scale") else 1.0
	if host.has_method("summon_point"):
		# Rosa-style: Ember steps out of her circle beside the player, on the player's lane.
		var spot: Vector2 = host.summon_point()
		skill.figure_scale = host.depth_scale(spot.y)
		skill.reduced_flash = host.has_method("flash_reduced") and host.flash_reduced()
		skill.base = spot - skill.position - Vector2(CIRCLE_SHIFT * skill.figure_scale, 0.0)
	skill.throws = throws
	skill.radius = blast_radius
	skill.enemy_damage = enemy_damage
	skill.friendly_damage = friendly_damage
	var players: Array = []
	if is_instance_valid(host.actor):
		players.append(host.actor)
	if not skill.cast(players, _collect_target_enemies()):
		return false
	if host.has_method("open_summon_gate"):
		host.open_summon_gate(self, skill, {
			"anchor": skill.base + Vector2(CIRCLE_SHIFT * skill.figure_scale, 0.0),
			"scale_mult": skill.figure_scale, "width": 128.0,
			"close_at": 3.0 + float(throws) * 0.68 - 0.55,
		})
	_sync_hud_text("EMBER SHADE   •   TEA SERVICE!")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if is_instance_valid(skill) and float(skill.clock) >= 0.0:
		skill.cancel()
	_boss_damage_dealt.clear()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_hits_landed = 0
	_friendly_hits = 0
	_boss_damage_dealt.clear()


func _blast_world() -> Vector2:
	return skill.to_global(skill.last_blast) if is_instance_valid(skill) else Vector2.ZERO


func _on_hit(target: Node2D, raw_damage: int) -> void:
	if host == null or not is_instance_valid(target):
		return
	if "camera_shake_time" in host:
		host.camera_shake_time = maxf(float(host.camera_shake_time), 0.18)
		host.camera_shake_amp = maxf(float(host.camera_shake_amp), 6.5)

	# Friendly fire: the bomb landed on the player's feet.
	if target == host.actor:
		_friendly_hits += 1
		if host.has_method("apply_support_friendly_fire"):
			host.apply_support_friendly_fire(_blast_world(), maxi(1, raw_damage))
		return

	if not target.is_in_group(&"enemies") or not host.enemies.has(target):
		return
	if "down" in target and bool(target.down):
		return

	var rank: String = str(target.get_meta("rank", "normal"))
	var dmg := maxi(1, raw_damage)
	if CAPS.has(rank):
		var max_hp := float(target.get_meta("max_hp", target.get_meta("max_life", target.get_meta("life", 1))))
		var cap_total := maxi(1, floori(max_hp * float(CAPS[rank])))
		var tid := target.get_instance_id()
		var dealt := int(_boss_damage_dealt.get(tid, 0))
		if dealt >= cap_total:
			dmg = 0
		else:
			dmg = mini(dmg, cap_total - dealt)
			_boss_damage_dealt[tid] = dealt + dmg

	_hits_landed += 1
	var blast := _blast_world()
	var push_dir: int = 1 if target.global_position.x >= blast.x else -1
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if push_dir < 0 else bounds.y
	var aid: Variant = host.next_attack_id("ember_bomb") if host.has_method("next_attack_id") else null
	var rx = target.get("reaction") if "reaction" in target else null

	if dmg <= 0:
		if rx != null:
			rx.flash_timer = maxf(rx.flash_timer, 0.14)
		return

	if rx != null and rx.is_airborne():
		var ko: bool = host.hit_enemy(target, dmg, false)
		rx.mark_attack_applied(aid)
		rx.flash_timer = maxf(rx.flash_timer, 0.20)
		if ko:
			if "down" in target:
				target.down = true
			rx.defeated = true
		return

	if host.has_method("apply_reaction_strike"):
		var can_kd: bool = rank != "boss" and (rx == null or rx.profile == null or bool(rx.profile.knockdownable))
		var mode := "knockdown" if can_kd else "lean"
		host.apply_reaction_strike(target, mode, push_dir, dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": 48.0 if mode == "lean" else 0.0,
			"lean_level": 1,
			"duration": 0.45 if mode == "lean" else (0.35 if rank == "miniboss" else 0.85),
			"fall_duration": 0.14,
			"allow_grounded": true,
			"breaks_armor": true,
		})
	else:
		host.hit_enemy(target, dmg, true)


func _on_finished() -> void:
	_boss_damage_dealt.clear()
	_sync_hud_text(("EMBER SHADE   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")
	if host != null and host.has_method("refresh_support_hud"):
		host.refresh_support_hud()


func _step_skill(dt: float) -> void:
	if is_instance_valid(skill) and float(skill.clock) >= 0.0:
		skill._process(dt)


func advance(dt: float, pressed: bool) -> void:
	if (requested or (pressed and not previous)) and can_activate():
		host.activate_support()
	previous = pressed
	requested = false

	var tossing: bool = host.is_support_tossing() if host != null and host.has_method("is_support_tossing") else false
	if is_equipped() and host != null and is_instance_valid(host.support):
		host.support.hint.disabled = not can_activate() or tossing or is_active()
		host.support.portrait.texture = portrait_texture
		host.support.portrait.visible = stored or is_active()
		host.support.hint.modulate = Color("ff9a4a")
		if is_active():
			host.support.hint.text = "EMBER SHADE   •   TEA SERVICE!"
		elif not tossing:
			host.support.hint.text = ("EMBER SHADE   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
