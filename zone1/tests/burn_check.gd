extends SceneTree
# Dragon Burn: fire hits play the burn reaction (orange for Nodoka & Sayoko and
# the brazier, green for Rosa), hide only the enemy's own sprite, pick the sheet
# by enemy type, last 2 s, then hand back to the enemy's own get-up. Bosses and
# mini-bosses take the damage without the burn.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("burn_check: " + label)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	demo.load_zone(1)
	demo.feet = Vector2(200, 447)
	demo.refresh()
	for kind in ["standard", "speed", "heavy"]:
		var e: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 6, kind == "heavy", "right", kind)
		e.set_meta("entered", true)
		var life := int(e.get_meta("life"))
		demo.fire_strike(e, 2, 1, false)
		expect(int(e.get_meta("life")) == life - 2, "%s takes the fire damage" % kind)
		expect(demo.is_burning(e), "%s burns" % kind)
		var b: Node2D = e.get_meta("burn_node")
		expect(str(b.kind) == kind.capitalize(), "%s uses the %s sheets (%s)" % [kind, kind.capitalize(), str(b.kind)])
		expect(e.self_modulate.a == 0.0 and e.visible, "%s: only its own sprite is hidden" % kind)
		expect(e.reaction.is_active(), "%s is knocked down under the burn" % kind)
		expect(not b.is_processing(), "%s: the burn is stepped only by the game (no double speed)" % kind)
		demo.fire_strike(e, 2, 1, false)
		expect(int(e.get_meta("life")) == life - 4, "%s: a second fire hit just deals damage" % kind)
		var face_down_seen := false
		var t := 0.0
		var n := 0
		while t < 4.0 and demo.is_burning(e):
			n += 1
			if n % 3 != 0:           # live, the knockdown clock can run behind the burn's
				e.advance_knockdown(DT)
			demo.step_burns(DT)
			t += DT
		expect(t >= demo.BURN_TIME, "%s: the burn plays in full (%.2f)" % [kind, t])
		expect(not demo.is_burning(e) and e.self_modulate.a == 1.0, "%s: burn hands back and the sprite comes back" % kind)
		expect(absf(t - (demo.BURN_TIME + demo.BURN_GETUP_TIME)) < 0.05, "%s: hands back after the face-up get-up (%.2f)" % [kind, t])
		e.advance_knockdown(DT)
		expect(not e.reaction.is_active(), "%s: standing again when the burn hands back" % kind)
		while e.reaction.is_active():
			if e.reaction.is_prone():
				face_down_seen = true
			e.advance_knockdown(DT)
		expect(not face_down_seen, "%s: the face-down lying pose never shows after the burn" % kind)
		demo.enemies.erase(e)
		e.queue_free()

	# A KO by fire stays face up (the burn's last frame) while it fades.
	var k: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 2, false, "right", "standard")
	k.set_meta("entered", true)
	demo.fire_strike(k, 2, 1, false)
	expect(k.reaction.defeated, "a 2-damage fire hit KOs a 2 HP thug")
	for i in int(2.4 / DT):
		k.advance_knockdown(DT)
		demo.step_burns(DT)
	expect(demo.is_burning(k), "the KO'd body keeps the face-up burn frame while it lies there")
	demo.clear_burns()
	demo.enemies.erase(k)
	k.queue_free()

	# Killed by fire (first hit, or while already burning): the burn still
	# plays out - flung back through the air, landing face up - before the fade.
	for lethal_second in [false, true]:
		var kk: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 3 if lethal_second else 2, false, "right", "standard")
		kk.set_meta("entered", true)
		var kx0: float = kk.position.x
		var kfull: float = demo.BURN_PUSH * absf(kk.scale.y)
		demo.fire_strike(kk, 1 if lethal_second else 2, 1, false)
		var tt := 0.0
		var seen_at_landing := false
		while tt < 4.0 and is_instance_valid(kk):
			if lethal_second and tt < 0.41 and tt + DT >= 0.41:
				demo.fire_strike(kk, 2, 1, false)
			demo.fight(DT, false)
			tt += DT
			if absf(tt - (demo.BURN_TIME - 0.1)) < DT * 0.5:   # just before the burn ends
				seen_at_landing = is_instance_valid(kk) and demo.is_burning(kk) and kk.modulate.a > 0.99 and absf((kk.position.x - kx0) - kfull) < 1.5
			await process_frame
		var tag := "killed while burning" if lethal_second else "killed by the first fire hit"
		expect(seen_at_landing, tag + ": still there as the burn ends, flung the full push, not faded")
		expect(not is_instance_valid(kk) or not demo.corpses.has(kk), tag + ": fades out after landing (gone by %.2f s)" % tt)

	# Other hits on a burning enemy (Lil Reaper's blackout cut, combo launches,
	# short knockdowns) only do damage: the burn plays through in full and the
	# enemy is never free to walk while it still looks on fire.
	for kind2 in ["heavy", "standard", "speed"]:
		var h: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 12, kind2 == "heavy", "right", kind2)
		h.set_meta("entered", true)
		demo.fire_strike(h, 1, 1, false)
		var life0: int = int(h.get_meta("life"))
		var tt := 0.0
		var free_while_burning := false
		var cut_done := false
		while tt < 4.0 and demo.is_burning(h):
			if not cut_done and tt >= 0.5:
				cut_done = true
				demo.apply_reaction_strike(h, "knockdown", -1, 1, {"attack_id": demo.next_attack_id("reaper_cut"), "duration": 0.6, "allow_grounded": true, "breaks_armor": true})
				demo.apply_reaction_strike(h, "launch", -1, 1, {"attack_id": demo.next_attack_id("combo"), "allow_grounded": true})
			if h.reaction.is_active():
				h.advance_knockdown(DT)
			demo.step_burns(DT)
			tt += DT
			if demo.is_burning(h) and not h.reaction.is_active():
				free_while_burning = true
		expect(int(h.get_meta("life")) == life0 - 2, "%s: hits on a burning enemy still do damage" % kind2)
		expect(absf(tt - (demo.BURN_TIME + demo.BURN_GETUP_TIME)) < 0.05, "%s: the burn plays through in full after other hits (%.2f s)" % [kind2, tt])
		expect(not free_while_burning, "%s: never free to walk while it still looks on fire" % kind2)
		demo.enemies.erase(h)
		h.queue_free()

	# Afterburn: after getting up the enemy smoulders for 3 s (orange, or green
	# for Rosa's fire), then it dies out. Not on a KO.
	for g in [false, true]:
		var ab_e: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 12, false, "right", "standard")
		ab_e.set_meta("entered", true)
		demo.fire_strike(ab_e, 0, 1, g)
		while demo.is_burning(ab_e):
			if ab_e.reaction.is_active():
				ab_e.advance_knockdown(DT)
			demo.step_burns(DT)
		expect(demo.is_afterburning(ab_e), "afterburn starts once the enemy is up (%s)" % ("green" if g else "orange"))
		var abn = ab_e.get_meta("afterburn")
		expect(abn.rosa == g, "afterburn colour matches the fire (%s)" % ("green" if g else "orange"))
		for i in int(3.1 / DT):
			if is_instance_valid(abn) and abn.is_processing():
				abn._process(DT)
		await process_frame
		expect(not demo.is_afterburning(ab_e), "afterburn dies out after about 3 s")
		demo.enemies.erase(ab_e)
		ab_e.queue_free()

	# Push-back: 1.5 body widths, moving with the airborne frames, still after landing.
	for d in [1, -1]:
		var p: Sprite2D = demo.spawn_thug(Vector2(700, 447), 1, 6, false, "right", "standard")
		p.set_meta("entered", true)
		var x0: float = p.position.x
		var full: float = demo.BURN_PUSH * absf(p.scale.y)
		demo.fire_strike(p, 0, d, false)
		for i in int(0.5 / DT):
			demo.step_burns(DT)
		var mid: float = (p.position.x - x0) * d
		expect(mid > full * 0.4 and mid < full, "push %d: travelling with the lift (%.1f of %.1f)" % [d, mid, full])
		for i in int((demo.BURN_AIR_TIME - 0.5) / DT) + 2:
			demo.step_burns(DT)
		var landed: float = (p.position.x - x0) * d
		expect(absf(landed - full) < 1.0, "push %d: 1.5 bodies by the landing (%.1f of %.1f)" % [d, landed, full])
		for i in int(0.3 / DT):
			demo.step_burns(DT)
		expect(absf((p.position.x - x0) * d - landed) < 0.01, "push %d: no slide after landing" % d)
		demo.clear_burns()
		demo.enemies.erase(p)
		p.queue_free()
	# A wall stops the push.
	var w: Sprite2D = demo.spawn_thug(Vector2(700, 447), 1, 6, false, "right", "standard")
	w.set_meta("entered", true)
	var wb: Vector2 = demo.wave_bounds()
	w.position.x = wb.y - 20.0
	demo.fire_strike(w, 0, 1, false)
	for i in int(2.0 / DT):
		demo.step_burns(DT)
	expect(w.position.x <= wb.y + 0.01, "the wall stops the push")
	demo.clear_burns()
	demo.enemies.erase(w)
	w.queue_free()

	# Rosa's fire is green.
	var g: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 6, false, "right", "standard")
	g.set_meta("entered", true)
	demo.fire_strike(g, 0, -1, true)
	var gb: Node2D = g.get_meta("burn_node")
	gb.age = demo.BURN_TIME + 0.05
	expect(gb.getup_frame() == 0, "get-up starts on its lying frame after the landing")
	gb.age = demo.BURN_TIME + 0.63
	expect(gb.getup_frame() == 4, "get-up ends on the fight stance")
	gb.age = 0.0
	expect(gb.green and gb.scale.x < 0.0, "green burn, mirrored for a hit from the right")
	demo.clear_burns()
	expect(not demo.is_burning(g) and g.self_modulate.a == 1.0, "restart clears burns")

	# Bosses: damage, no burn.
	var mb: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 18, true, "right", "heavy", "miniboss")
	mb.set_meta("entered", true)
	demo.fire_strike(mb, 2, 1, false)
	expect(not demo.is_burning(mb) and int(mb.get_meta("life")) == 16, "mini-boss: damage without the burn")

	# Mags' flame sword: the finishing slash burns (orange); slashes 1-2 don't.
	demo.select_character("mags_noctis")
	var m: Sprite2D = demo.spawn_thug(Vector2(260, 447), 1, 8, false, "right", "standard")
	m.set_meta("entered", true)
	demo.feet = Vector2(220, 447)
	demo.hero.flip_h = false
	demo.refresh()
	m.position = Vector2(demo.feet.x + 40.0, demo.feet.y)
	demo.mags_hit(1)
	expect(not demo.is_burning(m), "Mags slash 1 doesn't burn")
	m.reaction.reset() if m.reaction.has_method("reset") else null
	demo.mags_hit(3)
	expect(demo.is_burning(m) and not m.get_meta("burn_node").green, "Mags' finishing slash burns in orange")
	demo.clear_burns()
	demo.select_character("enter2credits")

	# Rosa in play: ignition gives every regular enemy the green burn.
	demo.reset_wave()
	demo.start_wave()
	for i in 20:
		demo._process(DT)
	demo.set_tuner_support(1)
	demo.activate_support()
	var any_green := false
	for i in int(4.0 / DT):
		demo._process(DT)
		demo.hp = demo.MAX_HP
		for e2 in demo.enemies:
			if demo.is_burning(e2) and e2.get_meta("burn_node").green:
				any_green = true
	expect(any_green, "Rosa's ignition plays green burns")

	if failures == 0:
		print("PASS burn_check")
	else:
		print("FAIL burn_check: %d" % failures)
	quit(1 if failures > 0 else 0)
