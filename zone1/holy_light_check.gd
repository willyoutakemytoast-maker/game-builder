extends SceneTree
# Comprehensive headless verification for Bowman's HOLY LIGHT special in Zone 1.
# Run: godot --headless -s holy_light_check.gd

const Characters := preload("res://characters.gd")

func _init() -> void:
	call_deferred("_run")

var failures := 0

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("HOLY_LIGHT_CHECK FAILED: " + msg)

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
	# 1. Sprite sheet & SpriteFrames validation
	var bible_tex: Texture2D = load("res://Bowman/Bowman-Bible.png")
	_assert_cond(bible_tex != null, "failed to load Bowman-Bible.png")
	var img := bible_tex.get_image()
	_assert_cond(img.get_width() == 480 and img.get_height() == 256, "Bowman-Bible.png must be 480x256")
	for r in 2:
		for c in 3:
			var bb := _cell_bbox(img, c * 160, r * 128, 160, 128)
			_assert_cond(bb.size.x > 0 and bb.size.y > 0, "Bowman-Bible frame %d empty" % (r * 3 + c))
			_assert_cond(bb.position.y + bb.size.y == 128, "Bowman-Bible frame %d foot anchor y must be 128, got %d" % [r * 3 + c, bb.position.y + bb.size.y])

	var sf: SpriteFrames = load("res://Bowman/Bowman.tres")
	_assert_cond(sf != null and sf.has_animation(&"holy_light"), "Bowman.tres must contain holy_light animation")
	_assert_cond(sf.get_frame_count(&"holy_light") == 6, "holy_light animation must have 6 frames")

	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	_assert_cond(game.select_character(Characters.BOWMAN_ID), "failed to select Bowman")
	_assert_cond(game.bowman_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Bowman sprite must use nearest-neighbor filtering")
	_assert_cond(bool(Characters.get_by_id(Characters.BOWMAN_ID).get("has_bonk", false)), "Bowman must have has_bonk=true in registry")

	# HUD layer above Holy Light FX
	var hud_layer: CanvasLayer = game.get_node_or_null("HUD")
	_assert_cond(hud_layer != null and hud_layer.layer >= 1, "HUD CanvasLayer must render above world effects")
	_assert_cond(game.bowman_holy_light._pillars_fx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "pillars FX must use nearest filter")
	_assert_cond(game.bowman_holy_light._status_fx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "status FX must use nearest filter")

	var dt := 1.0 / 60.0

	# 2. Test BOTH facing directions, 3.52 s duration, all 6 poses, 4 burn ticks, 2.0 s freeze,
	#    enemy damage reactions while frozen, off-screen enemy untouched, and recovery.
	for facing in [1, -1]:
		game.reset_wave()
		game.select_character(Characters.BOWMAN_ID)
		game.feet = Vector2(220.0 if facing > 0 else 720.0, 440.0)
		game.hero.flip_h = facing < 0
		game.bowman_sprite.flip_h = facing < 0
		game.refresh()

		var e1 = game.spawn_thug(Vector2(265.0 if facing > 0 else 675.0, 440.0), 1, 12, false, "right") # point-blank attacker
		var e2 = game.spawn_thug(Vector2(480.0, 455.0), 1, 12, false, "right")
		var e3 = game.spawn_thug(Vector2(600.0 if facing > 0 else 340.0, 420.0), 1, 12, false, "right")
		var offscreen = game.spawn_thug(Vector2(1500.0, 440.0), 1, 12, false, "right")
		for e in [e1, e2, e3]:
			e.set_meta("entered", true)
		offscreen.set_meta("entered", false)
		var hp_at_freeze_start: int = game.hp
		_assert_cond(game.bonk_ready, "Bowman bonk_ready must be true with on-screen enemies")
		_assert_cond(game.bonk_charges == 3, "Bowman must start with 3 charges")

		# Trigger via fight() with special_press=true, then keep holding it to verify NO hold-repeat!
		game.fight(dt, false, true)
		_assert_cond(game.is_bowman_holy_light_active(), "Holy Light must activate on rising edge (facing=%d)" % facing)
		_assert_cond(game.bonk_charges == 2, "must consume exactly 1 charge per cast")
		_assert_cond(game.bowman_sprite.offset == Vector2(0, -64), "foot anchor offset must be (0, -64) during cast")
		_assert_cond(game.bowman_sprite.flip_h == (facing < 0), "Bowman flip_h must match facing=%d" % facing)

		var seen_poses := {}
		var saw_lean_while_frozen := false
		var saw_flash_while_frozen := false
		var saved_pos := {}
		var tick_checks := {}
		var cast_elapsed := dt
		var finished_at := -1.0

		for step_i in range(1, 240):
			game.fight(dt, false, true) # Hold special button the whole time -> must NOT re-cast!
			cast_elapsed += dt
			if game.is_bowman_holy_light_active():
				seen_poses[game.bowman_sprite.frame] = true
			elif finished_at < 0.0:
				finished_at = cast_elapsed

			# Before contact (t ~ 0.90s): still 12 HP, not frozen yet
			if step_i == 53:
				_assert_cond(int(e1.get_meta("life")) == 12, "no burn damage before 1.0s contact")
				_assert_cond(not e1.is_frozen(), "not frozen before 1.0s contact")
			# Right before contact (t ~ 0.97s): start a point-blank enemy punch so freeze must interrupt it
			if step_i == 58:
				e1.position = game.feet + Vector2(36.0 * float(facing), 0.0)
				e1.punch_time = 0.15
			if step_i == 61:
				hp_at_freeze_start = game.hp

			# Just after contact & tick 1 (t ~ 1.05s): frozen, attack interrupted, 11 HP, damage reaction active
			if step_i == 63:
				for e in [e1, e2, e3]:
					_assert_cond(e.is_frozen(), "on-screen enemy must be frozen at t=1.05s")
					_assert_cond(e.punch_time < 0.0, "active enemy attack must be interrupted on freeze")
					_assert_cond(int(e.get_meta("life")) == 11, "tick 1 must deal 1 dmg (expected 11, got %d)" % int(e.get_meta("life")))
					saved_pos[e.get_instance_id()] = e.position
					if e.reaction != null and e.reaction.is_leaning():
						saw_lean_while_frozen = true
					if e.freeze_damage_flash > 0.0:
						saw_flash_while_frozen = true
				_assert_cond(not offscreen.is_frozen() and int(offscreen.get_meta("life")) == 12, "off-screen enemy must NOT be targeted")
				tick_checks[1] = true

			# Tick 2 (t ~ 1.55s): 10 HP, still frozen at exact saved position
			if step_i == 93:
				for e in [e1, e2, e3]:
					_assert_cond(e.is_frozen(), "enemy must remain frozen at t=1.55s")
					_assert_cond(e.position.distance_to(saved_pos[e.get_instance_id()]) < 0.01, "frozen enemy must not move")
					_assert_cond(int(e.get_meta("life")) == 10, "tick 2 must deal 1 dmg (expected 10, got %d)" % int(e.get_meta("life")))
				tick_checks[2] = true

			# Tick 3 (t ~ 2.05s): 9 HP
			if step_i == 123:
				for e in [e1, e2, e3]:
					_assert_cond(e.is_frozen(), "enemy must remain frozen at t=2.05s")
					_assert_cond(int(e.get_meta("life")) == 9, "tick 3 must deal 1 dmg (expected 9, got %d)" % int(e.get_meta("life")))
				tick_checks[3] = true

			# Tick 4 (t ~ 2.55s): 8 HP
			if step_i == 153:
				for e in [e1, e2, e3]:
					_assert_cond(e.is_frozen(), "enemy must remain frozen at t=2.55s")
					_assert_cond(int(e.get_meta("life")) == 8, "tick 4 must deal 1 dmg (expected 8, got %d)" % int(e.get_meta("life")))
				tick_checks[4] = true

			# Just before freeze release (t ~ 2.95s): still frozen, and Bowman took 0 damage from point-blank frozen enemy & no friendly fire!
			if step_i == 177:
				_assert_cond(game.hp == hp_at_freeze_start, "no friendly fire and frozen enemies deal 0 damage during freeze")
				for e in [e1, e2, e3]:
					_assert_cond(e.is_frozen(), "enemy still frozen at t=2.95s")

			# After freeze release (t ~ 3.10s): all surviving enemies unfrozen and recovering!
			if step_i == 186:
				for e in [e1, e2, e3]:
					_assert_cond(not e.is_frozen(), "enemy must be released after 2.0s freeze")

		_assert_cond(tick_checks.size() == 4, "all 4 burn ticks must be verified")
		_assert_cond(seen_poses.size() == 6, "all 6 Bible animation poses must play, got %s" % str(seen_poses.keys()))
		_assert_cond(saw_lean_while_frozen, "frozen enemies taking burn damage must trigger EnemyReaction lean")
		_assert_cond(saw_flash_while_frozen, "frozen enemies taking burn damage must trigger damage flash")
		_assert_cond(finished_at >= 3.48 and finished_at <= 3.60, "cast duration must be ~3.52s, got %.3fs" % finished_at)
		_assert_cond(not game.is_bowman_holy_light_active(), "holding K must NOT trigger repeat cast")
		_assert_cond(game.bonk_charges == 2, "holding K must NOT spend a second charge")
		_assert_cond(game.bowman_sprite.animation == &"idle" and game.bowman_sprite.offset == Vector2(0, -84), "Bowman must return to idle with normal foot anchor after cast")
		# Verify surviving enemies resumed moving after freeze expired (compared against frozen saved_pos)!
		_assert_cond(e2.position.distance_to(saved_pos[e2.get_instance_id()]) > 10.0, "surviving enemy must resume moving after freeze expires")

	# 3. Test 3-charge exhaustion (release + press for charges 2 and 3, then 0 charges fails)
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(220.0, 440.0)
	game.refresh()
	var dummy = game.spawn_thug(Vector2(450.0, 440.0), 1, 20, false, "right")
	dummy.set_meta("entered", true)
	for use_i in 3:
		_assert_cond(game.cast_bowman_holy_light(), "charge %d must cast" % (use_i + 1))
		_assert_cond(not game.cast_bowman_holy_light(), "cannot double-cast while active")
		for _s in 220:
			game.fight(dt, false, false)
	_assert_cond(game.bonk_charges == 0 and not game.cast_bowman_holy_light(), "0 charges must prevent casting")
	_assert_cond(int(dummy.get_meta("life")) == 8, "3 casts x 4 dmg = 12 dmg (20 -> 8), got %d" % int(dummy.get_meta("life")))

	# 4. Test player attacking a frozen enemy + enemy dying while frozen enters death animation!
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.hero.flip_h = false
	game.bowman_sprite.flip_h = false
	game.refresh()
	var low_hp_burn = game.spawn_thug(Vector2(400.0, 440.0), 1, 2, false, "right")
	var hit_while_frozen = game.spawn_thug(Vector2(480.0, 440.0), 1, 8, false, "right")
	low_hp_burn.set_meta("entered", true)
	hit_while_frozen.set_meta("entered", true)
	_assert_cond(game.cast_bowman_holy_light(), "cast for frozen-death & player-hit test")
	for _s in 65: # t ~ 1.08s: frozen + tick 1 landed (low_hp_burn=1, hit_while_frozen=7)
		game.fight(dt, false, false)
	_assert_cond(hit_while_frozen.is_frozen(), "hit_while_frozen must be frozen")
	# Simulate a teammate / player hitting hit_while_frozen while frozen
	var struck: bool = game.apply_reaction_strike(hit_while_frozen, "lean", 1, 2, {"attack_id": "test_hit_frozen", "duration": 0.25, "lean_level": 1})
	_assert_cond(struck, "players must be able to attack frozen enemies")
	_assert_cond(int(hit_while_frozen.get_meta("life")) == 5, "player hit while frozen must deal damage (7 -> 5)")
	_assert_cond(hit_while_frozen.is_frozen(), "player lean hit must keep enemy frozen")
	_assert_cond(hit_while_frozen.reaction.is_leaning() and hit_while_frozen.freeze_damage_flash > 0.0, "player hit on frozen enemy must trigger damage reaction")

	# Advance past tick 2 (t ~ 1.60s): low_hp_burn (1 HP -> 0 HP) must die and enter death animation!
	for _s in 32:
		game.fight(dt, false, false)
	_assert_cond(not game.enemies.has(low_hp_burn), "enemy defeated by burn while frozen must leave enemies list")
	_assert_cond(game.corpses.has(low_hp_burn), "enemy defeated while frozen must enter corpses death animation")
	_assert_cond(not low_hp_burn.is_frozen(), "defeated enemy must clear freeze immediately")
	_assert_cond(low_hp_burn.reaction.is_defeated(), "defeated enemy must be in EnemyReaction DEFEATED state")

	# Advance to let death animation finish cleanly
	for _s in 120:
		game.fight(dt, false, false)
	_assert_cond(not game.corpses.has(low_hp_burn), "defeated enemy death animation must finish and remove corpse")

	# 5. Boss and miniboss resistance test
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.refresh()
	var mini = game.spawn_thug(Vector2(420.0, 430.0), 1, 20, true, "right")
	mini.set_meta("entered", true)
	mini.set_meta("rank", "miniboss")
	mini.set_meta("max_hp", 20)
	var boss = game.spawn_thug(Vector2(520.0, 450.0), 1, 40, true, "right")
	boss.set_meta("entered", true)
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 40)
	_assert_cond(game.cast_bowman_holy_light(), "cast against miniboss & boss")
	for _s in 63: # t ~ 1.05s
		game.fight(dt, false, false)
	_assert_cond(mini.is_frozen() and boss.is_frozen(), "boss and miniboss briefly frozen at contact")
	for _s in 36: # t ~ 1.65s: boss (0.5s freeze) already unfrozen, miniboss (1.0s) still frozen
		game.fight(dt, false, false)
	_assert_cond(not boss.is_frozen(), "boss must resist freeze and recover early (~0.5s)")
	_assert_cond(mini.is_frozen(), "miniboss still frozen at 0.65s")
	for _s in 30: # t ~ 2.15s: miniboss (1.0s freeze) now unfrozen too
		game.fight(dt, false, false)
	_assert_cond(not mini.is_frozen(), "miniboss must recover early (~1.0s)")
	for _s in 100: # finish cast
		game.fight(dt, false, false)
	# Miniboss cap: 15% of 20 = 3 max dmg (20 -> 17); Boss cap: 5% of 40 = 2 max dmg (40 -> 38)
	_assert_cond(int(mini.get_meta("life")) == 17, "miniboss damage cap expected 17, got %d" % int(mini.get_meta("life")))
	_assert_cond(int(boss.get_meta("life")) == 38, "boss damage cap expected 38, got %d" % int(boss.get_meta("life")))

	# 6. Multiplayer independent charges & overlapping status effects
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.refresh()
	var p2_anchor := Node2D.new()
	p2_anchor.position = Vector2(260.0, 460.0)
	game.get_node("Actors").add_child(p2_anchor)
	var p2_ctrl = game.create_coop_holy_light(1, p2_anchor, null)
	var mp_foe = game.spawn_thug(Vector2(450.0, 440.0), 1, 20, false, "right")
	mp_foe.set_meta("entered", true)
	_assert_cond(game.cast_bowman_holy_light(), "P1 Holy Light cast")
	# Step 1.0s so P1 freezes mp_foe, then P2 casts overlapping Holy Light!
	for _s in 62:
		game.fight(dt, false, false)
	_assert_cond(mp_foe.is_frozen(), "P1 froze mp_foe")
	_assert_cond(game.cast_coop_holy_light(1, p2_anchor.position, 1), "P2 overlapping Holy Light cast")
	_assert_cond(p2_ctrl.get_charges() == 2 and game.bonk_charges == 2, "P1 and P2 maintain independent charge pools")
	# Step to t=3.15s (P1 released at 3.0s, P2 still holding freeze until ~4.03s!)
	for _s in 128:
		game.fight(dt, false, false)
	_assert_cond(mp_foe.is_frozen(), "releasing P1 must NOT clear P2's overlapping freeze")
	# Step past P2's release -> mp_foe must recover cleanly (no permanent freeze)
	for _s in 120:
		game.fight(dt, false, false)
	_assert_cond(not mp_foe.is_frozen(), "mp_foe must recover after both overlapping casts finish")
	_assert_cond(int(mp_foe.get_meta("life")) == 12, "two full casts = 8 total dmg (20 -> 12), got %d" % int(mp_foe.get_meta("life")))

	# 7. Cancel / character switch mid-freeze must release enemy cleanly
	game.reset_wave()
	game.select_character(Characters.BOWMAN_ID)
	game.feet = Vector2(200.0, 440.0)
	game.refresh()
	var c_foe = game.spawn_thug(Vector2(450.0, 440.0), 1, 12, false, "right")
	c_foe.set_meta("entered", true)
	_assert_cond(game.cast_bowman_holy_light(), "cast for cancel test")
	for _s in 65:
		game.fight(dt, false, false)
	_assert_cond(c_foe.is_frozen(), "c_foe frozen before cancel")
	game.select_character(Characters.ENTER2CREDITS_ID)
	_assert_cond(not c_foe.is_frozen(), "switching characters mid-cast must release freeze cleanly")

	if failures > 0:
		print("HOLY_LIGHT_CHECK FAILED (%d failures)" % failures)
		quit(1)
		return
	print("HOLY_LIGHT_CHECK PASSED")
	quit(0)
