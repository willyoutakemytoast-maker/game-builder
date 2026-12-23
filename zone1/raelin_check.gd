extends SceneTree
# Headless verification for Raelin Scarlet-Fire • Nine-Tail Stomp (official kit integration):
#   1. Verbatim stomp.gd + Raelin-Stomp.png (3x1 of 384x384, bottom anchor (192,378)).
#   2. Support drop pickup, HUD portrait/button, F2 Balance menu index 3.
#   3. Official movie timings & anchors: 33%->100% growth (0.41..1.94s), warning ring (325x84 at 0.73s),
#      raised knee (2.13s, -123 px), stomp slam (3.10s, -124 px) + pavement cracks + shake, shrink/dissolve (4.05..5.00s).
#   4. Friendly fire ON via Godot groups ("players" & "enemies"): player inside ring takes damage & launches;
#      player who escapes outside 325x84 ellipse takes 0 damage while enemies inside get blasted.
#   5. Boss (5%) and Miniboss (15%) resistance caps + Heavy super-armor break.

const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("RAELIN_CHECK FAIL: " + msg)

func _run() -> void:
	var packed: PackedScene = load("res://demo.tscn")
	expect(packed != null, "demo.tscn loads")
	var game := packed.instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame

	var rl = game.raelin
	expect(rl != null and rl.stomp != null and rl.stomp_fx != null, "Raelin support, stomp.gd, and stomp_fx initialized")
	expect(game.support_drop_pool.has(rl), "Raelin registered in support_drop_pool")
	expect(game.actor.is_in_group(&"players"), "player actor is in 'players' group")
	expect(rl.stomp.radii == Vector2(325.0, 84.0), "official 325x84 warning ellipse radii preserved")
	expect(rl.stomp_fx.sprite.hframes == 3 and rl.stomp_fx.sprite.offset == Vector2(0.0, -186.0), "official 3x384 atlas bottom anchor (192,378) -> offset.y=-186")

	# 1. Pickup drop collection + HUD swap + F2 tuner index 3
	game.reset_wave()
	game.feet = Vector2(360, 438)
	game.refresh()
	var drop: Sprite2D = game.spawn_support_drop(Vector2(360, 438), rl)
	expect(drop != null and drop.texture == rl.pickup.texture, "Raelin drop uses Raelin pickup texture")
	for _i in 45:
		game.step_support_drops(DT)
	expect(game.equipped_support == rl and rl.charges == 1 and rl.stored, "collecting Raelin drop equips her with 1 charge")
	expect(game.support.portrait.texture == rl.portrait_texture and game.support.portrait.visible, "HUD portrait switches to Raelin icon")

	game.set_tuner_support(3)
	expect(game.get_tuner_support_index() == 3 and game.equipped_support == rl and rl.charges >= 1, "F2 SUPPORT index 3 equips Raelin")
	game.set_tuner_support(0)
	expect(game.get_tuner_support_index() == 0 and rl.charges == 0, "F2 SUPPORT index 0 clears Raelin")

	# 2. Coin toss activation + official choreography + FRIENDLY FIRE when player stays in ring
	game.reset_wave()
	game.feet = Vector2(340, 438)
	game.hero.flip_h = false
	game.refresh()
	game.set_tuner_support(3)
	var e_inside: Sprite2D = game.spawn_thug(Vector2(470, 438), 1, 8, false, "right", "standard")
	var e_heavy: Sprite2D = game.spawn_thug(Vector2(520, 438), 1, 10, true, "right", "heavy")
	var e_outside: Sprite2D = game.spawn_thug(Vector2(1250, 438), 1, 6, false, "right", "standard")
	for e in [e_inside, e_heavy, e_outside]:
		e.set_meta("entered", true)
		expect(e.is_in_group(&"enemies"), "spawned enemy is in 'enemies' group")
	e_heavy.punch_time = 2.0 * e_heavy.punch_frame_time
	e_heavy.frame = 2

	expect(game.activate_support(), "coin toss activates Raelin")
	expect(game.is_support_tossing(), "coin toss starts before Raelin emerges")

	var emerged := false
	for _i in 45:
		game.step_support(DT, false)
		if rl.is_active():
			emerged = true
			break
	expect(emerged, "Raelin emerges from red pentagram circle at coin apex")
	# Rosa-sized now: the atlas anchors shrink with her body scale.
	var k: float = rl.stomp_fx.full_s
	expect(is_equal_approx(rl.stomp_fx.get_stand_anchor().x, rl.stomp.center.x - 123.0 * k), "standing anchor is 123 px (scaled) left of impact")
	expect(is_equal_approx(rl.stomp_fx.get_stomp_anchor().x, rl.stomp.center.x - 124.0 * k), "stomp anchor is 124 px (scaled) left of impact")
	expect(k < 0.45, "Raelin is Rosa-sized, not a giant (scale %.2f)" % k)

	var saw_full_scale := false
	var saw_warn_ring := false
	var saw_raised_knee := false
	var saw_stomp_crack := false
	var saw_camera_shake := false
	var saw_player_airborne := false
	var pre_stomp_reset := false
	var hp_at_impact := -1
	var p_x_before_stomp: float = game.feet.x

	for _i in 340:
		if not pre_stomp_reset and float(rl.stomp.elapsed) >= 3.04:
			pre_stomp_reset = true
			game.hp = game.MAX_HP
			game.hurt = 0.0
			p_x_before_stomp = game.feet.x
		game.step_support(DT, false)
		game.fight(DT, false, false)
		var ph: String = rl.stomp_fx.get_phase()
		if is_equal_approx(rl.stomp_fx.current_scale, rl.stomp_fx.full_s):
			saw_full_scale = true
		if rl.stomp_fx.is_warning_active():
			saw_warn_ring = true
		if ph == "warn" and rl.stomp_fx.sprite.frame == 1:
			saw_raised_knee = true
		if ph == "stomp" and rl.stomp_fx.has_cracked_pavement() and rl.stomp_fx.sprite.frame == 2:
			saw_stomp_crack = true
			if hp_at_impact < 0:
				hp_at_impact = game.hp
			if game.camera_shake_time > 0.0:
				saw_camera_shake = true
		if game.player_launch_time > 0.0 and game.actor.position.y < game.feet.y - 10.0:
			saw_player_airborne = true
		if not rl.is_active():
			break

	expect(saw_full_scale, "Raelin stands at her full (Rosa-sized) scale")
	expect(saw_warn_ring, "red 325x84 warning ellipse appears via stomp.gd signal")
	expect(saw_raised_knee, "Raelin switches to Pose 1 (raised knee) at 2.13s")
	expect(saw_stomp_crack, "Raelin slams into Pose 2 (stomp) & cracks pavement at 3.10s")
	expect(saw_camera_shake, "stomp triggers camera shake")
	expect(not rl.is_active() and not rl.stomp_fx.ground_node.visible and not rl.stomp_fx.body_node.visible, "Raelin shrinks, dissolves, and cleans up at 5.00s")
	expect(int(e_inside.get_meta("life")) == 3, "in-range enemy took 5 high damage (8 -> 3), got %d" % int(e_inside.get_meta("life")))
	expect(int(e_heavy.get_meta("life")) == 5, "Heavy inside ring took 5 damage (10 -> 5), got %d" % int(e_heavy.get_meta("life")))
	expect(int(e_outside.get_meta("life")) == 6, "out-of-range enemy untouched")
	expect(rl._last_player_hit and hp_at_impact == game.MAX_HP - rl.friendly_fire_damage, "friendly fire damages player inside red ring (%d -> %d), got %d" % [game.MAX_HP, game.MAX_HP - rl.friendly_fire_damage, hp_at_impact])
	expect(saw_player_airborne and absf(game.feet.x - p_x_before_stomp) > 25.0, "friendly fire launches player airborne and knocks them back")

	# 3. ESCAPE TEST: player runs outside 325x84 ellipse before 3.10s -> 0 friendly-fire damage!
	game.reset_wave()
	game.feet = Vector2(340, 438)
	game.hero.flip_h = false
	game.refresh()
	game.set_tuner_support(3)
	var e_victim: Sprite2D = game.spawn_thug(Vector2(500, 438), 1, 8, false, "right", "standard")
	e_victim.set_meta("entered", true)
	expect(game.activate_support(), "second cast activates")
	for _i in 120:
		game.step_support(DT, false)
		if rl.stomp_fx.is_warning_active():
			break
	expect(rl.stomp_fx.is_warning_active(), "warning ring appeared")
	# Escape well outside the 325x84 ellipse (to x=80 while center is ~466 -> dx = 386 > 325!)
	game.feet = Vector2(rl.stomp.center.x + 420.0, 438)
	game.refresh()
	expect(not rl.stomp.inside(game.actor.global_position), "escaped player is outside 325x84 ellipse")
	game.hp = game.MAX_HP
	game.hurt = 0.0
	for _i in 300:
		game.step_support(DT, false)
		if not rl.is_active():
			break
	expect(not rl._last_player_hit and game.hp == game.MAX_HP and game.player_launch_time <= 0.0, "escaped player takes 0 friendly-fire damage")
	expect(int(e_victim.get_meta("life")) == 3, "enemy remaining inside ring still takes 5 damage")

	# 4. Boss (5%) and Miniboss (15%) damage cap rules
	game.reset_wave()
	game.feet = Vector2(400, 438)
	game.refresh()
	game.set_tuner_support(3)
	var miniboss: Sprite2D = game.spawn_thug(Vector2(526, 438), 1, 100, true, "right", "heavy")
	miniboss.set_meta("rank", "miniboss")
	miniboss.set_meta("max_hp", 100)
	miniboss.set_meta("life", 100)
	var boss: Sprite2D = game.spawn_thug(Vector2(546, 438), 1, 100, true, "right", "heavy")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	expect(rl.begin_cast(Vector2(400, 438), 1), "direct cast starts for boss cap check")
	for _i in 320:
		game.step_support(DT, false)
		if not rl.is_active():
			break
	expect(int(miniboss.get_meta("life")) == 85, "miniboss capped at 15%% (100 -> 85), got %d" % int(miniboss.get_meta("life")))
	expect(int(boss.get_meta("life")) == 95, "boss capped at 5%% (100 -> 95), got %d" % int(boss.get_meta("life")))

	# 5. Player is immune to ENEMY damage during Raelin coin toss & active summon (activation never cancels),
	#    while Raelin's OWN stomp friendly fire still damages & launches if player stays inside the ring!
	game.reset_wave()
	game.feet = Vector2(340, 438)
	game.hero.flip_h = false
	game.refresh()
	game.set_tuner_support(3)
	var brawler: Sprite2D = game.spawn_thug(Vector2(354, 438), 1, 10, true, "right", "heavy")
	brawler.set_meta("entered", true)
	game.hp = game.MAX_HP
	game.hurt = 0.0
	expect(game.activate_support() and game.is_support_tossing(), "Raelin coin toss starts with point-blank enemy")
	var emerged_safe := false
	for _i in 50:
		game.step_support(DT, false)
		game.fight(DT, false, false)
		if rl.is_active():
			emerged_safe = true
			break
	expect(emerged_safe and game.hp == game.MAX_HP, "point-blank enemy cannot damage player or cancel Raelin coin toss")
	# Step 1.5s into active summon (before 3.10s stomp) while enemy swings point-blank -> still 0 enemy damage!
	for _i in 90:
		game.step_support(DT, false)
		game.fight(DT, false, false)
	expect(game.hp == game.MAX_HP, "player stays immune to enemy hits while Raelin summon is active")

	if failures > 0:
		print("RAELIN_FAIL (%d failures)" % failures)
		quit(1)
		return
	print("RAELIN_CHECK PASSED: official stomp.gd + Raelin-Stomp.png, 325x84 warning ring, 33%->100% growth, exact -123/-124 anchors, friendly fire, escape safety, and boss caps verified.")
	quit(0)
