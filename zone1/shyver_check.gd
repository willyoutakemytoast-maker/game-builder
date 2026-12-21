extends SceneTree
# Headless verification for Shyver • Jellyfish Blessing (Official Shyver-V3-Kit integration):
#   1. Verbatim shyver.gd + Shyver-V3-Cast.png + Geyser.png + Jelly.png in zone1/shyver/.
#   2. Support drop pickup, HUD portrait/button, F2 Balance menu index 6.
#   3. Official V3 timings from coin apex:
#      0-2s Geyser water circle, 0.45s Shyver appears, 1.53s gift hat forms (frame 5),
#      2.91s release, 3.95-5.95s Jelly.png shroud covers player & progressively refills SP (0->3),
#      6.41s fade out, 7.10s finished.
#   4. Moving receiver tracking, summon enemy-damage immunity, no health/enemy damage, between-wave use.

const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("SHYVER_CHECK FAIL: " + msg)

func _run() -> void:
	var packed: PackedScene = load("res://demo.tscn")
	expect(packed != null, "demo.tscn loads")
	var game := packed.instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame

	var sh = game.shyver
	expect(sh != null and sh.fx != null, "Shyver support and verbatim V3 fx node initialized")
	expect(game.support_drop_pool.has(sh), "Shyver registered in support_drop_pool")
	expect(not bool(sh.fx.demo), "V3 demo mode disabled in main game")
	expect(sh.fx.pool != null and sh.fx.gel != null and sh.fx.hat != null and sh.fx.actor != null, "Geyser, Jelly, Hat, and Cast sprites loaded")

	# 1. Pickup drop collection + HUD swap + F2 tuner index 6
	game.reset_wave()
	game.feet = Vector2(320, 447)
	game.refresh()
	var drop: Sprite2D = game.spawn_support_drop(Vector2(320, 447), sh)
	expect(drop != null and drop.texture == sh.pickup.texture, "Shyver drop uses Shyver pickup texture")
	for _i in 45:
		game.step_support_drops(DT)
	expect(game.equipped_support == sh and sh.charges == 1 and sh.stored, "collecting Shyver drop equips her with 1 charge")
	expect(game.support.portrait.texture == sh.portrait_texture and game.support.portrait.visible, "HUD portrait switches to Shyver icon")

	game.set_tuner_support(6)
	expect(game.get_tuner_support_index() == 6 and game.equipped_support == sh and sh.charges >= 1, "F2 SUPPORT index 6 equips Shyver")
	game.set_tuner_support(0)
	expect(game.get_tuner_support_index() == 0 and sh.charges == 0, "F2 SUPPORT index 0 clears Shyver")

	# 2. Full V3 choreography + progressive 2.0s SP refill (0 -> 3) + moving receiver + summon immunity
	game.reset_wave()
	game.feet = Vector2(320, 447)
	game.hero.flip_h = false
	game.refresh()
	game.set_tuner_support(6)
	game.set_player_special_charges(0)

	var thug: Sprite2D = game.spawn_thug(Vector2(334.0, 447.0), 1, 6, true, "right", "heavy")
	thug.set_meta("entered", true)
	game.hp = 4 # Verify Shyver does NOT alter HP (no health or damage effects!)
	game.hurt = 0.0

	expect(game.activate_support() and game.is_support_tossing(), "coin toss activates Shyver")

	var emerged := false
	for _i in 50:
		game.step_support(DT, false)
		game.fight(DT, false, false)
		if sh.is_active():
			emerged = true
			break
	expect(emerged and game.hp == 4, "Shyver V3 starts at coin apex with summon enemy-damage immunity")

	var saw_geyser := false
	var saw_hat_forming := false
	var saw_jelly_shroud := false
	var saw_mid_refill := false
	var saw_smile := false

	for _i in 480:
		# Move player smoothly during toss & jelly shroud to verify live receiver tracking!
		if sh.is_active() and float(sh.fx.clock) >= 3.0 and float(sh.fx.clock) <= 5.5:
			game.feet.x = minf(390.0, game.feet.x + 0.5)
			game.refresh()
		game.step_support(DT, false)
		game.fight(DT, false, false)
		if sh.is_active():
			var t: float = float(sh.fx.clock)
			if t < 1.9 and sh.fx.pool.visible:
				saw_geyser = true
			if t > 2.4 and t < 2.8 and sh.fx.hat.visible and sh.fx.actor.frame == 2 and game.bonk_charges == 0:
				saw_hat_forming = true
			if sh.fx.gel.visible:
				saw_jelly_shroud = true
				var expected_head: Vector2 = sh.fx.to_local(game.actor.global_position) + sh.fx.head_offset
				expect(sh.fx.hat.position.distance_to(expected_head) < 1.5, "gift hat tracks moving player head during jelly shroud")
				if game.bonk_charges > 0 and game.bonk_charges < game.MAX_BONKS:
					saw_mid_refill = true
			if t > 5.0 and t < 6.0 and sh.fx.actor.frame == 4:
				saw_smile = true
		else:
			break

	expect(saw_geyser, "24-frame Geyser.png water eruption plays (0..2s)")
	expect(saw_hat_forming, "separate gift jellyfish hat forms above Shyver's palms (1.53..2.91s) before refill")
	expect(saw_jelly_shroud, "24-frame Jelly.png shroud drapes over player during 3.95..5.95s refill")
	expect(saw_mid_refill, "special meter refills progressively over the 2.0s jelly cascade")
	expect(saw_smile, "Shyver smiles (frame 4) before fading out")
	expect(not sh.is_active() and not sh.fx.actor.visible and not sh.fx.gel.visible and not sh.fx.pool.visible and not sh.fx.hat.visible, "Shyver V3 finishes cleanly at 7.10s")
	expect(game.hp == 4 and int(thug.get_meta("life")) == 6, "Shyver has no health or enemy damage effects and keeps player immune during summon")
	expect(
		game.bonk_charges == game.MAX_BONKS
		and game.mags_bonk_rain.get_charges() == game.MAX_BONKS
		and game.comet_beast.get_charges() == game.MAX_BONKS
		and game.bowman_holy_light.get_charges() == game.MAX_BONKS
		and game.eva_null_rift.get_charges() == game.MAX_BONKS
		and game.kyubi_legion.get_charges() == game.MAX_BONKS,
		"all 6 characters' special meters are fully recharged to MAX_BONKS"
	)

	# 3. Also usable between waves (with zero enemies on screen!)
	game.reset_wave()
	game.set_player_special_charges(1)
	game.set_tuner_support(6)
	expect(game.enemies.is_empty() and sh.can_activate(), "Shyver can be activated between waves even with 0 enemies")

	if failures > 0:
		print("SHYVER_FAIL (%d failures)" % failures)
		quit(1)
		return
	print("SHYVER_CHECK PASSED: official Shyver-V3-Kit (Geyser.png, Jelly.png, Shyver-V3-Cast.png, shyver.gd), moving receiver tracking, progressive full SP refill, summon immunity, and clean finish verified.")
	quit(0)
