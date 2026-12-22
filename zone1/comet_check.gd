extends SceneTree
# Headless verification for Comet Eclipse integration in Zone 1.
# Run: godot --headless -s comet_check.gd

const Characters := preload("res://characters.gd")
const CometScript := preload("res://Comet/comet.gd")

func _init() -> void:
	call_deferred("_run")

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		push_error("COMET_CHECK FAILED: " + msg)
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
		["res://Comet/Comet-Walk.png", 1024, 384, 4, 2, 256, 192, [0, 1, 2, 3, 4, 5, 6, 7]],
		["res://Comet/Comet-Combo.png", 1280, 576, 4, 3, 320, 192, [0, 1, 11]],
		["res://Comet/Comet-Summon.png", 1024, 576, 4, 3, 256, 192, [0, 1, 2, 3, 8, 11]],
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
				# The stomp's pink ground impact sits on the foot line and can reach one pixel lower.
				var baseline_ok: bool = bottom_y == 180 or (s[0].ends_with("Comet-Combo.png") and idx == 9 and bottom_y == 181)
				_assert_cond(baseline_ok, "%s frame %d foot baseline expected 180, got %d" % [s[0], idx, bottom_y])
				if stand_frames.has(idx):
					_assert_cond(bb.size.y >= 104 and bb.size.y <= 112, "%s frame %d standing height expected ~108, got %d" % [s[0], idx, bb.size.y])

	# 2. Boot Zone 1 scene and verify 3-character registry + selection + HUD cycling.
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	_assert_cond(Characters.count() >= 3, "expected at least 3 registered characters, got %d" % Characters.count())
	_assert_cond(Characters.is_registered(Characters.ENTER2CREDITS_ID), "enter2credits missing")
	_assert_cond(Characters.is_registered(Characters.MAGS_NOCTIS_ID), "mags_noctis missing")
	_assert_cond(Characters.is_registered(Characters.COMET_ECLIPSE_ID), "comet_eclipse missing")
	_assert_cond(game.character_id == Characters.ENTER2CREDITS_ID, "default character must remain Enter2Credits")

	# Tab cycling across all 3 fighters
	_assert_cond(game.cycle_character() == Characters.MAGS_NOCTIS_ID, "1st cycle should select mags_noctis")
	_assert_cond(game.cycle_character() == Characters.COMET_ECLIPSE_ID, "2nd cycle should select comet_eclipse")
	_assert_cond(game.is_comet() and game.comet_sprite.visible and not game.hero.visible and not game.mags_sprite.visible, "comet sprite visibility mismatch")
	for _wrap in range(Characters.count() - 2):
		game.cycle_character()
	_assert_cond(game.character_id == Characters.ENTER2CREDITS_ID, "cycling through full roster should wrap to enter2credits")

	# F1 + KEY_3 HUD selection
	var hud := game.get_node("HUD/Display")
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	hud._input(f1)
	_assert_cond(hud.selecting_character, "F1 should open character select")
	var key3 := InputEventKey.new()
	key3.keycode = KEY_3
	key3.pressed = true
	hud._input(key3)
	_assert_cond(not hud.selecting_character and game.is_comet(), "KEY_3 should select Comet Eclipse and close overlay")

	# 3. Verify 8-frame walk, facing/mirroring, nearest-neighbor filtering.
	_assert_cond(game.comet_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest-neighbor filtering required")
	var walk_frames := {}
	for _i in range(40):
		game.comet_sprite.step_walk(0.025, true, 6.0)
		_assert_cond(game.comet_sprite.animation == &"walk", "walk animation expected")
		walk_frames[game.comet_sprite.frame] = true
	_assert_cond(walk_frames.size() == 8, "all 8 walk frames must be visited, got %d" % walk_frames.size())
	game.comet_sprite.step_walk(0.016, false)
	_assert_cond(game.comet_sprite.animation == &"idle" and game.comet_sprite.frame == 0, "stopping walk must return to idle")

	# 4. Verify 3-hit combo at 12 FPS across 30/60/120 FPS timesteps: damage frames [2, 5, 9], grounded, return frames 10-11.
	for fps in [30.0, 60.0, 120.0]:
		var dt: float = 1.0 / fps
		var c: AnimatedSprite2D = CometScript.new()
		root.add_child(c)
		var hits: Array = []
		var hit_frames: Array = []
		var saw_recovery_frames := {}
		c.brawler_hit.connect(func(n: int):
			hits.append(n)
			hit_frames.append(c.frame)
		)
		# Buffer 3 taps
		c.step_combo(dt, true, 3)
		for _step in range(int(ceil(1.6 * fps))):
			c.step_combo(dt, false, 0)
			if c.animation == &"combo" and (c.frame == 10 or c.frame == 11):
				saw_recovery_frames[c.frame] = true
		_assert_cond(hits == [1, 2, 3], "at %.0f FPS expected hits [1,2,3], got %s" % [fps, str(hits)])
		_assert_cond(hit_frames == [2, 5, 9], "at %.0f FPS expected damage frames [2,5,9], got %s" % [fps, str(hit_frames)])
		_assert_cond(saw_recovery_frames.has(10) and saw_recovery_frames.has(11), "at %.0f FPS expected stance return frames 10 & 11" % fps)
		_assert_cond(not c.is_attacking() and c.animation == &"idle", "combo must end in idle stance")
		c.queue_free()

	# 5. Verify 110 px forward-only reach, multi-enemy once-per-strike damage, no behind hits, configurable damage/knockback.
	game.select_character(Characters.COMET_ECLIPSE_ID)
	game.feet = Vector2(500, 440)
	game.hero.flip_h = false
	game.comet_sprite.flip_h = false
	game.actor.position = game.feet
	game.apply_depth_scale(game.actor, game.feet.y)
	var dscale: float = game.actor.scale.x

	# Spawn 4 test enemies: two in reach ahead, one out of reach ahead, one behind.
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	var e_near: Sprite2D = game.spawn_thug(Vector2(500 + 40.0 * dscale, 440), 1, 6, false, "right")
	var e_edge: Sprite2D = game.spawn_thug(Vector2(500 + 82.0 * dscale, 440), 1, 6, false, "right")
	var e_far: Sprite2D = game.spawn_thug(Vector2(500 + 200.0 * dscale, 440), 1, 6, false, "right")
	var e_behind: Sprite2D = game.spawn_thug(Vector2(500 - 50.0 * dscale, 440), 1, 6, false, "left")

	# Trigger strike 1 (damage 1), strike 2 (damage 1), strike 3 (damage 2)
	var near_x0: float = e_near.position.x
	game.comet_hit(1)
	_assert_cond(e_near.get_meta("life") == 5 and e_edge.get_meta("life") == 5, "strike 1 should hit both in-range enemies once for 1 dmg")
	_assert_cond(e_far.get_meta("life") == 6, "out-of-reach enemy must not be hit")
	_assert_cond(e_behind.get_meta("life") == 6, "enemy behind Comet must not be hit")
	_assert_cond(e_near.position.x > near_x0, "strike 1 must apply forward knockback")

	# Second hit knocks a surviving standing enemy down.
	game.comet_hit(2)
	_assert_cond(e_near.get_meta("life") == 4 and e_near.grounded, "strike 2 should knock the standing enemy down")
	_assert_cond(e_behind.get_meta("life") == 6, "enemy behind Comet must not be hit by strike 2")

	# Stomp is rejected while falling through the kneeling pose, then lands once fully prone.
	var stand_life: int = e_behind.get_meta("life")
	game.comet_hit(3)
	_assert_cond(e_near.get_meta("life") == 4, "stomp during fall pose must be rejected, got life=%d" % e_near.get_meta("life"))
	for _s in range(12):
		game.fight(1.0 / 60.0, false)
	game.comet_hit(3)
	_assert_cond(e_near.get_meta("life") == 2, "stomp should hit the fully prone enemy for 2, got life=%d" % e_near.get_meta("life"))
	_assert_cond(e_behind.get_meta("life") == stand_life, "stomp must not hit a standing enemy behind")

	# Flip left. The grounded enemy on the right is now behind and must not be hit.
	game.hero.flip_h = true
	game.comet_sprite.flip_h = true
	e_behind.knock_down(0.85)
	var near_life: int = e_near.get_meta("life")
	game.comet_hit(3)
	_assert_cond(e_behind.get_meta("life") == 4, "stomp facing left should hit grounded left enemy for 2 dmg, got life=%d" % e_behind.get_meta("life"))
	_assert_cond(e_near.get_meta("life") == near_life, "facing left must not hit enemy behind on the right")

	# Configurable damage/knockback/recovery (re-place foe in reach after strike 3's 52 px knockback)
	e_behind.position = Vector2(500 - 30.0 * dscale, 440)
	game.comet_sprite.strike_damage = [2, 2, 3]
	game.comet_sprite.combo_recovery = 0.12
	e_behind.grounded = false
	game.comet_hit(1)
	_assert_cond(e_behind.get_meta("life") == 2, "custom strike_damage[0]=2 should reduce life from 4 to 2, got %d" % e_behind.get_meta("life"))
	game.comet_sprite.strike_damage = [1, 1, 2]
	game.comet_sprite.combo_recovery = 0.08

	# 6. Verify silver coin toss summon hits apex at 0.60 s, consumes 1 charge once, triggers Rosa summon & flames.
	game.support.clear_charges()
	game.support.grant_charge()
	game.support.grant_charge()
	_assert_cond(game.support.charges == 2, "expected 2 support charges")
	_assert_cond(game.activate_support(), "Comet activate_support should succeed")
	_assert_cond(game.is_support_tossing() and game.comet_sprite.is_summoning(), "Comet should be in summon toss")
	var elapsed := 0.0
	var apex_time := -1.0
	var dt60 := 1.0 / 60.0
	for _i in range(60):
		var before_charges: int = game.support.charges
		game.step_support_toss(dt60)
		elapsed += dt60
		if before_charges == 2 and game.support.charges == 1:
			apex_time = elapsed
		if not game.is_support_tossing():
			break
	_assert_cond(apex_time >= 0.58 and apex_time <= 0.62, "summon apex expected at ~0.60s, got %.3fs" % apex_time)
	_assert_cond(game.support.charges == 1, "support charge must be consumed exactly once, left=%d" % game.support.charges)
	_assert_cond(game.support.cast >= 0.0, "Rosa summon must be active after Comet coin apex")

	# 7. Regression: Enter2Credits and Mags Noctis remain functional.
	game.select_character(Characters.MAGS_NOCTIS_ID)
	_assert_cond(game.is_mags() and game.mags_sprite.visible and not game.comet_sprite.visible, "Mags selection broken")
	game.select_character(Characters.ENTER2CREDITS_ID)
	_assert_cond(not game.is_mags() and not game.is_comet() and game.hero.visible, "Enter2Credits selection broken")

	print("COMET_CHECK PASSED: 3-character roster, 32 frames aligned y=180 & ~108px, 8-frame walk, 3-hit spectral combo (f2/f5/f9, 110px forward-only, knockdown, grounded stomp, multi-hit, configurable), 0.60s coin apex Rosa summon, Enter2Credits & Mags intact.")
	quit(0)
