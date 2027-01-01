extends Node2D
# Nodoka & Sayoko • Twin Dragon Fire support integration (Nodoka-Sayoko kit).
# Wraps res://nodoka/dragons.gd: two dragon sisters on summoning circles at the left of
# the view breathe fire down the two outer lanes. Every visible enemy in the top or
# bottom lane is struck once per cast; the middle lane is safe. Silver coin toss, HUD,
# per-cast boss caps as every support. One instance per lane so each dragon and her
# flame sort with her own lane (middle-lane fighters draw above the effect).

const DragonsScript := preload("res://nodoka/dragons.gd")
const PICKUP_TEX := preload("res://nodoka/pickup.png")
const ICON_TEX := preload("res://nodoka/icon32.png")

const CAPS := {"miniboss": 0.15, "boss": 0.05}
const NAME := "NODOKA & SAYOKO"
const COLOR := Color("e0aaff")
@export var enemy_damage: int = 3
# Kit default is 18 px either side of the outer lanes. Enemies drift toward the
# player's lane during the 1.25 s wind-up, so at 18 px the breath barely landed
# (0.3 of 6 enemies in the power test). 34 px covers each outer third of the street.
@export var lane_tolerance: float = 34.0

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var skill: Node2D = null      # Nodoka (top lane): runs the timing and the hits
var skill_b: Node2D = null    # Sayoko (bottom lane): draw only, time copied from skill
var _wraps: Array = []        # per-lane depth wrappers [wrap, counter]
var stored := false
var charges := 0

var _hits_landed := 0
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

	skill = DragonsScript.new()
	skill.only_lane = 0
	skill_b = DragonsScript.new()
	skill_b.only_lane = 1
	skill_b.hits_enabled = false
	skill.can_hit = _enemy_in_view
	skill.struck.connect(_on_struck)
	skill.finished.connect(_on_finished)
	var lanes := Vector2(384.0, 510.0)
	if host != null and "LANE_Y" in host:
		lanes = Vector2(float(host.LANE_Y[0]), float(host.LANE_Y[2]))
	for k in [skill, skill_b]:
		k.lanes = lanes
		k.tolerance = lane_tolerance
		k.visible = false
	# Each dragon sorts just in front of her own lane, behind the next lane down.
	for idx in 2:
		var wrap := Node2D.new()
		wrap.name = "DragonDepth%d" % idx
		var counter := Node2D.new()
		wrap.add_child(counter)
		var sort_y: float = lanes[idx] + 20.0
		wrap.position = Vector2(0.0, sort_y)
		counter.position = Vector2(0.0, -sort_y)
		counter.add_child(skill if idx == 0 else skill_b)
		if host != null and host.has_node("Actors"):
			host.get_node("Actors").add_child(wrap)
		else:
			add_child(wrap)
		_wraps.append(wrap)
	# Stepped by hand like every kit (NOTIFICATION_READY re-enables _process).
	skill.set_process(false)
	skill_b.set_process(false)
	# Sakura Wind V2 (Kane): screen-space blossoms under every fighter.
	sakura = SakuraWindScript.new()
	sakura.visible = false
	if host != null:
		host.add_child(sakura)
	else:
		add_child(sakura)
	reset()


func _exit_tree() -> void:
	if is_instance_valid(sakura):
		sakura.queue_free()
	for w in _wraps:
		if is_instance_valid(w):
			w.queue_free()
	_wraps.clear()
	skill = null
	skill_b = null


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return is_instance_valid(skill) and float(skill.time) >= 0.0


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


# The fire runs past the edge of the screen but only burns enemies in view.
func _enemy_in_view(e: Node2D) -> bool:
	if host == null or not host.has_method("bonk_rain_screen_rect"):
		return true
	var view: Rect2 = host.bonk_rain_screen_rect()
	return e.global_position.x >= view.position.x and e.global_position.x <= view.end.x


func can_activate() -> bool:
	return stored and not is_active()   # usable with no enemies on screen


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text(NAME + "   •   TOSS" if not stored else NAME + ("   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(NAME + ("   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(NAME + ("   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = COLOR


# Left edge of the view to cast in. In a fight that is where the camera settles,
# in case it is still scrolling there.
func _cam_left() -> float:
	if host != null and "wave_active" in host and host.wave_active and host.wave_index < host.waves.size():
		return float(host.waves[host.wave_index].camera)
	if host != null and host.has_node("Camera"):
		return float(host.get_node("Camera").position.x) - 480.0
	return 0.0


func begin_cast(_caster_origin: Variant = null, _caster_facing: int = 0) -> bool:
	if is_active() or not is_instance_valid(skill) or host == null:
		return false
	_hits_landed = 0
	_boss_damage_dealt.clear()
	# The kit works in view coordinates: its origin is the top-left of the view at the
	# cast. It stays there, so the sisters and their fire hold their ground when the
	# player walks and the camera scrolls.
	var left := _cam_left()
	for k in [skill, skill_b]:
		k.position = Vector2(left, 0.0)
		k.visible = true
		k.cast()
	# Rosa-style: each sister rises out of her own circle in a flare of her fire.
	if host.has_method("open_summon_gate"):
		host.open_summon_gate(self, skill, {"anchor": Vector2(80.0, skill.lanes[0]), "tint": Color("e0aaff"), "slot": 0})
		host.open_summon_gate(self, skill_b, {"anchor": Vector2(80.0, skill_b.lanes[1]), "tint": Color("ffd45b"), "natural": true, "slot": 1})
	_sync_hud_text(NAME + "   •   TWIN DRAGON FIRE!")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	for k in [skill, skill_b]:
		if is_instance_valid(k):
			k.time = -1.0
			k.visible = false
			k.queue_redraw()
	_boss_damage_dealt.clear()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_hits_landed = 0
	_boss_damage_dealt.clear()


# The kit asks for each enemy at most once per cast, as the flame reaches it.
func _on_struck(target: Node2D, _lane: StringName) -> void:
	if host == null or not is_instance_valid(target):
		return
	if not target.is_in_group(&"enemies") or not host.enemies.has(target):
		return
	if "down" in target and bool(target.down):
		return
	if "camera_shake_time" in host:
		host.camera_shake_time = maxf(float(host.camera_shake_time), 0.12)
		host.camera_shake_amp = maxf(float(host.camera_shake_amp), 4.0)
	var rank: String = str(target.get_meta("rank", "normal"))
	var dmg := maxi(1, enemy_damage)
	if CAPS.has(rank):
		var max_hp := float(target.get_meta("max_hp", target.get_meta("max_life", target.get_meta("life", 1))))
		var cap_total := maxi(1, floori(max_hp * float(CAPS[rank])))
		var tid := target.get_instance_id()
		var dealt := int(_boss_damage_dealt.get(tid, 0))
		dmg = 0 if dealt >= cap_total else mini(dmg, cap_total - dealt)
		_boss_damage_dealt[tid] = dealt + dmg
	_hits_landed += 1
	var push_dir := 1      # the breath blows left to right
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var aid: Variant = host.next_attack_id("twin_dragon") if host.has_method("next_attack_id") else null
	var rx = target.get("reaction") if "reaction" in target else null
	if dmg <= 0:
		if rx != null:
			rx.flash_timer = maxf(rx.flash_timer, 0.14)
		return
	if rx != null and rx.is_airborne():
		var ko: bool = host.hit_enemy(target, dmg, false)
		rx.mark_attack_applied(aid)
		if ko:
			if "down" in target:
				target.down = true
			rx.defeated = true
		return
	if host.has_method("fire_strike") and not CAPS.has(rank):
		host.fire_strike(target, dmg, push_dir, false, aid)
		return
	if host.has_method("apply_reaction_strike"):
		var can_kd: bool = rank != "boss" and (rx == null or rx.profile == null or bool(rx.profile.knockdownable))
		var mode := "knockdown" if can_kd else "lean"
		host.apply_reaction_strike(target, mode, push_dir, dmg, {
			"attack_id": aid,
			"wall": bounds.y,
			"knockback": 40.0 if mode == "lean" else 0.0,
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
	for k in [skill, skill_b]:
		if is_instance_valid(k):
			k.visible = false
	_sync_hud_text(NAME + ("   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")
	if host != null and host.has_method("refresh_support_hud"):
		host.refresh_support_hud()


const SakuraWindScript := preload("res://nodoka/sakura_wind.gd")
var sakura = null

func _step_skill(dt: float) -> void:
	if not is_instance_valid(skill) or float(skill.time) < 0.0:
		_step_sakura()
		return
	skill._process(dt)
	skill_b.time = skill.time
	skill_b.queue_redraw()
	_step_sakura()

func _step_sakura() -> void:
	if not is_instance_valid(sakura):
		return
	var time: float = float(skill.time) if is_instance_valid(skill) else -1.0
	var reduced: bool = host != null and host.has_method("flash_reduced") and host.flash_reduced()
	sakura.step(time, reduced)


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
		host.support.hint.modulate = COLOR
		if is_active():
			host.support.hint.text = NAME + "   •   TWIN DRAGON FIRE!"
		elif not tossing:
			host.support.hint.text = NAME + ("   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
