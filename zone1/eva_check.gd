extends SceneTree

const Characters := preload("res://characters.gd")
const EVaScript := preload("res://EVa/eva.gd")
const ThugScript := preload("res://thug.gd")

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
	# 1. Verify all 3 sprite sheets, exact dimensions, 32-frame y=180 baseline, and petite standing height (~100-106 px).
	var walk_img: Image = preload("res://EVa/EVa-Walk.png").get_image()
	var combo_img: Image = preload("res://EVa/EVa-Combo.png").get_image()
	var summon_img: Image = preload("res://EVa/EVa-Summon.png").get_image()
	_assert_cond(walk_img.get_width() == 1024 and walk_img.get_height() == 384, "EVa-Walk.png must be 1024x384")
	_assert_cond(combo_img.get_width() == 1280 and combo_img.get_height() == 576, "EVa-Combo.png must be 1280x576")
	_assert_cond(summon_img.get_width() == 1024 and summon_img.get_height() == 576, "EVa-Summon.png must be 1024x576")

	for i in 8:
		var reg := walk_img.get_region(Rect2i((i % 4) * 256, (i / 4) * 192, 256, 192))
		var used := reg.get_used_rect()
		_assert_cond(used.end.y == 180, "EVa-Walk frame %d end.y=%d expected 180" % [i, used.end.y])
		_assert_cond(used.size.y >= 98 and used.size.y <= 108, "EVa-Walk frame %d height=%d out of range" % [i, used.size.y])

	for i in 12:
		var reg := combo_img.get_region(Rect2i((i % 4) * 320, (i / 4) * 192, 320, 192))
		var used := reg.get_used_rect()
		_assert_cond(used.end.y == 180, "EVa-Combo frame %d end.y=%d expected 180" % [i, used.end.y])
		if i == 0 or i == 11:
			_assert_cond(used.size.y >= 98 and used.size.y <= 108, "EVa-Combo stance frame %d height=%d" % [i, used.size.y])

	for i in 12:
		var reg := summon_img.get_region(Rect2i((i % 4) * 256, (i / 4) * 192, 256, 192))
		var used := reg.get_used_rect()
		_assert_cond(used.end.y == 180, "EVa-Summon frame %d end.y=%d expected 180" % [i, used.end.y])

	# 2. Boot Zone 1 scene and verify 5-character roster + Tab cycling + F1 KEY_5 & Up/Down+Enter selection.
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	_assert_cond(Characters.count() == 5, "expected 5 registered characters, got %d" % Characters.count())
	_assert_cond(Characters.is_registered(Characters.EVA_ID), "e_va missing from registry")
	_assert_cond(game.character_id == Characters.ENTER2CREDITS_ID, "default character must remain Enter2Credits")

	_assert_cond(game.cycle_character() == Characters.MAGS_NOCTIS_ID, "1st Tab cycle -> mags_noctis")
	_assert_cond(game.cycle_character() == Characters.COMET_ECLIPSE_ID, "2nd Tab cycle -> comet_eclipse")
	_assert_cond(game.cycle_character() == Characters.BOWMAN_ID, "3rd Tab cycle -> bowman")
	_assert_cond(game.cycle_character() == Characters.EVA_ID, "4th Tab cycle -> e_va")
	_assert_cond(game.is_eva() and game.eva_sprite.visible and not game.hero.visible and not game.mags_sprite.visible and not game.comet_sprite.visible and not game.bowman_sprite.visible, "E-Va visibility mismatch")
	_assert_cond(game.cycle_character() == Characters.ENTER2CREDITS_ID, "5th Tab cycle -> wrap to enter2credits")

	var hud := game.get_node("HUD/Display")
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	hud._input(f1)
	_assert_cond(hud.selecting_character, "F1 should open character select")
	var key5 := InputEventKey.new()
	key5.keycode = KEY_5
	key5.pressed = true
	hud._input(key5)
	_assert_cond(not hud.selecting_character and game.is_eva(), "KEY_5 should select E-Va and close overlay")

	# Also test Up/Down + Enter selection
	hud._input(f1)
	var key_up := InputEventKey.new()
	key_up.keycode = KEY_UP
	key_up.pressed = true
	hud._input(key_up) # index 4 -> 3 (bowman)
	var key_down := InputEventKey.new()
	key_down.keycode = KEY_DOWN
	key_down.pressed = true
	hud._input(key_down) # index 3 -> 4 (e_va)
	var key_enter := InputEventKey.new()
	key_enter.keycode = KEY_ENTER
	key_enter.pressed = true
	hud._input(key_enter)
	_assert_cond(not hud.selecting_character and game.is_eva(), "Up/Down + Enter should confirm E-Va")

	# 3. Verify 8-frame walk cycle & nearest-neighbor filtering.
	_assert_cond(game.eva_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest-neighbor filtering required")
	_assert_cond(game.eva_sprite.offset == Vector2(0, -84), "offset must be (0, -84)")
	var walk_frames := {}
	for _i in range(40):
		game.eva_sprite.step_walk(0.025, true)
		_assert_cond(game.eva_sprite.animation == &"walk", "walk animation expected")
		walk_frames[game.eva_sprite.frame] = true
	_assert_cond(walk_frames.size() == 8, "all 8 walk frames must be visited, got %d" % walk_frames.size())
	game.eva_sprite.step_walk(0.016, false)
	_assert_cond(game.eva_sprite.animation == &"idle" and game.eva_sprite.frame == 0, "stopping walk must return to idle")

	# 4. Verify 3-hit neon whip combo at 12 FPS across 30/60/120 FPS: hits on frames [2, 5, 9].
	for fps in [30.0, 60.0, 120.0]:
		var dt: float = 1.0 / fps
		var ev: AnimatedSprite2D = EVaScript.new()
		root.add_child(ev)
		var hits: Array[Dictionary] = []
		ev.whip_hit.connect(func(n: int) -> void: hits.append({"n": n, "frame": ev.frame}))
		for step_i in range(int(ceil(1.6 * fps))):
			ev.step_combo(dt, step_i < int(ceil(1.0 * fps)), 1 if step_i == 0 else 0)
		_assert_cond(hits.size() == 3, "expected 3 hits at %.0f FPS, got %d" % [fps, hits.size()])
		_assert_cond(hits[0]["n"] == 1 and hits[0]["frame"] == 2, "hit 1 must fire on frame 2")
		_assert_cond(hits[1]["n"] == 2 and hits[1]["frame"] == 5, "hit 2 must fire on frame 5")
		_assert_cond(hits[2]["n"] == 3 and hits[2]["frame"] == 9, "hit 3 must fire on frame 9")
		_assert_cond(not ev.is_attacking() and ev.animation == &"idle", "combo must return to idle")
		ev.queue_free()

	# 5. Verify forward-only mid-long whip reach (~135 px), multi-enemy hit, lane-depth check, and both facings.
	game.feet = Vector2(400.0, 440.0)
	game.actor.position = game.feet
	game.actor.scale = Vector2.ONE
	game.hero.flip_h = false
	game.eva_sprite.flip_h = false

	var e_near := Node2D.new()
	e_near.position = Vector2(465.0, 440.0) # +65 px forward, same lane -> HIT
	var e_far_in := Node2D.new()
	e_far_in.position = Vector2(530.0, 452.0) # +130 px forward, +12 y -> HIT (within 135 px reach & 20 px lane)
	var e_too_far := Node2D.new()
	e_too_far.position = Vector2(550.0, 440.0) # +150 px forward -> MISS
	var e_off_lane := Node2D.new()
	e_off_lane.position = Vector2(470.0, 475.0) # +35 y -> MISS
	var e_behind := Node2D.new()
	e_behind.position = Vector2(340.0, 440.0) # -60 px behind -> MISS
	for n in [e_near, e_far_in, e_too_far, e_off_lane, e_behind]:
		root.add_child(n)

	var right_hits: Array = game.eva_sprite.targets_in_reach([e_near, e_far_in, e_too_far, e_off_lane, e_behind])
	_assert_cond(right_hits.size() == 2 and right_hits.has(e_near) and right_hits.has(e_far_in), "right-facing whip must hit multi-enemy forward in-lane targets only, got %d" % right_hits.size())

	# Flip facing left -> only e_behind (now +60 px forward) should be hit!
	game.hero.flip_h = true
	game.eva_sprite.flip_h = true
	var left_hits: Array = game.eva_sprite.targets_in_reach([e_near, e_far_in, e_too_far, e_off_lane, e_behind])
	_assert_cond(left_hits.size() == 1 and left_hits.has(e_behind), "left-facing whip must hit only forward-left target, got %d" % left_hits.size())
	for n in [e_near, e_far_in, e_too_far, e_off_lane, e_behind]:
		n.queue_free()

	# 6. Verify 0.60 s coin apex Rosa summon & green flames.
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
	_assert_cond(started and game.is_support_tossing() and game.eva_sprite.is_summoning(), "E-Va support summon must start")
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

	if failures > 0:
		printerr("EVA CHECK FAILED with %d failure(s)" % failures)
		quit(1)
		return
	print("EVA CHECK PASSED (5-char roster, 32 frames @ y=180, 8f walk, [2,5,9] whip combo @ 135px reach, 0.60s Rosa summon)")
	quit(0)
