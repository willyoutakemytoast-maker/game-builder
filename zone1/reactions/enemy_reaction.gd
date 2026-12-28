class_name EnemyReaction
extends Node2D
# Reusable per-enemy damage reaction controller template.
# Attach as a child of any Sprite2D enemy (or call bind(sprite, profile)) to get:
#   - Independent per-enemy state machine (forward lean, airborne launch + bounce,
#     kneeling knockdown, flat prone, grounded stomp, recovery, defeated)
#   - Ground-level pavement shadow independent of airborne height
#   - Lane-independent airborne height (never alters owner.position.y)
#   - Per-strike duplicate damage prevention via attack_id tracking
#   - Co-op / multiplayer compatibility (e.g., Mags launch -> settle -> Comet stomp)

signal landed
# Knocked into the screen edge mid-launch (once per launch). Visual only.
signal wall_hit(side: int)
signal settled
signal recovered
signal defeated_finished

enum State {
	NONE,
	LEAN,
	LAUNCHING,
	FALLING,
	PRONE,
	RECOVERING,
	DEFEATED,
}

var profile: EnemyReactionProfile = null
var owner_sprite: Sprite2D = null
var shadow: Polygon2D = null

var state: int = State.NONE
var facing_dir := 1 # Attacker facing direction (1 = attacker facing right, enemy faces left / flip_h=false)

# Forward-lean state
var lean_level := 0
var lean_timer := 0.0

# Airborne launch state (Air-Mags reference)
var height := 0.0
var launch_age := -1.0
var launch_start_x := 0.0
var launch_dir := 1
var launch_landed := false
var launch_settled := false
var launch_frame := -1

# Grounded knockdown / prone / stomp / recovery state (Ground-Comet reference)
var down_timer := 0.0
var fall_timer := 0.0
var stomped_this_knockdown := false
var flash_timer := 0.0
var ground_pose := -1 # -1 none, 0 lean0, 1 lean1, 2 kneel, 3 prone

# Defeated state
var defeated := false
var defeated_timer := 0.0
var defeated_hold := 0.28
var defeated_done := false

# Per-strike deduplication (attack_id -> true)
var _struck_attacks: Dictionary = {}
const JuiceRef := preload("res://fx/juice.gd")
var _wall_hit_sent := false
const MAX_TRACKED_ATTACKS := 32

func _init() -> void:
	show_behind_parent = true
	z_index = -1

func bind(sprite: Sprite2D, reaction_profile: EnemyReactionProfile) -> void:
	owner_sprite = sprite
	profile = reaction_profile if reaction_profile != null else EnemyReactionProfile.create_generic()
	_ensure_shadow()

func _ensure_shadow() -> void:
	if shadow != null:
		return
	shadow = Polygon2D.new()
	var rad: Vector2 = profile.shadow_radius if profile != null else Vector2(28.0, 5.0)
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(Vector2.from_angle(TAU * i / 24.0) * rad)
	shadow.polygon = pts
	shadow.color = profile.shadow_color if profile != null else Color(0.086, 0.078, 0.149, 0.58)
	shadow.position = Vector2.ZERO
	shadow.visible = false
	add_child(shadow)

func _base_tint() -> Color:
	if owner_sprite != null and "base_tint" in owner_sprite:
		return owner_sprite.base_tint
	return Color.WHITE

func _apply_tint() -> void:
	if owner_sprite == null:
		return
	var base := _base_tint()
	if flash_timer > 0.0:
		owner_sprite.modulate = Color(Color.SALMON.r, Color.SALMON.g, Color.SALMON.b, owner_sprite.modulate.a)
	else:
		owner_sprite.modulate = Color(base.r, base.g, base.b, owner_sprite.modulate.a)

# --- Queries ---

func is_active() -> bool:
	return state != State.NONE

func is_leaning() -> bool:
	return state == State.LEAN

func is_airborne() -> bool:
	return state == State.LAUNCHING

func is_grounded() -> bool:
	return state == State.FALLING or state == State.PRONE or state == State.RECOVERING

func is_prone() -> bool:
	return state == State.PRONE

func is_recovering() -> bool:
	return state == State.RECOVERING

func is_defeated() -> bool:
	return defeated

func is_defeated_finished() -> bool:
	return defeated_done

func can_accept_standing_hit() -> bool:
	return not defeated and (state == State.NONE or state == State.LEAN)

func can_accept_stomp() -> bool:
	if defeated or state != State.PRONE:
		return false
	if height > 0.0 or fall_timer > 0.0 or down_timer <= profile.getup_kneel_threshold:
		return false
	return not stomped_this_knockdown

func can_accept_attack(attack_id: Variant) -> bool:
	if attack_id == null:
		return true
	return not _struck_attacks.has(attack_id)

func mark_attack_applied(attack_id: Variant) -> void:
	if attack_id == null:
		return
	if _struck_attacks.size() >= MAX_TRACKED_ATTACKS:
		_struck_attacks.clear()
	_struck_attacks[attack_id] = true

# --- Reset ---

func reset(clear_attack_history: bool = false) -> void:
	state = State.NONE
	lean_level = 0
	lean_timer = 0.0
	height = 0.0
	launch_age = -1.0
	launch_landed = false
	launch_settled = false
	launch_frame = -1
	down_timer = 0.0
	fall_timer = 0.0
	stomped_this_knockdown = false
	flash_timer = 0.0
	ground_pose = -1
	defeated = false
	defeated_timer = 0.0
	defeated_done = false
	if clear_attack_history:
		_struck_attacks.clear()
	if shadow != null:
		shadow.visible = false
	if owner_sprite != null:
		owner_sprite.rotation = 0.0
		owner_sprite.offset = profile.base_offset if profile != null else Vector2(0, -50)
		var base := _base_tint()
		owner_sprite.modulate = Color(base.r, base.g, base.b, 1.0)

# --- Reaction Triggers ---

func start_lean(level: int, attacker_facing: int, duration: float = -1.0, attack_id: Variant = null) -> bool:
	if not can_accept_standing_hit() or not can_accept_attack(attack_id):
		return false
	mark_attack_applied(attack_id)
	facing_dir = -1 if attacker_facing < 0 else 1
	state = State.LEAN
	lean_level = clampi(level, 0, 1)
	lean_timer = duration if duration > 0.0 else profile.lean_default_duration
	height = 0.0
	launch_age = -1.0
	down_timer = 0.0
	fall_timer = 0.0
	if shadow != null:
		shadow.visible = false
	if owner_sprite != null:
		owner_sprite.flip_h = facing_dir < 0
	_render_lean(lean_level)
	_apply_tint()
	return true

func start_launch(attacker_facing: int, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if not can_accept_attack(attack_id):
		return false
	if not is_ko and not can_accept_standing_hit():
		return false
	if defeated:
		return false
	mark_attack_applied(attack_id)
	if not profile.launchable:
		if is_ko:
			return start_defeated(false, attacker_facing, profile.defeated_ground_hold)
		return start_lean(1, attacker_facing, profile.lean_default_duration, null)
	facing_dir = -1 if attacker_facing < 0 else 1
	launch_dir = facing_dir
	state = State.LAUNCHING
	defeated = is_ko
	defeated_timer = 0.0
	defeated_hold = profile.defeated_launch_hold
	defeated_done = false
	lean_timer = 0.0
	down_timer = 0.0
	fall_timer = 0.0
	stomped_this_knockdown = false
	launch_age = 0.0
	launch_landed = false
	launch_settled = false
	launch_start_x = owner_sprite.position.x if owner_sprite != null else 0.0
	_wall_hit_sent = false
	height = 0.0
	if owner_sprite != null:
		owner_sprite.flip_h = launch_dir < 0
	if shadow != null:
		shadow.visible = true
	_sample_launch(0.0, Vector2(-1e9, 1e9), false)
	_apply_tint()
	return true

func start_knockdown(attacker_facing: int, duration: float = -1.0, fall_time: float = -1.0, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if not can_accept_attack(attack_id):
		return false
	if defeated:
		return false
	mark_attack_applied(attack_id)
	facing_dir = -1 if attacker_facing < 0 else 1
	if owner_sprite != null:
		owner_sprite.flip_h = facing_dir < 0
	if is_ko:
		return start_defeated(false, facing_dir, profile.defeated_ground_hold)
	if not profile.knockdownable:
		return start_lean(1, facing_dir, profile.lean_default_duration, null)
	height = 0.0
	launch_age = -1.0
	lean_timer = 0.0
	stomped_this_knockdown = false
	var use_down := duration if duration > 0.0 else profile.knockdown_duration
	var use_fall := fall_time if fall_time >= 0.0 else profile.fall_duration
	down_timer = use_down
	fall_timer = use_fall
	if shadow != null:
		shadow.visible = false
	if fall_timer > 0.0:
		state = State.FALLING
		_render_ground_pose(1 if fall_timer > profile.fall_lean_threshold else 2)
	else:
		state = State.PRONE
		_render_ground_pose(3)
	_apply_tint()
	return true

func start_stomp(attacker_facing: int, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if not can_accept_stomp() or not can_accept_attack(attack_id):
		return false
	mark_attack_applied(attack_id)
	facing_dir = -1 if attacker_facing < 0 else 1
	stomped_this_knockdown = true
	flash_timer = profile.stomp_flash_duration
	if owner_sprite != null:
		owner_sprite.flip_h = facing_dir < 0
	_render_ground_pose(3)
	_apply_tint()
	if is_ko:
		defeated = true
		state = State.DEFEATED
		defeated_timer = 0.0
		defeated_hold = profile.defeated_stomp_hold
		defeated_done = false
		return true
	down_timer = profile.stomp_hold_duration
	fall_timer = 0.0
	state = State.PRONE
	return true

func start_defeated(lying: bool = false, attacker_facing: int = 0, hold_duration: float = -1.0) -> bool:
	defeated = true
	state = State.DEFEATED
	defeated_timer = 0.0
	defeated_done = false
	height = 0.0
	launch_age = -1.0
	lean_timer = 0.0
	down_timer = 0.0
	fall_timer = 0.0
	if attacker_facing != 0:
		facing_dir = -1 if attacker_facing < 0 else 1
		if owner_sprite != null:
			owner_sprite.flip_h = facing_dir < 0
	if hold_duration >= 0.0:
		defeated_hold = hold_duration
	else:
		defeated_hold = profile.defeated_stomp_hold if lying else profile.defeated_ground_hold
	if shadow != null:
		shadow.visible = false
	_render_ground_pose(3)
	_apply_tint()
	return true

# --- Per-frame Step ---

func step(dt: float, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> void:
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - dt)
		_apply_tint()

	match state:
		State.NONE:
			return
		State.LEAN:
			lean_timer -= dt
			if lean_timer <= 0.0:
				_finish_recovery()
		State.LAUNCHING:
			var prev := launch_age
			var total_time := profile.launch_recoil_time + profile.launch_duration + profile.launch_bounce_duration
			var land_time := profile.launch_recoil_time + profile.launch_duration
			launch_age += dt
			_sample_launch(launch_age, wall_bounds, clamp_x)
			if not launch_landed and prev < land_time and launch_age >= land_time:
				launch_landed = true
				landed.emit()
			if not launch_settled and launch_age >= total_time:
				launch_settled = true
				height = 0.0
				settled.emit()
				if defeated:
					state = State.DEFEATED
					defeated_timer = 0.0
					if shadow != null:
						shadow.visible = false
				else:
					# Surviving target is now fully prone on the pavement (eligible for stomp once).
					state = State.PRONE
					down_timer = profile.knockdown_duration
					fall_timer = 0.0
					stomped_this_knockdown = false
					if shadow != null:
						shadow.visible = false
					_render_ground_pose(3)
		State.FALLING, State.PRONE, State.RECOVERING:
			down_timer -= dt
			if fall_timer > 0.0:
				fall_timer = maxf(0.0, fall_timer - dt)
			if down_timer <= 0.0:
				_finish_recovery()
				return
			if fall_timer > profile.fall_lean_threshold:
				state = State.FALLING
				_render_ground_pose(1)
			elif fall_timer > 0.0:
				state = State.FALLING
				_render_ground_pose(2)
			elif down_timer > profile.getup_kneel_threshold:
				state = State.PRONE
				_render_ground_pose(3)
			elif down_timer > profile.getup_lean_threshold:
				state = State.RECOVERING
				_render_ground_pose(2)
			else:
				state = State.RECOVERING
				_render_ground_pose(1)
		State.DEFEATED:
			if defeated_done:
				return
			defeated_timer += dt
			if defeated_timer > defeated_hold:
				var fade_t := clampf((defeated_timer - defeated_hold) / maxf(profile.defeated_fade_duration, 0.001), 0.0, 1.0)
				if owner_sprite != null:
					var base := _base_tint()
					# Arcade-style defeat blink (Double Dragon, TMNT): on/off at 16 Hz
					# over the same fade time; the old smooth fade is one switch away.
					var a := 1.0 - fade_t
					if JuiceRef.defeat_blink_on and fade_t < 1.0:
						a = 1.0 if int((defeated_timer - defeated_hold) * 16.0) % 2 == 0 else 0.0
					owner_sprite.modulate = Color(base.r, base.g, base.b, a)
				if fade_t >= 1.0:
					defeated_done = true
					defeated_finished.emit()

func _finish_recovery() -> void:
	reset(false)
	recovered.emit()

# --- Rendering Helpers ---

func _render_lean(level: int) -> void:
	if owner_sprite == null:
		return
	ground_pose = clampi(level, 0, 1)
	if profile.lean_texture != null:
		owner_sprite.texture = profile.lean_texture
		owner_sprite.hframes = profile.lean_hframes
		owner_sprite.vframes = profile.lean_vframes
		var frame_idx: int = profile.lean_frames[ground_pose] if ground_pose < profile.lean_frames.size() else ground_pose
		owner_sprite.frame = clampi(frame_idx, 0, profile.lean_hframes * profile.lean_vframes - 1)
		owner_sprite.offset = profile.lean_offset
		owner_sprite.rotation = 0.0
	else:
		if profile.fallback_hurt_texture != null:
			owner_sprite.texture = profile.fallback_hurt_texture
			owner_sprite.hframes = profile.fallback_hurt_hframes
			owner_sprite.vframes = profile.fallback_hurt_vframes
			owner_sprite.frame = clampi(ground_pose, 0, profile.fallback_hurt_hframes * profile.fallback_hurt_vframes - 1)
		owner_sprite.offset = profile.base_offset
		owner_sprite.rotation = float(-facing_dir) * (0.12 if ground_pose == 0 else 0.22)

func _render_ground_pose(pose: int) -> void:
	if owner_sprite == null:
		return
	ground_pose = pose
	if pose < 2:
		_render_lean(pose)
		return
	if profile.ground_texture != null:
		owner_sprite.texture = profile.ground_texture
		owner_sprite.hframes = profile.ground_hframes
		owner_sprite.vframes = profile.ground_vframes
		owner_sprite.frame = profile.kneel_frame if pose == 2 else profile.prone_frame
		owner_sprite.offset = profile.ground_offset
		owner_sprite.rotation = 0.0
	else:
		if profile.fallback_hurt_texture != null:
			owner_sprite.texture = profile.fallback_hurt_texture
			owner_sprite.hframes = profile.fallback_hurt_hframes
			owner_sprite.vframes = profile.fallback_hurt_vframes
			owner_sprite.frame = clampi(pose, 0, profile.fallback_hurt_hframes * profile.fallback_hurt_vframes - 1)
			owner_sprite.offset = profile.base_offset
			owner_sprite.rotation = 0.0
		else:
			owner_sprite.offset = profile.base_offset
			owner_sprite.rotation = float(facing_dir) * (0.45 if pose == 2 else 1.45)

func _sample_launch(t: float, wall_bounds: Vector2, clamp_x: bool) -> void:
	var recoil := profile.launch_recoil_time
	var dur := maxf(profile.launch_duration, 0.001)
	var bounce := maxf(profile.launch_bounce_duration, 0.001)
	var u := clampf((t - recoil) / dur, 0.0, 1.0)
	if owner_sprite != null:
		var target_x := launch_start_x + roundf(float(launch_dir) * profile.launch_distance * u)
		if clamp_x:
			var clamped := clampf(target_x, wall_bounds.x, wall_bounds.y)
			if clamped != target_x and not _wall_hit_sent:
				_wall_hit_sent = true
				wall_hit.emit(1 if target_x > clamped else -1)
			target_x = clamped
		owner_sprite.position.x = target_x
	height = 4.0 * profile.launch_peak * u * (1.0 - u)
	var frame_idx := 0
	if u >= 1.0:
		var v := clampf((t - dur - recoil) / bounce, 0.0, 1.0)
		height = 4.0 * profile.launch_bounce_peak * v * (1.0 - v)
		frame_idx = 4 if v < 0.65 else 5
	elif t < recoil:
		frame_idx = 0
	elif u < 0.29:
		frame_idx = 1
	elif u < 0.61:
		frame_idx = 2
	else:
		frame_idx = 3
	launch_frame = frame_idx
	if owner_sprite == null:
		return
	if profile.launch_texture != null:
		owner_sprite.texture = profile.launch_texture
		owner_sprite.hframes = profile.launch_hframes
		owner_sprite.vframes = profile.launch_vframes
		owner_sprite.frame = frame_idx
		owner_sprite.offset = Vector2(profile.launch_offset.x, profile.launch_offset.y - roundf(height))
		owner_sprite.rotation = 0.0
	else:
		if profile.fallback_hurt_texture != null:
			owner_sprite.texture = profile.fallback_hurt_texture
			owner_sprite.hframes = profile.fallback_hurt_hframes
			owner_sprite.vframes = profile.fallback_hurt_vframes
			owner_sprite.frame = clampi(mini(frame_idx, 3), 0, profile.fallback_hurt_hframes * profile.fallback_hurt_vframes - 1)
		owner_sprite.offset = Vector2(profile.base_offset.x, profile.base_offset.y - roundf(height))
		owner_sprite.rotation = float(launch_dir) * (0.25 if frame_idx < 4 else 1.2)
