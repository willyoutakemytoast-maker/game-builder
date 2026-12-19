extends Sprite2D
# Both sheets face left. The feet in each 112 x 104 cell end at y=102.
const WALK := preload("res://street/thug_walk.png")
const PUNCH := preload("res://street/thug_punch.png")
const HURT := preload("res://street/thug_hurt.png")
const ReactionScript := preload("res://reactions/enemy_reaction.gd")
const ReactionProfileScript := preload("res://reactions/enemy_reaction_profile.gd")
const DOWN_FRAME := 0.12
const DOWN_HOLD := 0.28
var walk_speed := 94.0
const STRIDE := 13.0
const PUNCH_FRAME := 0.075
const IMPACT := 4
const ATTACK_PERIOD := 1.05
const REACH := 64.0
const DEPTH_TOLERANCE := 18.0
const BODY_WIDTH := 32.0
var travel := 0.0
var punch_time := -1.0
var next_attack := 0.0
var stunned := 0.0
var stunned_total := 0.0
var down := false
var down_time := 0.0
var recovery_delay := 0.0
const KNOCKDOWN_TIME := 0.85
var base_tint := Color.WHITE
# Overlapping freeze status tokens (source_id -> remaining seconds). Auto-expires to prevent permanent freeze.
var freeze_sources: Dictionary = {}
var freeze_damage_flash := 0.0
const FROZEN_TINT := Color("9cd8ff")
const FROZEN_FLASH_TINT := Color(1.0, 0.72, 0.54, 1.0)
# Overlapping Null Rift hold tokens (source_id -> remaining seconds). Held enemies
# cannot move, attack or deal damage, but players can still hit them. Auto-expires.
var rift_hold_sources: Dictionary = {}
const RIFT_HOLD_SAFETY := 3.0
# Overlapping Lisandro Legion panic/grab tokens (source_id -> remaining seconds).
# Attached enemies panic, cannot attack or deal damage, and auto-expire for safety.
const PANIC_SHEET := preload("res://reactions/Thug-Rift-Reach.png")
var legion_grab_sources: Dictionary = {}
var legion_panic_time := 0.0
const LEGION_GRAB_SAFETY := 4.5

var reaction: EnemyReaction = null

var grounded: bool:
	get:
		return reaction != null and reaction.is_grounded()
	set(value):
		if not value and reaction != null and reaction.is_grounded():
			reaction.reset(false)
			guard()

func _init() -> void:
	texture = PUNCH
	hframes = 4
	vframes = 2
	offset = Vector2(0, -50)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	reaction = ReactionScript.new()
	reaction.bind(self, ReactionProfileScript.create_thug_default())
	reaction.recovered.connect(_on_reaction_recovered)
	add_child(reaction)

func set_reaction_profile(next_profile: EnemyReactionProfile) -> void:
	if reaction != null:
		reaction.bind(self, next_profile)

func _on_reaction_recovered() -> void:
	stunned = 0.0
	stunned_total = 0.0
	punch_time = -1.0
	recovery_delay = reaction.profile.recovery_pause if reaction != null and reaction.profile != null else 0.12
	guard()

func guard() -> void:
	texture = PUNCH
	hframes = 4
	vframes = 2
	frame = 0
	offset = Vector2(0, -50)
	rotation = 0.0
	travel = 0.0

func show_hurt(index: int) -> void:
	texture = HURT
	hframes = 4
	vframes = 1
	offset = Vector2(0, -50)
	rotation = 0.0
	frame = clampi(index, 0, 3)

func walk_to(goal: Vector2, dt: float) -> void:
	var before := position
	position = position.move_toward(goal, walk_speed * dt)
	var distance := before.distance_to(position)
	if distance < 0.001:
		guard()
		return
	texture = WALK
	hframes = 4
	vframes = 2
	offset = Vector2(0, -50)
	rotation = 0.0
	travel = fmod(travel + distance, STRIDE * 8.0)
	frame = floori(travel / STRIDE)

func is_rift_held() -> bool:
	return not down and not rift_hold_sources.is_empty()

# True while the enemy is locked in place by Holy Light freeze or a Null Rift hold.
func is_legion_grabbed() -> bool:
	return not down and not legion_grab_sources.is_empty()

func apply_legion_grab(source_id: String, duration: float = LEGION_GRAB_SAFETY) -> void:
	if down or duration <= 0.0:
		return
	punch_time = -1.0
	stunned = 0.0
	var prev: float = float(legion_grab_sources.get(source_id, 0.0))
	legion_grab_sources[source_id] = maxf(prev, duration)
	if not is_frozen() and not is_rift_held() and (reaction == null or not reaction.is_active()):
		_show_legion_panic()

func release_legion_grab(source_id: String) -> void:
	if not legion_grab_sources.has(source_id):
		return
	legion_grab_sources.erase(source_id)
	if legion_grab_sources.is_empty() and not down and not is_frozen() and not is_rift_held():
		legion_panic_time = 0.0
		if reaction == null or not reaction.is_active():
			guard()

func clear_all_legion_grabs() -> void:
	legion_grab_sources.clear()
	legion_panic_time = 0.0

func _show_legion_panic() -> void:
	texture = PANIC_SHEET
	hframes = 3
	vframes = 2
	offset = Vector2(0, -72)
	rotation = 0.0
	frame = 1 + (int(legion_panic_time * 7.0) % 2)

func is_locked() -> bool:
	return is_frozen() or is_rift_held() or is_legion_grabbed()

func apply_rift_hold(source_id: String, duration: float = RIFT_HOLD_SAFETY) -> void:
	if down or duration <= 0.0:
		return
	punch_time = -1.0
	stunned = 0.0
	var prev: float = float(rift_hold_sources.get(source_id, 0.0))
	rift_hold_sources[source_id] = maxf(prev, duration)

func release_rift_hold(source_id: String) -> void:
	if not rift_hold_sources.has(source_id):
		return
	rift_hold_sources.erase(source_id)
	if rift_hold_sources.is_empty() and not down and not is_frozen():
		if reaction == null or not reaction.is_active():
			guard()

func clear_all_rift_holds() -> void:
	rift_hold_sources.clear()

# Null Rift damage tick on a held enemy: EnemyReaction lean + hit flash.
func apply_rift_damage_reaction(attacker_facing: int, level: int = 0, duration: float = 0.24, attack_id: Variant = null) -> bool:
	if down:
		return false
	var dir := attacker_facing if attacker_facing != 0 else (-1 if flip_h else 1)
	if reaction != null:
		reaction.flash_timer = maxf(reaction.flash_timer, 0.16)
		if reaction.can_accept_standing_hit():
			return apply_lean(level, dir, duration, attack_id)
		reaction.mark_attack_applied(attack_id)
		return true
	show_hurt(clampi(level, 0, 1))
	return true

func is_frozen() -> bool:
	return not down and not freeze_sources.is_empty()

func apply_freeze(source_id: String, duration: float) -> void:
	if down or duration <= 0.0:
		return
	punch_time = -1.0
	stunned = 0.0
	var prev: float = float(freeze_sources.get(source_id, 0.0))
	freeze_sources[source_id] = maxf(prev, duration)
	_apply_frozen_tint()

func release_freeze(source_id: String) -> void:
	if not freeze_sources.has(source_id):
		return
	freeze_sources.erase(source_id)
	if freeze_sources.is_empty() and not down:
		freeze_damage_flash = 0.0
		modulate = base_tint
		if reaction == null or not reaction.is_active():
			guard()

func clear_all_freezes() -> void:
	freeze_sources.clear()
	freeze_damage_flash = 0.0
	modulate = base_tint

func _apply_frozen_tint() -> void:
	if down:
		return
	if freeze_damage_flash > 0.0:
		modulate = Color(FROZEN_FLASH_TINT.r, FROZEN_FLASH_TINT.g, FROZEN_FLASH_TINT.b, modulate.a)
	else:
		var icy := base_tint.lerp(FROZEN_TINT, 0.35)
		modulate = Color(icy.r, icy.g, icy.b, modulate.a)

func apply_frozen_damage_reaction(attacker_facing: int, level: int = 0, duration: float = 0.24, attack_id: Variant = null) -> bool:
	if down:
		return false
	freeze_damage_flash = 0.16
	var dir := attacker_facing if attacker_facing != 0 else (-1 if flip_h else 1)
	if reaction != null:
		reaction.flash_timer = maxf(reaction.flash_timer, 0.16)
		if reaction.can_accept_standing_hit():
			var ok := apply_lean(level, dir, duration, attack_id)
			_apply_frozen_tint()
			return ok
		else:
			reaction.mark_attack_applied(attack_id)
			_apply_frozen_tint()
			return true
	show_hurt(clampi(level, 0, 1))
	_apply_frozen_tint()
	return true

func stagger(duration: float) -> void:
	if down or (reaction != null and (reaction.is_grounded() or reaction.is_airborne())):
		return
	if is_frozen():
		apply_frozen_damage_reaction(-1 if flip_h else 1, 0, clampf(duration, 0.18, 0.30))
		return
	if is_rift_held():
		apply_rift_damage_reaction(-1 if flip_h else 1, 0, clampf(duration, 0.18, 0.30))
		return
	punch_time = -1.0
	stunned = duration
	stunned_total = maxf(duration, 0.001)
	modulate = base_tint
	show_hurt(0)

# --- Reusable Reaction Template Methods ---

func apply_lean(level: int, attacker_facing: int, duration: float = 0.34, attack_id: Variant = null) -> bool:
	if down or reaction == null:
		return false
	if not reaction.start_lean(level, attacker_facing, duration, attack_id):
		return false
	punch_time = -1.0
	stunned = reaction.lean_timer
	stunned_total = maxf(stunned, 0.001)
	if is_frozen():
		freeze_damage_flash = 0.16
		reaction.flash_timer = maxf(reaction.flash_timer, 0.16)
		_apply_frozen_tint()
	return true

func apply_launch(attacker_facing: int, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if reaction == null:
		return false
	if not reaction.start_launch(attacker_facing, is_ko, attack_id):
		return false
	punch_time = -1.0
	stunned = 0.0
	if is_ko:
		down = true
	return true

func apply_knockdown(attacker_facing: int, duration: float = 0.78, fall_duration: float = 0.16, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if reaction == null:
		return false
	if not reaction.start_knockdown(attacker_facing, duration, fall_duration, is_ko, attack_id):
		return false
	punch_time = -1.0
	stunned = 0.0
	if is_ko:
		down = true
	return true

func apply_stomp(attacker_facing: int, is_ko: bool = false, attack_id: Variant = null) -> bool:
	if reaction == null:
		return false
	if not reaction.start_stomp(attacker_facing, is_ko, attack_id):
		return false
	punch_time = -1.0
	stunned = 0.0
	if is_ko:
		down = true
	return true

func knock_down(duration: float = KNOCKDOWN_TIME, fall_duration: float = 0.0, attacker_facing: int = 0) -> void:
	if down or reaction == null:
		return
	var face := attacker_facing if attacker_facing != 0 else (-1 if flip_h else 1)
	punch_time = -1.0
	stunned = 0.0
	reaction.start_knockdown(face, duration, fall_duration, false, null)

func begin_knockdown(lying: bool = false) -> void:
	clear_all_freezes()
	clear_all_rift_holds()
	clear_all_legion_grabs()
	down = true
	punch_time = -1.0
	stunned = 0.0
	if reaction != null and (lying or reaction.is_grounded()):
		reaction.start_defeated(true)
		return
	if reaction != null and reaction.is_airborne():
		reaction.defeated = true
		return
	if reaction != null:
		reaction.reset(false)
	down_time = 0.0 if not lying else 3.0 * DOWN_FRAME
	modulate = base_tint
	show_hurt(3 if lying else 0)

# Returns true when the knockdown/defeated reaction has finished and the sprite can be removed.
func advance_knockdown(dt: float, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> bool:
	if reaction != null and reaction.is_active():
		reaction.step(dt, wall_bounds, clamp_x)
		return reaction.is_defeated_finished()
	down_time += dt
	var index := mini(floori(down_time / DOWN_FRAME), 3)
	show_hurt(index)
	return down_time >= 4.0 * DOWN_FRAME + DOWN_HOLD

# True for just one update at contact. Lock facing during a swing, but test
# the player's current position on the extended fist, so dodges work.
func advance(dt: float, player: Vector2, goal: Vector2, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> bool:
	next_attack = maxf(0.0, next_attack - dt)
	freeze_damage_flash = maxf(0.0, freeze_damage_flash - dt)
	if not freeze_sources.is_empty():
		for src_id in freeze_sources.keys():
			var rem: float = float(freeze_sources[src_id]) - dt
			if rem <= 0.0:
				freeze_sources.erase(src_id)
			else:
				freeze_sources[src_id] = rem
		if freeze_sources.is_empty() and not down:
			freeze_damage_flash = 0.0
			modulate = base_tint
			if reaction == null or not reaction.is_active():
				guard()
	if not rift_hold_sources.is_empty():
		for src_id in rift_hold_sources.keys():
			var rem_h: float = float(rift_hold_sources[src_id]) - dt
			if rem_h <= 0.0:
				rift_hold_sources.erase(src_id)
			else:
				rift_hold_sources[src_id] = rem_h
	if is_frozen():
		punch_time = -1.0
		if reaction != null and reaction.is_active():
			reaction.step(dt, wall_bounds, clamp_x)
			stunned = reaction.lean_timer if reaction.is_leaning() else 0.0
		_apply_frozen_tint()
		return false
	if not legion_grab_sources.is_empty():
		for src_id in legion_grab_sources.keys():
			var rem_g: float = float(legion_grab_sources[src_id]) - dt
			if rem_g <= 0.0:
				legion_grab_sources.erase(src_id)
			else:
				legion_grab_sources[src_id] = rem_g
		if legion_grab_sources.is_empty() and not down and not is_frozen() and not is_rift_held():
			legion_panic_time = 0.0
			if reaction == null or not reaction.is_active():
				guard()
	if is_rift_held():
		punch_time = -1.0
		if reaction != null and reaction.is_active():
			reaction.step(dt, wall_bounds, clamp_x)
			stunned = reaction.lean_timer if reaction.is_leaning() else 0.0
		return false
	if is_legion_grabbed():
		punch_time = -1.0
		legion_panic_time += dt
		if reaction != null and reaction.is_active():
			reaction.step(dt, wall_bounds, clamp_x)
			stunned = reaction.lean_timer if reaction.is_leaning() else 0.0
		else:
			_show_legion_panic()
		return false
	if reaction != null and reaction.is_active():
		reaction.step(dt, wall_bounds, clamp_x)
		if reaction.is_leaning():
			stunned = reaction.lean_timer
		else:
			stunned = 0.0
		return false
	if recovery_delay > 0.0:
		recovery_delay = maxf(0.0, recovery_delay - dt)
		return false
	stunned = maxf(0.0, stunned - dt)
	if stunned > 0.0:
		var progress := 1.0 - stunned / stunned_total
		show_hurt(0 if progress < 0.5 else 1)
		return false
	modulate = base_tint
	var gap := player - position
	if punch_time >= 0.0:
		var previous := frame
		punch_time += dt
		frame = mini(floori(punch_time / PUNCH_FRAME), 7)
		var contact := previous < IMPACT and frame >= IMPACT
		if punch_time >= 8 * PUNCH_FRAME:
			punch_time = -1.0
			guard()
		var forward := gap.x if flip_h else -gap.x
		return contact and forward >= 0 and forward < REACH and absf(gap.y) < DEPTH_TOLERANCE

	flip_h = gap.x > 0
	if absf(gap.x) < 58.0 and absf(gap.y) < DEPTH_TOLERANCE:
		guard()
		if next_attack <= 0.0:
			next_attack = ATTACK_PERIOD
			punch_time = 0.0
			# Preserve point-blank contact if the two bodies already overlap.
			if absf(gap.x) < BODY_WIDTH:
				punch_time = IMPACT * PUNCH_FRAME
				frame = IMPACT
				return true
	else:
		walk_to(goal, dt)
	return false
