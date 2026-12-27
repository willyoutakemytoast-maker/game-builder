extends SceneTree
# Level 7 · Tartarus Media Network (res://Level7, TMN kit): the Level 6 rift
# leads on to it; each room shows its backdrop with the studio lights; the
# kit's groups of three, two and three (boss slots open); each of the five TMN
# enemies lands its own attack on a hero who stands still: Snap's flash stuns
# and whites out the screen, Feedback's cable reels the hero in, Dead Air,
# Big Rig and Cut hit for 2; every one has its own fire, green fire, shock and
# freeze strips; the level ends by signing off at the end of the Press Stage.

const DT := 1.0 / 60.0
const Street := preload("res://level2/street.gd")
const TMN := ["snap", "feedback", "dead_air", "big_rig", "cut"]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("level7_check: " + label)
		print("FAIL: " + label)


func press_right(on: bool) -> void:
	for k in [KEY_RIGHT, KEY_D]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = on
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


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


func arena(g, kind: String, at_x: float) -> Node:
	g.debug_goto(7, 1)
	g.feet = Vector2(420, 450)
	g.refresh()
	clear_street(g)
	g.wave_active = true
	calm(g)
	g.rival_gate = 0.0
	g.feet = Vector2(500, 450)
	g.refresh()
	var spec: Dictionary = g.EnemyArchetypesRef.get_spec(kind)
	var e = g.spawn_thug(Vector2(at_x, 450), 1, int(spec["base_hp"]), bool(spec["is_tough"]), "right", kind)
	e.set_meta("entered", true)
	return e


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var st = g.level2_street

	# --- Route.
	g.debug_goto(6, 3)
	g.gate_state = "complete"
	g.gate_t = 1.2
	g.step_zone3_story(DT, true)
	expect(g.current_level == 7 and g.current_zone == 1, "the Level 6 rift leads on to Level 7")
	for z in [1, 2, 3]:
		g.debug_goto(7, z)
		expect(st.backdrop.texture == Street.BACKDROPS[7][z], "Room %d shows its TMN backdrop" % z)
		expect(st.studio.visible and st.studio.is_processing() and st.studio.zone == z - 1, "Room %d runs its studio lights" % z)
		expect(not st.sky.visible, "no Inferno sky in Level 7")
		var sizes := []
		for w in g.zone_waves(7, z):
			expect(not w.has("boss"), "Level 7 Room %d keeps its boss slot open" % z)
			sizes.append(w["thugs"].size())
			for spec in w["thugs"]:
				expect(TMN.has(str(spec[4])), "Level 7 waves are all TMN (%s)" % spec[4])
		expect(sizes == [3, 2, 3], "groups of three, two and three (%s)" % str(sizes))
	g.debug_goto(6, 1)
	expect(not st.studio.visible and not st.studio.is_processing(), "no studio lights outside Level 7")
	for id in TMN:
		var sheets: Dictionary = g.EnemyArchetypesRef.load_sheets(id)
		expect(bool(sheets["uses_custom_sheets"]), "%s has its own full sheet set" % id)
		expect(int(g.EnemyArchetypesRef.get_spec(id)["base_hp"]) == [3, 4, 4, 6, 4][TMN.find(id)], "%s HP matches the kit" % id)
		expect(g.EnemyArchetypesRef.is_kit_enemy(id), "%s uses its own status strips" % id)
		for k in ["burn", "rosa_burn", "shock", "freeze"]:
			expect(ResourceLoader.exists("res://enemies/%s/%s.png" % [id, k]), "%s has a %s strip" % [id, k])

	# --- Each attack lands on a hero standing still.
	var plan := {
		"snap": [700.0, 1, "flash"],
		"feedback": [800.0, 1, "cable"],
		"dead_air": [780.0, 2, "static"],
		"big_rig": [740.0, 2, "ram"],
		"cut": [600.0, 2, "slate"],
	}
	for kind in TMN:
		var e = arena(g, kind, float(plan[kind][0]))
		var hp0: int = g.hp
		var x_hit := 0.0
		var t := 0.0
		while t < 10.0:
			g._process(DT)
			t += DT
			if g.hp < hp0:
				break
		var contact := str(e.get("last_contact")) if is_instance_valid(e) else ""
		expect(hp0 - g.hp == int(plan[kind][1]) and contact == str(plan[kind][2]), "%s lands its %s (%s, lost %d)" % [kind, plan[kind][2], contact, hp0 - g.hp])
		if kind == "snap":
			expect(g.stun_t > 0.4 and st.flash_t > 0.2, "Snap's flash stuns and whites out the screen")
			g.hurt = 0.0
			g.hero_react.cancel()
			press_right(true)
			var hold: Vector2 = g.feet
			for i in 10:
				g._process(DT)
			expect(g.stun_t > 0.0 and g.feet.distance_to(hold) < 1.0, "a stunned hero can't walk (moved %.1f)" % g.feet.distance_to(hold))
			for i in int(0.6 / DT):
				g._process(DT)
			var free: Vector2 = g.feet
			for i in 10:
				g._process(DT)
			expect(g.feet.x > free.x + 5.0, "and walks again once it wears off")
			press_right(false)
			for i in int(0.6 / DT):
				g._process(DT)
			expect(g.stun_t == 0.0, "the stun wears off after 0.57 s")
		if kind == "feedback":
			var gap0 := absf(e.position.x - g.feet.x)
			for i in int(0.36 / DT):
				g._process(DT)
			expect(absf(e.position.x - g.feet.x) < gap0 - 40.0, "Feedback's cable reels the hero in (%.0f -> %.0f)" % [gap0, absf(e.position.x - g.feet.x)])
	calm(g)
	g.stun_t = 0.4
	g.defeat(g.feet.x)
	expect(g.stun_t == 0.0, "losing a life ends a stun")
	g.finish_soul_return()

	# --- Sign off at the end of the Press Stage.
	g.debug_goto(7, 3)
	clear_street(g)
	calm(g)
	g.wave_active = false
	g.wave_index = g.waves.size()
	g.feet = Vector2(2000, 450)
	g.refresh()
	expect(g.gate_state == "open" and g.exit_prompt_text().begins_with("SIGN OFF"), "after the last group you can sign off")
	var done := [false]
	g.level_completed.connect(func(): done[0] = true)
	g.feet = Vector2(2200, 450)
	for i in 120:
		g._process(DT)
	expect(g.gate_state == "complete" and done[0], "Level 7 complete")
	expect(g.level_tagline() == "Transmission ended", "Level 7 results tagline")
	expect(not g.has_next_level(), "Level 7 is the last level for now")

	print("level7_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
