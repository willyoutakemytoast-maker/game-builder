extends SceneTree
# Headless verification for Comet Eclipse's "ECLIPSE BEAST" transformation special.
# Run: godot --headless -s comet_beast_check.gd

const Characters := preload("res://characters.gd")
const CometBeastFx := preload("res://Comet/beast_fx.gd")

func _init() -> void:
	call_deferred("_run")

var _failed := false

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		_failed = true
		push_error("COMET_BEAST_CHECK FAILED: " + msg)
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
	# 1. Verify Comet-Beast.png asset layout (768x576, 3x3 cells of 256x192, clean foot baseline y=180)
	var tex: Texture2D = load("res://Comet/Comet-Beast.png")
	_assert_cond(tex != null, "failed to load res://Comet/Comet-Beast.png")
	var img := tex.get_image()
	_assert_cond(img.get_width() == 768 and img.get_height() == 576, "Comet-Beast.png expected 768x576, got %dx%d" % [img.get_width(), img.get_height()])
	for r in range(3):
		for c in range(3):
			var idx := r * 3 + c
			var bb := _cell_bbox(img, c * 256, r * 192, 256, 192)
			_assert_cond(bb.size.x > 40 and bb.size.y > 40, "Comet-Beast frame %d looks empty or tiny: %s" % [idx, str(bb)])
			var bottom_y := bb.position.y + bb.size.y
			_assert_cond(bottom_y >= 178 and bottom_y <= 182, "Comet-Beast frame %d foot baseline expected ~180, got %d" % [idx, bottom_y])

	# 2. Verify character metadata & constants
	var meta: Dictionary = Characters.get_by_id(Characters.COMET_ECLIPSE_ID)
	_assert_cond(bool(meta.get("has_bonk", false)), "Comet Eclipse must have has_bonk=true for Eclipse Beast special")
	_assert_cond(is_equal_approx(CometBeastFx.GIANT_SWIPE_REACH, 225.0), "GIANT_SWIPE_REACH must be 225.0 (3 x 75 px), got %.1f" % CometBeastFx.GIANT_SWIPE_REACH)
	_assert_cond(CometBeastFx.COMBO_HITS == 4 and CometBeastFx.STRIKE_SPECS.size() == 4, "Beast combo must have 4 hits")

	# 3. Boot Zone 1, select Comet, verify activation & transform-in roar
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	game.select_character(Characters.COMET_ECLIPSE_ID)
	_assert_cond(game.is_comet(), "failed to select Comet Eclipse")
	var base_speed: Vector2 = game.current_move_speed()
	_assert_cond(base_speed.is_equal_approx(game.PLAYER_SPEED), "normal Comet speed should equal PLAYER_SPEED")

	game.feet = Vector2(460, 440)
	game.hero.flip_h = false
	game.comet_sprite.flip_h = false
	game.actor.position = game.feet
	game.apply_depth_scale(game.actor, game.feet.y)
	var dscale: float = game.actor.scale.x

	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()

	# Spawn a dummy enemy so bonk_ready is true
	game.spawn_thug(Vector2(460 + 180.0 * dscale, 440), 1, 12, false, "right")
	_assert_cond(game.bonk_ready, "Comet bonk_ready should be true when charges > 0 and enemies present")
	var charges_before: int = game.bonk_charges
	_assert_cond(game.cast_comet_beast(1), "cast_comet_beast should succeed")
	_assert_cond(game.bonk_charges == charges_before - 1, "cast_comet_beast must consume 1 charge")
	_assert_cond(game.is_comet_beast_active(), "is_comet_beast_active must be true")
	_assert_cond(game.comet_beast.is_invulnerable(), "comet_beast must report invulnerable")
	_assert_cond(not game.comet_sprite.visible and game.comet_beast.beast_sprite.visible, "normal sprite hidden, beast sprite visible")

	# 4. Verify 1.45x speed boost while transformed
	var boosted_speed: Vector2 = game.current_move_speed()
	var expected_speed: Vector2 = game.PLAYER_SPEED * CometBeastFx.SPEED_MULT
	_assert_cond(boosted_speed.is_equal_approx(expected_speed), "transformed speed expected %s, got %s" % [str(expected_speed), str(boosted_speed)])

	# Step through transform-in roar (0.36s): f2 -> f0 -> f1
	var dt := 1.0 / 60.0
	var intro_frames := {}
	for _i in range(24):
		game.comet_beast.step(dt, false, 0.0, false, 0)
		intro_frames[game.comet_beast.beast_sprite.frame] = true
	_assert_cond(intro_frames.has(2) and intro_frames.has(0) and intro_frames.has(1), "transform-in roar should show f2, f0, f1; saw %s" % str(intro_frames.keys()))
	_assert_cond(not game.comet_beast.is_transforming(), "should be past transform-in after 0.40s")

	# 5. Verify ALL-FOURS quadruped sprint: alternates strictly between f2 (coil) and f8 (bound), never upright 3/4/5
	var run_frames := {}
	var run_seq: Array[int] = []
	var last_f := -1
	for _i in range(45):
		game.comet_beast.step(dt, true, boosted_speed.x * dt, false, 0)
		var f: int = game.comet_beast.beast_sprite.frame
		run_frames[f] = true
		if f != last_f:
			run_seq.append(f)
			last_f = f
	_assert_cond(run_frames.has(2) and run_frames.has(8), "all-fours gallop must visit f2 and f8, got %s" % str(run_frames.keys()))
	_assert_cond(not run_frames.has(3) and not run_frames.has(4) and not run_frames.has(5), "all-fours gallop must not use upright frames 3/4/5, got %s" % str(run_frames.keys()))
	_assert_cond(run_seq.size() >= 4, "expected alternating all-fours gallop transitions, got %s" % str(run_seq))
	game.comet_beast.step(dt, false, 0.0, false, 0)
	_assert_cond(game.comet_beast.beast_sprite.frame == 1 and game.comet_beast.beast_sprite.scale.is_equal_approx(Vector2.ONE), "stopping run must return beast to combat idle f1 with unit scale")

	# 6. Verify 100% damage immunity while transformed
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	var e_puncher: Sprite2D = game.spawn_thug(Vector2(game.feet.x + 28.0, game.feet.y), 1, 10, false, "right")
	e_puncher.set_meta("entered", true)
	game.hp = game.MAX_HP
	game.hurt = 0.0
	for _i in range(90):
		game.step = Vector2.ZERO
		game.fight(dt, false, false)
	_assert_cond(game.hp == game.MAX_HP, "Comet must take 0 damage while transformed! hp=%d/%d" % [game.hp, game.MAX_HP])

	# 7. Verify 4-hit combo ([2, 2, 2, 3] = 9 dmg), 225 px giant swipes, and 320 px travelling ground-pound shockwave!
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	game.feet = Vector2(400, 440)
	game.hero.flip_h = false
	game.actor.position = game.feet
	game.apply_depth_scale(game.actor, game.feet.y)
	dscale = game.actor.scale.x

	var e_close: Sprite2D = game.spawn_thug(Vector2(400 + 90.0 * dscale, 440), 1, 15, false, "right")
	var e_giant: Sprite2D = game.spawn_thug(Vector2(400 + 185.0 * dscale, 440), 1, 15, false, "right")
	var e_wave_far: Sprite2D = game.spawn_thug(Vector2(400 + 290.0 * dscale, 440), 1, 15, false, "right")
	var e_beyond: Sprite2D = game.spawn_thug(Vector2(400 + 360.0 * dscale, 440), 1, 15, false, "right")
	var e_behind: Sprite2D = game.spawn_thug(Vector2(400 - 50.0 * dscale, 440), 1, 15, false, "left")

	game.comet_beast.t = 1.0
	game.comet_beast._reset_combo()
	var fired_stages: Array[int] = []
	var sw_info := {"count": 0, "far_hp": -1}
	game.comet_beast.beast_hit.connect(func(st: int, _r: float, _l: float, _d: int, _k: float, _f: int) -> void:
		fired_stages.append(st)
	)
	game.comet_beast.shockwave_launched.connect(func(_wid: int, _orig: Vector2, _fac: int) -> void:
		sw_info["count"] = int(sw_info["count"]) + 1
		sw_info["far_hp"] = int(e_wave_far.get_meta("life"))
	)
	# Buffer all 4 combo hits
	game.comet_beast.step(dt, false, 0.0, true, 4)
	for _i in range(140):
		game.comet_beast.step(dt, false, 0.0, false, 0)
		if int(sw_info["count"]) > 0 and not game.comet_beast.is_attacking() and not game.comet_beast.has_active_shockwaves():
			break
	_assert_cond(fired_stages == [1, 2, 3], "expected 3 giant claw swipe hits [1,2,3] before Hit 4 pound, got %s" % str(fired_stages))
	_assert_cond(int(sw_info["count"]) == 1, "Hit 4 ground pound must launch 1 travelling shockwave, got %d" % int(sw_info["count"]))
	_assert_cond(int(sw_info["far_hp"]) == 15, "far enemy at 290 px must be untouched before shockwave travels out (got %d at launch)" % int(sw_info["far_hp"]))
	_assert_cond(e_close.get_meta("life") == 6, "close enemy should take 2+2+2+3=9 dmg (15->6), got %d" % e_close.get_meta("life"))
	_assert_cond(e_giant.get_meta("life") == 6, "enemy at 185 px (inside 225 px swipes + shockwave) should take 2+2+2+3=9 dmg (15->6), got %d" % e_giant.get_meta("life"))
	_assert_cond(e_wave_far.get_meta("life") == 12, "far enemy at 290 px should be hit ONCE by travelling shockwave for 3 dmg (15->12), got %d" % e_wave_far.get_meta("life"))
	_assert_cond(e_beyond.get_meta("life") == 15, "enemy at 360 px (past 320 px shockwave) must not be hit, got %d" % e_beyond.get_meta("life"))
	_assert_cond(e_behind.get_meta("life") == 15, "enemy behind Comet must not be hit, got %d" % e_behind.get_meta("life"))

	# 8. Verify boss (5% cap, no launch/knockdown) and miniboss (15% cap) resistance including shockwaves
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	game._comet_beast_boss_damage.clear()
	game._comet_beast_shockwave_hits.clear()
	var e_boss: Sprite2D = game.spawn_thug(Vector2(400 + 110.0 * dscale, 440), 1, 100, true, "right")
	e_boss.set_meta("rank", "boss")
	e_boss.set_meta("max_hp", 100)
	e_boss.set_meta("life", 100)
	var e_mini: Sprite2D = game.spawn_thug(Vector2(400 + 120.0 * dscale, 440), 1, 40, true, "right")
	e_mini.set_meta("rank", "miniboss")
	e_mini.set_meta("max_hp", 40)
	e_mini.set_meta("life", 40)

	for c_i in range(4):
		game._on_comet_beast_hit(1, 225.0, 46.0, 2, 10.0, 1)
		game._on_comet_beast_hit(2, 225.0, 50.0, 2, 12.0, 1)
		game._on_comet_beast_hit(3, 225.0, 54.0, 2, 14.0, 1)
		game._on_comet_beast_shockwave_hit(game.feet, 320.0, 62.0, 3, 52.0, 1, 100 + c_i)
	_assert_cond(e_boss.get_meta("life") == 95, "boss damage must be capped at 5%% (100->95), got %d" % e_boss.get_meta("life"))
	_assert_cond(not e_boss.grounded and not e_boss.reaction.is_airborne(), "boss must not be launched or knocked down")
	_assert_cond(e_mini.get_meta("life") == 34, "miniboss damage must be capped at 15%% (40->34), got %d" % e_mini.get_meta("life"))

	# 9. Verify natural expiration restores normal sprite, speed, and active flag
	game.comet_beast.t = CometBeastFx.DURATION - 0.10
	for _i in range(12):
		game.comet_beast.step(dt, false, 0.0, false, 0)
	_assert_cond(not game.is_comet_beast_active(), "beast must finish cleanly after DURATION")
	_assert_cond(game.comet_sprite.visible and not game.comet_beast.beast_sprite.visible, "normal Comet sprite must be restored on finish")
	_assert_cond(game.current_move_speed().is_equal_approx(game.PLAYER_SPEED), "normal speed must be restored after transformation")

	# 10. Verify character switch cancels transformation cleanly
	_assert_cond(game.cast_comet_beast(1), "second cast should succeed")
	_assert_cond(game.is_comet_beast_active(), "second cast active")
	game.select_character(Characters.ENTER2CREDITS_ID)
	_assert_cond(not game.is_comet_beast_active(), "switching away must cancel beast transformation")
	_assert_cond(not game.comet_beast.beast_sprite.visible and game.hero.visible, "switching away must hide beast sprite and show hero")

	if _failed:
		quit(1)
		return
	print("COMET_BEAST_CHECK PASSED: all-fours gallop [f2/f8], 4-hit combo [2,2,2,3] with giant 225px swipes + 320px travelling ground-pound shockwave, 1.45x speed, 100% immunity, boss/miniboss caps, clean finish & cancel.")
	quit(0)
