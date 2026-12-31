extends SceneTree
# Level 5 · Butter Believe It! (res://Level5, Butter kit): the Level 4 results
# lead on to it; the kit's dairy groups (boss slots open); each of the seven
# dairy enemies lands its own attack on a hero who stands still (cream blinds);
# butter slicks make the hero skid, attacking on one is a slip that no hit
# lands through; enemies trip on slicks, the croissant flies over; Bowman's
# Holy Light freezes slicks into ice that blocks the way, heat and time melt
# it; Hell Belle tramples the enemies in her path and stops at ice; blades,
# pours and hot spots warn, then hit heroes and enemies once; the six props
# heal or spill; the level ends off the griddle.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")
const DAIRY := ["stick", "toast", "spreader", "whip", "belle", "bruiser", "croissant"]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level5_check: " + label)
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
	g.skid_t = 0.0
	g.slip_t = 0.0
	g._butter_seen.clear()
	g.player_launch_time = 0.0
	g.level2_street.blind_t = 0.0
	if is_instance_valid(g.hero_react):
		g.hero_react.cancel()


func quiet(st) -> void:
	st.butter.clear()
	st.butter_wait = 99.0


func arena(g, kind: String, at_x: float, zone: int = 1) -> Node:
	g.debug_goto(5, zone)
	g.feet = Vector2(420, 450)
	g.refresh()
	clear_street(g)
	quiet(g.level2_street)
	g.wave_active = true
	calm(g)
	g.rival_gate = 0.0
	g.feet = Vector2(500, 450)
	g.refresh()
	return spawn(g, kind, Vector2(at_x, 450))


func spawn(g, kind: String, at: Vector2) -> Node:
	var spec: Dictionary = g.EnemyArchetypesRef.get_spec(kind)
	var e = g.spawn_thug(at, 1, int(spec["base_hp"]), bool(spec["is_tough"]), "right", kind)
	e.set_meta("entered", true)
	return e


func wait_for_hit(g, e, seconds: float) -> Dictionary:
	var hp0: int = g.hp
	var t := 0.0
	while t < seconds:
		g.level2_street.butter_wait = 99.0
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
	var st = g.level2_street

	# --- Route
	g.debug_goto(4, 3)
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 5 and g.current_zone == 1, "the Level 4 results lead on to Level 5")
	if st.living != null:
		# Living background on (Kane's L5Z1 pack): its layers replace the flat
		# backdrop and the far-sky plate.
		expect(not st.backdrop.visible, "Zone 1's living layers replace the flat Butter Barn backdrop")
		expect(st.living.layers.size() > 0, "Zone 1 has its living layers")
	else:
		expect(st.backdrop.texture == Street.BACKDROPS[5][1] or (st.far_sky.visible and st.backdrop.texture.resource_path.ends_with("z1_world_plate.png")), "Zone 1 shows the Butter Barn (Kane's sky-cut world plate over the far sky)")
		expect(st.far_sky.visible and st.far_sky.texture.resource_path.ends_with("z1_far_sky_plate.png"), "Zone 1 has the far-sky parallax layer")
		st.set_view(800.0)
		expect(is_equal_approx(st.far_sky.position.x, roundf(800.0 * (1.0 - st.sky_scroll))), "the far sky trails the camera at its scroll rate")
	expect(g.waves.size() == 3 and g.waves[2]["thugs"].size() == 6, "three groups, the last a six-enemy barn brawl")
	var belle_seen := false
	for z in [1, 2, 3]:
		for w in g.zone_waves(5, z):
			expect(not w.has("boss"), "Level 5 Zone %d keeps its boss slot open" % z)
			for spec in w["thugs"]:
				expect(DAIRY.has(str(spec[4])), "Level 5 waves are all dairy (%s)" % spec[4])
				belle_seen = belle_seen or str(spec[4]) == "belle"
	expect(belle_seen, "Hell Belle turns up")
	expect(g.zone2_props.size() == 6, "six props per zone")
	for id in DAIRY:
		var sheets: Dictionary = g.EnemyArchetypesRef.load_sheets(id)
		expect(bool(sheets["uses_custom_sheets"]), "%s has its own full sheet set" % id)
		expect(int(g.EnemyArchetypesRef.get_spec(id)["base_hp"]) == [2, 3, 4, 3, 5, 7, 2][DAIRY.find(id)], "%s HP matches the kit" % id)
		expect(g.EnemyArchetypesRef.is_kit_enemy(id), "%s uses its own status strips" % id)

	# --- Each attack lands on a hero standing still.
	var plan := {
		"stick": [640.0, 1, "tackle"],
		"toast": [800.0, 1, "toast_hit"],
		"spreader": [590.0, 2, "knife"],
		"whip": [760.0, 1, "cream"],
		"belle": [760.0, 1, "charge"],
		"bruiser": [660.0, 2, "churn"],
		"croissant": [620.0, 1, "dive"],
	}
	for kind in DAIRY:
		var e = arena(g, kind, float(plan[kind][0]))
		var r := wait_for_hit(g, e, 10.0)
		expect(r["lost"] == int(plan[kind][1]) and r["contact"] == str(plan[kind][2]), "%s lands its %s (%s, lost %d)" % [kind, plan[kind][2], r["contact"], r["lost"]])
		if kind == "whip":
			expect(st.blind_t > 1.0, "cream in the eyes: the screen is blinded")
			for i in int(1.4 / DT):
				g._process(DT)
			expect(st.blind_t == 0.0, "and the cream clears after 1.28 s")
	expect(g.EnemyArchetypesRef.is_kit_enemy("croissant"), "croissant ok")

	# --- Slicks: skid, steer, slip.
	g.debug_goto(5, 1)
	g.feet = Vector2(500, 450)
	g.refresh()
	clear_street(g)
	quiet(st)
	calm(g)
	g.wave_active = false
	st.add_slick(g.feet.x, g.feet.y)
	expect(st.pool_at(g.feet) >= 0, "a slick lies under the hero")
	g._process(DT)
	expect(g.skid_active(), "stepping on butter starts a skid")
	expect(str(g.hero_react.animation) == "butter", "the hero plays their own butter strip")
	var x0: float = g.feet.x
	for i in 20:
		g._process(DT)
	expect(g.feet.x > x0 + 40.0, "the skid carries the hero forward (%.0f px)" % (g.feet.x - x0))
	for i in int(0.6 / DT):
		g._process(DT)
	expect(not g.skid_active() and not g.slip_active(), "the skid ends by itself after 0.64 s")
	# Attack during a skid: slip.
	calm(g)
	g.start_skid()
	g.yo_taps = 1
	g._step_skid(DT, Vector2.ZERO, true)
	expect(g.slip_active() and g.hurt >= 1.1, "attacking on the butter is a slip: down, no hits land")
	var hp_s: int = g.hp
	g.hazard_hit_player(1, g.feet.x + 60.0)
	expect(g.hp == hp_s, "nothing hits a hero who's slipping")
	for i in int(1.2 / DT):
		g._process(DT)
	expect(not g.slip_active(), "back up after the slip")
	# Same slick, once.
	calm(g)
	g._butter_seen["hero_%d" % st.pool_at(g.feet)] = true
	g._process(DT)
	expect(not g.skid_active(), "one skid per slick")

	# --- Enemies trip on butter; the croissant flies over.
	calm(g)
	quiet(st)
	var trip = spawn(g, "toast", Vector2(800, 450))
	var fly = spawn(g, "croissant", Vector2(1000, 450))
	st.add_slick(800, 450)
	st.add_slick(1000, 450)
	var hp_t: int = int(trip.get_meta("life"))
	g._apply_butter(DT)
	expect(trip._status_busy() and int(trip.get_meta("life")) == hp_t, "enemies trip on a slick (knocked down, no damage)")
	expect(not fly._status_busy(), "the flying croissant is over the butter")

	# --- Ice: Bowman's Holy Light freezes slicks; ice blocks; heat melts it.
	clear_street(g)
	quiet(st)
	calm(g)
	g.feet = Vector2(500, 450)
	st.add_slick(700, 450)
	for h in st.butter:
		h["t"] = 0.2
	expect(st.freeze_view() == 1, "the Holy Light freezes the slick on screen")
	expect(st.butter.any(func(h): return h["type"] == "ice"), "it turns to ice")
	expect(st.ice_blocks(Vector2(620, 450), 660.0), "ice blocks the way")
	expect(not st.ice_blocks(Vector2(620, 399), 660.0), "only in its own lane")
	g.feet = Vector2(630, 450)
	g._l5_prev_feet = g.feet
	g.feet.x = 660.0
	g._apply_butter(DT)
	expect(g.feet.x == 630.0, "the hero can't walk through ice")
	st.melt_near(Vector2(690, 450))
	expect(not st.butter.any(func(h): return h["type"] == "ice"), "fire melts the ice back to butter")
	st.add_slick(300, 450)
	st.freeze_view()
	for i in int(4.3 / DT):
		st.step_butter(DT, false, g.feet, 1)
	expect(not st.butter.any(func(h): return h["type"] == "ice"), "ice melts by itself after 4.1 s")
	# Bowman casts it.
	if g.select_character("bowman"):
		calm(g)
		g.bonk_charges = 3
		quiet(st)
		st.add_slick(700, 450)
		for h in st.butter:
			h["t"] = 0.2
		g.cast_bowman_holy_light()
		expect(st.butter.any(func(h): return h["type"] == "ice"), "Bowman's Holy Light turns butter to ice")
		g.select_character("mags_noctis")
	else:
		expect(false, "Bowman can be picked")

	# --- Hell Belle: tramples enemies ahead, stops at ice.
	var belle = arena(g, "belle", 900.0, 2)
	var victim = spawn(g, "toast", Vector2(840, 450))
	belle.r_dir = -1
	belle.flip_h = false
	g.belle_trample(belle)
	expect(victim._status_busy(), "Hell Belle's charge flattens enemies in her path")
	quiet(st)
	st.add_butter_hazard("ice", 800.0, 450.0, 0.0)
	expect(g.ice_blocks(Vector2(870, 450), 845.0), "and the ice in her lane stops her")

	# --- Zone hazards warn first, then hit once.
	for z in [1, 2, 3]:
		g.debug_goto(5, z)
		g.feet = Vector2(500, 450)
		g.refresh()
		clear_street(g)
		g.wave_active = true
		calm(g)
		st.butter.clear()
		st._butter_turn = 0
		st.butter_wait = 0.01
		st.step_butter(0.02, true, g.feet, 1)
		var kind: String = ["pool", "blade", "heat"][z - 1]
		expect(st.butter.size() == 1 and st.butter[0]["type"] == kind, "Zone %d: the %s is marked" % [z, kind])
		expect(st.butter_hits(g.feet).is_empty() and st.pool_at(g.feet) < 0, "the mark itself is harmless (%s)" % kind)
		if z == 1:
			continue
		var h: Dictionary = st.butter[0]
		h["x"] = g.feet.x
		h["t"] = 0.05
		var foe = spawn(g, "bruiser", Vector2(g.feet.x + 20.0, 450))
		var fl: int = int(foe.get_meta("life"))
		g._apply_butter(DT)
		expect(g.hp == g.MAX_HP - 1, "the %s hits the hero for 1 (hp %d)" % [kind, g.hp])
		expect(int(foe.get_meta("life")) < fl or foe._status_busy(), "the %s hits enemies too" % kind)
		g.hurt = 0.0
		var hp1: int = g.hp
		g._apply_butter(DT)
		expect(g.hp == hp1, "once per hazard (%s)" % kind)
		if z == 2:
			# The next one is a cream pour, which blinds.
			calm(g)
			st.butter.clear()
			st.butter_wait = 0.01
			st.step_butter(0.02, true, g.feet, 1)
			expect(st.butter[0]["type"] == "pour", "Zone 2 alternates blades and cream pours")
			st.butter[0]["x"] = g.feet.x
			st.butter[0]["t"] = 0.1
			g._apply_butter(DT)
			expect(g.hp == g.MAX_HP - 1 and st.blind_t > 1.0, "a cream pour: 1 damage and blinded")
		else:
			h["t"] = 2.3
			st.step_butter(DT, false, g.feet, 1)
			expect(st.butter.any(func(b): return b["type"] == "pool"), "a hot spot leaves a slick behind")

	# --- Props.
	for z in [1, 2, 3]:
		g.debug_goto(5, z)
		for p in g.zone2_props:
			if not is_instance_valid(p):
				continue
			calm(g)
			g.hp = 1
			st.butter.clear()
			p.take_hit(p.position.x - 40.0)
			match str(p.kind):
				"milk", "toast_stack":
					expect(g.hp == 3, "%s heals 2 (hp %d)" % [p.kind, g.hp])
				"butter_crate":
					expect(g.hp == 3 and st.pool_at(p.position) >= 0, "the butter crate heals 2 and spills butter")
				"golden_cow":
					expect(g.hp == 4, "the golden cow heals 3 (hp %d)" % g.hp)
				"churn":
					expect(st.pool_at(p.position) >= 0, "a churn spills butter")
				"cream_drum":
					expect(st.butter.any(func(b): return b["type"] == "pour"), "a cream drum lets loose a pour")
			for i in 30:
				p.step(DT)
			expect(p.sprite.frame == 3, "%s breaks through its 4 frames" % p.kind)

	# --- Off the griddle.
	g.debug_goto(5, 3)
	clear_street(g)
	calm(g)
	g.wave_active = false
	g.wave_index = g.waves.size()
	g.feet = Vector2(2000, 450)
	g.refresh()
	expect(g.gate_state == "open" and g.exit_prompt_text().begins_with("OFF THE GRIDDLE"), "after the last group the way off the griddle opens")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(2200, 450)
	for i in 120:
		quiet(st)
		g._process(DT)
	expect(g.gate_state == "complete" and done[0], "Level 5 complete")
	expect(g.has_next_level(), "Level 6 follows Level 5")

	print("level5_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
