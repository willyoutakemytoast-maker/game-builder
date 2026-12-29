extends SceneTree
# Comprehensive acceptance verification for LilReaperJR • Midnight Requiem V2
# Covers: HUD layering, coin apex offset, both facings & camera edges, single
# target, crowd, boss/miniboss resistance, airborne enemy landing path, co-op
# overlap rejection, invalidated targets, cancellation & lock release, player
# damage protection, and second cast.

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _run() -> void:
	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var lr = game.lilreaper
	var req = lr.requiem

	# 1. Assets, drop pool, and CanvasLayer strictly below 44px HUD
	expect(lr != null and req != null, "LilReaperJR and Midnight Requiem overlay initialized")
	expect(req.KNIGHT != null and req.CLOUD_SHADER != null and req.SEQUENCE_WAV != null, "knight.png, cloud.gdshader, and sequence.wav loaded")
	expect(game.support_drop_pool.has(lr), "LilReaperJR registered in support_drop_pool")
	expect(lr.overlay_layer.layer < game.get_node("HUD").layer, "ReaperLayer renders strictly below HUD CanvasLayer")
	expect(req.position == Vector2(0.0, 44.0), "overlay starts at y=44 below the 44px HUD")

	# 2. Pickup collection, coin toss -> apex (0.60s offset), full approved timeline
	game.reset_wave()
	game.feet = Vector2(360.0, 420.0)
	game.refresh()
	var positions := [Vector2(500, 395), Vector2(585, 440), Vector2(670, 475), Vector2(460, 465)]
	for i in game.enemies.size():
		game.enemies[i].position = positions[i]
		game.enemies[i].set_meta("entered", true)
	game.enemies[1].set_meta("life", 6)
	game.enemies[1].set_meta("max_life", 6)
	game.enemies[1].set_meta("tough", true)

	game.spawn_support_drop(game.feet, lr)
	game.step_support_drops(1.0)
	expect(game.equipped_support == lr and lr.charges == 1 and lr.stored, "collecting drop equips LilReaperJR with 1 charge")
	expect(game.support.portrait.texture == lr.portrait_texture and game.support.portrait.visible, "HUD portrait swaps to headless LilReaperJR")

	var dt := 1.0 / 60.0
	expect(game.activate_support(), "coin toss activates LilReaperJR")
	expect(lr.charges == 0 and game.is_support_tossing(), "one pickup spent once on toss")
	for _i in 35:
		game.step_support(dt, false)
	expect(not lr.is_active(), "waits for exact coin apex before starting Midnight Requiem")
	game.step_support(dt, false)
	expect(lr.is_active() and is_equal_approx(req.clock, 0.60), "Midnight Requiem starts at 0.60s apex offset (got %.2f)" % req.clock)
	expect(not lr.begin_cast(), "rejects overlapping cast while active")

	# Step through the entire approved sequence (0.60 -> 7.60s = ~420 frames at 60 FPS)
	var saw_lock := false
	var saw_smoke_fill := false
	var saw_blackout := false
	var damage_before_click := false
	var saw_unlock_after_click := false
	var impact_count := [0]
	req.impact.connect(func(): impact_count[0] += 1)

	for _step in 430:
		var prev_clock: float = req.clock
		game.step_support(dt, false)
		if not game.is_reaper_combat_locked():
			game.fight(dt, false)
		if lr.is_combat_locked():
			saw_lock = true
		if req.cloud.visible and req.clock >= 1.50 and req.clock < 3.69:
			saw_smoke_fill = true
		if lr.is_blackout_active() and req.cloud.visible:
			saw_blackout = true
			if int(game.enemies[0].get_meta("life")) < 3:
				damage_before_click = true
		if prev_clock < 5.68 and req.clock >= 5.68 and not lr.is_combat_locked():
			saw_unlock_after_click = true

	expect(saw_lock, "combat locks at 1.55s during cinematic")
	expect(saw_smoke_fill, "weapon smoke gradually fills screen over 2.2s")
	expect(saw_blackout, "playfield goes black for silver strikes")
	expect(not damage_before_click, "no damage dealt before the 5.68s sheath click")
	expect(impact_count[0] == 1, "exactly one simultaneous damage impact event (got %d)" % impact_count[0])
	expect(saw_unlock_after_click and not lr.is_combat_locked(), "combat lock cleanly releases at sheath click")
	expect(not lr.is_active() and not req.visible, "LilReaperJR dissolves and cleans up at 7.5s")
	expect(req.exit_point.x > req.entry.x, "facing right reveals LilReaperJR behind the enemy group")
	expect(game.enemies.size() == 1 and int(game.enemies[0].get_meta("life")) == 3, "3 regular thugs defeated, 6-HP tough thug dropped to 3 HP (left=%d)" % game.enemies.size())

	# 3. Left facing, single enemy, camera edge clamping, and player damage immunity during cinematic
	game.reset_wave()
	game.feet = Vector2(860.0, 440.0)
	game.hero.flip_h = true
	game.refresh()
	var solo = game.spawn_thug(Vector2(140.0, 440.0), 1, 3, false, "left")
	solo.set_meta("entered", true)
	# Also spawn an attacker right next to the player to verify zero player damage during cinematic!
	var close_foe = game.spawn_thug(Vector2(848.0, 440.0), 1, 6, true, "left")
	close_foe.set_meta("entered", true)
	var hp_before: int = game.hp
	expect(lr.begin_cast(game.feet, -1, false), "left-facing cast succeeds near right camera edge")
	expect(req.side == -1 and req.tip.x < req.entry.x, "left-facing rapier tip flips left")
	expect(req.exit_point.x >= 50.0 and req.exit_point.x < req.entry.x, "left-facing exit clamps on screen behind targets")
	for _i in 35:
		game.step_support(dt, false)
		game.fight(dt, false)
	expect(game.hp == hp_before, "player takes zero damage during pre-lock cinematic window")

	# 4. Cancellation releases held lock cleanly and prevents late impact; second cast works
	for _i in 80:
		game.step_support(dt, false)
	expect(lr.is_combat_locked(), "lock active before cancellation test")
	var impacts_before_cancel: int = impact_count[0]
	lr.cancel()
	expect(not lr.is_active() and not lr.is_combat_locked() and not req.visible, "cancel immediately releases lock and hides overlay")
	for _i in 260:
		game.step_support(dt, false)
	expect(impact_count[0] == impacts_before_cancel, "cancelled cast never emits late impact")

	# 5. Boss/miniboss resistance, airborne enemy landing path, invalidated target safety, and co-op trigger
	game.reset_wave()
	game.feet = Vector2(360.0, 430.0)
	game.hero.flip_h = false
	game.refresh()
	var boss = game.spawn_thug(Vector2(540.0, 430.0), 1, 100, true, "right")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("entered", true)
	var mini = game.spawn_thug(Vector2(600.0, 440.0), 1, 100, true, "right")
	mini.set_meta("rank", "miniboss")
	mini.set_meta("max_hp", 100)
	mini.set_meta("entered", true)
	var air = game.spawn_thug(Vector2(660.0, 430.0), 1, 3, false, "right")
	air.set_meta("entered", true)
	air.apply_launch(1, false, "launch_setup")
	var doomed = game.spawn_thug(Vector2(720.0, 445.0), 1, 3, false, "right")
	doomed.set_meta("entered", true)

	expect(game.cast_coop_lilreaper(Vector2(300.0, 430.0), 1, false), "co-op cast succeeds as second cast")
	expect(not game.cast_coop_lilreaper(Vector2(300.0, 430.0), 1, false), "co-op rejects overlapping cast")
	# Free one target mid-cast to verify invalidated-target safety
	game.enemies.erase(doomed)
	doomed.free()

	for _step in 430:
		game.step_support(dt, false)
		if not game.is_reaper_combat_locked():
			game.fight(dt, false)
	expect(int(boss.get_meta("life")) == 95 and not boss.reaction.is_grounded(), "boss capped at 5%% HP and resists knockdown (life=%d)" % int(boss.get_meta("life")))
	expect(int(mini.get_meta("life")) == 85, "miniboss capped at 15%% HP (life=%d)" % int(mini.get_meta("life")))
	expect(not game.enemies.has(air), "airborne enemy defeated through existing airborne landing path")
	expect(not lr.is_combat_locked() and not lr.is_active(), "co-op cast finishes with zero stuck locks")

	# 6. Player is immune to enemy damage during summon coin toss & active summon (activation never cancels!)
	game.reset_wave()
	game.feet = Vector2(360.0, 430.0)
	game.refresh()
	var hitter = game.spawn_thug(Vector2(374.0, 430.0), 1, 6, true, "right")
	hitter.set_meta("entered", true)
	game.equip_support(lr)
	lr.set_charges(1)
	expect(game.activate_support() and game.is_support_tossing(), "coin toss starts before enemy hit")
	var hp_start: int = game.hp
	var activated_after_hit := false
	for _i in 45:
		game.step_support(dt, false)
		game.fight(dt, false)
		if lr.is_active():
			activated_after_hit = true
			break
	expect(game.hp == hp_start, "player is immune to enemy damage during summon coin toss")
	expect(activated_after_hit, "enemy hit does not cancel summon activation; LilReaperJR activates cleanly")

	# 6b. He stands on the street, clear of the hero: walking (and the camera
	# scroll it causes) never moves him, with or without enemies around.
	for foes in [0, 3]:
		for facing in [1, -1]:
			game.reset_wave()
			for e in game.enemies.duplicate():
				game.enemies.erase(e)
				e.free()
			game.wave_active = false
			game.wave_index = game.waves.size()
			game.follow_step = 10000.0
			game.feet = Vector2(1000.0, 440.0)
			game.refresh()
			game.follow_step = 380.0 * dt
			for i in foes:
				var foe = game.spawn_thug(Vector2(1000.0 + facing * (60.0 + 40.0 * i), 440.0), 1, 20, true, "right")
				foe.set_meta("entered", true)
				foe.next_attack = 99.0
			var tag := "foes=%d facing=%d" % [foes, facing]
			expect(lr.begin_cast(game.feet, facing, false), "%s street cast starts" % tag)
			var entry_at: Vector2 = req.entry + lr._camera_origin() + lr.OVERLAY_ORIGIN
			expect(absf(entry_at.x - game.feet.x) >= lr.HERO_CLEAR - 0.01, "%s appears clear of the hero (%.0f px)" % [tag, absf(entry_at.x - game.feet.x)])
			var cam0: float = lr._camera_origin().x
			var entry_drift := 0.0
			var exit_at := Vector2.INF
			var exit_drift := 0.0
			var tip_offset: Vector2 = req.tip - req.entry
			var tip_ok := true
			while lr.is_active():
				if not lr.is_combat_locked():
					game.feet.x += 4.0
					game.refresh()
				game.step_support(dt, false)
				if not lr.is_active():
					break
				var base: Vector2 = lr._camera_origin() + lr.OVERLAY_ORIGIN
				entry_drift = maxf(entry_drift, (req.entry + base).distance_to(entry_at))
				tip_ok = tip_ok and (req.tip - req.entry).is_equal_approx(tip_offset)
				if req.clock >= 5.0:
					if exit_at == Vector2.INF:
						exit_at = req.exit_point + base
						expect(absf(exit_at.x - game.feet.x) >= lr.HERO_CLEAR - 0.01, "%s reappears clear of the hero (%.0f px)" % [tag, absf(exit_at.x - game.feet.x)])
					exit_drift = maxf(exit_drift, (req.exit_point + base).distance_to(exit_at))
			expect(absf(lr._camera_origin().x - cam0) > 100.0, "%s the camera really scrolled" % tag)
			expect(entry_drift < 0.01 and tip_ok, "%s walking does not move him before the slashes (%.1f px)" % [tag, entry_drift])
			expect(exit_drift < 0.01, "%s walking does not move him after the slashes (%.1f px)" % [tag, exit_drift])

	# Backed against either edge of the screen he still keeps his distance.
	game.reset_wave()
	game.follow_step = 10000.0
	for x in [54.0, 900.0]:
		for facing in [1, -1]:
			game.feet = Vector2(x, 440.0)
			game.refresh()
			var spots: Dictionary = lr._compute_anchors_and_marks(game.feet, facing, [])
			expect(absf(spots.entry_world.x - game.feet.x) >= lr.HERO_CLEAR - 0.01 and absf(spots.exit_world.x - game.feet.x) >= lr.HERO_CLEAR - 0.01, "x=%d facing=%d clear of the hero at the edge" % [x, facing])

	# 7. F2 Balance menu SUPPORT row equips Rosa / LilReaperJR / None
	game.reset_wave()
	game.set_tuner_support(1)
	expect(game.get_tuner_support_index() == 1 and game.equipped_support == game.support and game.support.charges == 1, "F2 tuner equips Rosa with 1 charge")
	game.set_tuner_support(2)
	expect(game.get_tuner_support_index() == 2 and game.equipped_support == lr and lr.charges == 1, "F2 tuner equips LilReaperJR with 1 charge")
	game.set_tuner_support(0)
	expect(game.get_tuner_support_index() == 0 and lr.charges == 0 and game.support.charges == 0, "F2 tuner clears support to NONE")

	print("LILREAPER_OK" if failures == 0 else "LILREAPER_FAIL (%d failures)" % failures)
	quit(0 if failures == 0 else 1)
