extends Node2D
# Tyrak Aeternus — Celestial Time Lock V4 (Kane's native art, Mark's gameplay, Jan 1 2027).
# t = 0 at the coin-toss apex. Rise 0-0.70, snap 0.70: clock opens and the ring
# expands to 1.35; every enemy the ring's outer edge reaches (at its FEET) is
# time-locked, once per cast. Peak hold to 3.35, then one ice hit per locked enemy,
# all at once; everything dissolves to 4.05. Bosses and mini-bosses are not locked
# but take the capped ice hit if the ring reached them. The player keeps moving and
# fighting; hits on a locked enemy still do damage but its knockback is cleared.

const NAME := "TYRAK"
const COLOR := Color("b89cff")
const CAPS := {"miniboss": 0.15, "boss": 0.05}
const SNAP := 0.70
const PEAK := 1.35
const RELEASE := 3.35
const DURATION := 4.05
const RING_R := Vector2(1200.0, 128.0)      # peak radii (Kane's 2400x256 ring, pivot 1200,128)
const RING_F := [0.145, 0.212, 0.310, 0.430, 0.560, 0.690, 0.810, 0.908, 0.975, 1.000]
const SUMMON_Y := 438.0                      # fixed, like Bones and Ember: the ring covers every lane
const BODY_TEX := preload("res://tyrak/Tyrak.png")                 # 4x4 of 256x192, foot 128,176
const CLOCK_TEX := preload("res://tyrak/celestial_clock.png")      # 4x4 of 320x320, centre
const RING_EXPAND := preload("res://tyrak/ring_expand.png")        # 10 rows of 2400x256
const RING_HOLD := preload("res://tyrak/ring_hold.png")            # 4 rows
const RING_DISSOLVE := preload("res://tyrak/ring_dissolve.png")    # 6 rows
const CRYSTAL_TEX := preload("res://tyrak/crystal_lock.png")       # 6x3 of 96x136, feet 48,135
const CRYSTAL_LARGE_TEX := preload("res://tyrak/crystal_lock_large.png")   # 6x3 of 128x176, feet 64,175
const PICKUP_PATH := "res://tyrak/pickup.png"
const ICON_PATH := "res://tyrak/icon32.png"

@export var ice_damage: int = 6

var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = null
var requested := false
var previous := false
var stored := false
var charges := 0
var cast := -1.0
var facing := 1
var kit := Node2D.new()          # Tyrak and the clock, sorted with the fighters by his feet
var body := Sprite2D.new()
var clock_sprite := Sprite2D.new()
var ring := Sprite2D.new()       # floor, under every fighter
var locked: Dictionary = {}      # instance_id -> {"e", "state", "crystal", "at"}
var reached_bosses: Dictionary = {}
var _boss_damage_dealt: Dictionary = {}
var _released := false


static func art_complete() -> bool:
	return ResourceLoader.exists(PICKUP_PATH) and ResourceLoader.exists(ICON_PATH)


func _ready() -> void:
	host = get_parent()
	if ResourceLoader.exists(PICKUP_PATH):
		pickup.texture = load(PICKUP_PATH)
	pickup.hframes = 8
	pickup.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pickup.hide()
	add_child(pickup)
	if ResourceLoader.exists(ICON_PATH):
		portrait_texture = load(ICON_PATH)
	portrait.texture = portrait_texture
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.hide()
	add_child(portrait)
	for sp in [body, clock_sprite, ring]:
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.texture = BODY_TEX
	body.hframes = 4
	body.vframes = 4
	body.centered = false
	body.offset = -Vector2(128, 176)
	clock_sprite.texture = CLOCK_TEX
	clock_sprite.hframes = 4
	clock_sprite.vframes = 4
	clock_sprite.position = Vector2(0, -120)
	kit.add_child(clock_sprite)     # behind Tyrak
	kit.add_child(body)
	ring.centered = false
	ring.offset = -Vector2(1200, 128)
	ring.region_enabled = true
	ring.z_as_relative = false
	ring.z_index = -2
	kit.add_child(ring)
	kit.visible = false
	if host != null and host.has_node("Actors"):
		host.get_node("Actors").add_child(kit)
	else:
		add_child(kit)
	reset()


func _exit_tree() -> void:
	_unlock_all()
	if is_instance_valid(kit):
		kit.queue_free()


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return cast >= 0.0


func can_activate() -> bool:
	return stored and not is_active()


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text(NAME + "   •   TOSS" if not stored else NAME + "   •   " + load("res://controls.gd").hint("support", true))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(NAME + "   •   " + load("res://controls.gd").hint("support", true))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(NAME + "   •   " + load("res://controls.gd").hint("support", true) if stored else "SUPPORT   •   EMPTY")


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
	host.support.portrait.visible = portrait_texture != null and (stored or is_active())
	host.support.hint.modulate = COLOR


func _summon_point() -> Vector2:
	var cam_x: float = float(host.get_node("Camera").position.x) if host != null and host.has_node("Camera") else 480.0
	var x: float = float(host.feet.x) - 175.0 if host != null and "feet" in host else cam_x - 175.0
	return Vector2(clampf(x, cam_x - 400.0, cam_x + 270.0), SUMMON_Y)


func begin_cast(_caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or host == null:
		return false
	_unlock_all()
	reached_bosses.clear()
	_boss_damage_dealt.clear()
	_released = false
	facing = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	kit.position = _summon_point()
	var k: float = host.summon_kit_scale(kit.position.y) if host.has_method("summon_kit_scale") else 1.0
	kit.scale = Vector2(k, k)
	body.flip_h = facing < 0
	cast = 0.0
	kit.visible = true
	_step_visuals()
	if host.has_method("open_summon_gate"):
		host.open_summon_gate(self, kit, {"tint": COLOR})
	_sync_hud_text(NAME + "   •   CELESTIAL TIME LOCK!")
	return true


func trigger_for_player(origin: Vector2, face: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, face)


func cancel() -> void:
	# Cancel, hero switch, death or zone change: every lock lets go at once, no damage.
	_unlock_all()
	reached_bosses.clear()
	_boss_damage_dealt.clear()
	cast = -1.0
	if is_instance_valid(kit):
		kit.visible = false


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0


# Ring fraction on screen right now (the same frame the player sees).
func ring_fraction() -> float:
	if cast < SNAP:
		return 0.0
	if cast < PEAK:
		return RING_F[clampi(int((cast - SNAP) * 16.0), 0, 9)]
	return 1.0 if cast < RELEASE else 0.0


func _ring_reaches(e: Node2D) -> bool:
	var f := ring_fraction()
	if f <= 0.0:
		return false
	var d: Vector2 = e.global_position - kit.global_position
	var r: Vector2 = RING_R * kit.scale.x * f
	return (d.x * d.x) / (r.x * r.x) + (d.y * d.y) / (r.y * r.y) <= 1.0


func is_time_locked(e) -> bool:
	return is_instance_valid(e) and locked.has(e.get_instance_id())


func _lock(e: Node2D) -> void:
	var id := e.get_instance_id()
	if locked.has(id):
		return
	var rx = e.get("reaction") if "reaction" in e else null
	if "punch_time" in e:
		e.punch_time = -1.0       # a wind-up in progress is cancelled, not replayed
	e.set_meta("time_lock", true)
	var big := _is_large(e)
	var c := Sprite2D.new()
	c.texture = CRYSTAL_LARGE_TEX if big else CRYSTAL_TEX
	c.hframes = 6
	c.vframes = 3
	c.centered = false
	c.offset = -(Vector2(64, 175) if big else Vector2(48, 135))
	c.show_behind_parent = true
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	e.add_child(c)
	locked[id] = {"e": e, "state": rx.state if rx != null else -1, "crystal": c, "at": cast}


func _is_large(e: Node2D) -> bool:
	if e is Sprite2D and e.texture != null:
		var h: float = float(e.texture.get_height()) / float(maxi(1, e.vframes))
		return h * absf(e.scale.y) > 170.0
	return false


func _unlock_all() -> void:
	for id in locked.keys():
		var rec: Dictionary = locked[id]
		var e = rec["e"]
		if is_instance_valid(rec["crystal"]):
			rec["crystal"].queue_free()
		if is_instance_valid(e):
			e.remove_meta("time_lock")
			_clear_lock_knockback(e, int(rec["state"]))
	locked.clear()


# Player hits during the lock did their damage; their knockback is dropped so the
# enemy doesn't fly off at release. A hit that defeated it plays out as normal.
func _clear_lock_knockback(e, state_at_lock: int) -> void:
	var rx = e.get("reaction") if "reaction" in e else null
	if rx == null:
		return
	var alive: bool = not e.has_meta("life") or int(e.get_meta("life")) > 0
	if alive and rx.state != state_at_lock and state_at_lock == rx.State.NONE and (rx.is_airborne() or rx.is_leaning()):
		rx.reset()
		if e.has_method("guard"):
			e.guard()


func _enemy_rank(e) -> String:
	return str(e.get_meta("rank", "normal"))


func _step_locks() -> void:
	if host == null or cast < SNAP or cast >= RELEASE:
		return
	for e in host.enemies:
		if not is_instance_valid(e) or not e.is_in_group(&"enemies"):
			continue
		var id: int = e.get_instance_id()
		if locked.has(id) or reached_bosses.has(id):
			continue
		if not _ring_reaches(e):
			continue
		var rank := _enemy_rank(e)
		if CAPS.has(rank) or e.has_method("is_boss_body"):
			reached_bosses[id] = e        # not frozen (no free stun), still takes the capped hit
		elif not ("down" in e and bool(e.down) and e.has_meta("life") and int(e.get_meta("life")) <= 0):
			_lock(e)


func _release() -> void:
	_released = true
	var targets: Array = []
	for rec in locked.values():
		if is_instance_valid(rec["e"]):
			targets.append(rec["e"])
	for e in reached_bosses.values():
		if is_instance_valid(e):
			targets.append(e)
	# Let go first (crystals stay to dissolve), then one ice hit each, all at once.
	for rec in locked.values():
		var e = rec["e"]
		if is_instance_valid(e):
			e.remove_meta("time_lock")
			_clear_lock_knockback(e, int(rec["state"]))
	for e in targets:
		if host.enemies.has(e):
			_ice_hit(e)


func _ice_hit(e) -> void:
	var dmg := maxi(1, ice_damage)
	var rank := _enemy_rank(e)
	if CAPS.has(rank):
		var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
		var cap_total := maxi(1, floori(max_hp * float(CAPS[rank])))
		var tid: int = e.get_instance_id()
		var dealt := int(_boss_damage_dealt.get(tid, 0))
		dmg = 0 if dealt >= cap_total else mini(dmg, cap_total - dealt)
		_boss_damage_dealt[tid] = dealt + dmg
	if host.has_method("status_burst") and host.has_method("_status_body"):
		host.status_burst("shard", host._status_body(e), absf(e.scale.y))
	if dmg > 0:
		host.hit_enemy(e, dmg, true)


func _step_visuals() -> void:
	var t := cast
	# Body: appear/idle, snap, hold loop, open palm, release hold.
	var bf := 0
	if t < 0.60: bf = int(t * 8.0) % 4
	elif t < 0.80: bf = 4 + clampi(int((t - 0.60) / 0.2 * 3.0), 0, 2)
	elif t < 3.25: bf = 7 + int((t - 0.80) * 6.0) % 4
	elif t < 3.50: bf = 11 + clampi(int((t - 3.25) / 0.25 * 3.0), 0, 2)
	else: bf = 14 + clampi(int((t - 3.50) / 0.55 * 2.0), 0, 1)
	body.frame = bf
	# Clock: opens at the snap, hands turn, stop at the peak, fracture at the release.
	var cf := -1
	if t >= SNAP and t < DURATION:
		if t < 0.95: cf = clampi(int((t - SNAP) * 16.0), 0, 3)
		elif t < PEAK: cf = 4 + int((t - 0.95) * 12.0) % 4
		elif t < RELEASE: cf = 8
		else: cf = clampi(9 + int((t - RELEASE) * 10.0), 9, 15)
	clock_sprite.visible = cf >= 0
	clock_sprite.frame = maxi(cf, 0)
	# Ring: expand rows, hold loop, dissolve, all 2400x256, world-locked at the summon point.
	var tex: Texture2D = null
	var row := 0
	if t >= SNAP and t < PEAK:
		tex = RING_EXPAND
		row = clampi(int((t - SNAP) * 16.0), 0, 9)
	elif t >= PEAK and t < RELEASE:
		tex = RING_HOLD
		row = int((t - PEAK) * 8.0) % 4
	elif t >= RELEASE and t < DURATION:
		tex = RING_DISSOLVE
		row = clampi(int((t - RELEASE) / 0.70 * 6.0), 0, 5)
	ring.visible = tex != null
	if tex != null:
		ring.texture = tex
		ring.region_rect = Rect2(0, row * 256, 2400, 256)
	# Crystals: form at each lock, hold, dissolve together at the release.
	for rec in locked.values():
		var c: Sprite2D = rec["crystal"]
		if not is_instance_valid(c):
			continue
		var fr := 0
		if t < RELEASE:
			var a: float = t - float(rec["at"])
			fr = clampi(int(a * 16.0), 0, 5) if a < 6.0 / 16.0 else 6 + int(a * 6.0) % 4
		else:
			var d: int = int((t - RELEASE) * 10.0)
			c.visible = d < 6
			fr = 12 + clampi(d, 0, 5)
		c.frame = fr


func _step(dt: float) -> void:
	if cast < 0.0:
		return
	var before := cast
	cast += dt
	_step_locks()
	if before < RELEASE and cast >= RELEASE and not _released:
		_release()
	_step_visuals()
	if cast >= DURATION:
		_finish()


func _finish() -> void:
	for rec in locked.values():
		if is_instance_valid(rec["crystal"]):
			rec["crystal"].queue_free()
	locked.clear()
	reached_bosses.clear()
	_boss_damage_dealt.clear()
	cast = -1.0
	kit.visible = false
	_sync_hud_text(NAME + "   •   " + load("res://controls.gd").hint("support", true) if stored else "SUPPORT   •   EMPTY")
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
		host.support.portrait.visible = portrait_texture != null and (stored or is_active())
		host.support.hint.modulate = COLOR
		if is_active():
			host.support.hint.text = NAME + "   •   CELESTIAL TIME LOCK!"
		elif not tossing:
			host.support.hint.text = NAME + "   •   " + load("res://controls.gd").hint("support", true) if stored else "SUPPORT   •   EMPTY"
	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step(dt)


func advance_background(dt: float) -> void:
	_step(dt)
