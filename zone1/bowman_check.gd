extends SceneTree
# Headless verification for Bowman (long-range feather-dagger fighter) in Zone 1.
# Run: godot --headless -s bowman_check.gd

const Characters := preload("res://characters.gd")
const BowmanScript := preload("res://Bowman/bowman.gd")

func _init() -> void:
	call_deferred("_run")

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		push_error("BOWMAN_CHECK FAILED: " + msg)
		quit(1)

func _cell_bbox(img: Image, x0: int, y0: int, w: int, h: int) -> Rect2i:
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x0 + x, y0 + y).a > 0.01:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y
	if max_x < min_x:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)

func _run() -> void:
	# 1. Verify sprite sheets: exact dimensions, ~108 px standing height, exact y=180 foot baseline across all 32 frames.
	var sheets := [
		["res://Bowman/Bowman-Walk.png", 1024, 384, 4, 2, 256, 192, [0, 1, 2, 3, 4, 5, 6, 7]],
		["res://Bowman/Bowman-Combo.png", 1280, 576, 4, 3, 320, 192, [0, 11]],
		["res://Bowman/Bowman-Summon.png", 1024, 576, 4, 3, 256, 192, [0, 1, 2, 3, 11]],
	]
	for s in sheets:
		var tex: Texture2D = load(s[0])
		_assert_cond(tex != null, "failed to load " + s[0])
		var img := tex.get_image()
		_assert_cond(img.get_width() == s[1] and img.get_height() == s[2], "%s dimensions mismatch" % s[0])
		var cols: int = s[3]
		var rows: int = s[4]
		var cw: int = s[5]
		var ch: int = s[6]
		var stand_frames: Array = s[7]
		for r in range(rows):
			for c in range(cols):
				var idx := r * cols + c
				var bb := _cell_bbox(img, c * cw, r * ch, cw, ch)
				_assert_cond(bb.size.x > 0 and bb.size.y > 0, "%s frame %d is empty" % [s[0], idx])
				var bottom_y := bb.position.y + bb.size.y
				_assert_cond(bottom_y == 180, "%s frame %d foot baseline expected 180, got %d" % [s[0], idx, bottom_y])
				if stand_frames.has(idx):
					_assert_cond(bb.size.y >= 100 and bb.size.y <= 112, "%s frame %d standing height expected ~108, got %d" % [s[0], idx, bb.size.y])

	var dagger_tex: Texture2D = load("res://Bowman/Bowman-Dagger.png")
	_assert_cond(dagger_tex != null and dagger_tex.get_width() > 0 and dagger_tex.get_height() > 0, "Bowman-Dagger.png must load")

	# 2. Boot Zone 1 scene and verify 4-character registry + F1/Tab selection.
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	_assert_cond(Characters.count() >= 4, "expected at least 4 registered characters, got %d" % Characters.count())
	_assert_cond(Characters.is_registered(Characters.ENTER2CREDITS_ID), "enter2credits missing")
	_assert_cond(Characters.is_registered(Characters.MAGS_NOCTIS_ID), "mags_noctis missing")
	_assert_cond(Characters.is_registered(Characters.COMET_ECLIPSE_ID), "comet_eclipse missing")
	_assert_cond(Characters.is_registered(Characters.BOWMAN_ID), "bowman missing")
	_assert_cond(game.character_id == Characters.ENTER2CREDITS_ID, "default character must remain Enter2Credits")

	# Tab cycling across all 4 fighters
	_assert_cond(game.cycle_character() == Characters.MAGS_NOCTIS_ID, "1st cycle should select mags_noctis")
	_assert_cond(game.cycle_character() == Characters.COMET_ECLIPSE_ID, "2nd cycle should select comet_eclipse")
	_assert_cond(game.cycle_character() == Characters.BOWMAN_ID, "3rd cycle should select bowman")
	_assert_cond(game.is_bowman() and game.bowman_sprite.visible and not game.hero.visible and not game.mags_sprite.visible and not game.comet_sprite.visible, "bowman visibility mismatch")
	var wrapped_id := ""
	for _wrap in range(Characters.count() - 3):
		wrapped_id = game.cycle_character()
	_assert_cond(wrapped_id == Characters.ENTER2CREDITS_ID, "cycling through remaining roster should wrap to enter2credits")

	# F1 + KEY_4 HUD selection
	var hud := game.get_node("HUD/Display")
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	hud._input(f1)
	_assert_cond(hud.selecting_character, "F1 should open character select")
	var key4 := InputEventKey.new()
	key4.keycode = KEY_4
	key4.pressed = true
	hud._input(key4)
	_assert_cond(not hud.selecting_character and game.is_bowman(), "KEY_4 should select Bowman and close overlay")

	# 3. Verify 8-frame walk, facing/mirroring, nearest-neighbor filtering.
	_assert_cond(game.bowman_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest-neighbor filtering required")
	var walk_frames := {}
	for _i in range(40):
		game.bowman_sprite.step_walk(0.025, true, 6.0)
		_assert_cond(game.bowman_sprite.animation == &"walk", "walk animation expected")
		walk_frames[game.bowman_sprite.frame] = true
	_assert_cond(walk_frames.size() == 8, "all 8 walk frames must be visited, got %d" % walk_frames.size())
	game.bowman_sprite.step_walk(0.016, false)
	_assert_cond(game.bowman_sprite.animation == &"idle" and game.bowman_sprite.frame == 0, "stopping walk must return to idle")

	# 4. Verify 3-hit combo at 12 FPS across 30/60/120 FPS: fire frames [2, 5, 9], return frames 10-11, volley sizes 1, 1, 3.
	for fps in [30.0, 60.0, 120.0]:
		var dt: float = 1.0 / fps
		var b: AnimatedSprite2D = BowmanScript.new()
		root.add_child(b)
		var fires: Array = []
		var fire_frames: Array = []
		var volley_counts: Array = []
		var saw_recovery_frames := {}
		b.dagger_fire.connect(func(n: int):
			fires.append(n)
			fire_frames.append(b.frame)
			volley_counts.append(b.build_volley(n, Vector2(200, 440), 1, 0.77).size())
		)
		b.step_combo(dt, true, 3)
		for _step in range(int(ceil(1.6 * fps))):
			b.step_combo(dt, false, 0)
			if b.animation == &"combo" and (b.frame == 10 or b.frame == 11):
				saw_recovery_frames[b.frame] = true
		_assert_cond(fires == [1, 2, 3], "at %.0f FPS expected fires [1,2,3], got %s" % [fps, str(fires)])
		_assert_cond(fire_frames == [2, 5, 9], "at %.0f FPS expected fire frames [2,5,9], got %s" % [fps, str(fire_frames)])
		_assert_cond(volley_counts == [1, 1, 3], "at %.0f FPS expected volley counts [1,1,3], got %s" % [fps, str(volley_counts)])
		_assert_cond(saw_recovery_frames.has(10) and saw_recovery_frames.has(11), "at %.0f FPS must pass through stance-return frames 10 and 11" % fps)
		_assert_cond(not b.is_attacking() and b.animation == &"idle", "combo must finish in idle stance")
		b.queue_free()

	# 5. Long-range & NON-PIERCING check: two enemies lined up in the same lane far beyond melee range.
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.hero.flip_h = false
	game.bowman_sprite.flip_h = false
	game.refresh()

	var front_enemy = game.spawn_thug(Vector2(430.0, 440.0), 1, 3, false, "right")
	var back_enemy = game.spawn_thug(Vector2(500.0, 440.0), 1, 3, false, "right")
	var behind_enemy = game.spawn_thug(Vector2(110.0, 440.0), 1, 3, false, "right")
	front_enemy.set_meta("entered", true)
	back_enemy.set_meta("entered", true)
	behind_enemy.set_meta("entered", true)

	# Fire Hit 1 (1 feather dagger from right wing)
	game.bowman_fire(1)
	_assert_cond(game.daggers.size() == 1, "Hit 1 must spawn exactly 1 feather dagger, got %d" % game.daggers.size())
	_assert_cond(game.daggers[0]["wing"] == "right", "Hit 1 must fire from right wing")

	# Advance daggers until impact
	for _i in range(60):
		game.step_daggers(1.0 / 60.0)
	_assert_cond(game.daggers.is_empty(), "feather dagger must stop and despawn immediately on hitting front enemy")
	_assert_cond(int(front_enemy.get_meta("life")) == 2, "front enemy at 230 px must take 1 damage from long-range dagger, got life=%d" % int(front_enemy.get_meta("life")))
	_assert_cond(int(back_enemy.get_meta("life")) == 3, "NON-PIERCING violated: back enemy must NOT be damaged by dagger that hit front enemy, got life=%d" % int(back_enemy.get_meta("life")))
	_assert_cond(int(behind_enemy.get_meta("life")) == 3, "enemy behind Bowman must NEVER be damaged")

	# Fire Hit 2 (1 feather dagger from left wing) facing left toward behind_enemy
	game.hero.flip_h = true
	game.bowman_sprite.flip_h = true
	game.bowman_fire(2)
	_assert_cond(game.daggers.size() == 1, "Hit 2 must spawn exactly 1 feather dagger")
	_assert_cond(game.daggers[0]["wing"] == "left", "Hit 2 must fire from left wing")
	_assert_cond(game.daggers[0]["node"].flip_h, "dagger sprite must mirror when facing left")
	for _i in range(60):
		game.step_daggers(1.0 / 60.0)
	_assert_cond(int(behind_enemy.get_meta("life")) == 2, "facing left must hit enemy to the left")
	_assert_cond(int(front_enemy.get_meta("life")) == 2, "facing left must not hit enemy behind Bowman (to the right)")

	# 6. Hit 3 (3-dagger spread) check: hits enemies across upper/center/lower lanes, each dagger stops on first enemy!
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.hero.flip_h = false
	game.bowman_sprite.flip_h = false
	game.refresh()

	# At dx ~ 200px, flight time ~ 0.40 s, upper/lower spread moves ~ +/-38 px in y!
	var e_center = game.spawn_thug(Vector2(420.0, 440.0), 1, 3, false, "right")
	var e_center_back = game.spawn_thug(Vector2(490.0, 440.0), 1, 3, false, "right")
	var e_upper = game.spawn_thug(Vector2(420.0, 404.0), 1, 3, false, "right")
	var e_lower = game.spawn_thug(Vector2(420.0, 476.0), 1, 3, false, "right")
	for e in [e_center, e_center_back, e_upper, e_lower]:
		e.set_meta("entered", true)

	game.bowman_fire(3)
	_assert_cond(game.daggers.size() == 3, "Hit 3 must spawn 3-dagger spread, got %d" % game.daggers.size())
	for _i in range(80):
		game.step_daggers(1.0 / 60.0)
	_assert_cond(game.daggers.is_empty(), "all 3 spread daggers must despawn on impact")
	_assert_cond(int(e_center.get_meta("life")) == 2, "center spread dagger must hit center enemy")
	_assert_cond(int(e_center_back.get_meta("life")) == 3, "center spread dagger must NOT pierce to enemy behind center")
	_assert_cond(int(e_upper.get_meta("life")) == 2, "upper spread dagger must hit upper-lane enemy")
	_assert_cond(int(e_lower.get_meta("life")) == 2, "lower spread dagger must hit lower-lane enemy")

	# 7. Max range despawn and cleanup on character switch / reset
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.hero.flip_h = false
	game.bowman_sprite.flip_h = false
	game.bowman_fire(1)
	_assert_cond(game.daggers.size() == 1, "expected 1 active dagger")
	for _i in range(90):
		game.step_daggers(1.0 / 60.0)
	_assert_cond(game.daggers.is_empty(), "dagger must despawn after exceeding max range")

	game.bowman_fire(3)
	_assert_cond(game.daggers.size() == 3, "expected 3 active daggers before switch")
	game.select_character(Characters.ENTER2CREDITS_ID)
	_assert_cond(game.daggers.is_empty(), "switching characters must clear active daggers")

	# 8. Silver coin toss support summon at 0.60 s apex with Rosa
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	var foe = game.spawn_thug(Vector2(420.0, 440.0), 1, 6, true, "right")
	foe.set_meta("entered", true)
	game.support.clear_charges()
	game.support.grant_charge()
	game.support.grant_charge()
	_assert_cond(game.support.charges == 2, "expected 2 support charges")
	var started: bool = game.activate_support()
	_assert_cond(started, "Bowman must activate equipped support when holding charges")
	_assert_cond(game.is_support_tossing() and game.bowman_sprite.is_summoning(), "Bowman summon must be active")
	var apex_time := -1.0
	var elapsed := 0.0
	var dt60 := 1.0 / 60.0
	while game.is_support_tossing() and elapsed < 1.5:
		var before_charges: int = game.support.charges
		game.step_support_toss(dt60)
		elapsed += dt60
		if before_charges == 2 and game.support.charges == 1:
			apex_time = elapsed
	_assert_cond(apex_time >= 0.58 and apex_time <= 0.62, "Bowman summon apex expected near 0.60s, got %.3fs" % apex_time)
	_assert_cond(game.support.charges == 1, "support summon must consume exactly 1 charge, left=%d" % game.support.charges)
	_assert_cond(game.support.cast >= 0.0, "Rosa support must be active after Bowman coin apex")

	# 9. Existing characters remain selectable and functional
	for cid in [Characters.ENTER2CREDITS_ID, Characters.MAGS_NOCTIS_ID, Characters.COMET_ECLIPSE_ID]:
		_assert_cond(game.select_character(cid), "failed to select existing character " + cid)

	print("BOWMAN_CHECK PASSED")
	quit(0)
