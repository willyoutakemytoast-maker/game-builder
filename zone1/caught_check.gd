extends SceneTree
# Caught at work (Mark approved 2026-12-28): a Level 2 House Regular is
# sometimes already on screen at the back, polishing a glass; a hero coming
# close, a hit, or a few seconds wake him (notice strip), then he fights as
# normal. Once per zone, never on a door enemy, Level 2 only.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	var SD = preload("res://fx/stage_dressing.gd")
	SD.doors_on = true        # surprise entrances on...
	SD.door_chance = 0.0      # ...but no door this time, so the House Regular is free
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("caught_check: " + label)
		print("FAIL: " + label)


func _caught(g) -> Array:
	return g.enemies.filter(func(e): return is_instance_valid(e) and g.is_caught_at_work(e))


func _clear(g) -> void:
	for e in g.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	g.enemies.clear()


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.caught_roll = func() -> float: return 0.0

	# Level 2 zone 1, first wave has left/right House Regulars.
	g.debug_goto(2, 1)
	await process_frame
	_clear(g)
	g.caught_zone_used = -1
	g.wave_index = 0
	g.feet = Vector2(g.waves[0].camera + 100.0, 450)
	g.start_wave()
	var cs := _caught(g)
	expect(cs.size() == 1, "one House Regular is caught at work (%d)" % cs.size())
	if cs.size() == 1:
		var e: Sprite2D = cs[0]
		expect(str(e.archetype_id) != "" and e.texture.resource_path.ends_with("polish_glass.png"), "he is polishing a glass")
		var cam: float = g.waves[0].camera
		expect(e.position.x > cam and e.position.x < cam + 960.0, "he is already on screen")
		expect(absf(e.position.y - g.lane_y(e.position.x, 0)) < 1.0, "in the back lane")
		var x0 := e.position.x
		for i in 60:
			g.step_caught(e, DT)
		expect(g.is_caught_at_work(e) and is_equal_approx(e.position.x, x0), "he keeps polishing while the hero is far away")
		# Hero walks up: he notices, then fights.
		g.feet = Vector2(e.position.x - 120.0, e.position.y)
		g.step_caught(e, DT)
		expect(e.texture.resource_path.ends_with("notice.png"), "a hero coming close makes him notice")
		var t := 0.0
		while g.is_caught_at_work(e) and t < 2.0:
			g.step_caught(e, DT)
			t += DT
		expect(not g.is_caught_at_work(e) and t < 0.7, "he sets the glass down and joins the fight (%.2f s)" % t)

	# Second wave in the same zone: no second one.
	_clear(g)
	g.wave_index = 0
	g.start_wave()
	expect(_caught(g).is_empty(), "at most once per zone")

	# A hit wakes him straight away.
	g.debug_goto(2, 2)
	await process_frame
	_clear(g)
	g.caught_zone_used = -1
	g.wave_index = 0
	g.feet = Vector2(g.waves[0].camera + 100.0, 450)
	g.start_wave()
	var cs2 := _caught(g)
	if cs2.size() == 1:
		var e2: Sprite2D = cs2[0]
		g._hero_strike += 1
		g.apply_reaction_strike(e2, "lean", 1, 1, {"attack_id": g.next_attack_id("c")})
		g._hero_strike -= 1
		expect(not g.is_caught_at_work(e2), "a hit wakes him at once and the normal hit plays")
	else:
		print("note: Level 2 zone 2 first wave has no edge House Regular")

	# Only on Level 2.
	g.debug_goto(4, 1)
	await process_frame
	_clear(g)
	g.caught_zone_used = -1
	g.wave_index = 0
	g.start_wave()
	expect(_caught(g).is_empty(), "never outside Level 2")

	print("caught_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
