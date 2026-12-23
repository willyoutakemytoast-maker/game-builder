extends SceneTree
# Headless verification for Exa • Crimson Mop Sweep support character:
#   1. Support drop pickup, HUD portrait/button, F2 Balance menu index 5.
#   2. Coin toss activation + summon enemy-damage immunity (never cancelled by enemy hits).
#   3. Red gemstone appears BEFORE Exa materializes.
#   4. 3-lane mop sweep hits ALL 9 test positions (3 lanes x left/mid/right) ONCE each:
#      proves full 3-lane coverage, knockdown on contact, Heavy armor break,
#      bucket trailing behind Exa, and purely-visual afterimages fading on direction change
#      with ZERO damage multiplication.
#   5. Boss (5%) and Miniboss (15%) damage caps preserved.

const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("EXA_CHECK FAIL: " + msg)

func _run() -> void:
	var packed: PackedScene = load("res://demo.tscn")
	expect(packed != null, "demo.tscn loads")
	var game := packed.instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame

	var ex = game.exa
	expect(ex != null and ex.mop_fx != null, "Exa support and mop_fx initialized")
	expect(game.support_drop_pool.has(ex), "Exa registered in support_drop_pool")

	# 1. Pickup drop collection + HUD swap + F2 tuner index 5
	game.reset_wave()
	game.feet = Vector2(320, 447)
	game.refresh()
	var drop: Sprite2D = game.spawn_support_drop(Vector2(320, 447), ex)
	expect(drop != null and drop.texture == ex.pickup.texture, "Exa drop uses Exa pickup texture")
	for _i in 45:
		game.step_support_drops(DT)
	expect(game.equipped_support == ex and ex.charges == 1 and ex.stored, "collecting Exa drop equips her with 1 charge")
	expect(game.support.portrait.texture == ex.portrait_texture and game.support.portrait.visible, "HUD portrait switches to Exa icon")

	game.set_tuner_support(5)
	expect(game.get_tuner_support_index() == 5 and game.equipped_support == ex and ex.charges >= 1, "F2 SUPPORT index 5 equips Exa")
	game.set_tuner_support(0)
	expect(game.get_tuner_support_index() == 0 and ex.charges == 0, "F2 SUPPORT index 0 clears Exa")

	# 2. All 9 test positions across all 3 lanes (3 lanes x left/mid/right) + gemstone + bucket + afterimages
	game.reset_wave()
	game.feet = Vector2(320, 447)
	game.hero.flip_h = false
	game.refresh()
	game.set_tuner_support(5)

	var nine_enemies: Array = []
	var lane_ys := [384.0, 447.0, 510.0]
	var test_xs := [140.0, 480.0, 820.0]
	for li in 3:
		for xi in 3:
			var arch := "heavy" if (li == 1 and xi == 1) else ("speed" if li == 2 else "standard")
			var e: Sprite2D = game.spawn_thug(Vector2(float(test_xs[xi]), float(lane_ys[li])), li, 6, arch == "heavy", "right", arch)
			e.set_meta("entered", true)
			nine_enemies.append(e)
	# Put center Heavy in windup super armor to verify Exa breaks armor & knocks him down
	var center_heavy: Sprite2D = nine_enemies[4]
	center_heavy.punch_time = 2.0 * center_heavy.punch_frame_time
	center_heavy.frame = 2

	# Also verify summon immunity with a point-blank enemy during coin toss
	var point_blank: Sprite2D = game.spawn_thug(Vector2(334.0, 447.0), 1, 6, false, "right", "standard")
	point_blank.set_meta("entered", true)

	game.hp = game.MAX_HP
	game.hurt = 0.0
	expect(game.activate_support() and game.is_support_tossing(), "coin toss activates Exa")

	var started := false
	for _i in 50:
		game.step_support(DT, false)
		game.fight(DT, false, false)
		if ex.is_active():
			started = true
			break
	expect(started and game.hp == game.MAX_HP, "Exa starts cleanly at coin apex with summon enemy-damage immunity")

	var saw_gem_before_exa := false
	var saw_materialize := false
	var saw_bucket_behind := false
	var saw_afterimages := false
	var saw_kd_on_contact := false
	var visited_lanes := {0: false, 1: false, 2: false}

	# Step Exa's sweep (don't move the 9 grid targets off their test positions while checking all 9 positions,
	# while still advancing enemy knockdown reactions!)
	for _i in 260:
		game.step_support(DT, false)
		for e in nine_enemies:
			if is_instance_valid(e) and e.reaction != null and e.reaction.is_active():
				e.reaction.step(DT, game.wave_bounds(), true)
		var ph: String = ex.mop_fx.get_phase()
		if ph == "gemstone" and not ex.mop_fx.exa_sprite.visible:
			saw_gem_before_exa = true
		if ph == "materialize" and ex.mop_fx.exa_sprite.visible:
			saw_materialize = true
		if ph == "sweep":
			var ey: float = ex.mop_fx.current_pos.y
			for li in 3:
				if absf(ey - float(lane_ys[li])) < 8.0:
					visited_lanes[li] = true
			# Check bucket lags behind Exa in her current travel direction on straight runs
			if ex.mop_fx.bucket_sprite.visible:
				var dx_b: float = (ex.mop_fx.current_pos.x - ex.mop_fx.bucket_pos.x) * float(ex.mop_fx.current_dir)
				if dx_b > 20.0:
					saw_bucket_behind = true
			if not ex.mop_fx.afterimages.is_empty():
				saw_afterimages = true
		if center_heavy.grounded or (center_heavy.reaction != null and center_heavy.reaction.is_grounded()):
			saw_kd_on_contact = true
		if not ex.is_active():
			break

	expect(saw_gem_before_exa, "red gemstone appears before Exa materializes")
	expect(saw_materialize, "Exa materializes after gemstone flash")
	expect(visited_lanes[0] and visited_lanes[1] and visited_lanes[2], "Exa sweeps across all three lanes (0, 1, 2)")
	expect(saw_bucket_behind, "Exa's mop bucket follows behind her")
	expect(saw_afterimages and ex.mop_fx._turn_afterimages_count > 0, "afterimages spawn & fade as she changes direction")
	expect(saw_kd_on_contact, "enemies are knocked down on contact (breaking Heavy armor)")
	expect(not ex.is_active() and ex.mop_fx.afterimages.is_empty() and not ex.mop_fx.body_node.visible, "Exa and afterimages clean up completely")

	# Verify ALL NINE grid positions were hit EXACTLY ONCE (6 -> 3 HP; afterimages never multiply damage!)
	for idx in 9:
		var e: Sprite2D = nine_enemies[idx]
		var rem_hp: int = int(e.get_meta("life"))
		expect(rem_hp == 3, "9-position test #%d must take exact 3 dmg once (6 -> 3), got %d" % [idx, rem_hp])

	# 3. Boss (5%) and Miniboss (15%) damage caps
	game.reset_wave()
	game.feet = Vector2(320, 447)
	game.refresh()
	game.set_tuner_support(5)
	var miniboss: Sprite2D = game.spawn_thug(Vector2(420, 447), 1, 100, true, "right", "heavy")
	miniboss.set_meta("rank", "miniboss")
	miniboss.set_meta("max_hp", 100)
	miniboss.set_meta("life", 100)
	var boss: Sprite2D = game.spawn_thug(Vector2(560, 447), 1, 100, true, "right", "heavy")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	expect(ex.begin_cast(Vector2(320, 447), 1), "direct cast starts for boss cap check")
	for _i in 260:
		game.step_support(DT, false)
		if not ex.is_active():
			break
	expect(int(miniboss.get_meta("life")) == 85, "miniboss capped at 15%% (100 -> 85), got %d" % int(miniboss.get_meta("life")))
	expect(int(boss.get_meta("life")) == 95, "boss capped at 5%% (100 -> 95), got %d" % int(boss.get_meta("life")))

	# She cleans the screen: a thug who steps into the top lane after she has
	# swept it gets another sweep; with no one left she leaves.
	game.reset_wave()
	game.feet = Vector2(320, 447)
	game.refresh()
	game.set_tuner_support(5)
	expect(ex.begin_cast(Vector2(320, 447), 1), "direct cast starts for the clean-up check")
	var late: Sprite2D = null
	var late_hit := false
	for _i in 900:
		game.step_support(DT, false)
		var fx = ex.mop_fx
		if late == null and fx.lane_list.size() >= 3:
			late = game.spawn_thug(Vector2(fx.left_x + 430.0, fx.LANE_YS[0]), 0, 20, false, "right")
			late.set_meta("entered", true)
			late.next_attack = 99.0
		if late != null:
			late.position = Vector2(fx.left_x + 430.0, fx.LANE_YS[0])   # stands still in the top lane
			if ex._hit_enemy_ids.has(late.get_instance_id()):
				late_hit = true
		if not ex.is_active():
			break
	expect(late_hit, "Exa makes an extra sweep for a thug she missed")
	expect(ex.mop_fx.lane_list.size() >= 4 and ex.mop_fx.lane_list.size() <= ex.mop_fx.MAX_PASSES, "more than three sweeps, within the cap (%d)" % ex.mop_fx.lane_list.size())
	expect(not ex.is_active(), "she leaves once the screen is clean")
	game.reset_wave()
	game.set_tuner_support(5)
	expect(ex.begin_cast(Vector2(320, 447), 1), "direct cast on an empty screen")
	for _i in 900:
		game.step_support(DT, false)
		if not ex.is_active():
			break
	expect(ex.mop_fx.lane_list.size() == 3 and not ex.is_active(), "empty screen: just the three lanes (%d)" % ex.mop_fx.lane_list.size())

	if failures > 0:
		print("EXA_FAIL (%d failures)" % failures)
		quit(1)
		return
	print("EXA_CHECK PASSED: red gemstone materialize, 3-lane mop sweep (all 9 positions hit once), extra sweeps until the screen is clean, trailing bucket, fading turn afterimages with zero damage multiply, knockdown, summon immunity, and boss caps verified.")
	quit(0)
