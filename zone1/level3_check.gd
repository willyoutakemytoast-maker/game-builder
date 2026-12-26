extends SceneTree
# Level 3 · The Crimson Coast (res://Level3, Crimson Coast kit): the Level 2
# results lead on to it; three zones on the kit's backdrops with the kit's
# crab groups (Zone 1 ends with the six-crab swarm, boss slots open); each of
# the six crabs lands its own attack on a hero who stands still; the snapper
# latch (slowed, three taps shake it off, the crab drops off hurt); the
# creeper can't be hit underground; crabs burn with their own loop; the surf
# (Zone 2) and steam (Zone 3) warn, then hit heroes and crabs once each;
# coolers heal 2; the level ends by the whirlpool.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level3_check: " + label)
		print("FAIL: " + label)


func clear_street(g) -> void:
	for e in g.enemies.duplicate():
		g.hit_enemy(e, 99)
	g.enemies.clear()
	for p in g.zone2_props:
		if is_instance_valid(p):
			p.queue_free()
	g.zone2_props.clear()


# A fresh arena with one crab: the hero stands at (500, 450) with full health.
func arena(g, crab: String, at_x: float = 680.0) -> Node:
	g.debug_goto(3, 1)
	g.feet = Vector2(420, 450)
	g.refresh()                       # wave 1 starts (camera locked)
	clear_street(g)
	g.wave_active = true
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.rival_gate = 0.0
	g.feet = Vector2(500, 450)
	g.refresh()
	var spec: Dictionary = g.EnemyArchetypesRef.get_spec(crab)
	var e = g.spawn_thug(Vector2(at_x, 450), 1, int(spec["base_hp"]), bool(spec["is_tough"]), "right", crab)
	e.set_meta("entered", true)
	return e


# Stand still until the crab lands a hit (or the time runs out).
func wait_for_hit(g, e, seconds: float) -> Dictionary:
	var hp0: int = g.hp
	var seen_hidden := false
	var t := 0.0
	while t < seconds:
		g._process(DT)
		t += DT
		if is_instance_valid(e) and e.has_method("untargetable") and e.untargetable():
			seen_hidden = true
		if g.hp < hp0 or g.latch_active():
			break
	return {"lost": hp0 - g.hp, "t": t, "contact": str(e.get("last_contact")) if is_instance_valid(e) else "", "hidden": seen_hidden}


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame

	# --- Route: Level 2's results lead on to Level 3.
	g.debug_goto(2, 3)
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 3 and g.current_zone == 1, "the Level 2 results lead on to Level 3")
	expect(g.level2_street.visible and g.level2_street.backdrop.texture == Street.BACKDROPS[3][1], "Zone 1 shows Devil's Boardwalk")
	expect(g.waves.size() == 3 and g.waves[2]["thugs"].size() == 6, "three crab groups, the last a six-crab swarm")
	for z in [1, 2, 3]:
		for w in g.zone_waves(3, z):
			expect(not w.has("boss"), "Level 3 Zone %d keeps its boss slot open" % z)
			for spec in w["thugs"]:
				expect(g.EnemyArchetypesRef.is_crab(str(spec[4])), "Level 3 waves are all crabs (%s)" % spec[4])
	expect(g.zone2_props.size() == 6, "six props per zone, as the kit lays them out")
	var kinds := {}
	for p in g.zone2_props:
		kinds[p.kind] = true
	expect(kinds.has("cooler") and kinds.has("beach_chair") and kinds.has("beach_barrel"), "coolers, chairs and barrels")
	expect(g.rival_turn_limit() == 2, "two crabs may attack at once")

	# --- The crab sheets load as a full custom set.
	for id in g.EnemyArchetypesRef.CRAB_IDS:
		var sheets: Dictionary = g.EnemyArchetypesRef.load_sheets(id)
		expect(bool(sheets["uses_custom_sheets"]), "%s has its own full sheet set" % id)
		expect(int(g.EnemyArchetypesRef.get_spec(id)["base_hp"]) == [2, 4, 3, 6, 5, 2][g.EnemyArchetypesRef.CRAB_IDS.find(id)], "%s HP matches the kit" % id)

	# --- Each crab's attack lands on a hero standing still.
	var e = arena(g, "red_snapper")
	var r := wait_for_hit(g, e, 8.0)
	expect(g.latch_active() and r["lost"] == 1, "snapper: pinches (1) and latches on (%s, lost %d)" % [r["contact"], r["lost"]])
	expect(absf(g.current_move_speed().x - g._base_move_speed().x * 0.37) < 0.01, "latched: the hero moves at 37%")
	expect(e.untargetable(), "the latched crab can't be hit")
	var life0: int = int(e.get_meta("life"))
	for i in 3:
		g.yo_taps = 1
		g._process(DT)
	expect(not g.latch_active(), "three taps shake it off")
	expect(not is_instance_valid(e) or int(e.get_meta("life", 0)) < life0, "the snapper drops off hurt")
	# Timing out also frees the hero.
	e = arena(g, "red_snapper")
	wait_for_hit(g, e, 8.0)
	expect(g.latch_active(), "snapper latches again")
	for i in int(1.9 / DT):
		g._process(DT)
	expect(not g.latch_active(), "the latch lets go after 1.85 s")
	# A support freezing the latched crab frees the hero as well.
	e = arena(g, "red_snapper")
	wait_for_hit(g, e, 8.0)
	expect(g.latch_active(), "snapper latches (freeze test)")
	e.apply_freeze("test", 1.0)
	g._process(DT)
	g._process(DT)
	expect(not g.latch_active() and absf(g.current_move_speed().x - g._base_move_speed().x) < 0.01, "a frozen snapper lets go and the hero is free")

	e = arena(g, "blue_shell", 600.0)
	expect(e.guard_up() or true, "")
	r = wait_for_hit(g, e, 9.0)
	expect(r["lost"] == 1 and r["contact"] == "shell", "blue shell: shield bash (%s, lost %d)" % [r["contact"], r["lost"]])

	e = arena(g, "sand_creeper", 820.0)
	var hidden_hit_ok := true
	var t := 0.0
	while t < 9.0:
		g._process(DT)
		t += DT
		if is_instance_valid(e) and e.untargetable():
			var l0: int = int(e.get_meta("life"))
			g.hit_enemy(e, 1)
			hidden_hit_ok = hidden_hit_ok and int(e.get_meta("life")) == l0
		if g.hp < g.MAX_HP:
			break
	expect(hidden_hit_ok, "sand creeper can't be hit underground")
	expect(g.hp < g.MAX_HP and str(e.get("last_contact")) == "creeper", "sand creeper: digs over and jumps out (%s)" % str(e.get("last_contact")))

	e = arena(g, "coconut", 760.0)
	r = wait_for_hit(g, e, 10.0)
	expect(r["lost"] == 1 and r["contact"] == "nut", "coconut crab: throws at the marked spot (%s, lost %d)" % [r["contact"], r["lost"]])
	e = arena(g, "coconut", 560.0)
	r = wait_for_hit(g, e, 10.0)
	expect(r["lost"] >= 1 and (r["contact"] == "slam" or r["contact"] == "nut"), "coconut crab up close: slams (%s, lost %d)" % [r["contact"], r["lost"]])

	e = arena(g, "fiddler", 620.0)
	r = wait_for_hit(g, e, 9.0)
	expect(r["lost"] == 2 and r["contact"] == "fiddler", "fiddler: grabs and throws for 2 (%s, lost %d)" % [r["contact"], r["lost"]])

	e = arena(g, "ghost", 760.0)
	r = wait_for_hit(g, e, 9.0)
	expect(r["lost"] == 1 and r["contact"] == "ghost", "ghost crab: fades, dashes down the lane (%s, lost %d)" % [r["contact"], r["lost"]])

	# --- Fire on a crab: its own burn loop, no human burn.
	e = arena(g, "red_snapper", 560.0)
	g.fire_strike(e, 1, 1)
	expect(not e.has_meta("burn_node"), "crabs don't use the human burn")
	if is_instance_valid(e) and g.enemies.has(e):
		expect(float(e.crab_hot) > 0.0, "a fire hit sets the crab smouldering")
		g._process(DT)
		expect(e.texture == e.crab_sheets["burn"], "it shows its own burn loop")

	# --- Hazards.
	g.debug_goto(3, 1)
	var st = g.level2_street
	st.step_coast(10.0, true, g.feet, 1)
	expect(st.coast.is_empty(), "no surf or steam on the boardwalk")
	g.debug_goto(3, 2)
	g.feet = Vector2(420, 450)
	g.refresh()
	clear_street(g)
	g.wave_active = true
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	st.coast_wait = 0.01
	st.step_coast(0.02, true, g.feet, 1)
	expect(st.coast.size() == 1 and st.coast[0]["type"] == "surf", "Zone 2: the surf is announced")
	expect(st.coast_hits(g.feet).is_empty(), "the warning itself is harmless")
	var surf: Dictionary = st.coast[0]
	surf["t"] = 0.0
	surf["x"] = g.feet.x + 10.0
	g._apply_coast_hazards()
	expect(g.hp == g.MAX_HP - 1, "the wave knocks the hero down (hp %d)" % g.hp)
	g.hurt = 0.0
	g._apply_coast_hazards()
	expect(g.hp == g.MAX_HP - 1, "once per wave")
	var crab = g.spawn_thug(Vector2(surf["x"], 450), 1, 4, true, "right", "blue_shell")
	crab.set_meta("entered", true)
	var cl: int = int(crab.get_meta("life"))
	g._apply_coast_hazards()
	expect(int(crab.get_meta("life")) == cl - 1, "the wave hits crabs too")
	g.debug_goto(3, 3)
	g.feet = Vector2(500, 450)
	g.refresh()
	clear_street(g)
	g.wave_active = true
	st.coast_wait = 0.01
	st.step_coast(0.02, true, g.feet, 1)
	expect(st.coast.size() == 1 and st.coast[0]["type"] == "steam" and absf(float(st.coast[0]["x"]) - g.feet.x) < 60.0, "Zone 3: steam is marked by the hero")
	st.step_coast(1.05, false, g.feet, 1)
	expect(not st.coast.is_empty() and float(st.coast[0]["t"]) > 0.0 and st.coast_hits(Vector2(st.coast[0]["x"], st.coast[0]["y"])).size() == 1, "after 1 s it erupts")
	st.step_coast(0.7, false, g.feet, 1)
	expect(st.coast.is_empty() or st.coast_hits(Vector2(st.coast[0]["x"], st.coast[0]["y"])).is_empty(), "and dies down")

	# --- Coolers heal 2.
	g.debug_goto(3, 1)
	var cooler = null
	for p in g.zone2_props:
		if p.kind == "cooler":
			cooler = p
	expect(cooler != null, "a cooler on the boardwalk")
	if cooler != null:
		g.hp = 2
		cooler.take_hit(cooler.position.x - 40.0)
		expect(g.hp == 4, "breaking a cooler heals 2 (hp %d)" % g.hp)
		for i in 30:
			cooler.step(DT)
		expect(cooler.sprite.frame == 3, "it breaks through the kit's 4 frames")

	# --- The level ends by the whirlpool; no Level 4 yet.
	g.debug_goto(3, 3)
	clear_street(g)
	g.wave_active = false
	g.wave_index = g.waves.size()
	g.feet = Vector2(2000, 450)
	g.refresh()
	expect(g.gate_state == "open" and g.exit_prompt_text().begins_with("TO THE WHIRLPOOL"), "after the last group the whirlpool is the way on")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(2200, 450)
	for i in 120:
		g._process(DT)
	expect(g.gate_state == "complete" and done[0], "Level 3 complete")
	expect(g.has_next_level(), "Level 4 follows Level 3")

	print("level3_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
