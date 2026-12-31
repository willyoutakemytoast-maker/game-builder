extends SceneTree
# Doors set in a slower-scrolling layer ("scroll" < 1, Level 6 rock plates)
# move with it; their enemy spawn point moves too. Normal doors don't move.
var fails := 0
func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	load("res://fx/stage_dressing.gd").door_chance = 0.0
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.debug_goto(6, 3)
	await process_frame
	var dr = g.dressing
	expect(dr.doors.size() >= 2, "L6Z3 has doors")
	var a: Dictionary = dr.doors[0]
	var b: Dictionary = dr.doors[1]
	# Kane's L6Z3 rock entrances all sit on the 0.595 rock plate.
	for dd in dr.doors:
		expect(is_equal_approx(dd["scroll"], 0.595), "L6Z3 door %s is on the rock plate" % dd["id"])
	a["scroll"] = 0.595
	b["scroll"] = 1.0      # fixture: a normal, world-locked door
	var ax0: float = a["x0"]
	var ex0: float = a["exit_x0"]
	var bx: float = b["sprite"].position.x
	dr.set_view(1000.0)
	expect(a["sprite"].position.x == ax0 + 405.0, "a 0.595 door moves 405 px at camera 1000 (%s)" % a["sprite"].position.x)
	expect(a["exit"].x == ex0 + 405.0, "its spawn point moves with it")
	expect(b["sprite"].position.x == bx, "a normal door stays put")
	dr.set_view(0.0)
	expect(a["sprite"].position.x == ax0, "back at camera 0 it is at its rect x")
	# Door spawns respect the zone's back limit (Kane's L6Z2 finding).
	g.debug_goto(6, 2)
	await process_frame
	var spawned := 0
	for dd in g.dressing.doors:
		dd["used_wave"] = -1
	g.waves[g.wave_index].camera = g.get_node("Camera").position.x - 480.0
	if g._door_entry([3, false, 0, 1], "door", "", "normal"):
		for e in g.enemies:
			if is_instance_valid(e) and e.has_meta("door"):
				spawned += 1
				expect(e.position.y >= 404.0, "L6Z2 door enemy spawns below the lava band (y %s)" % e.position.y)
	expect(spawned >= 1, "an L6Z2 door spawned an enemy for the test")
	print("door_scroll_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
