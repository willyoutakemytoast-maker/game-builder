extends SceneTree

const Characters := preload("res://characters.gd")
const EVaScript := preload("res://EVa/eva.gd")

func _init() -> void:
	call_deferred("_run")

var failures := 0

func _fail(msg: String) -> void:
	failures += 1
	printerr("EVA CHECK FAILED: ", msg)

func _assert_cond(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)

func _run() -> void:
	# 1. Verify all 3 approved sprite sheets (320x192 cells), no edge clipping, and consistent foot alignment near y=180.
	var walk_img: Image = preload("res://EVa/EVa-Walk.png").get_image()
	var combo_img: Image = preload("res://EVa/EVa-Combo.png").get_image()
	var summon_img: Image = preload("res://EVa/EVa-Summon.png").get_image()
	_assert_cond(walk_img.get_width() == 1280 and walk_img.get_height() == 384, "EVa-Walk.png must be 1280x384")
	_assert_cond(combo_img.get_width() == 1280 and combo_img.get_height() == 768, "EVa-Combo.png must be 1280x768")
	_assert_cond(summon_img.get_width() == 1280 and summon_img.get_height() == 576, "EVa-Summon.png must be 1280x576")

	for i in 8:
		var reg := walk_img.get_region(Rect2i((i % 4) * 320, (i / 4) * 192, 320, 192))
		var used := reg.get_used_rect()
		_assert_cond(used.position.x > 0 and used.end.x < 320 and used.position.y > 0 and used.end.y < 192, "EVa-Walk frame %d clips cell edge: %s" % [i, used])
		_assert_cond(used.end.y == 180, "EVa-Walk frame %d end.y=%d expected 180" % [i, used.end.y])
		_assert_cond(used.size.y >= 92 and used.size.y <= 102, "EVa-Walk frame %d height=%d out of range" % [i, used.size.y])

	for i in 16:
		var reg := combo_img.get_region(Rect2i((i % 4) * 320, (i / 4) * 192, 320, 192))
		var used := reg.get_used_rect()
		_assert_cond(used.position.x > 0 and used.end.x < 320 and used.position.y > 0 and used.end.y < 192, "EVa-Combo frame %d clips cell edge: %s" % [i, used])
		var feet_band := reg.get_region(Rect2i(120, 0, 80, 192)).get_used_rect()
		_assert_cond(feet_band.end.y >= 179 and feet_band.end.y <= 180, "EVa-Combo frame %d feet end.y=%d expected 179..180" % [i, feet_band.end.y])
		if i == 0 or i == 15:
			_assert_cond(used.size.y >= 92 and used.size.y <= 102, "EVa-Combo stance frame %d height=%d" % [i, used.size.y])

	for i in 12:
		var reg := summon_img.get_region(Rect2i((i % 4) * 320, (i / 4) * 192, 320, 192))
		var used := reg.get_used_rect()
		_assert_cond(used.position.x > 0 and used.end.x < 320 and used.position.y > 0 and used.end.y < 192, "EVa-Summon frame %d clips cell edge: %s" % [i, used])
		_assert_cond(used.end.y == 180, "EVa-Summon frame %d end.y=%d expected 180" % [i, used.end.y])

	# 2. Boot Zone 1 scene and verify 5-character roster (Bowman preserved, not Azrael) + selection.
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	_assert_cond(Characters.count() >= 5, "expected at least 5 registered characters, got %d" % Characters.count())
	_assert_cond(Characters.is_registered(Characters.EVA_ID), "e_va missing from registry")
	_assert_cond(Characters.get_by_id(Characters.BOWMAN_ID)["name"] == "Bowman", "Bowman must remain named Bowman")
	_assert_cond(game.character_id == Characters.ENTER2CREDITS_ID, "default character must remain Enter2Credits")
	_assert_cond(game.current_move_speed() == game.PLAYER_SPEED, "default character must keep host PLAYER_SPEED")

	_assert_cond(game.cycle_character() == Characters.MAGS_NOCTIS_ID, "1st Tab cycle -> mags_noctis")
	_assert_cond(game.current_move_speed() == game.PLAYER_SPEED, "Mags must keep host PLAYER_SPEED")
	_assert_cond(game.cycle_character() == Characters.COMET_ECLIPSE_ID, "2nd Tab cycle -> comet_eclipse")
	_assert_cond(game.cycle_character() == Characters.BOWMAN_ID, "3rd Tab cycle -> bowman")
	_assert_cond(game.cycle_character() == Characters.EVA_ID, "4th Tab cycle -> e_va")
	_assert_cond(game.is_eva() and game.eva_sprite.visible and not game.hero.visible and not game.mags_sprite.visible and not game.comet_sprite.visible and not game.bowman_sprite.visible, "E-Va visibility mismatch")
	_assert_cond(game.current_move_speed() == Vector2(140.0, 90.0), "E-Va move speed must be (140, 90), got %s" % game.current_move_speed())
	var wrapped_id := ""
	for _wrap in range(Characters.count() - 4):
		wrapped_id = game.cycle_character()
	_assert_cond(wrapped_id == Characters.ENTER2CREDITS_ID, "cycling through remaining roster -> wrap to enter2credits")

	var hud := game.get_node("HUD/Display")
	hud.open_hero_select()   # F2 > HERO > Enter opens the picker
	_assert_cond(hud.selecting_character, "the hero picker opens")
	var key5 := InputEventKey.new()
	key5.keycode = KEY_5
	key5.pressed = true
	hud._input(key5)
	_assert_cond(not hud.selecting_character and game.is_eva(), "KEY_5 should select E-Va and close overlay")

	hud.open_hero_select()
	var key_up := InputEventKey.new()
	key_up.keycode = KEY_UP
	key_up.pressed = true
	hud._input(key_up)
	var key_down := InputEventKey.new()
	key_down.keycode = KEY_DOWN
	key_down.pressed = true
	hud._input(key_down)
	var key_enter := InputEventKey.new()
	key_enter.keycode = KEY_ENTER
	key_enter.pressed = true
	hud._input(key_enter)
	_assert_cond(not hud.selecting_character and game.is_eva(), "Up/Down + Enter should confirm E-Va")

	# 3. Verify 8-frame walk cycle at 7 FPS, nearest-neighbor filtering, and SpriteFrames speeds.
	_assert_cond(game.eva_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest-neighbor filtering required")
	_assert_cond(game.eva_sprite.offset == Vector2(0, -84), "offset must be (0, -84)")
	_assert_cond(is_equal_approx(game.eva_sprite.sprite_frames.get_animation_speed(&"walk"), 7.0), "walk speed in EVa.tres must be 7 FPS")
	_assert_cond(is_equal_approx(game.eva_sprite.sprite_frames.get_animation_speed(&"combo"), 15.0), "combo speed in EVa.tres must be 15 FPS")
	_assert_cond(is_equal_approx(game.eva_sprite.sprite_frames.get_animation_speed(&"summon"), 15.0), "summon speed in EVa.tres must be 15 FPS")
	_assert_cond(game.eva_sprite.sprite_frames.get_frame_count(&"walk") == 8, "walk must have 8 frames")
	_assert_cond(game.eva_sprite.sprite_frames.get_frame_count(&"combo") == 16, "combo must have 16 frames")
	_assert_cond(game.eva_sprite.sprite_frames.get_frame_count(&"summon") == 12, "summon must have 12 frames")

	var walk_frames := {}
	for _i in range(60):
		game.eva_sprite.step_walk(0.02, true) # 1.2 s > 8/7 s
		_assert_cond(game.eva_sprite.animation == &"walk", "walk animation expected")
		walk_frames[game.eva_sprite.frame] = true
	_assert_cond(walk_frames.size() == 8, "all 8 walk frames must be visited, got %d" % walk_frames.size())
	game.eva_sprite.step_walk(0.016, false)
	_assert_cond(game.eva_sprite.animation == &"idle" and game.eva_sprite.frame == 0, "stopping walk must return to idle")

	# 4. Verify 16-frame 3-hit neon green whip combo at 15 FPS across 30/60/120 FPS: hits strictly on [3, 6, 13].
	for fps in [30.0, 60.0, 120.0]:
		var dt: float = 1.0 / fps
		var ev: AnimatedSprite2D = EVaScript.new()
		root.add_child(ev)
		var hits: Array[Dictionary] = []
		ev.whip_hit.connect(func(n: int) -> void: hits.append({"n": n, "frame": ev.frame}))
		for step_i in range(int(ceil(1.6 * fps))):
			# Three separate presses (each hit needs its own press now).
			var press_at := [0, int(0.3 * fps), int(0.6 * fps)]
			var held := false
			for p in press_at:
				if step_i >= p and step_i < p + maxi(1, int(0.06 * fps)):
					held = true
			ev.step_combo(dt, held, 1 if press_at.has(step_i) else 0)
		_assert_cond(hits.size() == 3, "expected 3 hits at %.0f FPS, got %d" % [fps, hits.size()])
		if hits.size() == 3:
			_assert_cond(hits[0]["n"] == 1 and hits[0]["frame"] == 3, "hit 1 must fire on frame 3, got %s" % hits[0])
			_assert_cond(hits[1]["n"] == 2 and hits[1]["frame"] == 6, "hit 2 must fire on frame 6, got %s" % hits[1])
			_assert_cond(hits[2]["n"] == 3 and hits[2]["frame"] == 13, "hit 3 must fire on frame 13, got %s" % hits[2])
		_assert_cond(not ev.is_attacking() and not ev.busy() and ev.animation == &"idle", "combo must return to idle")
		ev.queue_free()

	# 4b. Verify tap-chained combo (separate taps with brief pauses) also hits [3, 6, 13].
	var ev_tap: AnimatedSprite2D = EVaScript.new()
	root.add_child(ev_tap)
	var tap_hits: Array[Dictionary] = []
	ev_tap.whip_hit.connect(func(n: int) -> void: tap_hits.append({"n": n, "frame": ev_tap.frame}))
	var dt60 := 1.0 / 60.0
	ev_tap.step_combo(dt60, false, 1) # tap 1
	for _i in range(24): # 0.40s -> finishes strike 1 (5 frames = 0.333s) and enters LINK_WINDOW
		ev_tap.step_combo(dt60, false, 0)
	_assert_cond(tap_hits.size() == 1 and tap_hits[0]["frame"] == 3, "tap 1 must hit on frame 3")
	ev_tap.step_combo(dt60, false, 1) # tap 2 within link window
	for _i in range(20): # 0.33s -> finishes strike 2 (4 frames = 0.267s)
		ev_tap.step_combo(dt60, false, 0)
	_assert_cond(tap_hits.size() == 2 and tap_hits[1]["frame"] == 6, "tap 2 must hit on frame 6")
	ev_tap.step_combo(dt60, false, 1) # tap 3 within link window
	for _i in range(40): # 0.67s -> finishes strike 3 (7 frames = 0.467s)
		ev_tap.step_combo(dt60, false, 0)
	_assert_cond(tap_hits.size() == 3 and tap_hits[2]["frame"] == 13, "tap 3 must hit on frame 13")
	ev_tap.queue_free()

	# 5. Verify forward-only 134 px reach, 22 px lane tolerance, multi-enemy hit, damage 1/1/2, overhead slam knockback, both facings.
	_assert_cond(is_equal_approx(game.eva_sprite.whip_reach, 134.0), "whip_reach must be 134.0")
	_assert_cond(is_equal_approx(game.eva_sprite.lane_tolerance, 22.0), "lane_tolerance must be 22.0")
	_assert_cond(game.eva_sprite.get_strike_damage(1) == 1 and game.eva_sprite.get_strike_damage(2) == 1 and game.eva_sprite.get_strike_damage(3) == 2, "default damage must be 1/1/2")
	_assert_cond(game.eva_sprite.get_strike_knockback(3) > game.eva_sprite.get_strike_knockback(2) and game.eva_sprite.get_strike_knockback(3) > game.eva_sprite.get_strike_knockback(1), "3rd strike knockback must be increased")

	game.reset_wave()
	game.select_character(Characters.EVA_ID)
	game.feet = Vector2(500.0, 440.0)
	game.actor.position = game.feet
	game.actor.scale = Vector2.ONE
	game.hero.flip_h = false
	game.eva_sprite.flip_h = false

	var ds: float = game.depth_scale(440.0)
	var thug_near = game.spawn_thug(Vector2(560.0, 440.0), 1, 6, true, "right")
	var thug_edge = game.spawn_thug(Vector2(500.0 + 132.0 * ds, 440.0 + 21.0 * ds), 1, 6, true, "right") # +132 local px, +21 local y -> HIT
	var thug_far = game.spawn_thug(Vector2(500.0 + 200.0 * ds, 440.0), 1, 6, true, "right") # beyond whip tip + body -> MISS
	var thug_lane = game.spawn_thug(Vector2(560.0, 440.0 + 34.0 * ds), 1, 6, true, "right") # +34 local y (beyond the 22 px lane) -> MISS
	var thug_back = game.spawn_thug(Vector2(440.0, 440.0), 1, 6, true, "right") # -60 px behind -> MISS

	var x0_near: float = thug_near.position.x
	game.eva_hit(1)
	var kb1: float = thug_near.position.x - x0_near
	_assert_cond(int(thug_near.get_meta("life")) == 5 and int(thug_edge.get_meta("life")) == 5, "strike 1 must damage both forward in-lane enemies once (-1)")
	_assert_cond(int(thug_far.get_meta("life")) == 6 and int(thug_lane.get_meta("life")) == 6 and int(thug_back.get_meta("life")) == 6, "out-of-range/lane/behind enemies must not be damaged")

	# Reset near enemy position so strike 3 hits cleanly and compare knockback
	thug_near.position = Vector2(560.0, 440.0)
	var x0_slam: float = thug_near.position.x
	game.eva_hit(3)
	var kb3: float = thug_near.position.x - x0_slam
	_assert_cond(int(thug_near.get_meta("life")) == 3, "strike 3 overhead slam must deal 2 damage")
	_assert_cond(kb3 > kb1 * 2.0, "strike 3 knockback (%.1f) must be much larger than strike 1 (%.1f)" % [kb3, kb1])

	# Flip facing left -> only thug_back (+60 px forward-left) should be hit
	game.hero.flip_h = true
	game.eva_sprite.flip_h = true
	var back_x0: float = thug_back.position.x
	game.eva_hit(2)
	_assert_cond(int(thug_back.get_meta("life")) == 5 and thug_back.position.x < back_x0, "left-facing strike 2 must hit and push forward-left enemy")
	_assert_cond(int(thug_near.get_meta("life")) == 3 and int(thug_far.get_meta("life")) == 6, "left-facing strike must not hit enemies behind E-Va")

	# 6. Verify 0.60 s silver coin apex Rosa summon (frame 9 @ 15 FPS) & single charge consumption.
	game.reset_wave()
	game.select_character(Characters.EVA_ID)
	game.hero.flip_h = false
	game.eva_sprite.flip_h = false
	var foe = game.spawn_thug(Vector2(420.0, 440.0), 1, 6, true, "right")
	foe.set_meta("entered", true)
	game.support.clear_charges()
	game.support.grant_charge()
	game.support.grant_charge()
	_assert_cond(game.support.charges == 2, "expected 2 support charges")
	var apex_time := -1.0
	var apex_hits: Array[int] = []
	game.eva_sprite.summon_apex.connect(func() -> void: apex_hits.append(1))
	var started: bool = game.activate_support()
	_assert_cond(started and game.is_support_tossing() and game.eva_sprite.is_summoning() and game.eva_sprite.busy(), "E-Va support summon must start")
	var elapsed := 0.0
	var dt_s := 1.0 / 60.0
	while game.is_support_tossing() and elapsed < 1.5:
		var before_charges: int = game.support.charges
		elapsed += dt_s
		game.step_support_toss(dt_s)
		if before_charges == 2 and game.support.charges == 1 and apex_time < 0.0:
			apex_time = elapsed
	_assert_cond(apex_hits.size() == 1, "summon_apex must fire exactly once, got %d" % apex_hits.size())
	_assert_cond(apex_time >= 0.58 and apex_time <= 0.62, "summon_apex must fire at ~0.60 s, got %.3f s" % apex_time)
	_assert_cond(game.support.charges == 1, "support summon must consume 1 charge, left=%d" % game.support.charges)
	_assert_cond(game.support.cast >= 0.0, "Rosa support & green flames must be active after E-Va coin apex")
	_assert_cond(not game.is_support_tossing(), "summon must complete and return to idle")

	# 7. Verify independent multiplayer input compatibility while E-Va is active.
	var mp_inputs: Array = game.configure_multiplayer_inputs(2)
	_assert_cond(mp_inputs.size() == 2, "multiplayer mode must create 2 independent input slots")
	_assert_cond(mp_inputs[0].joypad_device == 0 and mp_inputs[1].joypad_device == 1, "P1 and P2 must own separate joypad devices")
	var p2_atk := InputEventKey.new()
	p2_atk.keycode = KEY_U
	p2_atk.pressed = true
	mp_inputs[0].handle_event(p2_atk)
	mp_inputs[1].handle_event(p2_atk)
	_assert_cond(mp_inputs[0].attack_taps == 0 and mp_inputs[1].attack_taps == 1, "P2 attack input must not bleed into P1 E-Va input")
	game.configure_multiplayer_inputs(1)

	if failures > 0:
		printerr("EVA CHECK FAILED with %d failure(s)" % failures)
		quit(1)
		return
	print("EVA CHECK PASSED (5-char roster w/ Bowman, 36 frames 320x192, 8f walk @ 7FPS (140,90), 16f combo @ 15FPS hits [3,6,13] reach 134 lane 22, 0.60s Rosa summon, MP inputs)")
	quit(0)
