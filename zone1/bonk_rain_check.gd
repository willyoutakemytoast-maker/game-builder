extends SceneTree
# Headless verification for Mags Noctis's BONK Rain: a rain of smaller BONK
# asteroids, one per living enemy on screen.

var game
var hud
var failures := 0
const DT := 1.0 / 60.0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func pin_all(pins: Dictionary) -> void:
	for e in pins:
		if is_instance_valid(e) and game.enemies.has(e):
			e.position = pins[e]

func run_cast(pins: Dictionary, ticks: int, special: bool, on_tick: Callable = Callable()) -> Array:
	var impacts: Array = []
	var cb := func(p: Vector2, r: float, idx: int, f: int):
		impacts.append({"t": game.mags_bonk_rain.rain.t, "p": p, "r": r})
	game.mags_bonk_rain.rock_impact.connect(cb)
	for tick in ticks:
		pin_all(pins)
		game.fight(DT, false, special)
		if on_tick.is_valid():
			on_tick.call(tick)
	game.mags_bonk_rain.rock_impact.disconnect(cb)
	return impacts

func setup_mags(at: Vector2, side: int) -> void:
	game.reset_wave()
	game.select_character("mags_noctis")
	game.wave_active = true
	game.feet = at
	game.hero.flip_h = side < 0
	game.refresh()

func test_assets_and_layers() -> void:
	var fx = game.mags_bonk_rain
	expect(fx.ROCK_SIZE == Vector2(43.0, 43.0) and is_equal_approx(fx.ROCK_SCALE, 0.5), "BONK asteroids drawn at half size (43x43)")
	expect(fx._sigil_back.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Sigil uses nearest-neighbor filtering")
	expect(fx._sky_fx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Sky asteroid FX use nearest-neighbor filtering")
	expect(fx._sigil_back.z_index == -1 and fx._sigil_back.show_behind_parent, "Sigil renders on ground behind Mags")
	expect(fx._ground_marks.get_index() < game.get_node("Actors").get_index(), "Ground target marks render below Actors")
	expect(fx._sky_fx.z_index == 10 and not (fx._sky_fx.get_parent() is CanvasLayer), "Asteroids render above actors and below HUD")

func test_count_scales_with_enemies(side: int) -> void:
	for count in [1, 2, 3, 5]:
		setup_mags(Vector2(480.0, 447.0), side)
		var view: Rect2 = game.bonk_rain_screen_rect()
		var foes: Array = []
		var pins := {}
		for i in count:
			var x: float = 480.0 + side * (-300.0 + 150.0 * i) if count == 5 else 480.0 + side * (120.0 + 100.0 * i)
			var e: Sprite2D = game.spawn_thug(Vector2(x, 425.0 + 12.0 * (i % 3)), 1, 6, true, "right")
			e.next_attack = 99.0
			foes.append(e)
			pins[e] = e.position
			expect(view.has_point(e.position), "side=%d count=%d enemy %d is on screen" % [side, count, i])
		# One living enemy off screen must not add an asteroid.
		var off: Sprite2D = game.spawn_thug(Vector2(view.end.x + 300.0 if side == 1 else view.position.x - 300.0, 447.0), 1, 6, true, "right")
		off.next_attack = 99.0
		pins[off] = off.position
		expect(not view.has_point(off.position), "side=%d off-screen enemy is outside the camera view" % side)
		expect(game.get_bonk_rain_targets().size() == count, "side=%d %d on-screen enemies -> %d targets (got %d)" % [side, count, count, game.get_bonk_rain_targets().size()])

		expect(game.bonk_charges == 3, "side=%d count=%d starts with 3 charges" % [side, count])
		for use in 3:
			var flags := {"tpose": false, "front": false, "rocks_mid": -1, "kd": {}}
			var impacts: Array = run_cast(pins, 195, true, func(tick: int):
				if tick == 60:
					flags["tpose"] = game.mags_sprite.animation == &"float" and game.mags_sprite.frame == 2 and game.mags_sprite.position.y <= -60.0
					flags["front"] = not game.mags_sprite.flip_h
					flags["rocks_mid"] = game.mags_bonk_rain.rain.rock_count()
				for e in foes:
					if is_instance_valid(e) and e.reaction != null and e.reaction.is_grounded():
						flags["kd"][e] = true
			)
			expect(flags["tpose"], "side=%d count=%d use=%d T-pose at ~64px lift" % [side, count, use])
			expect(flags["front"], "side=%d count=%d use=%d Mags faces camera" % [side, count, use])
			expect(flags["rocks_mid"] == count, "side=%d count=%d use=%d rain holds %d asteroids (got %d)" % [side, count, use, count, flags["rocks_mid"]])
			expect(impacts.size() == count, "side=%d count=%d use=%d exactly %d asteroids landed (got %d)" % [side, count, use, count, impacts.size()])
			var aimed_ok: bool = impacts.size() == count
			for im in impacts:
				var matched := false
				for e in foes:
					if pins[e].distance_to(im["p"]) < 0.01:
						matched = true
				if not matched:
					aimed_ok = false
			expect(aimed_ok, "side=%d count=%d use=%d every asteroid aimed at an on-screen enemy" % [side, count, use])
			if impacts.size() >= 2:
				var gap: float = impacts[1]["t"] - impacts[0]["t"]
				expect(gap <= 0.38 and gap >= 0.07, "side=%d count=%d staggered impacts (gap %.3f)" % [side, count, gap])
				expect(impacts[-1]["t"] <= 2.25, "side=%d count=%d last impact %.3f before descent" % [side, count, impacts[-1]["t"]])
			var all_one := true
			var all_kd := true
			for e in foes:
				if e.get_meta("life") != 6 - (use + 1):
					all_one = false
				if not flags["kd"].has(e):
					all_kd = false
			expect(all_one, "side=%d count=%d use=%d each enemy lost exactly 1 HP this cast" % [side, count, use])
			expect(all_kd, "side=%d count=%d use=%d each enemy was knocked down" % [side, count, use])
			expect(off.get_meta("life") == 6, "side=%d count=%d off-screen enemy untouched" % [side, count])
			expect(game.bonk_charges == 2 - use, "side=%d count=%d use=%d one charge consumed despite held button (left %d)" % [side, count, use, game.bonk_charges])
			expect(not game.is_mags_bonk_rain_active(), "side=%d count=%d use=%d no hold-repeat" % [side, count, use])
			expect(game.mags_sprite.position == Vector2.ZERO and game.mags_sprite.offset == Vector2(0, -84), "side=%d count=%d use=%d Mags back at ground anchor" % [side, count, use])
			expect(game.mags_sprite.animation == &"idle" and game.mags_sprite.flip_h == (side < 0), "side=%d count=%d use=%d idle + original facing restored" % [side, count, use])
			game.fight(DT, false, false)
		expect(game.bonk_charges == 0 and not game.bonk_ready and not game.cast_mags_bonk_rain(), "side=%d count=%d no cast at 0 charges" % [side, count])
		expect(game.hp == game.MAX_HP, "side=%d count=%d no friendly fire" % [side, count])

func test_cluster_once_per_enemy() -> void:
	setup_mags(Vector2(360.0, 447.0), 1)
	# Three enemies packed within 52px of each other: splash overlaps, but each is hit once.
	var a: Sprite2D = game.spawn_thug(Vector2(520.0, 447.0), 1, 6, true, "right")
	var b: Sprite2D = game.spawn_thug(Vector2(545.0, 447.0), 1, 6, true, "right")
	var c: Sprite2D = game.spawn_thug(Vector2(540.0, 470.0), 1, 6, true, "right")
	var pins := {a: a.position, b: b.position, c: c.position}
	for e in pins:
		e.next_attack = 99.0
	expect(game.cast_mags_bonk_rain(), "cluster cast succeeds")
	var impacts: Array = run_cast(pins, 185, false)
	expect(impacts.size() == 3, "cluster of 3 enemies -> 3 asteroids (got %d)" % impacts.size())
	expect(a.get_meta("life") == 5 and b.get_meta("life") == 5 and c.get_meta("life") == 5,
		"overlapping splash still hits each enemy once (got %d,%d,%d)" % [a.get_meta("life"), b.get_meta("life"), c.get_meta("life")])

func test_boss_and_miniboss_resistance() -> void:
	setup_mags(Vector2(300.0, 447.0), 1)
	var boss: Sprite2D = game.spawn_thug(Vector2(450.0, 447.0), 1, 20, true, "right")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 20)
	var mini: Sprite2D = game.spawn_thug(Vector2(640.0, 447.0), 1, 10, true, "right")
	mini.set_meta("rank", "miniboss")
	mini.set_meta("max_hp", 10)
	var pins := {boss: boss.position, mini: mini.position}
	for e in pins:
		e.next_attack = 99.0
	expect(game.cast_mags_bonk_rain(), "cast with boss + miniboss succeeds")
	var flags := {"kd": false, "lean": false}
	var impacts: Array = run_cast(pins, 185, false, func(_t: int):
		if boss.reaction.is_grounded():
			flags["kd"] = true
		if boss.reaction.is_leaning():
			flags["lean"] = true
	)
	expect(impacts.size() == 2, "boss + miniboss -> 2 asteroids (got %d)" % impacts.size())
	expect(not flags["kd"] and flags["lean"], "boss resists knockdown and takes lean stagger")
	expect(boss.get_meta("life") == 19, "boss takes 1 (20 -> 19, got %d)" % boss.get_meta("life"))
	expect(mini.get_meta("life") == 9, "miniboss takes 1 (10 -> 9, got %d)" % mini.get_meta("life"))

func test_multiplayer_compatibility() -> void:
	setup_mags(Vector2(260.0, 447.0), 1)
	expect(game.configure_multiplayer_inputs(2).size() == 2, "multiplayer 2-player inputs configured")
	var p2_anchor := Node2D.new()
	p2_anchor.position = Vector2(560.0, 447.0)
	game.get_node("Actors").add_child(p2_anchor)
	var p2_sprite := preload("res://Mags/mags.gd").new()
	p2_anchor.add_child(p2_sprite)
	var p2_ctrl = game.create_coop_bonk_rain(1, p2_anchor, p2_sprite)
	var e1: Sprite2D = game.spawn_thug(Vector2(380.0, 447.0), 1, 6, true, "right")
	var e2: Sprite2D = game.spawn_thug(Vector2(660.0, 447.0), 1, 6, true, "right")
	var pins := {e1: e1.position, e2: e2.position}
	for e in pins:
		e.next_attack = 99.0

	expect(game.cast_mags_bonk_rain(), "P1 casts BONK Rain")
	expect(not paused, "SceneTree is NOT paused during BONK Rain")
	expect(game.mags_bonk_rain.rain.rock_count() == 2, "P1 rain has one asteroid per on-screen enemy (2)")
	expect(game.bonk_charges == 2 and p2_ctrl.get_charges() == 3, "independent charges (P1=%d, P2=%d)" % [game.bonk_charges, p2_ctrl.get_charges()])
	for _tick in 25:
		pin_all(pins)
		p2_anchor.position.x += 2.0
		game.fight(DT, false, false)
	expect(p2_anchor.position.x > 600.0, "P2 keeps moving while P1 casts")
	var struck: Array = game.resolve_coop_strike("comet_eclipse", 1, Vector2(610.0, 447.0), 1)
	expect(struck.has(e2), "other player can fight while P1 casts")
	expect(game.cast_coop_bonk_rain(1, p2_anchor.position, 1), "P2 independently activates BONK Rain")
	expect(p2_ctrl.rain.rock_count() == 2, "P2 rain has one asteroid per on-screen enemy (2)")
	expect(p2_ctrl.get_charges() == 2 and game.bonk_charges == 2, "both players independently hold 2 charges")
	for _tick in 190:
		pin_all(pins)
		game.fight(DT, false, false)
	expect(e1.get_meta("life") == 4, "e1 hit once by P1 rain and once by P2 rain (6 -> 4, got %d)" % e1.get_meta("life"))
	expect(e2.get_meta("life") == 3, "e2 hit by P1 rain, co-op strike, P2 rain (6 -> 3, got %d)" % e2.get_meta("life"))

	p2_ctrl.cleanup()
	p2_ctrl.queue_free()
	p2_anchor.queue_free()
	game.coop_bonk_rains.erase(1)
	game.configure_multiplayer_inputs(1)



func real_key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func real_tap(code: Key) -> void:
	real_key(code, true)
	await process_frame
	real_key(code, false)
	await process_frame

func real_frames(n: int) -> void:
	for _i in n:
		await process_frame

func visible_enemy_count() -> int:
	var n := 0
	for e in game.enemies:
		if game.bonk_rain_enemy_on_screen(e, game.bonk_rain_screen_rect()):
			n += 1
	return n

func feet_inside_count() -> int:
	var n := 0
	for e in game.enemies:
		if game.bonk_rain_screen_rect().has_point(e.position):
			n += 1
	return n

func wait_rain_done() -> void:
	for _i in 1200:
		await process_frame
		if not game.is_mags_bonk_rain_active():
			return

func enter_wave1_as_mags() -> void:
	game.reset_wave()
	game.select_character("enter2credits")
	game.feet = Vector2(152, 397)
	await real_frames(2)
	game.get_node("HUD/Display").open_hero_select()   # F2 > HERO > Enter
	await real_tap(KEY_2)
	real_key(KEY_D, true)
	var n := 0
	while not game.wave_active and n < 900:
		await process_frame
		n += 1
	real_key(KEY_D, false)
	await process_frame

# Real gameplay input: Mags via F1 -> 2, walks into Wave 1, presses K while thugs
# are visibly walking in but their feet are still outside the camera rectangle.
func test_real_wave_entry_input() -> void:
	game.set_process(true)
	await enter_wave1_as_mags()
	expect(game.is_mags(), "F1 -> 2 selects Mags")
	var guard := 0
	while feet_inside_count() > 0 or visible_enemy_count() < 3:
		await process_frame
		guard += 1
		if guard > 600:
			break
	var visible := visible_enemy_count()
	print("wave1 entry: enemies=%d feet_inside=%d visible=%d targets=%d" % [game.enemies.size(), feet_inside_count(), visible, game.get_bonk_rain_targets().size()])
	expect(visible > feet_inside_count(), "during Wave 1 entry visible thugs have feet outside the view (feet=%d visible=%d)" % [feet_inside_count(), visible])
	expect(game.get_bonk_rain_targets().size() == visible, "targets include every visible entering thug")
	expect(game.bonk_ready, "BONK ready while entering thugs are visible")
	await real_tap(KEY_K)
	await real_frames(2)
	expect(game.is_mags_bonk_rain_active() and game.bonk_charges == 2, "K during Wave 1 entry starts BONK Rain")
	expect(game.mags_bonk_rain.rain.rock_count() == visible, "one asteroid per visible enemy (%d, got %d)" % [visible, game.mags_bonk_rain.rain.rock_count()])
	await wait_rain_done()
	expect(not game.is_mags_bonk_rain_active(), "rain finished")

	# Hold K from the first frame of Wave 6, when every thug is still fully off screen.
	game.reset_wave()
	game.feet = Vector2(152, 397)
	game.select_character("mags_noctis")
	await real_frames(2)
	game.wave_index = 5
	game.feet = Vector2(2000, 447)
	game.refresh()
	await real_frames(2)
	if not game.wave_active:
		game.start_wave()
	await process_frame
	var vis0 := visible_enemy_count()
	expect(game.wave_active and game.enemies.size() == 4 and vis0 == 0, "Wave 6 first frame: 4 thugs, none visible yet (visible=%d)" % vis0)
	expect(not game.bonk_ready, "BONK not shown ready while no enemy is visible")
	real_key(KEY_K, true)
	await real_frames(3)
	expect(not game.is_mags_bonk_rain_active() and game.bonk_charges == 3, "held K before any thug is visible does not spend a charge")
	var started := false
	for _i in 600:
		await process_frame
		if game.is_mags_bonk_rain_active():
			started = true
			break
	expect(started and game.bonk_charges == 2, "still-held K starts BONK Rain once entering thugs become visible")
	await wait_rain_done()
	await real_frames(30)
	expect(not game.is_mags_bonk_rain_active() and game.bonk_charges == 2, "held K does not repeat after the rain ends")
	real_key(KEY_K, false)
	await real_frames(2)

	# A tapped and released K while every enemy is fully off screen is not queued.
	game.reset_wave()
	game.select_character("mags_noctis")
	game.wave_active = true
	await real_frames(2)
	for e in game.enemies.duplicate():
		game.enemies.erase(e)
		e.queue_free()
	await real_frames(2)
	var view: Rect2 = game.bonk_rain_screen_rect()
	var far: Sprite2D = game.spawn_thug(Vector2(view.end.x + 300.0, 447.0), 1, 6, true, "right")
	var below: Sprite2D = game.spawn_thug(Vector2(view.position.x + 400.0, view.end.y + 200.0), 1, 6, true, "bottom")
	far.next_attack = 99.0
	below.next_attack = 99.0
	await process_frame
	for e in game.enemies:
		print("  off enemy ", e.position, " on=", game.bonk_rain_enemy_on_screen(e, game.bonk_rain_screen_rect()))
	print("  off view ", game.bonk_rain_screen_rect(), " ready=", game.bonk_ready, " charges=", game.bonk_charges, " mags=", game.is_mags())
	expect(visible_enemy_count() == 0 and not game.bonk_ready, "fully off-screen enemies are not targets and BONK is not ready")
	await real_tap(KEY_K)
	await real_frames(5)
	expect(game.bonk_charges == 3 and not game.is_mags_bonk_rain_active(), "tapped K with no visible enemy spends nothing")
	far.position = Vector2(view.end.x - 200.0, 447.0)
	below.position = Vector2(view.position.x + 400.0, 470.0)
	far.next_attack = 99.0
	below.next_attack = 99.0
	await real_frames(3)
	expect(visible_enemy_count() == 2, "both enemies now visible")
	expect(not game.is_mags_bonk_rain_active() and game.bonk_charges == 3, "released early K press is not queued for later")
	await real_tap(KEY_K)
	await real_frames(2)
	expect(game.is_mags_bonk_rain_active() and game.bonk_charges == 2, "fresh K press once enemies are visible works")
	expect(game.mags_bonk_rain.rain.rock_count() == 2, "two visible enemies -> two asteroids")
	await wait_rain_done()
	game.set_process(false)


# Homing: enemies walk freely (unpinned) during the cast.
func test_homing_moving_enemies(side: int) -> void:
	var cam_left: float = game.get_node("Camera").position.x - 480.0
	setup_mags(Vector2(cam_left + 480.0, 447.0), side)
	for old in game.enemies.duplicate() + game.corpses.duplicate():
		if is_instance_valid(old):
			old.free()
	game.enemies.clear()
	game.corpses.clear()
	cam_left = game.get_node("Camera").position.x - 480.0
	var foes: Array = []
	# Enemies start on both sides of Mags and keep walking toward her during the cast.
	var spots := [Vector2(200.0, 420.0), Vector2(760.0, 470.0), Vector2(250.0, 505.0), Vector2(720.0, 400.0)]
	if side < 0:
		for k in spots.size():
			spots[k] = Vector2(960.0 - spots[k].x, spots[k].y)
	for s in spots:
		var p: Vector2 = s + Vector2(cam_left, 0.0)
		var e: Sprite2D = game.spawn_thug(p, 1, 9, true, "right")
		foes.append(e)
	var start := {}
	for e in foes:
		start[e] = e.position
	print("  homing side=%d view=%s charges=%d enemies=%d targets=%d active=%s" % [side, str(game.bonk_rain_screen_rect()), game.bonk_charges, game.enemies.size(), game.get_bonk_rain_targets().size(), game.is_mags_bonk_rain_active()])
	expect(game.cast_mags_bonk_rain(), "side=%d homing cast succeeds" % side)
	var fx = game.mags_bonk_rain
	expect(fx.assigned.size() == 4 and fx.rain.rock_count() == 4, "side=%d four asteroids assigned to four visible enemies" % side)
	var impacts: Array = []
	var cb := func(p: Vector2, _r: float, idx: int, _f: int):
		impacts.append({"i": idx, "p": p})
	fx.rock_impact.connect(cb)
	var track_err := 0.0
	var frozen_slide := 0.0
	var landed_at := {}
	var kd := {}
	for _tick in 200:
		game.fight(DT, false, false)
		for i in fx.assigned.size():
			var e = fx.assigned[i]
			if i >= fx.landed.size():
				continue
			if not fx.landed[i] and is_instance_valid(e) and game.enemies.has(e):
				track_err = maxf(track_err, fx.rain.marks[i].distance_to(e.position))
			if fx.landed[i] and not landed_at.has(i):
				landed_at[i] = fx.rain.marks[i]
			elif fx.landed[i]:
				frozen_slide = maxf(frozen_slide, fx.rain.marks[i].distance_to(landed_at[i]))
		for e in foes:
			if is_instance_valid(e) and e.reaction != null and (e.reaction.is_grounded() or e.reaction.is_defeated()):
				kd[e] = true
	fx.rock_impact.disconnect(cb)
	expect(impacts.size() == 4, "side=%d four asteroids landed (got %d)" % [side, impacts.size()])
	expect(track_err < 0.01, "side=%d every falling asteroid + ring tracked its moving enemy (max error %.2f)" % [side, track_err])
	expect(frozen_slide < 0.01, "side=%d impact point stays frozen after landing (slide %.2f)" % [side, frozen_slide])
	var moved_far := true
	var hit_at_new := true
	for im in impacts:
		var e = fx.assigned[im["i"]]
		var moved: float = start[e].distance_to(im["p"])
		if moved < 40.0:
			moved_far = false
		print("  side=%d rock %d: cast at %s, impact at %s, moved %.1f px, enemy now %s" % [side, im["i"], str(start[e].round()), str(im["p"].round()), moved, str(e.position.round()) if is_instance_valid(e) else "freed"])
	expect(moved_far, "side=%d each asteroid impacted far from its initial cast position" % side)
	var all_hit := true
	for e in foes:
		if not is_instance_valid(e) or e.get_meta("life") != 8:
			all_hit = false
	expect(all_hit, "side=%d every moving enemy took exactly 1 damage" % side)
	expect(kd.size() == 4, "side=%d every moving enemy was knocked down (%d/4)" % [side, kd.size()])

func test_homing_enemy_dies_mid_fall() -> void:
	var cam_left2: float = game.get_node("Camera").position.x - 480.0
	setup_mags(Vector2(cam_left2 + 480.0, 447.0), 1)
	for old in game.enemies.duplicate() + game.corpses.duplicate():
		if is_instance_valid(old):
			old.free()
	game.enemies.clear()
	game.corpses.clear()
	cam_left2 = game.get_node("Camera").position.x - 480.0
	var a: Sprite2D = game.spawn_thug(Vector2(cam_left2 + 300.0, 440.0), 1, 9, true, "right")
	var b: Sprite2D = game.spawn_thug(Vector2(cam_left2 + 680.0, 460.0), 1, 9, true, "right")
	expect(game.cast_mags_bonk_rain(), "mid-fall death cast succeeds")
	var fx = game.mags_bonk_rain
	var idx_a: int = fx.assigned.find(a)
	expect(idx_a >= 0 and fx.assigned.size() == 2, "enemy a assigned an asteroid")
	var impacts: Array = []
	var cb := func(p: Vector2, _r: float, idx: int, _f: int):
		impacts.append({"i": idx, "p": p})
	fx.rock_impact.connect(cb)
	for _tick in 30:
		game.fight(DT, false, false)
	# Kill a mid-fall (as Rosa's flames or a teammate would) and free it immediately.
	var last: Vector2 = a.position
	game.enemies.erase(a)
	a.free()
	var clean := true
	for _tick in 180:
		game.fight(DT, false, false)
		if idx_a < fx.rain.marks.size() and fx.rain.marks[idx_a].distance_to(last) > 0.01:
			clean = false
	fx.rock_impact.disconnect(cb)
	var a_impact := Vector2.INF
	for im in impacts:
		if im["i"] == idx_a:
			a_impact = im["p"]
	expect(clean, "mark of the defeated enemy stayed frozen at its last position %s" % str(last))
	expect(a_impact.distance_to(last) < 0.01, "asteroid of the defeated enemy landed at its last position (impact %s, last %s)" % [str(a_impact), str(last)])
	expect(impacts.size() == 2, "both asteroids landed cleanly (got %d)" % impacts.size())
	expect(is_instance_valid(b) and b.get_meta("life") == 8, "surviving enemy still tracked and hit once")
	expect(not game.is_mags_bonk_rain_active(), "cast finished cleanly after mid-fall death")

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	hud = game.get_node("HUD/Display")
	test_assets_and_layers()
	test_count_scales_with_enemies(1)
	test_count_scales_with_enemies(-1)
	test_cluster_once_per_enemy()
	test_boss_and_miniboss_resistance()
	test_multiplayer_compatibility()
	await test_real_wave_entry_input()
	test_homing_moving_enemies(1)
	test_homing_moving_enemies(-1)
	test_homing_enemy_dies_mid_fall()
	print("BONK_RAIN_CHECK_OK" if failures == 0 else "BONK_RAIN_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
