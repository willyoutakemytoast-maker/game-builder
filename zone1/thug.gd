extends Sprite2D
# Both sheets face left. The feet in each 112 x 104 cell end at y=102.
const WALK := preload("res://street/thug_walk.png")
const JuiceBlink := preload("res://fx/juice.gd")
# A shock or freeze just started on this enemy (for the drawn hit flash).
signal status_started(kind: String)
const PUNCH := preload("res://street/thug_punch.png")
const HURT := preload("res://street/thug_hurt.png")
const ReactionScript := preload("res://reactions/enemy_reaction.gd")
const ReactionProfileScript := preload("res://reactions/enemy_reaction_profile.gd")
const EnemyArchetypesScript := preload("res://enemy_archetypes.gd")
const ThugShockScript := preload("res://reactions/shock/shock.gd")
const DOWN_FRAME := 0.12
const DOWN_HOLD := 0.28
var archetype_id := "standard"
# Level 2 House Staff: the art folder (empty = the role's own art).
var art_id := ""
var walk_sheet: Texture2D = WALK
var punch_sheet: Texture2D = PUNCH
var kick_sheet: Texture2D = null
var hurt_sheet: Texture2D = HURT
var panic_sheet: Texture2D = PANIC_SHEET
var walk_speed := 94.0
# Sheet layout (grid + foot offset) per archetype; classic thug values by default.
var lay_walk: Array = [4, 2, Vector2(0, -50)]
var lay_punch: Array = [4, 2, Vector2(0, -50)]
var lay_hurt: Array = [4, 1, Vector2(0, -50)]
var punch_frames := 8
var impact_frame := 4
var shock_sheet: Texture2D = null
# Drawn freeze (enemy in ice, 4-frame shimmer loop) and get-up (4 frames over the
# knockdown recovery) strips, in the same 160x128 cells as reactions.png. Kit
# enemies (rival.gd's crab path) draw their own; this is for the Level 1 cast.
var freeze_sheet: Texture2D = null
var getup_sheet: Texture2D = null
var freeze_art_drawn := false
var _freeze_clock := 0.0
const STRIDE := 13.0
const PUNCH_FRAME := 0.075
var punch_frame_time := PUNCH_FRAME
const IMPACT := 4
const ATTACK_PERIOD := 0.90
var attack_period := ATTACK_PERIOD
const REACH := 66.0
var attack_reach := REACH
var engage_dist := 58.0
var kick_reach := 0.0
var kick_engage_dist := 0.0
var kick_lunge := 0.0
var kick_push_player := 0.0
var punch_push_player := 0.0
var punch_shake := 0.0
var damage_bonus := 0
var knockback_mult := 1.0
var visual_scale := Vector2.ONE
var flank_aggression := false
var heavy_windup_flash := false
var heavy_armor_windup := false
var using_kick := false
var last_contact := ""   # what the last hit on the player was: "punch" or "kick" (rivals add more)
var attack_counter := 0
var _lunge_applied := false
var armor_flash_timer := 0.0
var last_hit_push := 0.0
var last_hit_shake := 0.0
var _fallback_material: ShaderMaterial = null
var _custom_textures: Dictionary = {}
var _custom_sheet_keys: Dictionary = {}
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
var shock_fx: ThugShock = null
var _post_shock_kd: Dictionary = {}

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

func configure_archetype(next_id: String, pace_mult: float = 1.0) -> void:
	art_id = next_id.strip_edges().to_lower() if EnemyArchetypesScript.is_art_alias(next_id) else ""
	archetype_id = EnemyArchetypesScript.normalize_id(EnemyArchetypesScript.role_of(next_id))
	var spec: Dictionary = EnemyArchetypesScript.get_spec(archetype_id)
	var sheets: Dictionary = EnemyArchetypesScript.load_sheets(archetype_id, art_id)
	walk_sheet = sheets["walk"]
	punch_sheet = sheets["punch"]
	kick_sheet = sheets.get("kick", null)
	hurt_sheet = sheets["hurt"]
	panic_sheet = sheets["rift_reach"]
	var lay: Dictionary = EnemyArchetypesScript.layout(archetype_id)
	lay_walk = lay["walk"]
	lay_punch = lay["punch"]
	lay_hurt = lay["hurt"]
	punch_frames = int(lay["punch_frames"])
	impact_frame = int(lay["impact"])
	var shock_path := EnemyArchetypesScript.art_path(art_id, archetype_id, "shock")
	shock_sheet = load(shock_path) if ResourceLoader.exists(shock_path) else null
	var freeze_path := EnemyArchetypesScript.art_path(art_id, archetype_id, "freeze")
	var getup_path := EnemyArchetypesScript.art_path(art_id, archetype_id, "getup")
	freeze_sheet = load(freeze_path) if ResourceLoader.exists(freeze_path) else null
	# Mark (Dec 29): Kane's ice-on-legs frost sprites replace the old ice block
	# for every enemy that has one (fx/status/frost/<enemy>_frost.png, same
	# cell, anchor and 4 frames as its freeze sheet).
	var frost_path := "res://fx/status/frost/%s_frost.png" % freeze_path.get_base_dir().get_file()
	if freeze_sheet != null and ResourceLoader.exists(frost_path):
		freeze_sheet = load(frost_path)
	getup_sheet = load(getup_path) if ResourceLoader.exists(getup_path) else null
	freeze_art_drawn = freeze_sheet != null
	walk_speed = float(spec["walk_speed"]) * pace_mult
	punch_frame_time = float(spec["punch_frame"])
	attack_period = float(spec["attack_period"])
	attack_reach = float(spec["reach"])
	engage_dist = float(spec["engage_dist"])
	kick_reach = float(spec.get("kick_reach", 0.0))
	kick_engage_dist = float(spec.get("kick_engage_dist", 0.0))
	kick_lunge = float(spec.get("kick_lunge", 0.0))
	kick_push_player = float(spec.get("kick_push_player", 0.0))
	punch_push_player = float(spec.get("punch_push_player", 0.0))
	punch_shake = float(spec.get("punch_shake", 0.0))
	damage_bonus = int(spec["damage_bonus"])
	knockback_mult = float(spec["knockback_mult"])
	visual_scale = spec["visual_scale"]
	flank_aggression = bool(spec["flank_aggression"])
	heavy_windup_flash = bool(spec["heavy_windup_flash"])
	heavy_armor_windup = bool(spec.get("heavy_armor_windup", false))
	using_kick = false
	attack_counter = 0
	_lunge_applied = false
	armor_flash_timer = 0.0
	last_hit_push = 0.0
	last_hit_shake = 0.0
	set_reaction_profile(EnemyArchetypesScript.build_reaction_profile(archetype_id, sheets))
	_custom_textures = sheets.get("custom_textures", {})
	_custom_sheet_keys = sheets.get("custom_map", {})
	if bool(sheets.get("uses_custom_sheets", false)):
		_fallback_material = null
	else:
		_fallback_material = EnemyArchetypesScript.create_fallback_material(archetype_id)
	guard()

func has_custom_sheet(sheet_key: String) -> bool:
	return bool(_custom_sheet_keys.get(sheet_key, false))

func _sync_archetype_material() -> void:
	if _fallback_material == null:
		material = null
		return
	material = null if _custom_textures.has(texture) else _fallback_material

func get_rift_reach_texture() -> Texture2D:
	return panic_sheet

func _on_reaction_recovered() -> void:
	stunned = 0.0
	stunned_total = 0.0
	punch_time = -1.0
	recovery_delay = reaction.profile.recovery_pause if reaction != null and reaction.profile != null else 0.12
	guard()

func _use_layout(l: Array) -> void:
	hframes = int(l[0])
	vframes = int(l[1])
	offset = l[2]

func guard() -> void:
	texture = punch_sheet
	_use_layout(lay_punch)
	frame = 0
	rotation = 0.0
	travel = 0.0
	_sync_archetype_material()

func show_hurt(index: int) -> void:
	texture = hurt_sheet
	_use_layout(lay_hurt)
	rotation = 0.0
	frame = clampi(index, 0, 3)
	_sync_archetype_material()

func walk_to(goal: Vector2, dt: float) -> void:
	var before := position
	position = position.move_toward(goal, walk_speed * dt)
	var distance := before.distance_to(position)
	if distance < 0.001:
		guard()
		return
	texture = walk_sheet
	_use_layout(lay_walk)
	rotation = 0.0
	var walk_count: int = int(lay_walk[0]) * int(lay_walk[1])
	travel = fmod(travel + distance, STRIDE * float(walk_count))
	frame = floori(travel / STRIDE)
	_sync_archetype_material()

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
	texture = panic_sheet
	hframes = 3
	vframes = 2
	offset = Vector2(0, -72)
	rotation = 0.0
	frame = 1 + (int(legion_panic_time * 7.0) % 2)
	_sync_archetype_material()

func is_locked() -> bool:
	return is_frozen() or is_rift_held() or is_legion_grabbed() or is_shocked()

# Safety net for bosses: drops every hold at once (freeze, rift, legion, shock).
func clear_all_locks() -> void:
	clear_all_freezes()
	clear_all_rift_holds()
	clear_all_legion_grabs()
	if is_instance_valid(shock_fx):
		shock_fx.queue_free()
	shock_fx = null

func _exit_tree() -> void:
	if is_instance_valid(shock_fx):
		shock_fx.cancel()
		shock_fx.queue_free()
		shock_fx = null

func is_shocked() -> bool:
	return is_instance_valid(shock_fx) and float(shock_fx.elapsed) >= 0.0

func _shock_kind() -> int:
	if archetype_id == "speed":
		return ThugShockScript.Kind.SPEED
	if archetype_id == "heavy":
		return ThugShockScript.Kind.HEAVY
	return ThugShockScript.Kind.STANDARD

func _ensure_shock_fx() -> ThugShock:
	if is_instance_valid(shock_fx):
		return shock_fx
	var parent := get_parent()
	if parent == null:
		return null
	shock_fx = ThugShockScript.new()
	shock_fx.body = self
	shock_fx.kind = _shock_kind()
	shock_fx.custom_sheet = shock_sheet
	shock_fx.finished.connect(_on_shock_finished)
	parent.add_child(shock_fx)
	# Keep deterministic 1x stepping driven by advance() / advance_knockdown()
	shock_fx.set_process(false)
	return shock_fx

func apply_shock(facing_right: bool = false, reduced_flash: bool = false) -> bool:
	var fx := _ensure_shock_fx()
	if fx == null:
		return false
	if is_shocked():
		return false
	status_started.emit("shock")
	punch_time = -1.0
	using_kick = false
	_lunge_applied = false
	stunned = 0.0
	fx.kind = _shock_kind()
	fx.reduced_flash = reduced_flash
	fx.position = position
	fx.z_index = z_index
	# Thug-Shock-WBW.png already draws Standard/Speed/Heavy at their archetype proportions;
	# divide out visual_scale so only street depth_scale applies.
	fx.scale = Vector2(scale.x / maxf(0.1, visual_scale.x), scale.y / maxf(0.1, visual_scale.y))
	var ok: bool = fx.trigger(facing_right)
	if ok:
		# trigger() re-enables set_process(true); keep deterministic manual stepping!
		fx.set_process(false)
	return ok

func queue_post_shock_knockdown(attacker_facing: int, duration: float = 0.85, fall_duration: float = 0.16, is_ko: bool = false, attack_id: Variant = null) -> void:
	_post_shock_kd = {
		"facing": attacker_facing,
		"duration": duration,
		"fall_duration": fall_duration,
		"is_ko": is_ko,
		"attack_id": attack_id,
	}

func cancel_shock() -> void:
	_post_shock_kd.clear()
	if is_instance_valid(shock_fx):
		shock_fx.cancel()

func _on_shock_finished() -> void:
	if _post_shock_kd.is_empty():
		return
	var kd := _post_shock_kd.duplicate()
	_post_shock_kd.clear()
	apply_knockdown(int(kd["facing"]), float(kd["duration"]), float(kd["fall_duration"]), bool(kd["is_ko"]), kd["attack_id"])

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
	if freeze_sources.is_empty():
		status_started.emit("ice")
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
	elif get("freeze_art_drawn") == true:
		modulate = Color(base_tint.r, base_tint.g, base_tint.b, modulate.a)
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

func has_super_armor() -> bool:
	return heavy_armor_windup and not down and not is_locked() and punch_time >= 0.0 and frame >= 1 and frame < IMPACT

func flash_armor() -> void:
	armor_flash_timer = 0.14

func stagger(duration: float, breaks_armor: bool = false) -> void:
	if down or (reaction != null and (reaction.is_grounded() or reaction.is_airborne())):
		return
	if is_shocked():
		return
	if is_frozen():
		apply_frozen_damage_reaction(-1 if flip_h else 1, 0, clampf(duration, 0.18, 0.30))
		return
	if is_rift_held():
		apply_rift_damage_reaction(-1 if flip_h else 1, 0, clampf(duration, 0.18, 0.30))
		return
	if not breaks_armor and has_super_armor():
		flash_armor()
		return
	punch_time = -1.0
	using_kick = false
	_lunge_applied = false
	stunned = duration
	stunned_total = maxf(duration, 0.001)
	modulate = base_tint
	show_hurt(0)

# --- Reusable Reaction Template Methods ---

func apply_lean(level: int, attacker_facing: int, duration: float = 0.34, attack_id: Variant = null, breaks_armor: bool = false) -> bool:
	if down or reaction == null:
		return false
	if not breaks_armor and has_super_armor():
		flash_armor()
		reaction.mark_attack_applied(attack_id)
		return false
	if not reaction.start_lean(level, attacker_facing, duration, attack_id):
		return false
	_sync_archetype_material()
	punch_time = -1.0
	using_kick = false
	_lunge_applied = false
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
	_sync_archetype_material()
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
	_sync_archetype_material()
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
	_sync_archetype_material()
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
	_sync_archetype_material()

func begin_knockdown(lying: bool = false) -> void:
	cancel_shock()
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
func _uses_kit_overlay() -> bool:
	return get("crab") == true


func _show_drawn_freeze() -> void:
	if freeze_sheet == null or _uses_kit_overlay():
		return
	texture = freeze_sheet
	hframes = 4
	vframes = 1
	frame = int(_freeze_clock * 6.0) % 4
	if reaction != null:
		offset = reaction.profile.ground_offset
	rotation = 0.0


func _show_drawn_getup() -> void:
	if getup_sheet == null or _uses_kit_overlay() or reaction == null or not reaction.is_recovering():
		return
	var window: float = maxf(0.01, reaction.profile.getup_kneel_threshold)
	texture = getup_sheet
	hframes = 4
	vframes = 1
	frame = int(clampf(1.0 - reaction.down_timer / window, 0.0, 0.999) * 4.0)
	offset = reaction.profile.ground_offset
	rotation = 0.0


func advance_knockdown(dt: float, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> bool:
	if is_shocked():
		shock_fx.position = position
		shock_fx._process(dt)
		return false
	if reaction != null and reaction.is_active():
		reaction.step(dt, wall_bounds, clamp_x)
		_sync_archetype_material()
		_show_drawn_getup()
		return reaction.is_defeated_finished()
	down_time += dt
	var index := mini(floori(down_time / DOWN_FRAME), 3)
	show_hurt(index)
	# Arcade-style defeat blink during the final hold (same total time).
	if _defeated() and JuiceBlink.defeat_blink_on:
		var into_hold := down_time - 4.0 * DOWN_FRAME
		var a := 1.0
		if into_hold > 0.0:
			a = 1.0 if int(into_hold * 16.0) % 2 == 0 else 0.0
		modulate.a = a
	return down_time >= 4.0 * DOWN_FRAME + DOWN_HOLD


func _defeated() -> bool:
	return has_meta("life") and int(get_meta("life")) <= 0

# True for just one update at contact. Lock facing during a swing, but test
# the player's current position on the extended fist, so dodges work.
func advance(dt: float, player: Vector2, goal: Vector2, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> bool:
	next_attack = maxf(0.0, next_attack - dt)
	freeze_damage_flash = maxf(0.0, freeze_damage_flash - dt)
	armor_flash_timer = maxf(0.0, armor_flash_timer - dt)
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
	if is_shocked():
		punch_time = -1.0
		shock_fx.position = position
		shock_fx._process(dt)
		return false
	if is_frozen():
		punch_time = -1.0
		if reaction != null and reaction.is_active():
			reaction.step(dt, wall_bounds, clamp_x)
			stunned = reaction.lean_timer if reaction.is_leaning() else 0.0
		_apply_frozen_tint()
		_freeze_clock += dt
		_show_drawn_freeze()
		return false
	_freeze_clock = 0.0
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
		_sync_archetype_material()
		_show_drawn_getup()
		if reaction.is_leaning():
			stunned = reaction.lean_timer
		else:
			stunned = 0.0
		return false
	# Bosses (Breaker, Menoga) only call advance to run out their holds; the
	# thug walk / punch below would swap in thug sheets for a frame.
	if has_method("is_boss_body"):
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
		var active_sheet: Texture2D = kick_sheet if (using_kick and kick_sheet != null) else punch_sheet
		if texture != active_sheet:
			texture = active_sheet
			_use_layout(lay_punch)
			_sync_archetype_material()
		frame = mini(floori(punch_time / punch_frame_time), punch_frames - 1)
		if using_kick and not _lunge_applied and frame >= 3:
			_lunge_applied = true
			var lunge_dir := 1.0 if flip_h else -1.0
			position.x += lunge_dir * kick_lunge
			if clamp_x:
				position.x = clampf(position.x, wall_bounds.x, wall_bounds.y)
			gap = player - position
		if heavy_windup_flash and frame >= 1 and frame < impact_frame:
			if armor_flash_timer > 0.0:
				modulate = Color(1.45, 1.32, 0.95, base_tint.a)
			else:
				modulate = base_tint.lerp(Color("ffb830"), 0.45)
		var contact := previous < impact_frame and frame >= impact_frame
		var active_reach := kick_reach if using_kick else attack_reach
		var forward := gap.x if flip_h else -gap.x
		var landed := contact and forward >= 0 and forward < active_reach and absf(gap.y) < DEPTH_TOLERANCE
		if landed:
			last_contact = "kick" if using_kick else "punch"
			last_hit_push = kick_push_player if using_kick else punch_push_player
			last_hit_shake = 0.0 if using_kick else punch_shake
		if punch_time >= punch_frames * punch_frame_time:
			punch_time = -1.0
			using_kick = false
			_lunge_applied = false
			modulate = base_tint
			guard()
		return landed

	flip_h = gap.x > 0
	var effective_engage := maxf(engage_dist, kick_engage_dist) if kick_sheet != null else engage_dist
	if absf(gap.x) < effective_engage and absf(gap.y) < DEPTH_TOLERANCE:
		guard()
		if next_attack <= 0.0:
			next_attack = attack_period
			punch_time = 0.0
			_lunge_applied = false
			using_kick = (kick_sheet != null) and (absf(gap.x) >= 52.0 or (attack_counter % 2 == 1))
			attack_counter += 1
			# Preserve point-blank contact if the two bodies already overlap.
			if absf(gap.x) < BODY_WIDTH:
				using_kick = false
				texture = punch_sheet
				_sync_archetype_material()
				punch_time = impact_frame * punch_frame_time
				frame = impact_frame
				last_hit_push = punch_push_player
				last_hit_shake = punch_shake
				return true
			if using_kick and kick_sheet != null:
				texture = kick_sheet
				_use_layout(lay_punch)
				frame = 0
				_sync_archetype_material()
	else:
		walk_to(goal, dt)
	return false
