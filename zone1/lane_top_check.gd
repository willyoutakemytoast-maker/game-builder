extends SceneTree
# Per-zone back limit (Mark's 0.48 playtest: no walking into the background).
var fails := 0
func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var want := {Vector2i(1, 1): 380.0, Vector2i(1, 2): 380.0, Vector2i(1, 3): 373.0, Vector2i(2, 1): 373.0,
		Vector2i(6, 1): 378.0, Vector2i(6, 2): 400.0, Vector2i(6, 3): 378.0, Vector2i(8, 3): 373.0}
	for k in want:
		g.debug_goto(k.x, k.y)
		await process_frame
		expect(is_equal_approx(g.STREET_TOP_Y, want[k]), "L%dZ%d back limit %s (want %s)" % [k.x, k.y, g.STREET_TOP_Y, want[k]])
		expect(g.support_drop_bounds().position.y == g.STREET_TOP_Y, "support drops stay at the zone's back limit")
	g.debug_goto(6, 2)
	await process_frame
	for e in g.enemies.duplicate():
		if is_instance_valid(e): e.queue_free()
	g.enemies.clear()
	g.feet = Vector2(400, 380)
	g.refresh()
	expect(g.feet.y >= 400.0, "the hero can't walk up past the back limit (feet y %s)" % g.feet.y)
	g.set_process(false)
	var bosses := {}
	for pair in [["Breaker", "res://Breaker/breaker_boss.gd"], ["Menoga", "res://Menoga/menoga_boss.gd"]]:
		var boss = load(pair[1]).new()
		boss.setup(g, 1)
		g.get_node("Actors").add_child(boss)
		bosses[pair[0]] = boss
	# Reuse the same bosses across zones to check that they read the live limit.
	var zones := {Vector2i(1, 2): 380.0, Vector2i(1, 3): 373.0, Vector2i(6, 2): 400.0, Vector2i(2, 1): 373.0}
	for k in zones:
		g.debug_goto(k.x, k.y)
		await process_frame
		var top: float = zones[k]
		for name in bosses:
			var boss = bosses[name]
			var cases := [Vector2(360.0, top), Vector2(373.0, top), Vector2(top, top), Vector2(447.0, 447.0), Vector2(530.0, 520.0)]
			for c in cases:
				boss._rest(99.0)
				boss.position = Vector2(400.0, c.x)
				boss.boss_step(1.0 / 60.0, Vector2(300.0, 447.0), Vector2(0, 2000))
				expect(is_equal_approx(boss.position.y, c.y), "L%dZ%d %s at y %s -> %s (want %s)" % [k.x, k.y, name, c.x, boss.position.y, c.y])
	for boss in bosses.values():
		boss.free()
	print("lane_top_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
