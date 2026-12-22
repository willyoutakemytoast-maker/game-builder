extends SceneTree

const Characters := preload("res://characters.gd")
const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _assert_cond(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)

func _check_sheet_bounds(tex: Texture2D, cols: int, rows: int, expected_w: int, expected_h: int, label: String, expected_foot_y: int) -> void:
	_assert_cond(tex != null, "%s texture must load" % label)
	if tex == null:
		return
	var img: Image = tex.get_image()
	_assert_cond(img.get_width() == cols * expected_w and img.get_height() == rows * expected_h,
		"%s size must be %dx%d, got %dx%d" % [label, cols * expected_w, rows * expected_h, img.get_width(), img.get_height()])
	for r in rows:
		for c in cols:
			var x0 := c * expected_w
			var y0 := r * expected_h
			var max_y := -1
			var min_x := expected_w
			var max_x := -1
			var min_y := expected_h
			for y in expected_h:
				for x in expected_w:
					if img.get_pixel(x0 + x, y0 + y).a > 0.01:
						if x < min_x: min_x = x
						if x > max_x: max_x = x
						if y < min_y: min_y = y
						if y > max_y: max_y = y
			_assert_cond(max_y >= 0, "%s frame %d must not be empty" % [label, r * cols + c])
			if expected_foot_y >= 0:
				_assert_cond(absi(max_y - expected_foot_y) <= 1, "%s frame %d foot_y=%d expected ~%d" % [label, r * cols + c, max_y, expected_foot_y])
			_assert_cond(min_x > 0 and max_x < expected_w - 1 and min_y > 0 and max_y < expected_h - 1,
				"%s frame %d must not clip cell edges" % [label, r * cols + c])

func _run() -> void:
	# 1. Verify spritesheets, dimensions, foot alignment, and nearest filtering.
	_check_sheet_bounds(preload("res://Kyubi/Kyubi-Walk.png"), 4, 2, 320, 192, "Kyubi-Walk", 179)
	_check_sheet_bounds(preload("res://Kyubi/Kyubi-Combo.png"), 4, 3, 256, 192, "Kyubi-Combo", 179)
	_check_sheet_bounds(preload("res://Kyubi/Kyubi-Summon.png"), 4, 3, 256, 192, "Kyubi-Summon", 179)
	_check_sheet_bounds(preload("res://Kyubi/Kyubi-Beasts.png"), 4, 2, 96, 80, "Kyubi-Beasts", -1)

	# 2. Boot Zone 1 and verify 6-character roster + HUD selection + visibility.
	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var hud = game.get_node("HUD/Display")
	var k = game.kyubi_sprite

	_assert_cond(Characters.count() == 6, "expected 6 registered characters, got %d" % Characters.count())
	_assert_cond(Characters.is_registered(Characters.DARK_KYUBI_ID), "dark_kyubi must be registered")
	_assert_cond(k.sprite_frames.get_animation_speed(&"walk") == 7.0, "Kyubi walk FPS must be 7.0")
	_assert_cond(k.sprite_frames.get_animation_speed(&"summon") == 15.0, "Kyubi summon FPS must be 15.0")
	_assert_cond(k.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Kyubi must use nearest filtering")
	_assert_cond(k.beasts.size() == 4, "Kyubi must spawn 4 independent beast sprites")
	for fox in k.beasts:
		_assert_cond(fox.get_parent() == game.actor and fox.get_parent() != k, "Beasts must be sibling Sprite2Ds, never attached to Kyubi body sprite")
		_assert_cond(fox.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Beasts must use nearest filtering")
		_assert_cond(not fox.visible, "Beasts must be hidden when another character is active")

	# Tab cycling through all 6 characters and wrapping to Enter2Credits
	_assert_cond(game.character_id == Characters.ENTER2CREDITS_ID, "default character must remain Enter2Credits")
	_assert_cond(game.cycle_character() == Characters.MAGS_NOCTIS_ID, "1st cycle -> mags_noctis")
	_assert_cond(game.cycle_character() == Characters.COMET_ECLIPSE_ID, "2nd cycle -> comet_eclipse")
	_assert_cond(game.cycle_character() == Characters.BOWMAN_ID, "3rd cycle -> bowman")
	_assert_cond(game.cycle_character() == Characters.EVA_ID, "4th cycle -> e_va")
	_assert_cond(game.cycle_character() == Characters.DARK_KYUBI_ID, "5th cycle -> dark_kyubi")
	_assert_cond(game.is_kyubi() and k.visible and not game.hero.visible and not game.eva_sprite.visible, "Kyubi visibility mismatch")
	_assert_cond(k.beasts.filter(func(b): return b.visible).size() == 2, "Kyubi idle must show 2 protective beasts")
	_assert_cond(game.cycle_character() == Characters.ENTER2CREDITS_ID, "6th cycle -> wrap to enter2credits")
	_assert_cond(k.beasts.filter(func(b): return b.visible).size() == 0, "Beasts must hide immediately when switching away from Kyubi")

	# F1 + KEY_6 selection
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	hud._input(f1)
	_assert_cond(hud.selecting_character, "F1 must open character select")
	var key6 := InputEventKey.new()
	key6.keycode = KEY_6
	key6.pressed = true
	hud._input(key6)
	_assert_cond(not hud.selecting_character and game.is_kyubi(), "KEY_6 must select Dark Kyubi and close overlay")

	# 3. Left and right movement at E-Va's template speed (140, 90) and 7 FPS walk.
	_assert_cond(game.current_move_speed() == Vector2(140.0, 90.0), "Kyubi move speed must match E-Va template (140, 90)")
	var seen_walk_frames := {}
	for face_left in [false, true]:
		game.hero.flip_h = face_left
		game.step = Vector2(-140.0 if face_left else 140.0, 0.0) * DT
		for _i in 70:
			game.fight(DT, false)
			_assert_cond(k.animation == &"walk", "Kyubi must play walk while moving")
			seen_walk_frames[k.frame] = true
			_assert_cond(k.beasts.filter(func(b): return b.visible).size() == 2, "Exactly 2 beasts must follow while walking")
	_assert_cond(seen_walk_frames.size() == 8, "Walk must cycle through all 8 frames, saw %d" % seen_walk_frames.size())
	game.step = Vector2.ZERO
	game.fight(DT, false)
	_assert_cond(k.animation == &"idle" and k.frame == 0, "Stopping walk must return to idle frame 0")

	# 4. Holding attack must NOT auto-advance past stage 1.
	var stages_seen: Array[int] = []
	k.sweep_started.connect(func(n): stages_seen.append(n))
	game.reset_wave()
	game.feet = Vector2(500, 420)
	game.refresh()
	for _i in 90:
		game.fight(DT, true)
	_assert_cond(stages_seen == [1], "Holding attack must only run stage 1, got %s" % str(stages_seen))
	_assert_cond(not k.busy(), "Stage 1 + link window must finish cleanly")
	_assert_cond(k.beasts.filter(func(b): return b.visible).size() == 2, "Must return to 2 beasts after stage 1")

	# Release attack so next press is a fresh press
	game.fight(DT, false)

	# 5. Buffered 3-stage combo: beast counts 2 -> 3 -> 4, pointing pose held, depth ordering z_index 0/1, durations.
	stages_seen.clear()
	var stage_ticks := [0, 0, 0, 0]
	var saw_z0 := false
	var saw_z1 := false
	# Simulate 3 discrete taps (presses without echo)
	game.yo_taps = 3
	game.fight(DT, false)
	var safety := 0
	while k.stage > 0 and safety < 300:
		var st: int = k.stage
		stage_ticks[st] += 1
		_assert_cond(k.animation == &"combo" and k.frame == 1, "Kyubi must hold pointing pose (combo frame 1) during stage %d" % st)
		var vis_beasts: Array = k.beasts.filter(func(b): return b.visible)
		var expected_beasts: int = [2, 2, 3, 4][st]
		_assert_cond(vis_beasts.size() == expected_beasts, "Stage %d must show %d beasts, got %d" % [st, expected_beasts, vis_beasts.size()])
		for b in vis_beasts:
			if b.z_index == 0: saw_z0 = true
			if b.z_index == 1: saw_z1 = true
		game.fight(DT, false)
		safety += 1
	_assert_cond(stages_seen == [1, 2, 3], "Buffered 3 taps must execute stages [1, 2, 3], got %s" % str(stages_seen))
	_assert_cond(stage_ticks[1] >= 28 and stage_ticks[1] <= 34, "Stage 1 duration ~0.50s (30 ticks), got %d" % stage_ticks[1])
	_assert_cond(stage_ticks[2] >= 34 and stage_ticks[2] <= 40, "Stage 2 duration ~0.60s (36 ticks), got %d" % stage_ticks[2])
	_assert_cond(stage_ticks[3] >= 70 and stage_ticks[3] <= 76, "Stage 3 duration ~1.20s (72 ticks), got %d" % stage_ticks[3])
	_assert_cond(saw_z0 and saw_z1, "Orbiting beasts must use both background (z=0) and foreground (z=1) depth ordering")
	_assert_cond(k.beasts.filter(func(b): return b.visible).size() == 2, "Must return to 2 protective beasts after 3-stage combo")

	# 6. 360-degree hit detection from every direction (16 angles, both facings) + outward knockback on stage 3 + once per stage.
	for face_left in [false, true]:
		game.hero.flip_h = face_left
		for n in [1, 2, 3]:
			var rad := 52.0 * float(n)
			for j in 16:
				game.reset_wave()
				game.feet = Vector2(500, 440)
				game.refresh()
				var axis := Vector2.from_angle(TAU * float(j) / 16.0)
				# The fox orbit: an ellipse R across, R x 0.38 deep (scaled with depth),
				# grown by a fox (30 art px) + the enemy's half body across and the
				# 22 px hero lane in depth. In just inside the edge, out just outside.
				var sc: float = game.depth_scale(game.feet.y)
				var e_in = game.spawn_thug(game.feet, 1, 6, true, "right")
				var e_out = game.spawn_thug(game.feet, 1, 6, true, "right")
				var half: float = game.enemy_body_half(e_in)
				var across: float = rad * sc + 30.0 * sc + half
				var deep: float = rad * sc * 0.38 + 22.0
				var edge: float = 1.0 / sqrt(pow(axis.x / across, 2.0) + pow(axis.y / deep, 2.0))
				e_in.position = game.feet + axis * (edge * 0.92)
				e_out.position = game.feet + axis * (edge * 1.08)
				var before_dist: float = e_in.position.distance_to(game.feet)
				game.kyubi_struck.clear()
				game.kyubi_strike(n, rad)
				game.kyubi_strike(n, rad) # duplicate tick must NOT double-damage
				var expected_life := 4 if n == 3 else 5
				_assert_cond(e_in.get_meta("life") == expected_life,
					"Stage %d angle %d (flip=%s): in-range enemy life=%d expected %d" % [n, j, str(face_left), e_in.get_meta("life"), expected_life])
				_assert_cond(e_out.get_meta("life") == 6,
					"Stage %d angle %d (flip=%s): out-of-range enemy must not be hit" % [n, j, str(face_left)])
				if n == 3:
					var after_dist: float = e_in.position.distance_to(game.feet)
					# Only assert strict radial push when not clamped against street top/bottom wall
					if absf(axis.y) < 0.5:
						_assert_cond(after_dist > before_dist + 10.0, "Stage 3 must apply outward knockback")

	# 7. Rear protection mechanic (guard_rear).
	game.reset_wave()
	game.feet = Vector2(500, 440)
	game.hero.flip_h = false # facing right
	game.refresh()
	var rear_thug = game.spawn_thug(Vector2(476, 440), 1, 3, false, "left") # behind Kyubi (left), point-blank
	var start_hp: int = game.hp
	var start_x: float = rear_thug.position.x
	game.fight(DT, false)
	_assert_cond(game.hp == start_hp, "Rear attack while free must be intercepted by shadow beast (hp=%d vs %d)" % [game.hp, start_hp])
	_assert_cond(rear_thug.position.x < start_x - 10.0, "Rear protection must push rear attacker back")
	_assert_cond(rear_thug.stunned > 0.0, "Rear protection must stagger rear attacker")
	_assert_cond(k.guard_delay > 1.5, "Rear protection must enter cooldown")

	# Frontal attack must NOT be intercepted
	game.reset_wave()
	game.feet = Vector2(500, 440)
	game.hero.flip_h = false # facing right
	game.refresh()
	var front_thug = game.spawn_thug(Vector2(524, 440), 1, 3, false, "right")
	game.fight(DT, false)
	_assert_cond(game.hp == start_hp - 1, "Frontal attack must not be intercepted by rear guard (hp=%d)" % game.hp)

	# 8. Summon activation at frame 9 (15 FPS -> 0.60s) with existing Rosa support & HUD.
	game.reset_wave()
	game.feet = Vector2(500, 440)
	game.refresh()
	game.spawn_thug(Vector2(620, 440), 1, 3, false, "right")
	game.support.set_charges(2)
	game.equip_support(game.support)
	var apex_hits: Array = []
	k.summon_apex.connect(func(): apex_hits.append(1))
	var started: bool = game.activate_support()
	_assert_cond(started and game.is_support_tossing() and k.is_summoning() and k.busy(), "Kyubi support summon must start")
	var elapsed := 0.0
	var apex_time := -1.0
	while game.is_support_tossing() and elapsed < 1.5:
		var before_charges: int = game.support.charges
		elapsed += DT
		game.step_support_toss(DT)
		if before_charges == 2 and game.support.charges == 1 and apex_time < 0.0:
			apex_time = elapsed
	_assert_cond(apex_hits.size() == 1, "summon_apex must fire exactly once, got %d" % apex_hits.size())
	_assert_cond(apex_time >= 0.58 and apex_time <= 0.62, "summon_apex must fire at ~0.60 s (frame 9 @ 15 FPS), got %.3f s" % apex_time)
	_assert_cond(game.support.charges == 1, "Summon must consume 1 charge, left=%d" % game.support.charges)
	_assert_cond(game.support.cast >= 0.0, "Rosa support must activate at coin apex")
	_assert_cond(not game.is_support_tossing(), "Summon must finish and return to idle")

	# 9. Multiplayer input compatibility.
	var mp_inputs: Array = game.configure_multiplayer_inputs(2)
	_assert_cond(mp_inputs.size() == 2, "Multiplayer mode must create 2 independent input slots")
	_assert_cond(mp_inputs[0].joypad_device == 0 and mp_inputs[1].joypad_device == 1, "P1 and P2 must own separate joypad devices")
	var p2_atk := InputEventKey.new()
	p2_atk.keycode = KEY_U
	p2_atk.pressed = true
	mp_inputs[0].handle_event(p2_atk)
	mp_inputs[1].handle_event(p2_atk)
	_assert_cond(mp_inputs[0].attack_taps == 0 and mp_inputs[1].attack_taps == 1, "P2 attack input must not bleed into P1 Dark Kyubi input")
	game.configure_multiplayer_inputs(1)

	if failures > 0:
		printerr("KYUBI CHECK FAILED with %d failure(s)" % failures)
		quit(1)
		return
	print("KYUBI CHECK PASSED (6-char roster, 8f walk @ 7FPS (140,90), 3-stage 360-deg beast orbit 2/3/4 @ 52/104/156px & 0.5/0.6/1.2s, no hold auto-advance, depth z0/z1, rear guard, 0.60s Rosa summon, MP inputs)")
	quit(0)
