extends Node2D
# Sylas • The Outcast support integration for Zone 1 (Official Sylas-Godot Kit).
# Wraps verbatim res://sylas/charm.gd with Zone 1's support pickup, HUD portrait/button,
# silver coin toss, Sylas visual cast & charm hearts, and enemy-vs-enemy brawling.

const CharmScript := preload("res://sylas/charm.gd")
const SylasFxScript := preload("res://sylas/sylas_fx.gd")
const PICKUP_TEX := preload("res://sylas/pickup.png")
const ICON_TEX := preload("res://sylas/icon32.png")

const CHARM_AT := 1.82
const CHARM_DURATION := 4.0
const CAST_DURATION := 5.85

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var charm = null
var fx: Node2D = null
var stored := false
var charges := 0

var _clock := -1.0
var _charm_triggered := false
var _facing := 1
var _charmed_hits := 0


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

	charm = CharmScript.new()
	fx = SylasFxScript.new()
	fx.z_as_relative = false
	fx.z_index = 20
	if host != null and host.has_node("Actors"):
		host.get_node("Actors").add_child(fx)
	else:
		add_child(fx)
	# Charm companions (Kane's exact atlas, 2 poses x 3 of 48x120, sole 24,118): decoration
	# only, sorted with the fighters by their feet.
	for i in 3:
		var c := Sprite2D.new()
		c.texture = COMPANIONS_TEX
		c.region_enabled = true
		c.centered = false
		c.offset = -Vector2(24, 118)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.visible = false
		if host != null and host.has_node("Actors"):
			host.get_node("Actors").add_child(c)
		else:
			add_child(c)
		companions.append(c)
	reset()


func _exit_tree() -> void:
	cancel()
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null
	for c in companions:
		if is_instance_valid(c):
			c.queue_free()
	companions.clear()


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return _clock >= 0.0


func is_enemy_charmed(enemy: Node2D) -> bool:
	return charm != null and charm.active(enemy)


func get_charmed_target(enemy: Node2D) -> Node2D:
	if charm == null:
		return null
	return charm.target(enemy)


func _collect_eligible_enemies() -> Array:
	var out: Array = []
	if host == null:
		return out
	var view: Rect2 = host.bonk_rain_screen_rect() if host.has_method("bonk_rain_screen_rect") else Rect2(0, 0, 960, 540)
	for e in host.enemies:
		if not is_instance_valid(e) or not e.is_in_group(&"enemies") or e.is_in_group(&"players"):
			continue
		if "down" in e and bool(e.down):
			continue
		# Bosses and mini-bosses resist the charm (no free stun, no uncapped thug-on-boss chip damage).
		if str(e.get_meta("rank", "normal")) in ["boss", "miniboss"]:
			continue
		if not e.is_visible_in_tree():
			continue
		if view.has_point(e.position):
			out.append(e)
	return out


func can_activate() -> bool:
	# Usable any time it is charged; with fewer than two enemies the charm finds no pair.
	return stored and not is_active()


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("SYLAS   •   TOSS" if not stored else ("SYLAS   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("SYLAS   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("SYLAS   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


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
	host.support.hint.modulate = Color("88ffcf")


func _compute_cast_point() -> Vector2:
	# Rosa-style: the circle opens beside the player, on the player's lane.
	if host != null and host.has_method("summon_point"):
		return host.summon_point()
	var cam_left := 0.0
	if host != null and host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var sx := clampf(cam_left + 210.0, bounds.x + 112.0, bounds.y - 112.0)
	return Vector2(sx, 452.0)


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or charm == null or not is_instance_valid(fx) or host == null:
		return false
	var foes := _collect_eligible_enemies()
	# Fewer than two foes is fine: the cast plays, the charm finds no pair.
	_facing = 1
	_clock = 0.0
	_charm_triggered = false
	_charmed_hits = 0
	charm.clear()
	var center := _compute_cast_point()
	fx.start(center, charm, foes, _facing)
	if host.has_method("summon_kit_scale"):
		fx.scale = Vector2.ONE * host.summon_kit_scale(center.y)
		host.open_summon_gate(self, fx)
	_sync_hud_text("SYLAS   •   THE OUTCAST!")
	return true


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	_clock = -1.0
	_charm_triggered = false
	if charm != null:
		charm.clear()
	if is_instance_valid(fx):
		fx.cancel()


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_charmed_hits = 0


# Called by demo.gd when a charmed enemy lands an attack on another charmed enemy.
func on_charmed_hit(attacker: Node2D, victim: Node2D) -> void:
	if host == null or not is_instance_valid(attacker) or not is_instance_valid(victim):
		return
	if not host.enemies.has(victim) or not charm.active(attacker):
		return
	var dmg: int = 2 if ("archetype_id" in attacker and str(attacker.archetype_id) == "heavy") else 1
	_charmed_hits += 1
	if is_instance_valid(fx):
		fx.add_impact_flash(victim.global_position + Vector2(0.0, -72.0))
	var push_dir: int = 1 if victim.global_position.x >= attacker.global_position.x else -1
	var bounds: Vector2 = host.wave_bounds() if host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var wall: float = bounds.x if push_dir < 0 else bounds.y
	var aid: Variant = host.next_attack_id("sylas_charm") if host.has_method("next_attack_id") else null
	if host.has_method("apply_reaction_strike"):
		host.apply_reaction_strike(victim, "lean", push_dir, dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": 24.0,
			"lean_level": 1,
			"breaks_armor": false,
		})
	else:
		host.hit_enemy(victim, dmg, false)


const COMPANIONS_TEX := preload("res://sylas/Companions.png")
const COMPANION_SPOTS := [Vector2(-136, -6), Vector2(-76, -39), Vector2(89, -8)]   # Emerald, Ruby, Amethyst
var companions: Array = []

func _step_companions() -> void:
	var t: float = float(fx.elapsed) if is_instance_valid(fx) else -1.0
	for i in companions.size():
		var c: Sprite2D = companions[i]
		if not is_instance_valid(c):
			continue
		var a := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(2.55, 3.08, t)) * smoothstep(0.14, 0.47, t) if t >= 0.0 else 0.0
		c.visible = a > 0.005
		if not c.visible:
			continue
		var kiss := t >= 1.28 and t < 1.82
		c.region_rect = Rect2(48 if kiss else 0, i * 120, 48, 120)
		var spot: Vector2 = COMPANION_SPOTS[i]
		var k: float = fx.scale.x
		c.global_position = fx.global_position + Vector2(spot.x * float(fx.facing), spot.y) * k
		c.flip_h = fx.facing < 0
		c.scale = Vector2.ONE * (host.summon_kit_scale(c.global_position.y) if host != null and host.has_method("summon_kit_scale") else k)
		c.modulate.a = a

func _step_skill(dt: float) -> void:
	if _clock < 0.0:
		_step_companions()
		return
	var old := _clock
	_clock += dt
	if old < CHARM_AT and _clock >= CHARM_AT:
		_charm_triggered = true
		var foes := _collect_eligible_enemies()
		# Fewer than two foes: the charm finds no pair. The charge stays spent (no refunds).
		charm.cast(foes, CHARM_DURATION)
	if old >= CHARM_AT and charm != null and float(charm.remaining) > 0.0:
		charm.advance(dt)
		# One charmed enemy left has no one to fight: end the charm so it rejoins the brawl.
		if float(charm.remaining) > 0.0 and charm.marked.filter(charm.eligible).size() < 2:
			charm.clear()
	if is_instance_valid(fx):
		fx.step(dt)
	_step_companions()
	if _clock >= CAST_DURATION or (_charm_triggered and float(charm.remaining) <= 0.0 and _clock >= 3.15):
		cancel()
		_sync_hud_text(("SYLAS   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")
		if host != null and host.has_method("refresh_support_hud"):
			host.refresh_support_hud()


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
		host.support.hint.modulate = Color("88ffcf")
		if is_active():
			if charm != null and float(charm.remaining) > 0.0:
				host.support.hint.text = "SYLAS   •   CHARMED %.1fs" % float(charm.remaining)
			else:
				host.support.hint.text = "SYLAS   •   THE OUTCAST!"
		elif not tossing:
			host.support.hint.text = ("SYLAS   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_skill(dt)


func advance_background(dt: float) -> void:
	_step_skill(dt)
