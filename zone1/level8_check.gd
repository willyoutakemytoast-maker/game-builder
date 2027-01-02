extends SceneTree
# Level 8 · The Last Batch (res://Level8, Level 8 kit): the Level 7 sign-off
# leads on to it; the kit's groups (4, 4 and 6) of returning enemies with
# their own HP; the Overbaked slam and spit chocolate; then Fox U at the end
# of The Final Batch: three Overbaked per summon (untargetable while they
# rise), his landing ring locks a hero inside it for 0.72 s and never hurts,
# each Overbaked drops a muffin, a carried muffin is thrown with the support
# button when he rests, three a form, and after the ninth he falls asleep and
# the way off the stage opens. Sword hits never reach him.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level8_check: " + label)
		print("FAIL: " + label)


func clear_street(g) -> void:
	for e in g.enemies.duplicate():
		g.hit_enemy(e, 99)
	g.enemies.clear()


func calm(g) -> void:
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.stun_t = 0.0
	g.cable_t = 0.0
	g.player_launch_time = 0.0
	if is_instance_valid(g.hero_react):
		g.hero_react.cancel()


func run(g, seconds: float) -> void:
	for i in int(seconds / DT):
		g._process(DT)


func overbaked(g) -> Array:
	var out := []
	for e in g.enemies:
		if is_instance_valid(e) and str(e.get("rival")) == "overbaked":
			out.append(e)
	return out


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var st = g.level2_street
	var fox = g.fox

	# --- Route and groups.
	g.debug_goto(7, 3)
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 8 and g.current_zone == 1, "the Level 7 sign-off leads on to Level 8")
	var counts := [4, 4, 6]
	var kinds := {}
	for z in [1, 2, 3]:
		g.debug_goto(8, z)
		expect(st.backdrop.texture == Street.BACKDROPS[8][z], "Zone %d shows its Last Batch backdrop" % z)
		var ws: Array = g.zone_waves(8, z)
		expect(ws.size() == counts[z - 1], "Zone %d has %d groups (%d)" % [z, counts[z - 1], ws.size()])
		expect(float(ws[ws.size() - 1]["camera"]) == 1600.0, "Zone %d's last group is in the final view" % z)
		for w in ws:
			for spec in w["thugs"]:
				var id := str(spec[4])
				kinds[id] = true
				expect(int(spec[0]) == int(g.EnemyArchetypesRef.get_spec(id)["base_hp"]), "%s keeps its own HP" % id)
				expect(g.EnemyArchetypesRef.normalize_id(id) == id, "%s is an enemy the game has" % id)
	expect(kinds.size() >= 30, "a mix of returning enemies (%d kinds)" % kinds.size())

	# --- The Level 8 pixel-art pack: crates, the Overbaked's new sheet, every hero's throw.
	for z in [1, 2, 3]:
		g.debug_goto(8, z)
		var crates: Array = g.zone2_props.filter(func(p): return is_instance_valid(p) and str(p.kind) == "muffin_crate")
		expect(crates.size() == 2, "Zone %d has two muffin crates (%d)" % [z, crates.size()])
		for c in crates:
			expect(c.position.x < 1600.0, "crates stay out of the Fox U arena (x %.0f)" % c.position.x)
	g.debug_goto(8, 1)
	calm(g)
	var drops0: int = g.support_drops.size() if "support_drops" in g else -1
	var crate = g.zone2_props.filter(func(p): return is_instance_valid(p) and str(p.kind) == "muffin_crate")[0]
	crate.take_hit(crate.position.x - 40.0)
	for i in 10:
		crate.step(DT)
	if drops0 >= 0:
		expect(g.support_drops.size() == drops0 + 1, "a broken crate drops one support")
	var ob_sheets: Dictionary = g.EnemyArchetypesRef.load_sheets("overbaked")
	expect(ob_sheets["walk"].get_size() == Vector2(768, 320), "the Overbaked walks on the new 192x160 sheet")
	expect(ResourceLoader.exists("res://enemies/overbaked/getup.png"), "the new get-up row is kept for later")
	for id in ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]:
		expect(g.select_character(id), "%s can be picked" % id)
		g.hero_react._ensure_frames()
		expect(g.hero_react.has_toss(), "%s has a muffin throw" % id)
		var hand: Vector2 = g.hero_toss_hand(1.0)
		expect(hand.x > 20.0 and hand.y < -50.0, "%s throws from the hand, up and in front (%s)" % [id, hand])
	g.select_character("enter2credits")

	# --- The Overbaked: slam close up, spit from range.
	for plan in [[600.0, "choc_slam"], [800.0, "choc"]]:
		g.debug_goto(8, 1)
		clear_street(g)
		calm(g)
		g.wave_active = true
		g.rival_gate = 0.0
		g.feet = Vector2(500, 450)
		g.refresh()
		var ob = g.spawn_overbaked(Vector2(plan[0], 450))
		expect(ob.untargetable(), "an Overbaked can't be hit while it rises")
		var hp0: int = g.hp
		var t := 0.0
		while t < 10.0 and g.hp == hp0:
			g._process(DT)
			t += DT
		expect(hp0 - g.hp == 1 and str(ob.get("last_contact")) == str(plan[1]), "the Overbaked lands its %s for 1 (%s, lost %d)" % [plan[1], ob.get("last_contact"), hp0 - g.hp])

	# --- Fox U.
	g.debug_goto(8, 3)
	clear_street(g)
	calm(g)
	g.wave_active = false
	g.wave_index = g.waves.size()
	g.feet = Vector2(1700, 450)
	g.refresh()
	expect(not fox.active() and g.gate_state == "closed", "no Fox U until you reach the last 960 px")
	g.feet = Vector2(1920, 450)
	g.refresh()
	expect(fox.active() and g.wave_active and g.gate_state == "closed", "the final view summons Fox U and locks the arena")
	expect(g.enemies.filter(func(x): return x == fox).is_empty(), "Fox U is not a target: swords never reach him")
	run(g, 2.0)
	expect(overbaked(g).size() == 3, "he summons three Overbaked at once (%d)" % overbaked(g).size())
	var lanes := {}
	for e in overbaked(g):
		lanes[int(e.position.y)] = true
	expect(lanes.size() == 3, "one per lane")
	var fed_before := 0
	for form in 3:
		expect(fox.form_name() == ["HANGRY", "HUNGRY", "SNACKISH"][form], "form %d is %s (%s)" % [form, ["HANGRY", "HUNGRY", "SNACKISH"][form], fox.form_name()])
		# Wait out the summon, beat the three, collect a muffin.
		var t2 := 0.0
		while t2 < 4.0 and (overbaked(g).size() < 3 or overbaked(g)[0].untargetable()):
			calm(g)
			g._process(DT)
			t2 += DT
		# Catch the first landing of each form standing inside the ring, dodge it otherwise.
		var inside := form == 0
		g.feet = Vector2(2150, 450) if inside else Vector2(1700, 450)
		var locks0: int = fox.locks
		var hp_l: int = g.hp
		t2 = 0.0
		while t2 < 4.0 and fox.state != "rest":
			g.feet = Vector2(2150, 450) if inside else Vector2(1700, 450)
			g.hurt = 0.0
			for e in overbaked(g):
				e.r_cd = 9.0     # keep the adds quiet while we watch the landing
			g._process(DT)
			t2 += DT
		if inside:
			expect(fox.locks == locks0 + 1 and g.stun_t > 0.6, "landing inside the ring locks the hero for 0.72 s")
			expect(g.hp == hp_l, "his landing never deals damage")
		else:
			expect(fox.locks == locks0 and g.stun_t == 0.0, "outside the ring the hero stays free")
		calm(g)
		for e in overbaked(g):
			g.hit_enemy(e, 99)
		run(g, 1.2)
		expect(fox.drops.size() == 3, "each Overbaked drops a perfect muffin (%d)" % fox.drops.size())
		for k in 3:
			# Walk over a muffin, press support, wait for him to rest and eat.
			calm(g)
			var d = fox.drops[0]
			g.feet = d.position
			g._process(DT)
			expect(fox.carrying, "walking over a muffin picks it up")
			g.support_tapped = true
			var want: int = fox.fed + 1
			t2 = 0.0
			while t2 < 12.0 and fox.fed < want:
				g.hurt = 0.0
				g.stun_t = 0.0
				if fox.carrying and not fox.request:
					fox.queue_throw()
				g._process(DT)
				t2 += DT
			expect(fox.fed == want, "the throw lands: %d fed" % fox.fed)
			if form == 0 and k == 0:
				expect(fox.last_release_wait >= 0.24, "the muffin leaves the hand on the release frame (%.2f s)" % fox.last_release_wait)
		expect(fox.fed == fed_before + 3, "three muffins a form")
		fed_before = fox.fed
		run(g, 2.6)
		if form < 2:
			expect(overbaked(g).size() == 3 or overbaked(g).size() == 0, "a new summon only after all three are eaten")
	run(g, 0.2)
	expect(fox.asleep(), "after the ninth he curls up asleep (%s)" % fox.state)
	run(g, 3.0)
	expect(fox.state == "done" and not g.wave_active, "the fight is over")
	g.refresh()
	g._process(DT)
	expect(g.gate_state == "open" and g.exit_prompt_text().begins_with("LET HIM SLEEP"), "the way off the stage opens")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(2200, 450)
	run(g, 2.0)
	expect(g.gate_state == "complete" and done[0], "Level 8 complete")
	expect(not g.has_next_level(), "Level 8 is the last level")
	# Kane's point command: each summoning form points for the first 0.98 s, then its sheet.
	var fox_st: String = fox.state
	var ph: int = fox.phase
	var el: float = fox.elapsed
	for form in 3:
		fox.phase = form
		fox.state = "summon"
		fox.elapsed = 0.5
		fox._redraw()
		expect(fox.sprite.texture == fox.COMMAND and fox.sprite.hframes == 4 and fox.sprite.vframes == 1 and fox.sprite.frame == form, "form %d points while the Overbaked rise" % form)
		fox.elapsed = 1.2
		fox._redraw()
		expect(fox.sprite.texture == fox.SHEET and fox.sprite.vframes == 4 and fox.sprite.frame == form * 4, "form %d back to its own sheet after 0.98 s" % form)
	fox.phase = 3
	fox.state = "summon"
	fox.elapsed = 0.2
	fox._redraw()
	expect(fox.sprite.texture == fox.SHEET, "SATISFIED never points")
	fox.state = fox_st
	fox.phase = ph
	fox.elapsed = el
	fox._redraw()

	print("level8_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
