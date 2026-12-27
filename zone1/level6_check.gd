extends SceneTree
# Level 6 · The Open Inferno (res://Level6, Serpent kit): the Level 5 results
# lead on to it; each zone shows its backdrop with the animated scenery layer
# (plate parallax, serpent loop, seal in the rift); the Boneyard cast fights
# in groups of three, two and three (boss slots open), with Pearl's parry,
# Lockjaw's guard and the Collector's hook; switching motion
# off falls back to the flat backdrop; the level ends through the rift.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")
const InfernoSky := preload("res://Level6/inferno_sky.gd")

const CAST := ["pearl", "pip", "collector", "lockjaw", "brimstone"]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level6_check: " + label)
		print("FAIL: " + label)


func arena(g, kind: String, at_x: float) -> Node:
	g.debug_goto(6, 1)
	g.feet = Vector2(420, 450)
	g.refresh()
	clear_street(g)
	g.wave_active = true
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.stun_t = 0.0
	g.cable_t = 0.0
	g.player_launch_time = 0.0
	if is_instance_valid(g.hero_react):
		g.hero_react.cancel()
	g.rival_gate = 0.0
	g.feet = Vector2(500, 450)
	g.refresh()
	var spec: Dictionary = g.EnemyArchetypesRef.get_spec(kind)
	var e = g.spawn_thug(Vector2(at_x, 450), 1, int(spec["base_hp"]), bool(spec["is_tough"]), "right", kind)
	e.set_meta("entered", true)
	return e


func clear_street(g) -> void:
	for e in g.enemies.duplicate():
		g.hit_enemy(e, 99)
	g.enemies.clear()


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var st = g.level2_street

	# --- Route.
	g.debug_goto(5, 3)
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 6 and g.current_zone == 1, "the Level 5 results lead on to Level 6")
	var known: Array = CAST
	for z in [1, 2, 3]:
		g.debug_goto(6, z)
		expect(st.backdrop.texture == Street.BACKDROPS[6][z], "Zone %d shows its Inferno backdrop" % z)
		expect(st.sky.visible and st.sky.is_processing() and st.sky.zone == z - 1, "Zone %d runs the animated scenery" % z)
		var sizes := []
		for w in g.zone_waves(6, z):
			sizes.append(w["thugs"].size())
		expect(sizes == [3, 2, 3], "groups of three, two and three in Zone %d" % z)
		for w in g.zone_waves(6, z):
			expect(not w.has("boss"), "Level 6 Zone %d keeps its boss slot open" % z)
			for spec in w["thugs"]:
				expect(known.has(str(spec[4])), "Level 6 waves are all the Boneyard cast (%s)" % spec[4])
	g.debug_goto(5, 1)
	expect(not st.sky.visible and not st.sky.is_processing(), "no Inferno scenery outside Level 6")

	# --- Scenery maths (the kit's numbers).
	g.debug_goto(6, 2)
	var sky = st.sky
	st.set_view(0.0)
	expect(sky.plate_offset() == 0, "the plate starts at its left edge")
	st.set_view(1600.0)
	expect(sky.plate_offset() == 1808 - 960, "and ends at its right edge in the last view")
	expect(InfernoSky.loop_frame(0.0) == 0 and InfernoSky.loop_frame(7.99) == 159 and InfernoSky.loop_frame(8.0) == 0, "the serpent loops 160 frames every 8 s")
	var c0: float = sky.clock
	for i in 30:
		sky._process(DT)
	expect(sky.clock > c0, "the scenery clock runs")
	InfernoSky.motion_on = false
	var c1: float = sky.clock
	for i in 30:
		sky._process(DT)
	expect(sky.clock == c1, "motion off holds the scenery still")
	InfernoSky.motion_on = true
	for z in [0, 1, 2]:
		sky.set_stage(z)
		for x in [0.0, 800.0, 1600.0]:
			st.set_view(x)
			sky.clock = 3.7
			sky.queue_redraw()
			await process_frame   # draws every stage at both ends and the middle

	# --- The Boneyard cast: each attack lands on a hero standing still.
	var plan := {
		"pearl": [600.0, 2, "uppercut"],
		"pip": [700.0, 1, "hop"],
		"collector": [800.0, 1, "hook"],
		"lockjaw": [620.0, 2, "bash"],
		"brimstone": [900.0, 2, "gallop"],
	}
	for kind in CAST:
		var e = arena(g, kind, float(plan[kind][0]))
		var hp0: int = g.hp
		var t := 0.0
		var galloped := false
		while t < 10.0:
			g._process(DT)
			t += DT
			if kind == "brimstone" and is_instance_valid(e) and e.texture == e.BRIM_GALLOP_SHEET:
				galloped = true
			if g.hp < hp0:
				break
		var contact := str(e.get("last_contact")) if is_instance_valid(e) else ""
		expect(hp0 - g.hp == int(plan[kind][1]) and contact == str(plan[kind][2]), "%s lands its %s (%s, lost %d)" % [kind, plan[kind][2], contact, hp0 - g.hp])
		if kind == "collector":
			var gap0 := absf(e.position.x - g.feet.x)
			for i in int(0.4 / DT):
				g._process(DT)
			expect(absf(e.position.x - g.feet.x) < gap0 - 40.0, "the Collector's hook reels the hero in (%.0f -> %.0f)" % [gap0, absf(e.position.x - g.feet.x)])
		if kind == "brimstone":
			expect(galloped, "Brimstone charges on his own gallop frames")
	# Guards.
	var lj = arena(g, "lockjaw", 620.0)
	expect(not lj.guard_up(), "Lockjaw's guard is down while he walks")
	lj.r_mode = "warn"
	lj.r_time = 0.5
	expect(lj.guard_up(), "and up while he braces for the bash")
	var pe = arena(g, "pearl", 600.0)
	pe.r_mode = "warn"
	pe.r_time = 0.5
	expect(pe.guard_up(), "Pearl parries early in her wind-up")
	pe.register_block()
	expect(pe.r_time <= 0.1, "and counters straight after the parry")
	pe.r_time = 0.15
	expect(not pe.guard_up(), "late in the wind-up she's open")
	# The random Boneyard gallop is off now that Brimstone fights.
	g.debug_goto(6, 1)
	clear_street(g)
	g.wave_active = true
	g.brim_wait = 0.01
	g._step_brimstone(0.02)
	expect(st.brim.is_empty() and not g.BRIM_HAZARD, "no random Brimstone gallops while he fights as an enemy")

	# --- Through the rift.
	g.debug_goto(6, 3)
	clear_street(g)
	g.wave_active = false
	g.wave_index = g.waves.size()
	g.feet = Vector2(1900, 430)
	g.refresh()
	expect(g.gate_state == "open" and g.exit_prompt_text().begins_with("INTO THE RIFT"), "after the last group the rift opens")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(g.LEVEL_EXIT_X, g.STREET_TOP_Y)
	for i in 120:
		g._process(DT)
	expect(g.gate_state == "complete" and done[0], "Level 6 complete")
	expect(g.level_tagline() == "Out of the Open Inferno", "Level 6 results tagline")
	expect(g.has_next_level(), "Level 7 follows Level 6")

	print("level6_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
