extends SceneTree
# Headless verification for reusable Speed, Standard, and Heavy enemy archetypes.
# Run: godot --headless -s enemy_archetypes_check.gd

const EnemyArchetypesScript := preload("res://enemy_archetypes.gd")

func _init() -> void:
	call_deferred("_run")

var _failed := false

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		_failed = true
		push_error("ENEMY_ARCHETYPES_CHECK FAILED: " + msg)
		quit(1)

func _run() -> void:
	# 1. Verify registry & 7-sheet manifest for all 3 archetypes
	_assert_cond(EnemyArchetypesScript.ids().size() == 3, "expected 3 core enemy archetypes")
	for aid in ["speed", "standard", "heavy"]:
		var sheets: Dictionary = EnemyArchetypesScript.load_sheets(aid)
		for k in EnemyArchetypesScript.SHEET_KEYS:
			_assert_cond(sheets.has(k) and sheets[k] is Texture2D, "%s missing sheet key %s" % [aid, k])
		var prof := EnemyArchetypesScript.build_reaction_profile(aid, sheets)
		_assert_cond(prof.lean_texture != null and prof.launch_texture != null and prof.ground_texture != null and prof.fallback_hurt_texture != null, "%s reaction profile incomplete" % aid)

	# 2. Boot Zone 1 and spawn all 3 archetypes
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()

	var dscale: float = game.depth_scale(440.0)
	var e_spd: Sprite2D = game.spawn_thug(Vector2(520, 440), 1, 2, false, "right", "speed")
	var e_std: Sprite2D = game.spawn_thug(Vector2(560, 440), 1, 3, false, "right", "standard")
	var e_hvy: Sprite2D = game.spawn_thug(Vector2(600, 440), 1, 6, true, "right", "heavy")

	_assert_cond(e_spd.archetype_id == "speed" and e_std.archetype_id == "standard" and e_hvy.archetype_id == "heavy", "archetype_id mismatch")
	_assert_cond(e_spd.walk_speed > e_std.walk_speed * 1.4 and e_hvy.walk_speed < e_std.walk_speed, "speed ordering broken: spd=%.1f std=%.1f hvy=%.1f" % [e_spd.walk_speed, e_std.walk_speed, e_hvy.walk_speed])
	_assert_cond(e_spd.attack_period < e_std.attack_period and e_hvy.attack_period > e_std.attack_period, "attack_period ordering broken")
	_assert_cond(e_spd.flank_aggression and not e_std.flank_aggression and not e_hvy.flank_aggression, "flank_aggression flags mismatch")
	_assert_cond(e_hvy.damage_bonus == 1 and e_spd.damage_bonus == 0 and e_std.damage_bonus == 0, "Heavy must have +1 damage_bonus")
	_assert_cond(is_equal_approx(e_hvy.knockback_mult, 0.50), "Heavy knockback_mult must be 0.50")
	_assert_cond(e_hvy.scale.y > e_std.scale.y * 1.12 and e_spd.scale.y < e_std.scale.y, "visual depth-scale sizing mismatch: spd=%.3f std=%.3f hvy=%.3f (dscale=%.3f)" % [e_spd.scale.y, e_std.scale.y, e_hvy.scale.y, dscale])
	_assert_cond(e_spd.reaction.profile.launch_peak > e_std.reaction.profile.launch_peak and e_hvy.reaction.profile.launch_peak < e_std.reaction.profile.launch_peak, "launch_peak weight ordering broken")

	# 3. Verify Heavy Thug resists 50% of light hit knockback
	game.feet = Vector2(460, 440)
	game.hero.flip_h = false
	var std_x0: float = e_std.position.x
	var hvy_x0: float = e_hvy.position.x
	game.apply_reaction_strike(e_std, "lean", 1, 1, {"knockback": 20.0, "attack_id": "arch_kb_std"})
	game.apply_reaction_strike(e_hvy, "lean", 1, 1, {"knockback": 20.0, "attack_id": "arch_kb_hvy"})
	var std_dx: float = e_std.position.x - std_x0
	var hvy_dx: float = e_hvy.position.x - hvy_x0
	_assert_cond(is_equal_approx(std_dx, 20.0) and is_equal_approx(hvy_dx, 10.0), "Heavy knockback must be half of Standard (std=%.1f hvy=%.1f)" % [std_dx, hvy_dx])

	# 4. Verify Heavy Thug contact deals damage.enemy + 1 to player
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	game.feet = Vector2(460, 440)
	var hvy_puncher: Sprite2D = game.spawn_thug(Vector2(478, 440), 1, 6, true, "right", "heavy")
	hvy_puncher.set_meta("entered", true)
	game.hp = game.MAX_HP
	game.hurt = 0.0
	game.step = Vector2.ZERO
	game.fight(1.0 / 60.0, false, false)
	var expected_hp: int = game.MAX_HP - (game.damage.enemy + 1)
	_assert_cond(game.hp == expected_hp, "Heavy Thug punch should deal damage.enemy+1 (%d -> %d), got %d" % [game.MAX_HP, expected_hp, game.hp])

	# 5. Verify full reaction compatibility + ALL 7 custom sheets loaded (material == null!) on Speed & Heavy
	for aid in ["speed", "heavy"]:
		var e: Sprite2D = game.spawn_thug(Vector2(540, 440), 1, 10, aid == "heavy", "right", aid)
		for rk in ["walk", "punch", "hurt", "lean", "launch", "reactions", "rift_reach"]:
			_assert_cond(e.has_custom_sheet(rk), "%s must load custom %s.png" % [aid, rk])
		_assert_cond(e.material == null, "%s with all 7 custom sheets must have material == null" % aid)
		_assert_cond(e.apply_lean(0, 1, 0.34, "test_lean_" + aid) and e.material == null, "%s custom lean must disable fallback shader" % aid)
		e.reaction.reset(false)
		_assert_cond(e.apply_launch(1, false, "test_launch_" + aid) and e.reaction.is_airborne() and e.material == null, "%s launch failed or shader stayed active" % aid)
		e.reaction.reset(false)
		_assert_cond(e.apply_knockdown(1, 0.78, 0.0, false, "test_kd_" + aid) and e.grounded and e.material == null, "%s knockdown failed" % aid)
		_assert_cond(e.apply_stomp(1, false, "test_stomp_" + aid), "%s stomp failed" % aid)
		e.reaction.reset(false)
		e.apply_freeze("test_frz", 1.0)
		_assert_cond(e.is_frozen(), "%s freeze failed" % aid)
		e.clear_all_freezes()
		e.apply_rift_hold("test_rift", 1.0)
		_assert_cond(e.is_rift_held(), "%s rift hold failed" % aid)
		e.clear_all_rift_holds()
		e.apply_legion_grab("test_leg", 1.0)
		_assert_cond(e.is_legion_grabbed() and e.material == null, "%s legion grab failed or shader stayed active" % aid)
		e.clear_all_legion_grabs()

	# 6. Verify Zone 1 wave roster: Wave 1 Standard intro, Wave 2 Speed debut, Wave 3 Heavy debut
	game.reset_wave()
	game.wave_index = 0
	game.start_wave()
	var w1_archs := {}
	for e in game.enemies:
		w1_archs[e.archetype_id] = int(w1_archs.get(e.archetype_id, 0)) + 1
	_assert_cond(int(w1_archs.get("standard", 0)) == 4, "Wave 1 expected 4 standard, got %s" % str(w1_archs))

	game.reset_wave()
	game.wave_index = 1
	game.start_wave()
	var w2_archs := {}
	for e in game.enemies:
		w2_archs[e.archetype_id] = int(w2_archs.get(e.archetype_id, 0)) + 1
	_assert_cond(int(w2_archs.get("standard", 0)) == 2 and int(w2_archs.get("speed", 0)) == 2, "Wave 2 expected 2 standard + 2 speed, got %s" % str(w2_archs))

	game.reset_wave()
	game.wave_index = 2
	game.start_wave()
	var w3_archs := {}
	for e in game.enemies:
		w3_archs[e.archetype_id] = int(w3_archs.get(e.archetype_id, 0)) + 1
	_assert_cond(int(w3_archs.get("standard", 0)) == 2 and int(w3_archs.get("speed", 0)) == 1 and int(w3_archs.get("knife", 0)) == 1, "Wave 3 (the Knife's debut) expected 2 std + 1 spd + 1 knife, got %s" % str(w3_archs))

	# 7. Verify MULTIPLE enemies in range attack SIMULTANEOUSLY (never limited to 1 at a time!)
	game.reset_wave()
	game.feet = Vector2(460, 440)
	game.player_engaged = true
	var sim_a: Sprite2D = game.spawn_thug(Vector2(506, 440), 1, 6, false, "right", "standard")
	var sim_b: Sprite2D = game.spawn_thug(Vector2(512, 446), 1, 6, false, "right", "speed")
	var sim_c: Sprite2D = game.spawn_thug(Vector2(516, 434), 1, 6, true, "right", "heavy")
	for e in [sim_a, sim_b, sim_c]:
		e.set_meta("entered", true)
	game.hp = game.MAX_HP
	game.hurt = 0.0
	game.step = Vector2.ZERO
	game.fight(1.0 / 60.0, false, false)
	var simultaneous := 0
	for e in [sim_a, sim_b, sim_c]:
		if e.punch_time >= 0.0:
			simultaneous += 1
	_assert_cond(simultaneous == 3, "all 3 in-range enemies must swing simultaneously, got %d" % simultaneous)

	# 8. Verify Speed Thug Snap Side-Kick mixup: loads kick.png, engages at 66 px, lunges, shoves player
	game.reset_wave()
	game.feet = Vector2(460, 440)
	game.player_engaged = true
	var kicker: Sprite2D = game.spawn_thug(Vector2(526, 440), 1, 4, false, "right", "speed")
	kicker.set_meta("entered", true)
	_assert_cond(kicker.has_custom_sheet("kick") and kicker.kick_sheet != null, "Speed Thug must load custom kick.png")
	game.hp = game.MAX_HP
	game.hurt = 0.0
	game.step = Vector2.ZERO
	var kicker_x0: float = kicker.position.x
	var player_x0: float = game.feet.x
	var saw_kick := false
	var saw_lunge := false
	for _step in 24:
		game.fight(1.0 / 60.0, false, false)
		if kicker.using_kick and kicker.texture == kicker.kick_sheet:
			saw_kick = true
		if kicker.position.x < kicker_x0 - 8.0:
			saw_lunge = true
	_assert_cond(saw_kick, "Speed Thug at 66 px must trigger Snap Side-Kick using kick_sheet")
	_assert_cond(saw_lunge, "Speed Thug Snap Side-Kick must lunge forward toward player")
	_assert_cond(game.hp == game.MAX_HP - game.damage.enemy, "Speed Thug Snap Side-Kick should land damage (hp=%d)" % game.hp)
	# Heavy hits knock the hero down now: the knockdown reaction carries the push.
	for _r in 60:
		if game.hero_react.active():
			game.hero_react.step(1.0 / 60.0)
	_assert_cond(game.feet.x < player_x0 - 16.0, "Speed Thug Snap Side-Kick should push player back (x0=%.1f x1=%.1f)" % [player_x0, game.feet.x])

	# 9. Verify Heavy Thug windup super armor (light hits deal dmg w/o interrupt, Hit 3 launch breaks armor)
	#    and Heavy Haymaker shoves player back + triggers micro camera shake
	game.reset_wave()
	game.feet = Vector2(460, 440)
	game.hero.flip_h = false
	game.player_engaged = true
	var bruiser: Sprite2D = game.spawn_thug(Vector2(520, 440), 1, 8, true, "right", "heavy")
	bruiser.set_meta("entered", true)
	game.hp = game.MAX_HP
	game.hurt = 0.0
	game.step = Vector2.ZERO
	# Advance into windup frame 2 (super armor active)
	var entered_armor := false
	for _step in 20:
		game.fight(1.0 / 60.0, false, false)
		if bruiser.has_super_armor():
			entered_armor = true
			break
	_assert_cond(entered_armor, "Heavy Thug must enter windup super armor (f1..f3)")
	var bx_before: float = bruiser.position.x
	var blife_before: int = int(bruiser.get_meta("life"))
	game.apply_reaction_strike(bruiser, "lean", 1, 1, {"knockback": 24.0, "attack_id": "armor_light_test"})
	_assert_cond(int(bruiser.get_meta("life")) == blife_before - 1, "Light hit during Heavy super armor must still deal damage")
	_assert_cond(is_equal_approx(bruiser.position.x, bx_before), "Light hit during Heavy super armor must not knock Heavy back")
	_assert_cond(bruiser.punch_time >= 0.0 and bruiser.armor_flash_timer > 0.0, "Light hit must NOT interrupt Heavy windup and must flash armor")

	# Let Heavy finish his armored haymaker into impact frame -> shoves player + triggers camera shake
	var p_x_before: float = game.feet.x
	var saw_shake := false
	for _step in 26:
		game.fight(1.0 / 60.0, false, false)
		if game.camera_shake_time > 0.0:
			saw_shake = true
	_assert_cond(game.hp == game.MAX_HP - (game.damage.enemy + 1), "Armored Heavy haymaker should still land +1 bonus damage")
	# Heavy hits knock the hero down now: the knockdown reaction carries the push.
	for _r in 60:
		if game.hero_react.active():
			game.hero_react.step(1.0 / 60.0)
	_assert_cond(game.feet.x < p_x_before - 30.0, "Heavy haymaker must shove player back ~42 px (x0=%.1f x1=%.1f)" % [p_x_before, game.feet.x])
	_assert_cond(saw_shake, "Heavy haymaker impact must trigger micro camera shake")
	for _step in 20:
		game.fight(1.0 / 60.0, false, false)
	_assert_cond(game.camera_shake_time <= 0.0001 and game.get_node("Camera").offset == Vector2.ZERO, "Camera shake must cleanly settle back to ZERO")

	# Now verify a Hit 3 launcher BREAKS Heavy's windup super armor
	bruiser.next_attack = 0.0
	bruiser.punch_time = -1.0
	bruiser.position = Vector2(game.feet.x + 56.0, 440)
	var re_armored := false
	for _step in 20:
		game.fight(1.0 / 60.0, false, false)
		if bruiser.has_super_armor():
			re_armored = true
			break
	_assert_cond(re_armored, "Heavy Thug must re-enter super armor for launch break test")
	game.apply_reaction_strike(bruiser, "launch", 1, 1, {"attack_id": "armor_launch_break"})
	_assert_cond(bruiser.punch_time < 0.0 and bruiser.reaction.is_airborne(), "Hit 3 launch must break Heavy windup super armor and launch him")

	if _failed:
		quit(1)
		return
	print("ENEMY_ARCHETYPES_CHECK PASSED: Speed Snap-Kick mixup, Heavy armored haymaker & push/shake, 7-sheet reaction parity, simultaneous aggression, and Zone 1 waves verified.")
	quit(0)
