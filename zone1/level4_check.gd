extends SceneTree
# Level 4 · When Life Gives You Lemons (res://Level4, Lemon kit): the Level 3
# results lead on to it; the kit's citrus groups (Zone 1 ends with the lemon
# rush, boss slots open); each of the seven citrus enemies lands its own
# attack on a hero who stands still; Sour (1 damage, 55% speed for 2 s, the
# hero's Sour strip, ended by a knockdown); falling fruit, the press and the
# acid pipe warn first and hit heroes and enemies once; the conveyors push;
# the six props heal or leave acid; the level ends at the gilded doors.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")
const CITRUS := ["lemon_head", "punk", "zester", "pucker", "rolling", "squeeze", "drop"]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level4_check: " + label)
		print("FAIL: " + label)


func clear_street(g) -> void:
	for e in g.enemies.duplicate():
		g.hit_enemy(e, 99)
	g.enemies.clear()
	for p in g.zone2_props:
		if is_instance_valid(p):
			p.queue_free()
	g.zone2_props.clear()


func calm(g) -> void:
	g.hp = g.MAX_HP
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.sour_t = 0.0
	g.player_launch_time = 0.0
	if is_instance_valid(g.hero_react):
		g.hero_react.cancel()


func arena(g, kind: String, at_x: float) -> Node:
	g.debug_goto(4, 1)
	g.feet = Vector2(420, 450)
	g.refresh()
	clear_street(g)
	g.level2_street.citrus.clear()
	g.level2_street.citrus_wait = 99.0
	g.wave_active = true
	calm(g)
	g.rival_gate = 0.0
	g.feet = Vector2(500, 450)
	g.refresh()
	var spec: Dictionary = g.EnemyArchetypesRef.get_spec(kind)
	var e = g.spawn_thug(Vector2(at_x, 450), 1, int(spec["base_hp"]), bool(spec["is_tough"]), "right", kind)
	e.set_meta("entered", true)
	return e


func wait_for_hit(g, e, seconds: float) -> Dictionary:
	var hp0: int = g.hp
	var t := 0.0
	while t < seconds:
		g.level2_street.citrus_wait = 99.0
		g._process(DT)
		t += DT
		if g.hp < hp0:
			break
	return {"lost": hp0 - g.hp, "contact": str(e.get("last_contact")) if is_instance_valid(e) else ""}


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame

	# --- Route
	g.debug_goto(3, 3)
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 4 and g.current_zone == 1, "the Level 3 results lead on to Level 4")
	expect(g.level2_street.backdrop.texture == Street.BACKDROPS[4][1], "Zone 1 shows the Sour Grove")
	expect(g.waves.size() == 3 and g.waves[2]["thugs"].size() == 6, "three groups, the last a six-enemy lemon rush")
	for z in [1, 2, 3]:
		for w in g.zone_waves(4, z):
			expect(not w.has("boss"), "Level 4 Zone %d keeps its boss slot open" % z)
			for spec in w["thugs"]:
				expect(CITRUS.has(str(spec[4])), "Level 4 waves are all citrus (%s)" % spec[4])
	expect(g.zone2_props.size() == 6, "six props per zone")
	for id in CITRUS:
		var sheets: Dictionary = g.EnemyArchetypesRef.load_sheets(id)
		expect(bool(sheets["uses_custom_sheets"]), "%s has its own full sheet set" % id)
		expect(int(g.EnemyArchetypesRef.get_spec(id)["base_hp"]) == [2, 3, 4, 3, 5, 7, 2][CITRUS.find(id)], "%s HP matches the kit" % id)
		expect(g.EnemyArchetypesRef.is_kit_enemy(id), "%s uses its own status strips" % id)

	# --- Each attack lands on a hero standing still.
	var plan := {
		"lemon_head": [620.0, 1, "headbutt", false],
		"punk": [780.0, 1, "acid", true],
		"zester": [590.0, 2, "grate", false],
		"pucker": [760.0, 1, "acid", true],
		"rolling": [760.0, 1, "roll", false],
		"squeeze": [590.0, 2, "squeeze", false],
		"drop": [620.0, 1, "acid", true],
	}
	for kind in CITRUS:
		var e = arena(g, kind, float(plan[kind][0]))
		var r := wait_for_hit(g, e, 10.0)
		expect(r["lost"] == int(plan[kind][1]) and r["contact"] == str(plan[kind][2]), "%s lands its %s (%s, lost %d)" % [kind, plan[kind][2], r["contact"], r["lost"]])
		if bool(plan[kind][3]):
			expect(g.sour_active(), "%s leaves the hero Sour" % kind)

	# --- Sour itself.
	var e2 = arena(g, "pucker", 760.0)
	wait_for_hit(g, e2, 10.0)
	expect(g.sour_active(), "Sour after a juice hit")
	expect(absf(g.current_move_speed().x - g._base_move_speed().x * 0.55) < 0.01, "Sour: 55% speed")
	g._process(DT)
	expect(str(g.hero_react.animation) == "sour", "the hero plays their own Sour strip")
	for i in int(2.1 / DT):
		g._process(DT)
	expect(not g.sour_active(), "Sour wears off after 2 s")
	g.start_sour()
	g.player_launch_time = 0.3
	g._process(DT)
	expect(not g.sour_active(), "a heavy knockback ends Sour")
	g.player_launch_time = 0.0
	calm(g)
	g.start_sour()
	g.defeat(g.feet.x)
	expect(not g.sour_active(), "losing a life ends Sour")
	g.finish_soul_return()

	# --- Hazards.
	var st = g.level2_street
	for z in [1, 2, 3]:
		g.debug_goto(4, z)
		g.feet = Vector2(500, 450)
		g.refresh()
		clear_street(g)
		g.wave_active = true
		calm(g)
		st.citrus.clear()
		st.citrus_wait = 0.01
		st.step_citrus(0.02, true, g.feet, 1)
		var kind: String = ["fall", "press", "pipe"][z - 1]
		if kind == "pipe" and st.L4_FIXED_PIPES:
			var near_pipe := false
			for pp in st.L4_PIPES:
				if st.citrus.size() == 1 and absf(float(st.citrus[0]["x"]) - float(pp[0])) < 1.0: near_pipe = true
			expect(near_pipe, "the drip comes from one of the fixed ceiling pipes")
		expect(st.citrus.size() == 1 and st.citrus[0]["type"] == kind, "Zone %d: the %s is announced" % [z, kind])
		expect(st.citrus_hits(g.feet).is_empty(), "the warning itself is harmless (%s)" % kind)
		var h: Dictionary = st.citrus[0]
		h["x"] = g.feet.x
		h["y"] = g.feet.y      # zone 3 drips come from the nearest fixed pipe's lane
		h["t"] = 0.05
		var crab = g.spawn_thug(Vector2(g.feet.x + 20.0, 450), 1, 7, true, "right", "squeeze")
		crab.set_meta("entered", true)
		var cl: int = int(crab.get_meta("life"))
		g._apply_citrus_hazards()
		if kind == "press":
			expect(g.hp == g.MAX_HP - 2 and not g.sour_active(), "the press hits for 2 (hp %d)" % g.hp)
		else:
			expect(g.hp == g.MAX_HP - 1 and g.sour_active(), "the %s turns the hero Sour (hp %d)" % [kind, g.hp])
		expect(int(crab.get_meta("life")) < cl, "the %s hits enemies too" % kind)
		g.hurt = 0.0
		var hp1: int = g.hp
		g._apply_citrus_hazards()
		expect(g.hp == hp1, "once per burst (%s)" % kind)
		if kind == "pipe":
			h["t"] = 1.5
			expect(not st.citrus_hits(g.feet).is_empty(), "the acid pool stays live for 1.64 s")
			h["t"] = 1.7
			expect(st.citrus_hits(g.feet).is_empty(), "and then dries up")
		else:
			h["t"] = 0.3
			expect(st.citrus_hits(g.feet).is_empty(), "the %s is only live at impact" % kind)
	# Belts.
	g.debug_goto(4, 2)
	clear_street(g)
	calm(g)
	g.wave_active = false
	g.feet = Vector2(470, 450)       # on the first belt (lane 1, pushing right)
	var x0: float = g.feet.x
	for i in 60:
		g._apply_belts(DT)
	expect(absf(g.feet.x - x0 - 59.0) < 2.0, "the conveyor carries the hero 59 px/s (%.1f)" % (g.feet.x - x0))
	g.feet = Vector2(1020, 399)      # second belt, lane 0, pushing left
	x0 = g.feet.x
	g._apply_belts(0.5)
	expect(g.feet.x < x0, "belts run both ways")
	g.debug_goto(4, 1)
	clear_street(g)
	g.feet = Vector2(470, 450)
	x0 = g.feet.x
	g._apply_belts(0.5)
	expect(g.feet.x == x0, "no belts outside the Juice Works")

	# --- Props.
	for z in [1, 3]:
		g.debug_goto(4, z)
		for p in g.zone2_props:
			if not is_instance_valid(p):
				continue
			calm(g)
			g.hp = 1
			st.citrus.clear()
			p.take_hit(p.position.x - 40.0)
			match str(p.kind):
				"citrus_crate", "lemon_stand", "sugar":
					expect(g.hp == 3, "%s heals 2 (hp %d)" % [p.kind, g.hp])
				"statue":
					expect(g.hp == 4, "the statue heals 3 (hp %d)" % g.hp)
				"dispenser", "acid_barrel":
					expect(st.citrus.size() == 1 and st.citrus[0]["type"] == "pool", "%s leaves an acid pool" % p.kind)
			for i in 30:
				p.step(DT)
			expect(p.sprite.frame == 3, "%s breaks through its 4 frames" % p.kind)

	# --- Zone 3 ceiling pipe (Kane's drop art): comes down from the top of the
	# picture, pours to the floor, goes back up; nothing hangs there in between.
	var S = st.get_script()
	expect(S.pipe_drop_frame(-1.2) == -1 and S.pipe_drop_frame(2.0) == -1, "no pipe shows before the warning or after the drip")
	expect(S.pipe_drop_frame(-1.0) == 0 and S.pipe_drop_frame(-0.6) == 5, "the pipe slides down during the warning")
	expect(S.pipe_drop_frame(0.5) == 5 and S.pipe_drop_frame(1.6) < 5, "it holds while pouring, then goes back up")
	var sp: Array = S.acid_span(0.5, 450.0)
	expect(sp.size() == 2 and is_equal_approx(float(sp[0]), 128.0) and is_equal_approx(float(sp[1]), 450.0), "acid falls from the nozzle to the floor (%s)" % [sp])
	expect(S.acid_span(-0.5, 450.0).is_empty() and S.acid_span(1.3, 450.0).is_empty(), "no acid before it opens or after it stops")
	expect(S.acid_splash_frame(0.6) <= 2 and S.acid_splash_frame(1.6) == 5, "the floor splashes while pouring and settles after")

	# --- Exit at the gilded doors.
	g.debug_goto(4, 3)
	clear_street(g)
	calm(g)
	g.wave_active = false
	g.wave_index = g.waves.size()
	g.feet = Vector2(1900, 430)
	g.refresh()
	expect(g.gate_state == "open" and g.exit_prompt_text().begins_with("THE GILDED DOORS"), "after the last group the gilded doors open")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(g.LEVEL_EXIT_X, g.STREET_TOP_Y)
	for i in 120:
		g._process(DT)
	expect(g.gate_state == "complete" and done[0], "Level 4 complete")
	expect(g.has_next_level(), "Level 5 follows Level 4")

	print("level4_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
