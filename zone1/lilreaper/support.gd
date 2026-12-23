extends Node2D

const REAPER_CIRCLE := preload("res://lilreaper/Circle.png")
# LilReaperJR • Midnight Requiem V2 support integration for Zone 1.
# Uses the existing support slot, pickup, HUD portrait/button, and silver coin toss.
# Wraps res://reaper/requiem.gd on a screen-space CanvasLayer strictly below HUD.

const RequiemScript := preload("res://reaper/requiem.gd")
const PICKUP_TEX := preload("res://lilreaper/pickup.png")
const ICON_TEX := preload("res://lilreaper/icon32.png")

const OVERLAY_ORIGIN := Vector2(0.0, 44.0)
const OVERLAY_SIZE := Vector2(960.0, 496.0)
const APEX_OFFSET := 0.60
const CAPS := {"miniboss": 0.15, "boss": 0.05}
# He appears, and reappears after the slashes, at least this far from the hero.
const HERO_CLEAR := 170.0

@export var burst_damage: int = 3
@export var sound_enabled: bool = false

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var overlay_layer: CanvasLayer = null
var requiem: Node2D = null

var stored := false
var charges := 0
var combat_locked := false

# Active cast tracking (unique enemy refs + caster metadata)
var _facing: int = 1
var _caster_origin := Vector2.ZERO
var _caster_is_hero := true        # false: a co-op player cast it
var _entry_world := Vector2.ZERO
var _exit_world := Vector2.ZERO
var _target_enemies: Array = []
var _impact_resolved := false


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

	# Place Midnight Requiem on a screen-space CanvasLayer strictly below HUD (layer 2)
	# and above gameplay (layer 0).
	overlay_layer = CanvasLayer.new()
	overlay_layer.name = "ReaperLayer"
	overlay_layer.layer = 1
	if host != null:
		var hud_layer: Node = host.get_node_or_null("HUD")
		if hud_layer is CanvasLayer and (hud_layer as CanvasLayer).layer <= overlay_layer.layer:
			(hud_layer as CanvasLayer).layer = 2
		host.add_child(overlay_layer)
	else:
		add_child(overlay_layer)

	requiem = RequiemScript.new()
	requiem.position = OVERLAY_ORIGIN
	requiem.locked.connect(_on_requiem_locked)
	requiem.impact.connect(_on_requiem_impact)
	requiem.finished.connect(_on_requiem_finished)
	overlay_layer.add_child(requiem)
	# Must be called AFTER add_child() because NOTIFICATION_READY re-enables _process.
	requiem.set_process(false)
	reset()


func _exit_tree() -> void:
	cancel()
	if is_instance_valid(overlay_layer):
		overlay_layer.queue_free()


func _depth_scale(y: float) -> float:
	if host != null and host.has_method("depth_scale"):
		return float(host.depth_scale(y))
	return 0.78


func _camera_origin() -> Vector2:
	if host != null and host.has_node("Camera"):
		var cam: Node2D = host.get_node("Camera")
		return cam.position - Vector2(480.0, 270.0)
	return Vector2.ZERO


func _world_to_overlay(world_pos: Vector2) -> Vector2:
	return world_pos - _camera_origin() - OVERLAY_ORIGIN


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
	return out


# x kept on stage and at least HERO_CLEAR from the hero, in front if there is room.
func _clear_of_hero(x: float, hero_x: float, facing: int, min_x: float, max_x: float) -> float:
	x = clampf(x, min_x, max_x)
	if absf(x - hero_x) >= HERO_CLEAR:
		return x
	for dir in [facing, -facing]:
		var spot := hero_x + float(dir) * HERO_CLEAR
		if spot >= min_x and spot <= max_x:
			return spot
	return min_x if hero_x - min_x > max_x - hero_x else max_x


func _compute_anchors_and_marks(caster_pos: Vector2, facing: int, targets: Array) -> Dictionary:
	var cam_left: float = _camera_origin().x
	var sc_entry: float = _depth_scale(caster_pos.y)
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var stage_min_x := maxf(bounds.x + 16.0, cam_left + 72.0)
	var stage_max_x := minf(bounds.y - 16.0, cam_left + 888.0)

	# Entrance foot anchor well in front of the player, so the two never overlap
	var entry_x := _clear_of_hero(caster_pos.x + float(facing) * HERO_CLEAR, caster_pos.x, facing, stage_min_x, stage_max_x)
	var entry_y := clampf(caster_pos.y + 2.0, 378.0, 512.0)
	var entry_world := Vector2(entry_x, entry_y)

	# Chest marks + exit foot anchor placed behind the enemy group and clamped to stage/view
	var marks_local: Array = []
	var sum_y := 0.0
	var valid_count := 0
	var extreme_x := entry_x
	var have_extreme := false
	for e in targets:
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var ep: Vector2 = (e as Node2D).position
		var sc: float = _depth_scale(ep.y)
		var chest_world := ep - Vector2(0.0, 52.0 * sc)
		marks_local.append(_world_to_overlay(chest_world))
		sum_y += ep.y
		valid_count += 1
		if not have_extreme:
			extreme_x = ep.x
			have_extreme = true
		elif facing > 0 and ep.x > extreme_x:
			extreme_x = ep.x
		elif facing < 0 and ep.x < extreme_x:
			extreme_x = ep.x

	var exit_y := clampf(sum_y / float(maxi(1, valid_count)) if valid_count > 0 else entry_y, 378.0, 512.0)
	var sc_exit: float = _depth_scale(exit_y)
	# The hero can still walk until combat locks, so stay clear of where they are now.
	var hero_x: float = float(host.feet.x) if _caster_is_hero and host != null and "feet" in host else caster_pos.x
	var exit_x := _clear_of_hero(extreme_x + float(facing) * 82.0 * sc_exit, hero_x, facing, stage_min_x, stage_max_x)
	var exit_world := Vector2(exit_x, exit_y)

	return {
		"entry_world": entry_world,
		"exit_world": exit_world,
		"entry_local": _world_to_overlay(entry_world),
		"exit_local": _world_to_overlay(exit_world),
		"marks_local": marks_local,
		"scale": 0.145 * (sc_entry / 0.77),
	}


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return requiem != null and requiem.is_active()


func is_combat_locked() -> bool:
	return combat_locked


func is_cinematic_protected() -> bool:
	return is_active() and requiem.clock < requiem.IMPACT_AT + 0.12


func is_blackout_active() -> bool:
	return requiem != null and requiem.is_blackout_active()


func can_activate() -> bool:
	return stored and not is_active()   # usable with no enemies on screen


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("LILREAPERJR   •   TOSS" if not stored else ("LILREAPERJR   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("LILREAPERJR   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("LILREAPERJR   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("c4d8ff")


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0, play_sound: Variant = null, start_offset: float = APEX_OFFSET) -> bool:
	if is_active() or requiem == null:
		return false
	var origin: Vector2 = caster_origin if caster_origin is Vector2 else (Vector2(host.feet) if host != null and "feet" in host else Vector2(360.0, 420.0))
	var facing: int = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host != null and host.has_method("player_facing") else 1)
	var targets := _collect_target_enemies(origin)
	# Nothing on screen is fine: the cast still plays.

	_facing = facing
	_caster_origin = origin
	_caster_is_hero = host != null and "feet" in host and origin.distance_to(host.feet) < 1.0
	_target_enemies = targets
	_impact_resolved = false
	var layout := _compute_anchors_and_marks(origin, facing, targets)
	_entry_world = layout.entry_world
	_exit_world = layout.exit_world

	var use_sound: bool = bool(play_sound) if play_sound is bool else (sound_enabled and DisplayServer.get_name() != "headless")
	var ok: bool = requiem.start(
		OVERLAY_SIZE,
		layout.entry_local,
		layout.exit_local,
		layout.marks_local,
		_facing,
		use_sound,
		start_offset,
		float(layout.scale)
	)
	if ok:
		_sync_hud_text("LILREAPERJR   •   MIDNIGHT REQUIEM")
		if host != null and host.has_method("open_summon_gate"):
			# Rosa-style: the knight's smoke pours out of a circle at his entry point.
			var spot: Vector2 = layout.entry_world
			host.open_summon_gate(self, host.summon_anchor_node(), {
				"anchor": spot, "circle": REAPER_CIRCLE,
				"scale_mult": host.summon_kit_scale(spot.y), "peak": 0.45, "close_at": 2.0,
			})
	return ok


# Co-op / multiplayer entry point so any player slot can trigger Midnight Requiem
# without overlapping casts.
func trigger_for_player(origin: Vector2, facing: int, play_sound: Variant = null, start_offset: float = APEX_OFFSET) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing, play_sound, start_offset)


func cancel() -> void:
	if requiem != null and requiem.is_active():
		requiem.cancel()
	combat_locked = false
	_target_enemies.clear()
	_impact_resolved = false


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0


func _on_requiem_locked(value: bool) -> void:
	combat_locked = value


func _on_requiem_impact() -> void:
	if _impact_resolved:
		return
	_impact_resolved = true
	if host == null:
		return
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if _facing < 0 else bounds.y
	var seen := {}
	for i in _target_enemies.size():
		var e = _target_enemies[i]
		if not is_instance_valid(e) or not host.enemies.has(e):
			continue
		var eid: int = e.get_instance_id()
		if seen.has(eid):
			continue
		seen[eid] = true

		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := maxi(1, burst_damage)
		if CAPS.has(rank):
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			dmg = maxi(1, floori(max_hp * float(CAPS[rank])))

		var aid: Variant = host.next_attack_id("midnight_requiem_%d" % i) if host.has_method("next_attack_id") else null
		var rx = e.get("reaction") if "reaction" in e else null

		# Existing airborne landing path: apply damage & hit flash without teleporting out of the arc.
		if rx != null and rx.is_airborne():
			var ko: bool = host.hit_enemy(e, dmg, false)
			rx.mark_attack_applied(aid)
			rx.flash_timer = maxf(rx.flash_timer, 0.22)
			if ko:
				if "down" in e:
					e.down = true
				rx.defeated = true
			continue

		if host.has_method("apply_reaction_strike"):
			var can_kd: bool = (rank != "boss") and (rx == null or rx.profile == null or bool(rx.profile.knockdownable))
			var mode := "knockdown" if can_kd else "lean"
			var applied: bool = host.apply_reaction_strike(e, mode, _facing, dmg, {
				"attack_id": aid,
				"wall": wall,
				"duration": 0.45 if rank == "miniboss" else (0.78 if mode == "knockdown" else 0.28),
				"fall_duration": 0.14,
				"lean_level": 1,
				"allow_grounded": true,
			})
			if applied and is_instance_valid(e) and rx != null:
				rx.flash_timer = maxf(rx.flash_timer, 0.22)
		elif host.has_method("hit_enemy"):
			if not host.hit_enemy(e, dmg):
				if e.has_method("stagger"):
					e.stagger(0.38)


func _on_requiem_finished() -> void:
	combat_locked = false
	_target_enemies.clear()
	if is_equipped():
		_sync_hud_text(("LILREAPERJR   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func _step_requiem(dt: float) -> void:
	if requiem == null or not requiem.is_active():
		return
	# Update target chest marks & behind-enemy exit while enemies can still move, before the 1.55s lock
	# only: once locked, his exit spot is settled, also after the lock lifts.
	if requiem.clock < requiem.LOCK_AT:
		var live_targets: Array = []
		for e in _target_enemies:
			if is_instance_valid(e) and host != null and host.enemies.has(e):
				live_targets.append(e)
		var layout := _compute_anchors_and_marks(_caster_origin, _facing, live_targets)
		_exit_world = layout.exit_world
		requiem.update_anchors(_world_to_overlay(_entry_world), layout.exit_local, layout.marks_local)
	# He is drawn in screen space but stands on the street: follow the camera every
	# frame, or walking (which scrolls the view) would drag him along.
	requiem.place(_world_to_overlay(_entry_world), _world_to_overlay(_exit_world))
	requiem.step(dt)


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
		host.support.hint.modulate = Color("c4d8ff")
		if not is_active() and not tossing:
			host.support.hint.text = ("LILREAPERJR   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_requiem(dt)


func advance_background(dt: float) -> void:
	_step_requiem(dt)
