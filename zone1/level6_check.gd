extends SceneTree
# Level 6 · The Open Inferno (res://Level6, Serpent kit): the Level 5 results
# lead on to it; each zone shows its backdrop with the animated scenery layer
# (plate parallax, serpent loop, seal in the rift); the placeholder waves use
# only enemies the game already has, with boss slots open; switching motion
# off falls back to the flat backdrop; the level ends through the rift.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")
const InfernoSky := preload("res://Level6/inferno_sky.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level6_check: " + label)
		print("FAIL: " + label)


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
	var known: Array = g.EnemyArchetypesRef.RIVAL_IDS + ["standard", "speed", "heavy"]
	for z in [1, 2, 3]:
		g.debug_goto(6, z)
		expect(st.backdrop.texture == Street.BACKDROPS[6][z], "Zone %d shows its Inferno backdrop" % z)
		expect(st.sky.visible and st.sky.is_processing() and st.sky.zone == z - 1, "Zone %d runs the animated scenery" % z)
		expect(g.waves.size() == 3, "three groups in Zone %d" % z)
		for w in g.zone_waves(6, z):
			expect(not w.has("boss"), "Level 6 Zone %d keeps its boss slot open" % z)
			for spec in w["thugs"]:
				expect(known.has(str(spec[4])), "placeholder enemy %s exists" % spec[4])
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

	# --- Brimstone gallops through the Boneyard.
	g.debug_goto(6, 1)
	clear_street(g)
	g.wave_active = true
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.feet = Vector2(500, 450)
	g.brim_wait = 0.01
	g._step_brimstone(0.02)
	expect(not st.brim.is_empty() and float(st.brim["t"]) < 0.0 and st.brim["y"] == 450.0, "the hero's lane is marked first")
	expect(not g.brim_sprite.visible, "the warning is only a warning")
	var dir: float = st.brim["dir"]
	var foe = g.spawn_thug(Vector2(500.0 - dir * 160.0, 450), 1, 6, true, "right", "heavy")
	foe.set_meta("entered", true)
	var other = g.spawn_thug(Vector2(500.0, 399), 1, 6, true, "right", "heavy")
	other.set_meta("entered", true)
	var fl: int = int(foe.get_meta("life"))
	var ol: int = int(other.get_meta("life"))
	var hp0: int = g.hp
	var seen_frames := {}
	for i in int(3.0 / DT):
		g.wave_active = true
		g.feet.y = 450.0
		g._step_brimstone(DT)
		if g.brim_sprite.visible:
			seen_frames[g.brim_sprite.frame] = true
			expect(g.brim_sprite.flip_h == (dir < 0.0), "he faces the way he runs")
	expect(seen_frames.size() == 8, "he gallops through all 8 frames (%d)" % seen_frames.size())
	expect(g.hp == hp0 - 1, "he runs the hero down for 1 (hp %d)" % g.hp)
	expect(int(foe.get_meta("life")) == fl - 1, "and tramples the enemies in his lane")
	expect(int(other.get_meta("life")) == ol, "other lanes are safe")
	expect(st.brim.is_empty() and not g.brim_sprite.visible, "he leaves the screen")
	g.debug_goto(6, 2)
	g.wave_active = true
	g.brim_wait = 0.01
	g._step_brimstone(0.02)
	expect(st.brim.is_empty(), "Brimstone stays in the Boneyard")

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
	expect(not g.has_next_level(), "Level 6 is the last level for now")

	print("level6_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
