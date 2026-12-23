extends SceneTree
# Headless verification for Mags Noctis playable character integration.
var game
var hud
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func tap(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()

func check_registration_and_selection() -> void:
	var roster: Array = game.get_registered_characters()
	expect(roster.size() >= 2, "at least two playable characters registered")
	expect(game.character_id == "enter2credits", "Enter2Credits remains the default character on load")
	expect(game.hero.visible and not game.mags_sprite.visible, "Enter2Credits sprite visible by default")

	expect(game.select_character("mags_noctis"), "can select Mags Noctis")
	expect(game.is_mags(), "Mags Noctis is active")
	expect(not game.hero.visible and game.mags_sprite.visible, "Mags sprite visible and Panda sprite hidden")

	# F1 character select overlay
	hud.open_hero_select()   # F2 > HERO > Enter
	expect(hud.selecting_character, "the hero picker opens")
	tap(KEY_1)
	expect(not hud.selecting_character and game.character_id == "enter2credits", "key 1 selects Enter2Credits")
	game.cycle_character()
	expect(game.character_id == "mags_noctis", "cycling heroes goes to Mags Noctis")

	# Independent multiplayer input configuration
	var inputs: Array = game.configure_multiplayer_inputs(2)
	expect(inputs.size() == 2, "multiplayer configures two independent player slots")
	var p1 = inputs[0]
	var p2 = inputs[1]
	expect(p1.joypad_device == 0 and p2.joypad_device == 1, "dedicated joypad slots for P1 and P2")
	var overlap := false
	for k in p1.left_keys + p1.right_keys + p1.up_keys + p1.down_keys + p1.attack_keys + p1.special_keys + p1.support_keys:
		if k in p2.left_keys + p2.right_keys + p2.up_keys + p2.down_keys + p2.attack_keys + p2.special_keys + p2.support_keys:
			overlap = true
	expect(not overlap, "P1 and P2 multiplayer keyboard bindings are completely independent")
	# Restore solo input for remaining checks
	game.configure_multiplayer_inputs(1)

func check_sprites_and_proportions() -> void:
	game.select_character("mags_noctis")
	var ms: AnimatedSprite2D = game.mags_sprite
	expect(ms.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Mags uses nearest-neighbor texture filtering")
	expect(ms.offset == Vector2(0, -84), "Mags offset anchors feet at y=180 to node origin")
	expect(ms.position == Vector2.ZERO, "Mags sprite stays at player feet origin")

	# Inspect pixel bounding boxes across all frames to verify ~108 px standing height,
	# consistent foot baseline (y=180), grounded upward finisher, and red sword trail.
	var walk_img: Image = preload("res://Mags/Mags-Walk.png").get_image()
	var combo_img: Image = preload("res://Mags/Mags-Combo.png").get_image()
	var summon_img: Image = preload("res://Mags/Mags-Summon.png").get_image()

	var all_feet_consistent := true
	var walk_h := 0
	for i in 8:
		var region := walk_img.get_region(Rect2i((i % 4) * 256, (i / 4) * 192, 256, 192))
		var used := region.get_used_rect()
		if used.end.y != 180:
			all_feet_consistent = false
		if i == 0:
			walk_h = used.size.y

	var idle_h := 0
	var finisher_bottom := 0
	var red_trail_frames := 0
	for i in 12:
		var region := combo_img.get_region(Rect2i((i % 4) * 320, (i / 4) * 192, 320, 192))
		var used := region.get_used_rect()
		if used.end.y != 180:
			all_feet_consistent = false
		if i == 0:
			idle_h = used.size.y
		if i == 9:
			finisher_bottom = used.end.y
		if i in [2, 5, 9]:
			var found_red := false
			for y in range(used.position.y, used.end.y, 2):
				for x in range(used.position.x, used.end.x, 2):
					var c := region.get_pixel(x, y)
					if c.a > 0.5 and c.r > 0.7 and c.g < 0.35 and c.b < 0.35:
						found_red = true
						break
				if found_red:
					break
			if found_red:
				red_trail_frames += 1

	for i in 12:
		var region := summon_img.get_region(Rect2i((i % 4) * 256, (i / 4) * 192, 256, 192))
		var used := region.get_used_rect()
		if used.end.y != 180:
			all_feet_consistent = false

	expect(walk_h == 108 and idle_h == 108, "Mags standing height is 108 px (walk=%d, idle=%d)" % [walk_h, idle_h])
	expect(all_feet_consistent, "all Walk/Combo/Summon frames share foot baseline y=180")
	expect(finisher_bottom == 180, "upward finisher keeps both feet grounded at y=180")
	expect(red_trail_frames == 3, "red sword trails preserved on all 3 damage frames (%d/3)" % red_trail_frames)

func check_walking_and_facing() -> void:
	game.reset_wave()
	game.select_character("mags_noctis")
	game.feet = Vector2(300, 447)
	game.refresh()

	# Walk right and verify all 8 walk frames play
	var seen_frames := {}
	game.hero.flip_h = false
	var dt := 1.0 / 60.0
	for _i in 60:
		game.step = Vector2(game.PLAYER_SPEED.x * dt, 0.0)
		game.feet += game.step
		game.refresh()
		game.fight(dt, false)
		expect(game.mags_sprite.animation == &"walk", "walk animation active while moving")
		seen_frames[game.mags_sprite.frame] = true
	expect(seen_frames.size() == 8, "all 8 walk frames played (%d/8)" % seen_frames.size())
	expect(not game.mags_sprite.flip_h and game.feet.x > 400.0, "moved right facing right")

	# Walk left and verify mirroring
	var before_x: float = game.feet.x
	game.hero.flip_h = true
	for _i in 30:
		game.step = Vector2(-game.PLAYER_SPEED.x * dt, 0.0)
		game.feet += game.step
		game.refresh()
		game.fight(dt, false)
	expect(game.mags_sprite.flip_h and game.feet.x < before_x, "mirrored when facing left")

	# Walk up, down, diagonal
	var before_y: float = game.feet.y
	game.step = Vector2(0.0, -game.PLAYER_SPEED.y * dt)
	game.feet += game.step
	game.refresh()
	expect(game.feet.y < before_y, "moves up across depth")
	game.step = Vector2(game.PLAYER_SPEED.x * dt, game.PLAYER_SPEED.y * dt).limit_length(game.PLAYER_SPEED.x * dt)
	game.feet += game.step
	game.refresh()
	expect(game.mags_sprite.position == Vector2.ZERO and game.mags_sprite.offset == Vector2(0, -84), "consistent foot position while moving")

	# Stop moving -> returns to idle
	game.step = Vector2.ZERO
	game.fight(dt, false)
	expect(game.mags_sprite.animation == &"idle", "returns to idle when stationary")

func check_combo_timing_and_buffering() -> void:
	for fps in [30, 60, 120]:
		var dt := 1.0 / float(fps)
		game.reset_wave()
		game.select_character("mags_noctis")
		game.feet = Vector2(300, 447)
		game.hero.flip_h = false
		game.refresh()
		var start_y: float = game.feet.y

		var hit_frames: Array[int] = []
		var hit_numbers: Array[int] = []
		var on_hit := func(num: int):
			hit_numbers.append(num)
			hit_frames.append(game.mags_sprite.frame)
		game.mags_sprite.sword_hit.connect(on_hit)

		var seen_combo_frames: Array[int] = []
		var elapsed := 0.0
		var grounded := true
		for _step in int(fps * 2):
			game.yo_taps += 1; game.fight(dt, true)
			elapsed += dt
			if game.mags_sprite.animation == &"combo":
				if seen_combo_frames.is_empty() or seen_combo_frames[-1] != game.mags_sprite.frame:
					seen_combo_frames.append(game.mags_sprite.frame)
				if absf(game.feet.y - start_y) > 0.001 or game.mags_sprite.position.y != 0.0:
					grounded = false
			elif not seen_combo_frames.is_empty():
				break

		game.mags_sprite.sword_hit.disconnect(on_hit)
		expect(hit_numbers == [1, 2, 3], "fps=%d emitted strikes [1,2,3] (got %s)" % [fps, str(hit_numbers)])
		expect(hit_frames == [2, 5, 9], "fps=%d damage frames are [2, 5, 9] (got %s)" % [fps, str(hit_frames)])
		expect(seen_combo_frames.has(10) and seen_combo_frames.has(11), "fps=%d played resheathe frames 10-11" % fps)
		expect(game.mags_sprite.animation == &"idle", "fps=%d returned to idle after resheathe" % fps)
		expect(grounded, "fps=%d stayed grounded during upward finisher" % fps)
		expect(absf(elapsed - 1.0) <= dt * 2.5, "fps=%d 12-frame combo at 12 FPS takes ~1.0s (got %.3f)" % [fps, elapsed])
		print("combo fps=%d duration=%.3fs frames=%s hits=%s" % [fps, elapsed, str(seen_combo_frames), str(hit_frames)])

	# Test combo input buffering (single tap stops after Strike 1, second tap chains into Strike 2)
	game.reset_wave()
	game.select_character("mags_noctis")
	var dt60 := 1.0 / 60.0
	var buffered_hits: Array[int] = []
	var cb := func(num: int): buffered_hits.append(num)
	game.mags_sprite.sword_hit.connect(cb)
	game.yo_taps = 1
	for _i in 24:
		game.fight(dt60, false)
	expect(buffered_hits == [1] and not game.mags_sprite.is_attacking(), "single tap stops cleanly after strike 1")
	# Tap again within link window -> chains into Strike 2
	game.yo_taps = 1
	for _i in 24:
		game.fight(dt60, false)
	expect(buffered_hits == [1, 2], "second tap within link window chains into strike 2")
	game.mags_sprite.sword_hit.disconnect(cb)

func check_reach_behind_and_multi_enemy() -> void:
	var dt := 1.0 / 60.0
	for lane in 3:
		var ly: float = game.lane_y(300.0, lane)
		var sc: float = game.depth_scale(ly)
		var world_reach: float = 90.0 * sc
		for side in [1, -1]:
			game.reset_wave()
			game.select_character("mags_noctis")
			game.mags_sprite.strike_knockback = [0.0, 0.0, 0.0] # isolate reach without pushing out
			game.feet = Vector2(450.0, ly)
			game.hero.flip_h = side < 0
			game.refresh()

			var inside: Sprite2D = game.spawn_thug(Vector2(450.0 + side * (55.0 * sc), ly), lane, 10, false, "right")
			var near_edge: Sprite2D = game.spawn_thug(Vector2(450.0 + side * (world_reach - 2.0), ly), lane, 10, false, "right")
			var outside: Sprite2D = game.spawn_thug(Vector2(450.0 + side * (150.0 * sc), ly), lane, 10, false, "right")
			var behind: Sprite2D = game.spawn_thug(Vector2(450.0 - side * (50.0 * sc), ly), lane, 10, false, "left")
			var other_lane: int = 1 if lane == 0 else 0
			var off_lane: Sprite2D = game.spawn_thug(Vector2(450.0 + side * (55.0 * sc), game.lane_y(450.0, other_lane)), other_lane, 10, false, "right")

			# Run full 3-hit combo while pinning thugs in place so AI doesn't walk them in/out
			var pins := {
				inside: inside.position,
				near_edge: near_edge.position,
				outside: outside.position,
				behind: behind.position,
				off_lane: off_lane.position,
			}
			for _i in 62:
				for e in pins:
					e.position = pins[e]
					e.next_attack = 99.0   # reach test: thugs don't hit back (that would break the combo)
				game.yo_taps += 1; game.fight(dt, true)
				if not game.mags_sprite.is_attacking() and _i > 10:
					break

			expect(inside.get_meta("life") == 7, "lane=%d side=%d inside(55px) took 3 hits (1 per strike), hp=%d" % [lane, side, inside.get_meta("life")])
			expect(near_edge.get_meta("life") == 7, "lane=%d side=%d near_edge(90px) took 3 hits (multi-enemy), hp=%d" % [lane, side, near_edge.get_meta("life")])
			expect(outside.get_meta("life") == 10, "lane=%d side=%d outside(150px) took 0 hits, hp=%d" % [lane, side, outside.get_meta("life")])
			expect(behind.get_meta("life") == 10, "lane=%d side=%d behind took 0 hits, hp=%d" % [lane, side, behind.get_meta("life")])
			expect(off_lane.get_meta("life") == 10, "lane=%d side=%d other lane took 0 hits, hp=%d" % [lane, side, off_lane.get_meta("life")])

	# Restore default knockback
	game.mags_sprite.strike_knockback = [12.0, 16.0, 44.0]
	print("reach=90px multi-enemy, lane depth, and no-behind checks passed across all 3 lanes & both facings")

func check_configurable_combat() -> void:
	var dt := 1.0 / 60.0
	game.reset_wave()
	game.select_character("mags_noctis")
	game.feet = Vector2(300.0, 447.0)
	game.hero.flip_h = false
	game.refresh()

	# Configure custom damage, knockback, recovery
	game.mags_sprite.strike_damage = [2, 1, 3]
	game.mags_sprite.strike_knockback = [25.0, 15.0, 50.0]
	game.mags_sprite.combo_recovery = 0.25

	var foe: Sprite2D = game.spawn_thug(Vector2(340.0, 447.0), 1, 10, true, "right")
	var start_x: float = foe.position.x
	# Strike 1 hits on frame 2 (~10-11 ticks at 60 FPS)
	game.yo_taps = 1
	for _i in 12:
		game.fight(dt, false)
	expect(foe.get_meta("life") == 8, "configured strike 1 damage=2 applied (hp=%d)" % foe.get_meta("life"))
	expect(foe.position.x > start_x + 15.0, "configured knockback=25 pushed enemy (dx=%.1f)" % (foe.position.x - start_x))

	# Finish full combo and verify recovery=0.25s blocks immediate re-attack
	game.reset_wave()
	game.select_character("mags_noctis")
	game.mags_sprite.combo_recovery = 0.25
	for _i in 62:
		game.yo_taps += 1; game.fight(dt, true)
		if not game.mags_sprite.is_attacking() and _i > 10:
			break
	expect(game.mags_sprite.is_in_recovery(), "enters configured recovery window after combo")
	# Hold attack during first 0.15s of recovery -> must stay idle
	for _i in 9:
		game.yo_taps += 1; game.fight(dt, true)
	expect(not game.mags_sprite.is_attacking(), "cannot start new combo during recovery window")
	# Advance past 0.25s -> new combo starts cleanly
	for _i in 10:
		game.yo_taps += 1; game.fight(dt, true)
	expect(game.mags_sprite.is_attacking(), "new combo starts after recovery completes")

	# Restore defaults
	game.mags_sprite.strike_damage = [1, 1, 1]
	game.mags_sprite.strike_knockback = [12.0, 16.0, 44.0]
	game.mags_sprite.combo_recovery = 0.08

func check_support_summon() -> void:
	var dt := 1.0 / 60.0
	game.reset_wave()
	game.select_character("mags_noctis")
	game.feet = Vector2(360.0, 447.0)
	game.hero.flip_h = false
	game.refresh()

	var foe: Sprite2D = game.spawn_thug(Vector2(500.0, 447.0), 1, 6, true, "right")
	var drop: Sprite2D = game.spawn_support_drop(game.feet, game.support)
	for _i in 45:
		game.step_support_drops(dt)
	expect(game.support.charges == 1 and game.support.portrait.visible, "Mags picks up Rosa support drop -> 1 charge on HUD")

	# Trigger summon
	game.step_support(dt, true)
	expect(game.mags_sprite.is_summoning() and game.mags_sprite.animation == &"summon", "Mags plays built-in silver coin toss animation")
	expect(game.toss.elapsed < 0.0, "does not trigger Panda's separate coin toss sheet")

	# Step to 0.55 s (33 ticks total -> before 0.60 s peak)
	for _i in 32:
		game.step_support(dt, false)
	expect(game.support.cast < 0.0 and game.support.charges == 1, "Rosa has NOT activated before 0.60 s coin peak")

	# Step to 0.60 s (36 ticks -> frame 9 peak!)
	for _i in 3:
		game.step_support(dt, false)
	expect(game.support.cast >= 0.0 and game.support.rose.visible, "Rosa activates at 0.60 s coin peak")
	expect(game.support.charges == 0 and not game.support.portrait.visible, "support charge consumed exactly once at peak")

	# Step past summon end (0.80 s), Rosa ignition (1.875 s), and first burn tick (+0.75 s = 2.625 s)
	for _i in 175:
		game.step_support(dt, false)
	expect(not game.mags_sprite.is_summoning(), "Mags finishes summon animation cleanly")
	expect(foe.has_meta("fire") and foe.get_meta("life") < 6, "Rosa flame burn ignites and damages enemy")
	print("support summon activated at 0.60s peak, consumed 1 charge, Rosa burn active (foe hp=%d)" % foe.get_meta("life"))

func check_enter2credits_still_works() -> void:
	var dt := 1.0 / 60.0
	game.reset_wave()
	game.select_character("enter2credits")
	game.feet = Vector2(240.0, 447.0)
	game.hero.flip_h = false
	game.refresh()
	var foe: Sprite2D = game.spawn_thug(Vector2(300.0, 447.0), 1, 3, false, "right")
	game.yo_taps += 1; game.fight(dt, true)
	for _i in 19:
		game.fight(dt, false)
	expect(foe.get_meta("life") == 2, "Enter2Credits yo-yo still works after switching back")

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	hud = game.get_node("HUD/Display")

	check_registration_and_selection()
	check_sprites_and_proportions()
	check_walking_and_facing()
	check_combo_timing_and_buffering()
	check_reach_behind_and_multi_enemy()
	check_configurable_combat()
	check_support_summon()
	check_enter2credits_still_works()

	print("MAGS_OK" if failures == 0 else "MAGS_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
