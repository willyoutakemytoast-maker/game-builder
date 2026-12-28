extends SceneTree
# Level 2 (level2/, Level-2-Backdrops kit): the results screen leads on to
# Level 2 with lives, continues and the support kept; three zones on the new
# backdrops; placeholder waves (Axel Graves stands in as the Zone 2 mini-boss);
# the Zone 3 arena is empty and the level ends at the freight lift; no bonus
# round; the dance floor's shock tiles hit heroes and enemies once per
# discharge. Level 1 is unchanged.

const DT := 1.0 / 60.0
const L2Street := preload("res://level2/street.gd")

var failures := 0


func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false   # wave-scripted check: an enemy hidden behind a door can't be shocked
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level2_check: " + label)
		print("FAIL: " + label)


func steps(g, n: int) -> void:
	for i in n:
		g._process(DT)


func clear_street(g) -> void:
	for e in g.enemies.duplicate():
		g.hit_enemy(e, 99)
	g.enemies.clear()
	g.wave_active = false
	g.wave_index = g.waves.size()


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame

	# --- Level 1 results lead to Level 2, keeping what the player earned.
	expect(g.current_level == 1 and g.has_next_level(), "the game starts on Level 1, with a Level 2 after it")
	g.load_zone(3, true)
	g.lives = 4                       # e.g. won the bonus round
	g.continues_left = 1
	g.debug_give_support(2)
	var sup = g.equipped_support
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 2 and g.current_zone == 1, "the results screen leads to Level 2 Zone 1")
	expect(g.lives == 4, "lives carry into Level 2 (%d)" % g.lives)
	expect(g.continues_left == 1, "continues carry into Level 2")
	expect(g.equipped_support == sup and sup != null, "the support slot carries into Level 2")
	expect(g.gate_state == "closed", "Level 2 starts with no exit open")
	expect(g.level2_street.visible and not g.get_node("Street").visible and not g.zone2_street.visible and not g.zone3_street.visible, "only the Level 2 backdrop shows")
	expect(g.level2_street.backdrop.texture == L2Street.BACKDROPS[2][1], "Zone 1 shows the dance floor backdrop")
	expect(g.waves.size() == 6 and g.waves[0]["trigger"] == 340.0, "Level 2 Zone 1 has its own 6 waves")
	expect(g.street_max_x() == g.ZONE2_STREET_MAX_X, "Level 2 zones are the full 2560 wide")

	# --- Zone 1 -> Zone 2 at the right edge (2440, the VIP door), after the waves.
	clear_street(g)
	var asked := [false]
	g.zone_two_requested.connect(func(): asked[0] = true)
	g.feet = Vector2(2300, 430)
	g.reached = false
	g.refresh()
	expect(not asked[0], "Zone 1 does not end at Level 1's 2180")
	g.feet = Vector2(2450, 430)
	g.refresh()
	expect(asked[0], "Zone 1 ends at the VIP door")
	g.load_zone(2, true)
	expect(g.level2_street.backdrop.texture == L2Street.BACKDROPS[2][2], "Zone 2 shows the VIP lounge backdrop")
	expect(g.rival_turn_limit() == 2, "two rivals may attack at once in Level 2")

	# --- Zone 2: the last wave brings the stand-in mini-boss.
	g.wave_index = g.waves.size() - 1
	g.feet = Vector2(2170, 430)
	g.refresh()
	expect(g.wave_active and is_instance_valid(g.breaker), "Zone 2's last wave brings the placeholder mini-boss (Axel Graves)")
	clear_street(g)
	if is_instance_valid(g.breaker):
		g.breaker.queue_free()
	g.load_zone(3, true)
	expect(g.level2_street.backdrop.texture == L2Street.BACKDROPS[2][3], "Zone 3 shows the boiler room backdrop")
	expect(g.waves.size() == 5, "Zone 3 has 5 waves; the arena is left empty for the boss")
	for w in g.waves:
		expect(not w.has("boss"), "no boss in Level 2 Zone 3 yet")

	# --- Zone 3: after the waves the freight lift opens; walking in ends the level.
	clear_street(g)
	g.feet = Vector2(1900, 430)
	g.refresh()
	expect(g.gate_state == "open" and g.gate_prompt_visible(), "after the last wave the lift is the way out")
	expect(g.exit_prompt_text().begins_with("TAKE THE LIFT"), "the prompt says to take the lift")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(g.LEVEL_EXIT_X, g.STREET_TOP_Y)
	steps(g, 2)
	expect(g.gate_state == "entering" and not g.bonus_active(), "into the lift, with no bonus round in Level 2")
	steps(g, 100)
	expect(g.gate_state == "complete" and done[0], "Level 2 complete")
	expect(g.has_next_level(), "Level 3 follows Level 2")
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 3 and g.current_zone == 1, "the Level 2 results lead on to Level 3")
	g.current_level = 1
	g.continues_left = g.START_CONTINUES
	g.load_zone(1)
	expect(g.current_level == 1 and g.current_zone == 1 and g.lives == g.START_LIVES, "a new run starts on Level 1")
	expect(g.get_node("Street").visible and not g.level2_street.visible, "Level 1 looks as before")
	expect(g.zone_waves(1, 1).size() == 6 and g.street_max_x() == g.STREET_MAX_X, "Level 1 Zone 1 is unchanged")

	# --- Continue in Level 2 restarts Level 2 Zone 1.
	g.debug_goto(2, 3)
	expect(g.current_level == 2 and g.current_zone == 3, "F2 can jump to Level 2 zones")
	g.continues_left = 2
	g.continue_from = "level"         # the "level" rule (continue_check covers the default)
	g.resolve_game_over(0)
	g.continue_from = g.CONTINUE_FROM
	expect(g.current_level == 2 and g.current_zone == 1 and g.lives == g.START_LIVES, "CONTINUE restarts Level 2 at Zone 1 with full lives")

	# --- The shock floor.
	var st = g.level2_street
	st.shock_t = -1.0
	st.shock_wait = 1.0
	st.step_shock(5.0, false)
	expect(st.shock_t < 0.0, "the floor is quiet with no wave on")
	g.debug_goto(2, 2)
	st.step_shock(5.0, true)
	expect(st.shock_t < 0.0, "only Zone 1 (the dance floor) shocks")
	g.debug_goto(2, 1)
	g.feet = Vector2(400, 430)
	g.refresh()        # wave 1 starts
	expect(g.wave_active, "a dance floor wave is on")
	st.set_view(0.0)
	st._pattern_i = 0                # "lane" pattern
	st._start_discharge()
	var lane: int = st.shock_tiles[0].y
	var frames := []
	var t := 0.0
	while st.shock_t >= 0.0 and t < 3.0:
		frames.append(st.frame())
		st.step_shock(DT, true)
		t += DT
	expect(frames.has(0) and frames.has(2) and frames.has(3) and frames.has(6) and frames.has(7), "the tile plays warn, discharge and fade frames")
	var warn_s := float(frames.filter(func(f): return f >= 0 and f <= 2).size()) * DT
	expect(warn_s > 0.55 and warn_s < 0.7, "about 0.6 s of warning before it goes live (%.2f s)" % warn_s)
	for tl in st.shock_tiles:
		pass
	# A fresh discharge, held in its live part.
	st._pattern_i = 0
	st._start_discharge()
	lane = st.shock_tiles[0].y
	st.shock_t = 3.0 / 8.0 + 0.25 + 0.05
	expect(st.discharging(), "frames 3-6 are the live part")
	var y_on: float = 374.0 + 55.0 * lane + 20.0
	var y_off: float = 374.0 + 55.0 * ((lane + 1) % 3) + 20.0
	expect(st.shocks_at(Vector2(300, y_on)) and not st.shocks_at(Vector2(300, y_off)), "only the lit lane shocks")
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.hp = g.MAX_HP
	g.feet = Vector2(300, y_off)
	g._apply_floor_shock()
	expect(g.hp == g.MAX_HP, "a hero on a dark tile is safe")
	g.feet = Vector2(300, y_on)
	g._apply_floor_shock()
	expect(g.hp == g.MAX_HP - 1, "a hero on a lit tile is shocked (hp %d)" % g.hp)
	g.hurt = 0.0
	g._apply_floor_shock()
	expect(g.hp == g.MAX_HP - 1, "once per discharge")
	var e = null
	for x in g.enemies:
		if is_instance_valid(x):
			e = x
			break
	expect(e != null, "the wave has enemies")
	if e != null:
		e.set_meta("entered", true)
		e.position = Vector2(500, y_on)
		var life0: int = int(e.get_meta("life", 0))
		g._apply_floor_shock()
		expect(not is_instance_valid(e) or not g.enemies.has(e) or int(e.get_meta("life", 0)) < life0, "enemies on a lit tile are shocked too")
		if is_instance_valid(e) and g.enemies.has(e):
			var life1: int = int(e.get_meta("life", 0))
			g._apply_floor_shock()
			expect(int(e.get_meta("life", 0)) == life1, "enemies too only once per discharge")
	# Discharges keep coming while the wave is on.
	st.shock_t = -1.0
	st.shock_wait = 0.1
	var id0: int = st.shock_id
	st.step_shock(0.2, true)
	expect(st.shock_id == id0 + 1 and st.shock_tiles.size() > 0, "the next discharge starts on its own")
	for tl in st.shock_tiles:
		expect(tl.x >= L2Street.column_of(st._view_left) and tl.x <= L2Street.column_of(st._view_left + 959.0), "tiles light up only on screen")
		break

	print("level2_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
