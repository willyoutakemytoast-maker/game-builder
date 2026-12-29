extends SceneTree
# Zone 3 + MENOGA (Level 1 boss): zone wiring, intro, every attack hitting or
# missing the player, wall crash stun timing, poise stagger, no launches,
# phases, support cap, defeat -> gate opens -> walk in -> Level 1 complete.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("menoga_check: " + label)


func _step(demo: Node, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		demo._process(DT)


func _until(demo: Node, cond: Callable, max_s: float) -> bool:
	var n := 0
	while not cond.call() and n < int(max_s / DT):
		demo._process(DT)
		n += 1
	return cond.call()


# Load Zone 3, clear the five waves instantly and walk into the boss arena.
func _to_boss(demo: Node) -> Sprite2D:
	demo.load_zone(3)
	demo.wave_index = 5
	demo.feet = Vector2(1960.0, 447.0)
	demo.refresh()
	var m: Sprite2D = demo.menoga
	return m


func _skip_intro(demo: Node, m: Sprite2D) -> void:
	m.skip_intro()
	demo.hp = demo.MAX_HP
	demo.hurt = 0.0


# Put her into a state with the player placed relative to her.
func _arrange(demo: Node, m: Sprite2D, boss_pos: Vector2, player_pos: Vector2) -> void:
	m.position = boss_pos
	m._enter("idle")
	m.play("guard")
	m.cooldown = 99.0
	demo.finish_soul_return()   # an earlier knockout's Soul Return would block her hits
	demo.respawn_guard = 0.0
	if demo.hero_react.active():
		demo.hero_react.cancel()
	for other in demo.enemies:
		if other != m and "next_attack" in other:
			other.next_attack = 99.0   # boss test: side thugs don't punch (heavy hits now knock down)
	demo.feet = player_pos
	demo.hp = demo.MAX_HP
	demo.hurt = 0.0
	demo.player_launch_time = 0.0
	demo.refresh()


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	demo.set_process(false)

	# --- zone wiring
	demo.load_zone(3)
	expect(demo.current_zone == 3 and demo.waves.size() == 6, "Zone 3 has 5 waves + boss wave")
	expect(demo.zone3_street.visible and not demo.zone2_street.visible and not demo.get_node("Street").visible, "only the Zone 3 street is shown")
	expect(is_equal_approx(demo.street_max_x(), 2506.0), "Zone 3 street runs to 2506")
	expect(str(demo.waves[5].get("boss", "")) == "menoga", "wave 6 is MENOGA")
	demo.load_zone(2)
	demo.wave_index = demo.waves.size()
	var zone3_asked := [false]
	demo.zone_three_requested.connect(func(): zone3_asked[0] = true)
	demo.feet = Vector2(2450.0, 447.0)
	demo.refresh()
	expect(zone3_asked[0], "clearing Zone 2 and walking right asks for Zone 3")

	# --- intro
	var m: Sprite2D = _to_boss(demo)
	expect(is_instance_valid(m) and m.is_boss_body(), "boss wave spawns Menoga")
	expect(str(m.get_meta("rank")) == "boss" and int(m.get_meta("max_life")) == 90, "rank boss with 90 HP")
	expect(m.intro_active(), "intro plays on first meeting")
	var start_feet: Vector2 = demo.feet
	_step(demo, 0.5)
	expect(demo.feet == start_feet, "player is held still during the intro")
	var intro_len := [0.0]
	expect(_until(demo, func():
		intro_len[0] += DT
		return not m.intro_active(), 12.0), "intro finishes on its own (%s)" % m.state)
	print("intro length %.1f s" % intro_len[0])
	_step(demo, 0.05)
	expect(demo.menoga_intro_seen, "intro marked as seen")
	var s: Vector2 = m.texture.get_size() / Vector2(float(m.hframes), float(m.vframes))
	expect(s == Vector2(224, 192), "frames are 224 x 192 cells")

	# --- Savage Combo: three hits, the hammer knocks down
	_arrange(demo, m, Vector2(2000, 447), Vector2(1940, 447))
	m.flip_h = false
	m._enter("combo")
	m.play("savage_combo")
	_until(demo, func(): return m.state != "combo", 3.0)
	expect(demo.hp <= demo.MAX_HP - 1, "combo damages a player standing in front (hp %d)" % demo.hp)
	# dodge by lane
	_arrange(demo, m, Vector2(2000, 447), Vector2(1940, 500))
	m.flip_h = false
	m._enter("combo")
	m.play("savage_combo")
	_until(demo, func(): return m.state != "combo", 3.0)
	expect(demo.hp == demo.MAX_HP, "combo misses a player in another lane")

	# --- Bull Rush: miss -> wall crash, stars, 2.5 s stun, then recover
	_arrange(demo, m, Vector2(2300, 447), Vector2(1900, 390))
	m._start_rush(Vector2(1800, 447))
	expect(m.state == "rush_start", "rush starts with the telegraph")
	expect(_until(demo, func(): return m.state == "crash", 4.0), "missed charge crashes into the arena edge")
	expect(absf(m.position.x - 1654.0) < 1.0, "crash at the left wall")
	var stun_t := 0.0
	while m.state in ["crash", "dizzy"] and stun_t < 5.0:
		expect(m.stunned_stars(), "stars while stunned")
		demo._process(DT)
		stun_t += DT
	expect(absf(stun_t - 2.5) < 0.1, "phase 1 stun lasts 2.5 s (%.2f)" % stun_t)
	# hits don't cut the stun short
	_arrange(demo, m, Vector2(2300, 447), Vector2(1900, 390))
	m._start_rush(Vector2(1800, 447))
	_until(demo, func(): return m.state == "crash", 4.0)
	var hits := 0
	stun_t = 0.0
	while m.state in ["crash", "dizzy"] and stun_t < 5.0:
		if hits < 12 and int(stun_t / DT) % 6 == 0:
			demo.apply_reaction_strike(m, "lean", 1, 0, {"attack_id": demo.next_attack_id("t")})
			hits += 1
		demo._process(DT)
		stun_t += DT
	expect(absf(stun_t - 2.5) < 0.1, "hits during the stun keep its timer (%.2f)" % stun_t)
	# charge into the player: launched, no crash
	_arrange(demo, m, Vector2(2300, 447), Vector2(1900, 447))
	m._start_rush(demo.feet)
	_until(demo, func(): return m.state != "rush_start" and m.state != "charge", 4.0)
	expect(demo.hp == demo.MAX_HP - 2 and m.state != "crash", "charge that hits deals 2 and does not crash (hp %d, %s)" % [demo.hp, m.state])

	# --- Spinning Backhand after a second behind her
	_arrange(demo, m, Vector2(2000, 447), Vector2(2050, 447))
	m.flip_h = false     # facing left, player behind on the right
	m.cooldown = 0.0
	m.rules.rear_time = 0.0
	_step(demo, 1.25)
	expect(m.state == "backhand" or demo.hp < demo.MAX_HP, "standing behind her for 1 s triggers the backhand (%s)" % m.state)
	_until(demo, func(): return m.state != "backhand", 2.0)
	expect(demo.hp < demo.MAX_HP, "backhand hits the player behind her")

	# --- poise: 8 chained light hits stagger once, then 3 s immunity; never launched
	_arrange(demo, m, Vector2(2000, 447), Vector2(1700, 390))
	m.rules = m.RulesScript.new()
	for i in 7:
		demo.apply_reaction_strike(m, "lean", 1, 0, {"attack_id": demo.next_attack_id("p")})
	expect(m.state != "stagger", "7 hits only lean")
	demo.apply_reaction_strike(m, "launch", 1, 0, {"attack_id": demo.next_attack_id("p")})
	expect(m.state == "stagger", "8th chained hit staggers (%s)" % m.state)
	expect(m.reaction == null or not m.reaction.is_airborne(), "launch attacks never launch her")
	expect(m.rules.immunity > 2.9, "3 s stagger immunity")

	# --- phases: war cry summons two Speed Thugs, berserk at 35%
	_arrange(demo, m, Vector2(2000, 447), Vector2(1700, 390))
	m.set_meta("life", 41)
	m.cooldown = 0.0
	_step(demo, 0.05)
	expect(m.phase == 2 and m.state == "war_cry", "below 70%% she war-cries (%d, %s)" % [m.phase, m.state])
	_until(demo, func(): return m.state != "war_cry", 3.0)
	expect(demo.boss_add_count() == 2, "war cry brings two adds (%d)" % demo.boss_add_count())
	var speedy := true
	for e in demo.enemies:
		if e != m and e.archetype_id != "speed":
			speedy = false
	expect(speedy, "adds are Speed Thugs")
	m._enter("war_cry")
	m.play("war_cry")
	_until(demo, func(): return m.state != "war_cry", 3.0)
	expect(demo.boss_add_count() == 2, "second roar never goes over two adds")
	for e in demo.enemies.duplicate():
		if e != m:
			demo.hit_enemy(e, 99)
	m.set_meta("life", 20)
	_arrange(demo, m, Vector2(2000, 447), Vector2(1700, 390))
	m.cooldown = 0.0
	_step(demo, 0.05)
	expect(m.phase == 3 and m.state == "berserk", "below 35%% she goes berserk")
	_until(demo, func(): return m.state != "berserk", 3.0)

	# --- berserk double charge: first leg turns, second crashes for 1.8 s
	_arrange(demo, m, Vector2(2300, 447), Vector2(1900, 390))
	m._start_rush(Vector2(1800, 447))
	expect(_until(demo, func(): return m.state == "turn", 4.0), "berserk charge turns at the first wall")
	expect(_until(demo, func(): return m.state == "crash", 5.0), "second leg crashes")
	expect(absf(m.position.x - 2506.0) < 1.0, "second crash at the right wall")
	stun_t = 0.0
	while m.state in ["crash", "dizzy"] and stun_t < 5.0:
		demo._process(DT)
		stun_t += DT
	expect(absf(stun_t - 1.8) < 0.1, "berserk stun lasts 1.8 s (%.2f)" % stun_t)

	# --- Earthbreaker x3 in berserk: band hurts, centre is safe
	_arrange(demo, m, Vector2(2000, 447), Vector2(2000 - 34 + 0.0, 447))
	m.flip_h = false
	m._enter("quake")
	m.play("earthbreaker")
	_step(demo, 3.6)
	expect(demo.hp == demo.MAX_HP, "standing at the ring centre is safe (hp %d)" % demo.hp)
	_arrange(demo, m, Vector2(2000, 447), Vector2(1760, 447))
	m.flip_h = false
	m._enter("quake")
	m.play("earthbreaker")
	_until(demo, func(): return m.active_rings.size() > 0, 2.0)
	var spawned: int = m.active_rings.size()
	_step(demo, 4.0)
	expect(spawned == 1 and demo.hp < demo.MAX_HP, "ring band hits a player in its path (hp %d)" % demo.hp)
	expect(m.active_rings.is_empty(), "ring nodes are freed afterwards")

	# --- Orc Toss: grab, carry, throw; thugs in the path get knocked down
	_arrange(demo, m, Vector2(2200, 447), Vector2(2150, 447))
	m.flip_h = false
	demo.spawn_thug(Vector2(2000, 447), 1, 6, true, "left", "heavy")
	var bystander: Sprite2D = demo.enemies[demo.enemies.size() - 1]
	bystander.set_meta("entered", true)
	m._enter("toss")
	m.play("orc_toss")
	_step(demo, 0.25)
	expect(demo.boss_holding, "Orc Toss grabs a player in front")
	expect(demo.hero_react.mode == "held" and demo.hero_react.visible, "held hero uses the grabbed reaction art")
	_step(demo, 0.3)
	var lift_px: float = demo.feet.y - demo.hero_react.global_position.y
	expect(lift_px > 90.0, "hero is carried overhead (%.0f px)" % lift_px)
	expect(not demo.boss_player_hittable(), "a carried hero can't be hit again")
	_until(demo, func(): return demo.hero_react.mode == "flight", 2.0)
	expect(demo.hero_react.mode == "flight" and demo.hp == demo.MAX_HP, "released on frame 8 into the throw")
	var thrown_from: float = demo.feet.x
	_until(demo, func(): return demo.hero_react.mode == "down", 1.5)
	expect(demo.hp == demo.MAX_HP - 2, "throw deals 2 once, at floor contact (hp %d)" % demo.hp)
	expect(thrown_from - demo.feet.x > 150.0, "thrown about 275 px the way she faces (%.0f)" % (thrown_from - demo.feet.x))
	_until(demo, func(): return not demo.hero_react.active(), 2.0)
	expect(demo.hero.get_parent().visible, "normal hero sprite back after get_up")
	expect(not is_instance_valid(bystander) or int(bystander.get_meta("life")) < 6 or demo.corpses.has(bystander), "thrown player knocks down a thug in the path")
	expect(is_zero_approx(demo.actor.rotation), "player upright again after the throw")
	# whiff
	_arrange(demo, m, Vector2(2200, 447), Vector2(2000, 447))
	m.flip_h = false
	m._enter("toss")
	m.play("orc_toss")
	_step(demo, 0.3)
	expect(not demo.boss_holding and m.state == "rest", "missed grab aborts into a long recovery")

	# --- hero reactions: each confirmed hit plays the matching reaction
	_arrange(demo, m, Vector2(2000, 447), Vector2(1940, 447))
	m.flip_h = false
	m._enter("combo")
	m.play("savage_combo")
	var seen := {}
	var hidden_ok := true
	for _i in 140:
		demo._process(DT)
		if demo.hero_react.active():
			seen[demo.hero_react.clip] = true
			if demo.hero.get_parent().visible:
				hidden_ok = false
	expect(seen.has("jab") and seen.has("cross") and seen.has("hammer"), "combo plays jab, cross and hammer reactions (%s)" % str(seen.keys()))
	expect(hidden_ok, "normal sprite hidden during reactions")
	expect(demo.hp == demo.MAX_HP - 4, "full combo deals 1 + 1 + 2 (hp %d)" % demo.hp)
	_until(demo, func(): return not demo.hero_react.active(), 3.0)
	expect(demo.hero.get_parent().visible and not demo.hero_react.visible, "hero restored after get_up")
	for id in ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]:
		demo.select_character(id)
		_arrange(demo, m, Vector2(2000, 447), Vector2(1900, 447))
		expect(demo.boss_hit_player(2, 2000.0, "bull_rush"), "%s takes a Bull Rush" % id)
		expect(demo.hero_react.visible and demo.hero_react.sprite_frames != null, "%s has reaction art" % id)
		_step(demo, 0.3)
		expect(demo.feet.x < 1900.0 - 100.0, "%s is knocked back away from her (%.0f)" % [id, demo.feet.x])
		_until(demo, func(): return not demo.hero_react.active(), 3.0)
		expect(not demo.hero_react.active(), "%s gets back up" % id)
	demo.select_character("enter2credits")
	# death mid-reaction restores the sprite
	_arrange(demo, m, Vector2(2000, 447), Vector2(1900, 447))
	demo.hp = 2
	demo.boss_hit_player(1, 2000.0, "jab")
	demo.hurt = 0.0
	demo.boss_hit_player(2, 2000.0, "hammer")
	expect(not demo.hero_react.active() and demo.soul_returning(), "defeat cancels the reaction and plays the Soul Return")
	demo.finish_soul_return()
	expect(demo.hero.get_parent().visible and not demo.soul.visible, "the hero is back after the Soul Return")

	# --- support cap: 5% of max per cast still applies
	expect(demo.BOSS_BONK_CAPS["boss"] == 0.05, "boss support cap is 5%")

	# --- defeat -> gate -> Level 1 complete
	_arrange(demo, m, Vector2(2200, 447), Vector2(2000, 447))
	for e in demo.enemies.duplicate():
		if e != m:
			demo.hit_enemy(e, 99)
	demo.hit_enemy(m, 999)
	expect(m.is_dead and demo.corpses.has(m), "she falls and stays as a body")
	expect(demo.gate_state == "opening", "gate starts opening")
	_step(demo, 5.0)
	expect(is_instance_valid(m) and m.clip == "defeat" and m.clip_done, "holds her last defeat pose")
	expect(demo.gate_state == "open" and demo.zone3_street.is_open(), "gate fully open (%s)" % demo.gate_state)
	demo.feet = Vector2(2080, 380)
	demo.refresh()
	_step(demo, 0.1)
	expect(demo.bonus_active(), "reaching the doors starts the bonus round")
	demo.finish_bonus(false)
	expect(demo.gate_state == "entering", "after the bonus round the hero walks in")
	var done := [false]
	demo.level_completed.connect(func(): done[0] = true)
	_step(demo, 2.0)
	expect(done[0] and demo.gate_state == "complete", "Level 1 complete")
	expect(demo.level_kos > 0, "results count KOs")

	# --- second meeting: intro can be skipped
	m = _to_boss(demo)
	expect(m.intro_active(), "intro starts again")
	m.skip_intro()
	expect(not m.intro_active() and m.state == "idle", "intro can be skipped once seen")
	demo.reset_wave()
	expect(not is_instance_valid(demo.menoga) or demo.menoga.is_queued_for_deletion(), "restart clears the boss")

	# --- tuning: poise, reading lane dodges, rationed Earthbreaker, gliding lunges
	m = _to_boss(demo)
	m.skip_intro()
	_arrange(demo, m, Vector2(2000, 447), Vector2(1700, 447))
	m.cooldown = 99.0
	for i in 30:                               # walking in: light hits don't stop her
		m.boss_step(DT, demo.feet, Vector2(1654, 2506))
	m._take_hit(1, demo.next_attack_id("t"))
	expect(m.state != "lean", "poise: she walks through a light hit (%s)" % m.state)
	m._rest()
	m._take_hit(1, demo.next_attack_id("t"))
	expect(m.state == "rest", "poise: she doesn't flinch in her recovery stance")
	m._enter("idle")
	m.play("guard")
	m.poise_t = 0.0
	m._take_hit(1, demo.next_attack_id("t"))
	expect(m.state == "lean", "standing idle, a hit still makes her flinch")
	m._enter("idle")
	m.play("guard")
	m._take_hit(1, demo.next_attack_id("t"))
	expect(m.state != "lean", "at most one flinch per %.1f s" % m.POISE_TIME)
	# Lane dodge mid-combo -> Earthbreaker, rationed by its cooldown.
	_arrange(demo, m, Vector2(2000, 447), Vector2(1930, 447))
	m.quake_cd = 0.0
	m.rng.seed = 1
	var cancelled := false
	for attempt in 12:
		m._enter("combo")
		m.play("savage_combo")
		m.quake_cd = 0.0
		demo.feet = Vector2(1930, 447 - 63)      # stepped a lane up, still close
		var t := 0.0
		while t < 1.5 and m.state == "combo":
			m.boss_step(DT, demo.feet, Vector2(1654, 2506))
			t += DT
		if m.state == "quake":
			cancelled = true
			break
	expect(cancelled, "a lane dodge mid-combo can be answered with the Earthbreaker")
	expect(m.quake_cd > 0.0, "the Earthbreaker then goes on cooldown (%.1f s)" % m.quake_cd)
	m._enter("combo")
	m.play("savage_combo")
	expect(not m._dodged_lane(Vector2(1930, 447 - 63)), "no second Earthbreaker while it's on cooldown")
	# Lunges glide: no jump bigger than the glide speed allows.
	_arrange(demo, m, Vector2(2000, 447), Vector2(1920, 447))
	m._enter("combo")
	m.play("savage_combo")
	var max_jump := 0.0
	var px: float = m.position.x
	for i in 90:
		m.boss_step(DT, demo.feet, Vector2(1654, 2506))
		max_jump = maxf(max_jump, absf(m.position.x - px))
		px = m.position.x
		demo.hurt = 0.0
	expect(max_jump <= m.LUNGE_SPEED * DT + 0.01, "combo lunges glide (biggest step %.2f px)" % max_jump)
	# Turning: no flip-flop when the player stands right above/below her.
	m.flip_h = false
	m.face_player(m.position + Vector2(10, -60))
	expect(not m.flip_h, "she doesn't turn for a player just past her centre")
	m.face_player(m.position + Vector2(40, 0))
	expect(m.flip_h, "she turns once the player is clearly past her")

	if failures == 0:
		print("PASS menoga_check")
	else:
		print("FAIL menoga_check: %d" % failures)
	quit(1 if failures > 0 else 0)
