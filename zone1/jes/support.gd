extends Node2D
# Jes Maid • Blessing support integration for Zone 1 (Official Jes-Fitted-Kit).
# Wraps verbatim res://jes/jes.gd with Zone 1's support pickup, HUD portrait/button,
# silver coin toss, per-character adjustable HatSocket head anchors, and full-health restoration.

const JesSkillScript := preload("res://jes/jes.gd")
const PICKUP_TEX := preload("res://jes/pickup.png")
const ICON_TEX := preload("res://jes/icon32.png")
const Characters := preload("res://characters.gd")

# Adjustable per-character head attachment points (in actor-local space before depth_scale),
# worn hat pixel width, and tilt (radians, facing right; mirrored automatically when facing left).
# Enter2Credits uses the kit's tuned (-1, -107) * 1.08 visual scale, 36 * 1.08 width, and -0.12 tilt.
var HAT_SOCKETS := {
	Characters.ENTER2CREDITS_ID: {"offset": Vector2(-1.0, -115.5), "width": 39.0, "tilt": -0.12},
	Characters.MAGS_NOCTIS_ID:   {"offset": Vector2(0.0, -120.0),  "width": 38.0, "tilt": -0.10},
	Characters.COMET_ECLIPSE_ID: {"offset": Vector2(2.0, -118.0),  "width": 38.0, "tilt": -0.10},
	Characters.BOWMAN_ID:        {"offset": Vector2(1.0, -118.0),  "width": 37.0, "tilt": -0.09},
	Characters.EVA_ID:           {"offset": Vector2(0.0, -120.0),  "width": 37.0, "tilt": -0.10},
	Characters.DARK_KYUBI_ID:    {"offset": Vector2(1.0, -119.0),  "width": 38.0, "tilt": -0.10},
}

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var skill: Node2D = null
var hat_socket: Marker2D = null
var stored := false
var charges := 0

var _facing := 1
var _last_restored := 0.0
var _blessed_count := 0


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

	skill = JesSkillScript.new()
	skill.demo = false
	skill.z_as_relative = false
	skill.z_index = 20
	skill.blessed.connect(_on_blessed)
	skill.finished.connect(_on_finished)
	if host != null and host.has_node("Actors"):
		host.get_node("Actors").add_child(skill)
	else:
		add_child(skill)
	# Must be called AFTER add_child() because NOTIFICATION_READY re-enables _process.
	skill.set_process(false)
	_ensure_hat_socket()
	reset()


func _exit_tree() -> void:
	if is_instance_valid(skill):
		skill.cancel()
		skill.queue_free()
	skill = null
	if is_instance_valid(hat_socket):
		hat_socket.queue_free()
	hat_socket = null


func _ensure_hat_socket() -> void:
	if host == null or not ("actor" in host) or not is_instance_valid(host.actor):
		return
	var existing: Node = host.actor.get_node_or_null("HatSocket")
	if existing is Marker2D:
		hat_socket = existing
	else:
		hat_socket = Marker2D.new()
		hat_socket.name = "HatSocket"
		host.actor.add_child(hat_socket)
	_sync_hat_socket()


func _active_hat_spec() -> Dictionary:
	var cid: String = str(host.character_id) if host != null and "character_id" in host else Characters.ENTER2CREDITS_ID
	if HAT_SOCKETS.has(cid):
		return HAT_SOCKETS[cid]
	return HAT_SOCKETS[Characters.ENTER2CREDITS_ID]


func _sync_hat_socket() -> void:
	if not is_instance_valid(hat_socket) or not is_instance_valid(skill) or host == null:
		return
	var spec: Dictionary = _active_hat_spec()
	var off: Vector2 = spec["offset"]
	var facing: int = host.player_facing() if host.has_method("player_facing") else 1
	var facing_left := facing < 0
	hat_socket.position = Vector2(-off.x if facing_left else off.x, off.y)
	var dscale: float = float(host.actor.scale.x) if "actor" in host and is_instance_valid(host.actor) else 1.0
	skill.worn_width = float(spec["width"]) * dscale
	skill.tilt = float(spec["tilt"])


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return is_instance_valid(skill) and float(skill.clock) >= 0.0


func can_activate() -> bool:
	# Healing support can be cast anytime the player is alive (mid-wave or between waves).
	return stored and not is_active() and host != null and ("hp" in host) and int(host.hp) > 0


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("JES   •   TOSS" if not stored else ("JES   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("JES   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("JES   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("66f0e0")


func _compute_spawn_point(origin: Vector2, facing: int) -> Vector2:
	# Rosa-style: the water circle opens beside the player, on the player's lane.
	if host != null and host.has_method("summon_point"):
		return host.summon_point()
	var cam_left := 0.0
	if host != null and host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var min_x := maxf(bounds.x + 80.0, cam_left + 110.0)
	var max_x := minf(bounds.y - 80.0, cam_left + 850.0)
	# Place Jes nearby in front of the player; flip behind if near screen edge.
	var desired_x := origin.x + float(facing) * 145.0
	if desired_x < min_x or desired_x > max_x:
		desired_x = origin.x - float(facing) * 145.0
	var sx := clampf(desired_x, min_x, max_x)
	var sy := clampf(origin.y, 405.0, 470.0)
	return Vector2(sx, sy)


func _heal_to_full(player: Node2D) -> float:
	if host == null or not is_instance_valid(player):
		return 0.0
	if int(host.hp) <= 0:
		return 0.0
	var max_hp: int = int(host.MAX_HP)
	var missing: int = maxi(0, max_hp - int(host.hp))
	host.hp = max_hp
	if host.has_method("refresh"):
		host.refresh()
	return float(missing)


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or not is_instance_valid(skill) or host == null:
		return false
	if int(host.hp) <= 0 or not is_instance_valid(host.actor):
		return false
	_ensure_hat_socket()
	_sync_hat_socket()
	var origin: Vector2 = caster_origin if caster_origin is Vector2 else (Vector2(host.feet) if "feet" in host else Vector2(400.0, 449.0))
	_facing = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	_last_restored = 0.0
	var spawn := _compute_spawn_point(origin, _facing)
	if not skill.cast(host.actor, spawn, _heal_to_full):
		return false
	_sync_hud_text("JES   •   BLESSING!")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if is_instance_valid(skill) and float(skill.clock) >= 0.0:
		skill.cancel()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_last_restored = 0.0
	_blessed_count = 0


func _on_blessed(_player: Node2D, restored: float) -> void:
	_last_restored = restored
	_blessed_count += 1
	_sync_hud_text("JES   •   FULL HP!")


func _on_finished() -> void:
	_sync_hud_text(("JES   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")
	if host != null and host.has_method("refresh_support_hud"):
		host.refresh_support_hud()


func _step_skill(dt: float) -> void:
	if not is_instance_valid(skill) or float(skill.clock) < 0.0:
		return
	if host != null and int(host.hp) <= 0:
		skill.cancel()
		return
	_sync_hat_socket()
	skill._process(dt)
	# Mirror hat sprite & tilt when player is facing left (actor is a Node2D, not Sprite2D).
	if is_instance_valid(skill) and float(skill.clock) >= 0.0 and is_instance_valid(skill.hat) and host != null:
		var facing_left: bool = host.player_facing() < 0 if host.has_method("player_facing") else false
		skill.hat.flip_h = facing_left
		skill.hat.rotation = float(skill.tilt) * (-1.0 if facing_left else 1.0)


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
		host.support.hint.modulate = Color("66f0e0")
		if is_active():
			host.support.hint.text = "JES   •   BLESSING!"
		elif not tossing:
			host.support.hint.text = ("JES   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
