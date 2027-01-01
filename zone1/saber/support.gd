extends Node2D
# Saber • Pocket Chaos support integration for Zone 1 (Official Saber-18-Items Kit).
# Wraps verbatim res://saber/saber.gd (6 unique household throws chosen from 18) with Zone 1's
# support pickup, HUD portrait/button, silver coin toss, per-cast boss caps, and camera shake.

const SaberSkillScript := preload("res://saber/saber.gd")
const PICKUP_TEX := preload("res://saber/pickup.png")
const ICON_TEX := preload("res://saber/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
@export var throw_damage: int = 3

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var skill: Node2D = null
var stored := false
var charges := 0

var _facing := 1
var _throws_hit := 0
var _finishers_hit := 0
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

	skill = SaberSkillScript.new()
	skill.damage = throw_damage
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
	# Pocket Chaos V2 (Kane, Mark's YES Jan 1): neon green circle (original geometry)
	# and its green floor light, both under every fighter; light additive, kit scale once.
	skill.floor_circle = true
	glow.texture = GREEN_LIGHT
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	circle.texture = GREEN_CIRCLE
	ring.texture = GREEN_RING
	ring.hframes = 4
	ring.offset = Vector2(0, -2)   # cell centre is 120,32; Kane's pivot 120,34 sits on the circle centre
	for s in [glow, circle, ring]:
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_as_relative = false
		s.hide()
		skill.add_child(s)
	glow.z_index = -3
	circle.z_index = -2
	ring.z_index = -1   # in front of the circle, behind every fighter
	reset()


func _exit_tree() -> void:
	if is_instance_valid(skill):
		skill.cancel()
		skill.queue_free()
	skill = null


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return is_instance_valid(skill) and float(skill.t) >= 0.0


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
	_sync_hud_text("SABER   •   TOSS" if not stored else ("SABER   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("SABER   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("SABER   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("ffa84e")


func _compute_cast_point() -> Vector2:
	# Rosa-style: the circle opens beside the player, on the player's lane.
	if host != null and host.has_method("summon_point"):
		return host.summon_point()
	var cam_left := 0.0
	if host != null and host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	# README: near the left edge of the street, facing right, with 112 px clearance on each side for Circle.png.
	var sx := clampf(cam_left + 190.0, bounds.x + 112.0, bounds.y - 112.0)
	return Vector2(sx, 438.0)


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or not is_instance_valid(skill) or host == null:
		return false
	_facing = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	_throws_hit = 0
	_finishers_hit = 0
	_boss_damage_dealt.clear()
	skill.damage = throw_damage
	var center := _compute_cast_point()
	if not skill.cast(center):
		return false
	if host.has_method("summon_kit_scale"):
		skill.scale = Vector2.ONE * host.summon_kit_scale(center.y)
		host.open_summon_gate(self, skill)
	_sync_hud_text("SABER   •   POCKET CHAOS!")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if is_instance_valid(skill) and float(skill.t) >= 0.0:
		skill.cancel()
	_boss_damage_dealt.clear()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_throws_hit = 0
	_finishers_hit = 0
	_boss_damage_dealt.clear()


func _on_hit(target: Node2D, raw_damage: int, finisher: bool) -> void:
	if host == null or not is_instance_valid(target):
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

	if "camera_shake_time" in host:
		host.camera_shake_time = maxf(float(host.camera_shake_time), 0.22 if finisher else 0.12)
		host.camera_shake_amp = maxf(float(host.camera_shake_amp), 7.5 if finisher else 4.5)

	_throws_hit += 1
	if finisher:
		_finishers_hit += 1

	var center_x: float = skill.global_position.x if is_instance_valid(skill) else 190.0
	var ep: Vector2 = target.global_position
	var push_dir: int = 1 if ep.x >= center_x else -1
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if push_dir < 0 else bounds.y
	var aid: Variant = host.next_attack_id("saber_chaos") if host.has_method("next_attack_id") else null
	var rx = target.get("reaction") if "reaction" in target else null

	if dmg <= 0:
		if rx != null:
			rx.flash_timer = maxf(rx.flash_timer, 0.14)
		return

	if rx != null and rx.is_airborne():
		var ko: bool = host.hit_enemy(target, dmg, false)
		rx.mark_attack_applied(aid)
		rx.flash_timer = maxf(rx.flash_timer, 0.18)
		if ko:
			if "down" in target:
				target.down = true
			rx.defeated = true
		return

	if host.has_method("apply_reaction_strike"):
		var can_launch: bool = finisher and (rank != "boss") and (rx == null or rx.profile == null or bool(rx.profile.launchable))
		var mode := "launch" if can_launch else "lean"
		host.apply_reaction_strike(target, mode, push_dir, dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": 54.0 if finisher else 28.0,
			"lean_level": 1,
			"breaks_armor": true,
		})
	else:
		host.hit_enemy(target, dmg, finisher)


func _on_finished() -> void:
	_boss_damage_dealt.clear()
	_sync_hud_text(("SABER   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")
	if host != null and host.has_method("refresh_support_hud"):
		host.refresh_support_hud()


const GREEN_CIRCLE := preload("res://saber/circle_neon_green.png")   # 224x80, same geometry as Circle.png
const GREEN_LIGHT := preload("res://saber/neon_green_light.png")      # 160x64 pure light, pivot 80,32
const GREEN_RING := preload("res://saber/green_flame_ring.png")   # 4 x 240x64, pivot 120,34, 9 fps
var circle := Sprite2D.new()
var ring := Sprite2D.new()
var glow := Sprite2D.new()

func _step_skill(dt: float) -> void:
	if is_instance_valid(skill) and float(skill.t) >= 0.0:
		skill._process(dt)
	if is_instance_valid(skill):
		skill.reduced_flash = host != null and host.has_method("flash_reduced") and host.flash_reduced()
	var t: float = float(skill.t) if is_instance_valid(skill) else -1.0
	var fade := smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(6.55, 7.08, t)) if t >= 0.0 else 0.0
	for s in [glow, circle, ring]:
		s.visible = fade > 0.0
		s.modulate.a = fade
	ring.frame = int(maxf(t, 0.0) * 9.0) % 4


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
		host.support.hint.modulate = Color("ffa84e")
		if is_active():
			host.support.hint.text = "SABER   •   POCKET CHAOS!"
		elif not tossing:
			host.support.hint.text = ("SABER   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
