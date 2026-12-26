extends SceneTree
# Effects pass (fx/juice.gd): hit-stop on the hero's hits and on kills (not
# on damage that ticks by itself), rationed and always ending; sparks, dust,
# droplets and embers as one-shot particles that clean themselves up;
# afterimages behind dashing enemies; dust when an enemy lands; the glow layer
# on burning fire; the engine clock is back to normal when the game closes.

const DT := 1.0 / 60.0
const Juice := preload("res://fx/juice.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("fx_check: " + label)
		print("FAIL: " + label)


func particles(g) -> int:
	var n := 0
	for c in g.fx.get_children():
		if c is CPUParticles2D:
			n += 1
	return n


func settle(g) -> void:
	# Real time passing: each scaled frame counts as a real 1/60 s.
	for i in 30:
		g.fx.step(DT * Engine.time_scale)


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	expect(g.fx != null and g.fx.get_parent() == g, "the game has an effects layer")
	g.feet = Vector2(420, 397)
	g.refresh()           # wave 1
	settle(g)
	var e = null
	for x in g.enemies:
		e = x
		break
	expect(e != null, "an enemy to hit")

	# --- Damage that ticks by itself: sparks, no stop.
	var stops0: int = g.fx.stops_started
	var p0 := particles(g)
	e.set_meta("life", 10)
	g.hit_enemy(e, 1)
	expect(g.fx.stops_started == stops0 and is_equal_approx(Engine.time_scale, 1.0), "ticking damage doesn't stop the action")
	expect(particles(g) == p0 + 1, "a hit sparks")
	g.hit_enemy(e, 1)
	expect(particles(g) == p0 + 1, "one spark burst per enemy per 0.08 s")

	# --- A kill: a short stop that ends on its own.
	g.hit_enemy(e, 99)
	expect(g.fx.stops_started == stops0 + 1 and Engine.time_scale < 0.1, "a kill stops the action for a moment")
	settle(g)
	expect(is_equal_approx(Engine.time_scale, 1.0) and not g.fx.stopping(), "and the action resumes")

	# --- Rationing: no second stop within 0.1 s.
	g.fx._since_stop = 0.0
	var s1: int = g.fx.stops_started
	g.fx.hit_stop(0.05)
	expect(g.fx.stops_started == s1, "no stop within 0.1 s of the last one")
	g.fx._since_stop = 1.0
	g.fx.hit_stop(5.0)
	expect(g.fx._stop_left <= Juice.STOP_MAX, "a stop never lasts longer than %.2f s" % Juice.STOP_MAX)
	# A stop ends even while the F2 menu is open.
	g.get_node("HUD/Display").tuning = true
	for i in 30:
		g._process(DT * Engine.time_scale)
	g.get_node("HUD/Display").tuning = false
	expect(is_equal_approx(Engine.time_scale, 1.0), "a stop ends even with the menu open")

	# --- The hero getting hit.
	var s2: int = g.fx.stops_started
	g.fx._since_stop = 1.0
	g.fx_hero_hit(true)
	expect(g.fx.stops_started == s2 + 1, "the hero getting hit stops the action")
	settle(g)

	# --- Particles clean themselves up.
	g.fx.dust(Vector2(400, 450))
	g.fx.droplets(Vector2(400, 450), Color.YELLOW)
	g.fx.embers(Vector2(400, 450))
	expect(particles(g) >= 3, "dust, droplets and embers")
	for i in 120:
		g.fx.step(DT)
	await process_frame
	expect(particles(g) == 0, "and they free themselves")

	# --- Afterimages behind a dashing enemy.
	g.debug_goto(3, 1)
	g.feet = Vector2(420, 450)
	g.refresh()
	for x in g.enemies.duplicate():
		g.hit_enemy(x, 99)
	g.enemies.clear()
	settle(g)
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.rival_gate = 0.0
	g.wave_active = true
	g.feet = Vector2(500, 450)
	var ghost = g.spawn_thug(Vector2(760, 450), 1, 2, false, "right", "ghost")
	ghost.set_meta("entered", true)
	var seen := 0
	for i in 600:
		g._process(DT)
		g.fx.step(DT)
		for c in g.fx.get_children():
			if c is Sprite2D:
				seen = maxi(seen, 1)
		if seen > 0:
			break
	expect(seen > 0, "the ghost crab's dash leaves afterimages")
	settle(g)
	for i in 60:
		g.fx.step(DT)
	await process_frame
	var left := 0
	for c in g.fx.get_children():
		if c is Sprite2D:
			left += 1
	expect(left == 0, "afterimages fade and free themselves")

	# --- Dust when a knocked-down enemy lands.
	var thug = g.spawn_thug(Vector2(560, 450), 1, 5, false, "right", "standard")
	thug.set_meta("entered", true)
	g.apply_reaction_strike(thug, "launch", 1, 1, {"attack_id": g.next_attack_id("fx_test")})
	var dusted := false
	for i in 120:
		thug.advance_knockdown(DT) if thug.has_method("advance_knockdown") else null
		if particles(g) > 0:
			dusted = true
			break
	expect(dusted, "a knocked-down enemy kicks up dust when it lands")

	# --- Fire glows.
	g.debug_goto(1, 1)
	g.feet = Vector2(420, 397)
	g.refresh()
	var victim = null
	for x in g.enemies:
		victim = x
		break
	if victim != null:
		victim.set_meta("life", 20)
		g.fire_strike(victim, 1, 1)
		var burn = victim.get_meta("burn_node", null) if victim.has_meta("burn_node") else null
		var glow_ok := false
		for n in g.get_tree().root.find_children("*", "Node2D", true, false):
			if n.material is CanvasItemMaterial and (n.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD:
				glow_ok = true
				break
		expect(glow_ok, "burning fire has an additive glow layer")

	# --- Closing the game always restores the engine clock.
	g.fx._since_stop = 1.0
	g.fx.hit_stop(0.1)
	expect(Engine.time_scale < 0.1, "a stop is running")
	g.queue_free()
	await process_frame
	await process_frame
	expect(is_equal_approx(Engine.time_scale, 1.0), "closing the game resets the engine clock")

	print("fx_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
