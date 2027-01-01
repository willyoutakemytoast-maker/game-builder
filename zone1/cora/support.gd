extends Node2D
# Cora Carina • Bullet Hail support integration for Zone 1 (Official Cora-Flash-Kit).
# Wraps verbatim res://cora/cora.gd with Zone 1's support pickup, HUD portrait/button,
# silver coin toss, boss/miniboss per-cast damage caps, Heavy super-armor break, and camera shake.

const CoraSkillScript := preload("res://cora/cora.gd")
const PICKUP_TEX := preload("res://cora/pickup.png")
const ICON_TEX := preload("res://cora/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
@export var pulse_damage: int = 1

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
const LIGHT_STRIPS := [preload("res://cora/security_red_light_strip.png"), preload("res://cora/security_blue_light_strip.png")]
const LIGHT_STEADY := [preload("res://cora/security_red_light_steady.png"), preload("res://cora/security_blue_light_steady.png")]
const LIGHT_FPS := 8.4          # 12 cells, 0.70 cycles/s; red and blue phases are baked in
const LIGHT_X := 151.0          # caster local, red behind Cora, blue in front of her
const LIGHT_Y := 5.0
var lights: Array = []
const PERIMETER_TEX := preload("res://cora/sec_perimeter.png")   # 8 x 336x72, pivot 168,36
const BEACON_TEX := [preload("res://cora/sec_red_beacon.png"), preload("res://cora/sec_blue_beacon.png")]   # 12 x 56x56, pivot 28,54
var perimeter := Sprite2D.new()
var beacons: Array = []
var _pulses_hit := 0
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

	skill = CoraSkillScript.new()
	skill.damage = pulse_damage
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
	# Security lights (Kane, pure light, Mark requires red AND blue in game): two
	# floor pools under the beacons, under every fighter, additive, kit scale once.
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in 2:
		var l := Sprite2D.new()
		l.material = add
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.z_as_relative = false
		l.z_index = -2
		l.hide()
		skill.add_child(l)
		lights.append(l)
	# Perimeter: floor caution ring under the lights and every fighter.
	perimeter.texture = PERIMETER_TEX
	perimeter.hframes = 8
	perimeter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	perimeter.z_as_relative = false
	perimeter.z_index = -3
	perimeter.hide()
	skill.add_child(perimeter)
	# Beacons: standalone on the floor, sorted with the fighters by their ground y.
	for i in 2:
		var b := Sprite2D.new()
		b.texture = BEACON_TEX[i]
		b.hframes = 12
		b.centered = false
		b.offset = -Vector2(28, 54)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.hide()
		if host != null and host.has_node("Actors"):
			host.get_node("Actors").add_child(b)
		else:
			add_child(b)
		beacons.append(b)
	reset()


func _exit_tree() -> void:
	for b in beacons:
		if is_instance_valid(b):
			b.queue_free()
	beacons.clear()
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
	_sync_hud_text("CORA   •   TOSS" if not stored else ("CORA   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("CORA   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("CORA   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("e476ff")


func _compute_cast_point() -> Vector2:
	# Rosa-style: the circle opens beside the player, on the player's lane.
	if host != null and host.has_method("summon_point"):
		return host.summon_point()
	var cam_x := 480.0
	if host != null and host.has_node("Camera"):
		cam_x = float(host.get_node("Camera").position.x)
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var cx := clampf(cam_x, bounds.x + 180.0, bounds.y - 180.0)
	return Vector2(cx, 416.0)


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or not is_instance_valid(skill) or host == null:
		return false
	_facing = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	_pulses_hit = 0
	_finishers_hit = 0
	_boss_damage_dealt.clear()
	skill.damage = pulse_damage
	var center := _compute_cast_point()
	if not skill.cast(center):
		return false
	if host.has_method("summon_kit_scale"):
		skill.scale = Vector2.ONE * host.summon_kit_scale(center.y)
		host.open_summon_gate(self, skill)
	_sync_hud_text("CORA   •   BULLET HAIL!")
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
	_pulses_hit = 0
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
		host.camera_shake_time = maxf(float(host.camera_shake_time), 0.16 if finisher else 0.06)
		host.camera_shake_amp = maxf(float(host.camera_shake_amp), 6.5 if finisher else 2.5)

	_pulses_hit += 1
	if finisher:
		_finishers_hit += 1

	var center_x: float = skill.global_position.x if is_instance_valid(skill) else 480.0
	var ep: Vector2 = target.global_position
	var push_dir: int = (1 if ep.x >= center_x else -1) if absf(ep.x - center_x) >= 1.0 else _facing
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if push_dir < 0 else bounds.y
	var aid: Variant = host.next_attack_id("cora_hail") if host.has_method("next_attack_id") else null
	var rx = target.get("reaction") if "reaction" in target else null

	if dmg <= 0:
		if rx != null:
			rx.flash_timer = maxf(rx.flash_timer, 0.10)
		return

	if rx != null and rx.is_airborne():
		var ko: bool = host.hit_enemy(target, dmg, false)
		rx.mark_attack_applied(aid)
		rx.flash_timer = maxf(rx.flash_timer, 0.14)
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
			"knockback": 48.0 if finisher else 6.0,
			"lean_level": 1,
			"breaks_armor": true,
		})
	else:
		host.hit_enemy(target, dmg, finisher)


func _on_finished() -> void:
	_boss_damage_dealt.clear()
	_sync_hud_text(("CORA   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")
	if host != null and host.has_method("refresh_support_hud"):
		host.refresh_support_hud()


func _step_skill(dt: float) -> void:
	if is_instance_valid(skill) and float(skill.t) >= 0.0:
		skill._process(dt)
	_step_lights()

func _step_lights() -> void:
	var t: float = float(skill.t) if is_instance_valid(skill) else -1.0
	var reduced: bool = host != null and host.has_method("flash_reduced") and host.flash_reduced()
	for i in lights.size():
		var l: Sprite2D = lights[i]
		if t < 0.0:
			l.hide()
			continue
		var a := smoothstep(0.71, 1.11, t) * (1.0 - smoothstep(4.65, 5.20, t))
		l.visible = a > 0.0
		if reduced:
			l.texture = LIGHT_STEADY[i]
			l.hframes = 1
			l.vframes = 1
			l.frame = 0
		else:
			l.texture = LIGHT_STRIPS[i]
			l.hframes = 6
			l.vframes = 2
			l.frame = int(t * LIGHT_FPS) % 12
		l.position = Vector2((-1.0 if i == 0 else 1.0) * LIGHT_X * _facing, LIGHT_Y)
		l.modulate.a = a
		# Beacon over each light pool; same frame clock so dome spin and pavement light match.
		if i < beacons.size() and is_instance_valid(beacons[i]):
			var b: Sprite2D = beacons[i]
			b.visible = a > 0.0
			b.frame = 0 if reduced else int(t * LIGHT_FPS) % 12
			b.global_position = skill.to_global(Vector2((-1.0 if i == 0 else 1.0) * LIGHT_X * _facing, 2.0))
			b.scale = skill.scale
			b.modulate.a = a
	if t < 0.0:
		perimeter.hide()
		for b in beacons:
			if is_instance_valid(b):
				b.hide()
		return
	# Doors phase: the kit sorts with the fighters by its feet; then back over them (z 20).
	skill.z_index = 0 if t < 1.36 else 20
	skill.facing = _facing
	var pf := -1
	if t >= 0.04 and t < 5.40:
		pf = clampi(int((t - 0.04) * 8.0), 0, 3) if t < 0.54 else (4 + int((t - 0.54) * 6.0) % 2 if t < 4.78 else clampi(6 + int((t - 4.78) * 3.2), 6, 7))
	perimeter.visible = pf >= 0
	perimeter.frame = maxi(pf, 0)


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
		host.support.hint.modulate = Color("e476ff")
		if is_active():
			host.support.hint.text = "CORA   •   BULLET HAIL!"
		elif not tossing:
			host.support.hint.text = ("CORA   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
