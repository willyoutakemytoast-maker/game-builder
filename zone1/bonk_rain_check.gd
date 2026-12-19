extends SceneTree
# Comprehensive headless verification for Mags Noctis's BONK Rain special attack in Zone 1.

var game
var hud
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func step_frames(count: int, dt: float = 1.0 / 60.0, attack: bool = false, special: bool = false) -> void:
	for _i in count:
		game.fight(dt, attack, special)

func test_assets_and_layers() -> void:
	var float_img: Image = preload("res://BonkRain/Mags-Float.png").get_image()
	var sigil_img: Image = preload("res://BonkRain/Sigil.png").get_image()
	var bonk_img: Image = preload("res://BonkRain/BONK.png").get_image()
	expect(float_img.get_size() == Vector2i(384, 112), "Mags-Float.png is 384x112")
	expect(sigil_img.get_size() == Vector2i(112, 112), "Sigil.png is 112x112")
	expect(bonk_img.get_size() == Vector2i(86, 86), "BONK.png is 86x86")

	for i in 3:
		var region := float_img.get_region(Rect2i(i * 128, 0, 128, 112))
		var used := region.get_used_rect()
		expect(used.size.y == 108 and used.end.y == 112, "Mags-Float frame %d has 108px height anchored at y=112 (got %s)" % [i, str(used)])

	var fx = game.mags_bonk_rain
	expect(fx._sigil_back.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Sigil uses nearest-neighbor filtering")
	expect(fx._ground_marks.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Ground marks use nearest-neighbor filtering")
	expect(fx._sky_fx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Sky asteroid FX use nearest-neighbor filtering")
	expect(fx._sigil_back.z_index == -1 and fx._sigil_back.show_behind_parent, "Sigil renders on ground behind Mags")
	expect(fx._ground_marks.get_index() < game.get_node("Actors").get_index(), "Ground target marks render below Actors")
	expect(fx._sky_fx.get_parent() == game and not (fx._sky_fx.get_parent() is CanvasLayer), "Sky FX live in world space below HUD CanvasLayer")
	expect(fx._sky_fx.z_index == 10, "Asteroids render in foreground above actors and below HUD")

func test_both_facings_sequence_and_charges() -> void:
	var dt := 1.0 / 60.0
	for side in [1, -1]:
		game.reset_wave()
		game.select_character("mags_noctis")
		var start_feet := Vector2(300.0 if side == 1 else 660.0, 447.0)
		game.wave_active = true
		game.feet = start_feet
		game.hero.flip_h = side < 0
		game.refresh()

		var t0: Sprite2D = game.spawn_thug(Vector2(start_feet.x + side * 120.0, 430.0), 1, 3, false, "right")
		var t1: Sprite2D = game.spawn_thug(Vector2(start_feet.x + side * 220.0, 455.0), 1, 3, false, "right")
		var t2: Sprite2D = game.spawn_thug(Vector2(start_feet.x + side * 320.0, 425.0), 1, 3, false, "right")
		var pins := {t0: t0.position, t1: t1.position, t2: t2.position}

		expect(game.bonk_charges == 3 and hud.slot_text == "3/3" and game.bonk_ready, "side=%d starts with 3 BONK charges ready" % side)

		for use in 3:
			var impact_times: Array[float] = []
			var on_impact := func(_p: Vector2, _r: float, _idx: int, _f: int):
				impact_times.append(game.mags_bonk_rain.rain.t)
			game.mags_bonk_rain.rock_impact.connect(on_impact)

			# Hold special button down for entire cast + extra ticks to verify single activation!
			var saw_tpose_and_lift := false
			var saw_front_facing := false
			for tick in 195:
				for e in pins:
					if is_instance_valid(e) and game.enemies.has(e):
						e.position = pins[e]
				game.fight(dt, false, true)
				if tick == 60:
					if game.mags_sprite.animation == &"float" and game.mags_sprite.frame == 2 and game.mags_sprite.position.y <= -60.0:
						saw_tpose_and_lift = true
					if not game.mags_sprite.flip_h:
						saw_front_facing = true
			game.mags_bonk_rain.rock_impact.disconnect(on_impact)

			expect(saw_tpose_and_lift, "side=%d use=%d reached T-pose (frame 2) and ~64px lift" % [side, use])
			expect(saw_front_facing, "side=%d use=%d Mags faces camera unmirrored during float" % [side, use])
			expect(impact_times.size() == 3, "side=%d use=%d fired exactly 3 asteroids (got %d)" % [side, use, impact_times.size()])
			if impact_times.size() == 3:
				expect(absf((impact_times[1] - impact_times[0]) - 0.37) < 0.03, "side=%d stagger 0->1 is ~0.37s (got %.3f)" % [side, impact_times[1] - impact_times[0]])
				expect(absf((impact_times[2] - impact_times[1]) - 0.37) < 0.03, "side=%d stagger 1->2 is ~0.37s (got %.3f)" % [side, impact_times[2] - impact_times[1]])

			expect(game.bonk_charges == 2 - use, "side=%d use=%d consumed exactly 1 charge even while holding button (left=%d)" % [side, use, game.bonk_charges])
			expect(not game.is_mags_bonk_rain_active(), "side=%d use=%d finished cleanly without re-triggering on held button" % [side, use])
			expect(game.feet == start_feet, "side=%d use=%d Mags ground feet unchanged" % [side, use])
			expect(game.mags_sprite.position == Vector2.ZERO and game.mags_sprite.offset == Vector2(0, -84), "side=%d use=%d Mags returned to original ground sprite anchor" % [side, use])
			expect(game.mags_sprite.animation == &"idle", "side=%d use=%d Mags returned to idle" % [side, use])
			expect(game.mags_sprite.flip_h == (side < 0), "side=%d use=%d Mags restored original idle facing" % [side, use])

			var expected_hp := 2 - use
			expect(t0.get_meta("life") == expected_hp and t1.get_meta("life") == expected_hp and t2.get_meta("life") == expected_hp,
				"side=%d use=%d all 3 thugs dropped to hp=%d (got %d,%d,%d)" % [side, use, expected_hp, t0.get_meta("life"), t1.get_meta("life"), t2.get_meta("life")])

			# Release button before next charge
			game.fight(dt, false, false)

		expect(game.bonk_charges == 0 and not game.bonk_ready, "side=%d 0 charges left after 3 uses" % side)
		expect(not game.cast_mags_bonk_rain(), "side=%d cannot cast at 0 charges" % side)

func test_radius_multi_enemy_knockdown_and_friendly_fire() -> void:
	var dt := 1.0 / 60.0
	game.reset_wave()
	game.select_character("mags_noctis")
	game.feet = Vector2(360.0, 447.0)
	game.hero.flip_h = false
	game.refresh()

	# Place 2 enemies inside 52px radius of target mark, 1 outside (70px away)
	# Also place Mags herself at 360,447 and target right on her to test zero friendly fire!
	var e_a: Sprite2D = game.spawn_thug(Vector2(360.0, 447.0), 1, 6, true, "right")
	var e_b: Sprite2D = game.spawn_thug(Vector2(398.0, 447.0), 1, 6, true, "right") # 38 px away -> inside 52 px
	var e_out: Sprite2D = game.spawn_thug(Vector2(430.0, 447.0), 1, 6, true, "right") # 70 px away -> outside 52 px
	var pins := {e_a: e_a.position, e_b: e_b.position, e_out: e_out.position}
	for e in pins:
		e.next_attack = 99.0

	# Cast with explicit mark at (360, 447) so all 3 rocks land at (360, 447)
	var pts: Array[Vector2] = [Vector2(360.0, 447.0)]
	var ok: bool = game.cast_mags_bonk_rain(pts, 1)
	expect(ok, "cast with explicit single target mark succeeds")

	var saw_knockdown_a := false
	var saw_knockdown_b := false
	for _tick in 185:
		for e in pins:
			e.position = pins[e]
		game.fight(dt, false, false)
		if e_a.reaction != null and e_a.reaction.is_grounded():
			saw_knockdown_a = true
		if e_b.reaction != null and e_b.reaction.is_grounded():
			saw_knockdown_b = true

	expect(e_a.get_meta("life") == 3 and e_b.get_meta("life") == 3, "both clustered enemies inside 52px took 3 asteroid hits (a=%d, b=%d)" % [e_a.get_meta("life"), e_b.get_meta("life")])
	expect(e_out.get_meta("life") == 6, "enemy outside 52px took 0 hits (out=%d)" % e_out.get_meta("life"))
	expect(saw_knockdown_a and saw_knockdown_b, "both affected enemies entered EnemyReaction knockdown")
	expect(game.hp == game.MAX_HP, "no friendly fire on Mags even when standing at ground zero (hp=%d)" % game.hp)

func test_boss_and_miniboss_resistance() -> void:
	var dt := 1.0 / 60.0
	game.reset_wave()
	game.select_character("mags_noctis")
	game.feet = Vector2(300.0, 447.0)
	game.refresh()

	var boss: Sprite2D = game.spawn_thug(Vector2(450.0, 447.0), 1, 20, true, "right")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 20)
	var mini: Sprite2D = game.spawn_thug(Vector2(620.0, 447.0), 1, 10, true, "right")
	mini.set_meta("rank", "miniboss")
	mini.set_meta("max_hp", 10)
	var pins := {boss: boss.position, mini: mini.position}

	# Cast all 3 rocks at boss first
	var boss_pts: Array[Vector2] = [boss.position]
	expect(game.cast_mags_bonk_rain(boss_pts, 1), "cast at boss succeeds")
	var boss_knocked_down := false
	var boss_leaned := false
	for _tick in 185:
		boss.position = pins[boss]
		mini.position = pins[mini]
		game.fight(dt, false, false)
		if boss.reaction.is_grounded():
			boss_knocked_down = true
		if boss.reaction.is_leaning():
			boss_leaned = true

	expect(not boss_knocked_down and boss_leaned, "boss resists knockdown and takes lean stagger instead")
	expect(boss.get_meta("life") == 19, "boss 5%% damage cap per cast respected (20 -> 19, got %d)" % boss.get_meta("life"))

	# Cast all 3 rocks at miniboss (10 HP -> 15% cap = 1 damage per cast)
	var mini_pts: Array[Vector2] = [mini.position]
	expect(game.cast_mags_bonk_rain(mini_pts, 1), "cast at miniboss succeeds")
	for _tick in 185:
		boss.position = pins[boss]
		mini.position = pins[mini]
		game.fight(dt, false, false)
	expect(mini.get_meta("life") == 9, "miniboss 15%% damage cap per cast respected (10 -> 9, got %d)" % mini.get_meta("life"))

func test_multiplayer_compatibility() -> void:
	var dt := 1.0 / 60.0
	game.reset_wave()
	game.select_character("mags_noctis")
	var inputs: Array = game.configure_multiplayer_inputs(2)
	expect(inputs.size() == 2, "multiplayer 2-player inputs configured")

	game.feet = Vector2(260.0, 447.0)
	game.refresh()

	# Spawn P2 anchor & Mags sprite independently
	var p2_anchor := Node2D.new()
	p2_anchor.position = Vector2(560.0, 447.0)
	game.get_node("Actors").add_child(p2_anchor)
	var p2_sprite := preload("res://Mags/mags.gd").new()
	p2_anchor.add_child(p2_sprite)
	var p2_ctrl = game.create_coop_bonk_rain(1, p2_anchor, p2_sprite)

	var e1: Sprite2D = game.spawn_thug(Vector2(380.0, 447.0), 1, 6, true, "right")
	var e2: Sprite2D = game.spawn_thug(Vector2(660.0, 447.0), 1, 6, true, "right")
	var pins := {e1: e1.position, e2: e2.position}

	# P1 casts BONK Rain on e1
	var p1_pts: Array[Vector2] = [e1.position]
	expect(game.cast_mags_bonk_rain(p1_pts, 1), "P1 casts BONK Rain")
	expect(not paused, "SceneTree is NOT paused during BONK Rain")
	expect(game.bonk_charges == 2 and p2_ctrl.get_charges() == 3, "P1 and P2 preserve independent charges (P1=%d, P2=%d)" % [game.bonk_charges, p2_ctrl.get_charges()])

	# Mid-cast: P2 moves and performs a co-op strike AND casts P2's own BONK Rain on e2!
	for _tick in 25:
		e1.position = pins[e1]
		e2.position = pins[e2]
		p2_anchor.position.x += 2.0 # P2 keeps moving while P1 casts
		game.fight(dt, false, false)

	expect(p2_anchor.position.x > 600.0, "P2 continues moving freely while P1 casts BONK Rain")
	var struck: Array = game.resolve_coop_strike("comet_eclipse", 1, Vector2(610.0, 447.0), 1)
	expect(struck.has(e2), "other player can fight enemies while P1 casts BONK Rain")
	var p2_pts: Array[Vector2] = [e2.position]
	expect(game.cast_coop_bonk_rain(1, p2_anchor.position, 1, p2_pts), "P2 independently activates BONK Rain")
	expect(p2_ctrl.get_charges() == 2 and game.bonk_charges == 2, "both players independently hold 2 charges")

	for _tick in 190:
		e1.position = pins[e1]
		e2.position = pins[e2]
		game.fight(dt, false, false)

	expect(e1.get_meta("life") == 3, "P1's BONK Rain dealt 3 hits to e1 (hp=%d)" % e1.get_meta("life"))
	expect(e2.get_meta("life") == 2, "P2's co-op hit (1) + P2's BONK Rain (3) dealt 4 hits to e2 (hp=%d)" % e2.get_meta("life"))

	p2_ctrl.cleanup()
	p2_ctrl.queue_free()
	p2_anchor.queue_free()
	game.coop_bonk_rains.erase(1)
	game.configure_multiplayer_inputs(1)

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	hud = game.get_node("HUD/Display")

	test_assets_and_layers()
	test_both_facings_sequence_and_charges()
	test_radius_multi_enemy_knockdown_and_friendly_fire()
	test_boss_and_miniboss_resistance()
	test_multiplayer_compatibility()

	print("BONK_RAIN_CHECK_OK" if failures == 0 else "BONK_RAIN_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
