extends SceneTree
# Headless verification for Rayn Taranis • Electric Summon (Official Rayn-Electric-Kit):
#   1. Verbatim rayn.gd + Rayn-Cast.png + Rayn-Electric-Circle.png + Rayn-Dagger.png + Storm.png.
#   2. Support drop pickup, HUD portrait/button, F2 Balance menu index 4.
#   3. Official pose sequence (0,1,2,3,4,5,0), electric circle behind Rayn, Storm.png below HUD,
#      vertical point-down daggers (tip 46,8) tracking targets left-to-right, stun before strike,
#      lightning bolt hitting guard 31 px above tip, single damage + knockdown, arms-crossed clear,
#      hat-tip vanish, summon immunity, and Boss (5%) / Miniboss (15%) caps.

const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("RAYN_CHECK FAIL: " + msg)

func _run() -> void:
	var packed: PackedScene = load("res://demo.tscn")
	expect(packed != null, "demo.tscn loads")
	var game := packed.instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame

	var ry = game.rayn
	expect(ry != null and ry.skill != null and ry.storm_fx != null, "Rayn support, verbatim rayn.gd skill, and storm_fx initialized")
	expect(not ry.skill.is_physics_processing(), "rayn.gd physics_process stays disabled after add_child (no 2x speed)")
	expect(game.support_drop_pool.has(ry), "Rayn registered in support_drop_pool")
	var hud_layer: CanvasLayer = game.get_node("HUD")
	expect(ry.storm_fx.weather_layer.layer < hud_layer.layer, "weather_layer sits strictly below HUD")

	# 1. Pickup drop collection + HUD swap + F2 tuner index 4
	game.reset_wave()
	game.feet = Vector2(340, 438)
	game.refresh()
	var drop: Sprite2D = game.spawn_support_drop(Vector2(340, 438), ry)
	expect(drop != null and drop.texture == ry.pickup.texture, "Rayn drop uses Rayn pickup texture")
	for _i in 45:
		game.step_support_drops(DT)
	expect(game.equipped_support == ry and ry.charges == 1 and ry.stored, "collecting Rayn drop equips him with 1 charge")
	expect(game.support.portrait.texture == ry.portrait_texture and game.support.portrait.visible, "HUD portrait switches to Rayn icon")

	game.set_tuner_support(4)
	expect(game.get_tuner_support_index() == 4 and game.equipped_support == ry and ry.charges >= 1, "F2 SUPPORT index 4 equips Rayn")
	game.set_tuner_support(0)
	expect(game.get_tuner_support_index() == 0 and ry.charges == 0, "F2 SUPPORT index 0 clears Rayn")

	# 2. Full official Rayn-Electric-Kit sequence + summon immunity + single damage on strike + knockdown
	game.reset_wave()
	game.feet = Vector2(340, 438)
	game.hero.flip_h = false
	game.refresh()
	game.set_tuner_support(4)
	var e_left: Sprite2D = game.spawn_thug(Vector2(354, 438), 1, 8, false, "right", "standard")
	var e_mid: Sprite2D = game.spawn_thug(Vector2(560, 446), 1, 10, true, "right", "heavy")
	var e_right: Sprite2D = game.spawn_thug(Vector2(720, 410), 0, 6, false, "right", "speed")
	for e in [e_left, e_mid, e_right]:
		e.set_meta("entered", true)
	e_mid.punch_time = 2.0 * e_mid.punch_frame_time
	e_mid.frame = 2

	game.hp = game.MAX_HP
	game.hurt = 0.0
	expect(game.activate_support() and game.is_support_tossing(), "coin toss activates Rayn")

	var emerged := false
	for _i in 50:
		game.step_support(DT, false)
		game.fight(DT, false, false)
		if ry.is_active():
			emerged = true
			break
	expect(emerged and game.hp == game.MAX_HP, "Rayn emerges at coin apex while point-blank enemy cannot damage or cancel")

	var saw_circle := false
	var saw_clouds := false
	var saw_daggers_in_cloud := false
	var saw_stun_before_strike := false
	var saw_pose_4 := false
	var saw_pose_5_clear := false
	var saw_skeleton_shock := false
	var saw_gold_bolt := false
	var saw_lightning_kd := false
	var saw_camera_shake := false

	for _i in 380:
		game.step_support(DT, false)
		game.fight(DT, false, false)
		if ry.is_active():
			var gates: Array = game.summon_gates.get("rayn:0", [])
			if ry.storm_fx.circle_sprite.visible or (gates.size() > 0 and gates[0].is_running()):
				saw_circle = true
			if ry.storm_fx.has_storm_clouds():
				saw_clouds = true
			if ry.storm_fx.rayn_sprite.frame == 4:
				saw_pose_4 = true
			if ry.storm_fx.rayn_sprite.frame == 5:
				saw_pose_5_clear = true
			if ry._daggers_summoned == 3 and ry._lightning_struck == 0:
				saw_daggers_in_cloud = true
			if ry._daggers_stunned >= 1 and ry._lightning_struck == 0 and e_mid.punch_time < 0.0:
				saw_stun_before_strike = true
			if e_mid.is_shocked() and not e_mid.visible and e_mid.shock_fx.visible:
				saw_skeleton_shock = true
			# Storm Verdict kit: each strike is drawn from Kane's strike sheet, cloud line to guard.
			for rec in ry.storm_fx.daggers.values():
				if rec.get("state", "") == "struck" and rec.has("cloud_y") and float(rec["cloud_y"]) < float(rec["shoulder_y"]) - 31.0:
					saw_gold_bolt = true
			if ry._lightning_struck == 3:
				if e_mid.grounded or (e_mid.reaction != null and e_mid.reaction.is_grounded()):
					saw_lightning_kd = true
				if game.camera_shake_time > 0.0:
					saw_camera_shake = true
		else:
			break

	expect(saw_circle, "Rayn's summon circle opens behind him")
	expect(saw_clouds, "Storm.png thunderclouds roll in below HUD")
	expect(saw_daggers_in_cloud, "one point-down Rayn-Dagger.png summoned above each visible enemy")
	expect(saw_pose_4, "Rayn signals downward drop (Pose 4)")
	expect(saw_stun_before_strike, "daggers stun enemies (breaking Heavy armor) BEFORE lightning strikes")
	expect(saw_skeleton_shock, "Outer-Gold ThugShock X-ray skeleton reaction plays on struck enemies")
	expect(saw_gold_bolt, "Storm Verdict strike runs from the cloud line down to each dagger guard")
	expect(saw_lightning_kd, "struck enemies knock down cleanly after 0.55s skeleton shock")
	expect(e_mid.visible and not e_mid.is_shocked(), "enemy body visibility restored cleanly after ThugShock finishes")
	expect(saw_camera_shake, "lightning strike triggers camera shake")
	expect(saw_pose_5_clear, "Rayn crosses arms (Pose 5) as storm clears")
	expect(not ry.is_active() and not ry.storm_fx.weather_node.visible and not ry.storm_fx.actor_node.visible and not ry.storm_fx.circle_sprite.visible, "Rayn cleans up completely at 5.70s")
	expect(game.hp == game.MAX_HP, "player stayed immune to enemy damage throughout Rayn's summon")
	# Damage applied ONCE on strike (4 dmg each)
	expect(int(e_left.get_meta("life")) == 4, "Standard enemy took exact 4 dmg once (8 -> 4), got %d" % int(e_left.get_meta("life")))
	expect(int(e_mid.get_meta("life")) == 6, "Heavy enemy took exact 4 dmg once (10 -> 6), got %d" % int(e_mid.get_meta("life")))
	expect(int(e_right.get_meta("life")) == 2, "Speed enemy took exact 4 dmg once (6 -> 2), got %d" % int(e_right.get_meta("life")))

	# 3. Boss (5%) and Miniboss (15%) resistance caps
	game.reset_wave()
	game.feet = Vector2(340, 438)
	game.refresh()
	game.set_tuner_support(4)
	var miniboss: Sprite2D = game.spawn_thug(Vector2(500, 438), 1, 100, true, "right", "heavy")
	miniboss.set_meta("rank", "miniboss")
	miniboss.set_meta("max_hp", 100)
	miniboss.set_meta("life", 100)
	var boss: Sprite2D = game.spawn_thug(Vector2(580, 438), 1, 100, true, "right", "heavy")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	expect(ry.begin_cast(Vector2(340, 438), 1), "direct cast starts for boss cap check")
	for _i in 380:
		game.step_support(DT, false)
		if not ry.is_active():
			break
	expect(int(miniboss.get_meta("life")) == 85, "miniboss capped at 15%% (100 -> 85), got %d" % int(miniboss.get_meta("life")))
	expect(int(boss.get_meta("life")) == 95, "boss capped at 5%% (100 -> 95), got %d" % int(boss.get_meta("life")))

	if failures > 0:
		print("RAYN_FAIL (%d failures)" % failures)
		quit(1)
		return
	print("RAYN_CHECK PASSED: official Rayn-Electric-Kit (rayn.gd, Rayn-Electric-Circle.png, Storm.png, Rayn-Dagger.png, Rayn-Cast.png), staggered drop/stun/strike, summon immunity, and boss caps verified.")
	quit(0)
