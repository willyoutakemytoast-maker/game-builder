extends SceneTree
# Summons stand on the street: every summoned figure sits under a wrapper in the
# y-sorted $Actors at its feet, draws in the same world spot as before (the
# counter node cancels the wrapper), sorts in front of / behind the player by
# feet, and Mango's squad no longer slides with the camera.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("summon_depth_check: " + label)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	expect(demo._summon_depth.size() == 15, "15 summon figures are depth-sorted (%d)" % demo._summon_depth.size())
	for d in demo._summon_depth:
		var node: Node2D = d["node"]
		expect(d["wrap"].get_parent() == demo.get_node("Actors"), "%s wrapper is in Actors" % node.name)
		expect(node.z_as_relative and node.z_index == 0, "%s no longer forced on top (z %d)" % [node.name, node.z_index])
		expect(node.get_parent().global_position == Vector2.ZERO, "%s parent cancels the wrapper" % node.name)

	# Cast each support: the wrapper follows the figure's feet and the figure keeps its world spot.
	for k in range(1, 17):
		if k == 2:
			continue    # Lil Reaper is a full-screen cinematic, not a figure on the street
		demo.load_zone(1)
		demo.feet = Vector2(420, 447)
		demo.refresh()
		demo.start_wave()
		for i in 20:
			demo._process(DT)
		demo.set_tuner_support(k)
		demo.activate_support()
		for i in int(2.0 / DT):
			demo._process(DT)
			demo.hp = demo.MAX_HP
		var found := false
		for d in demo._summon_depth:
			var node: Node2D = d["node"]
			if node.is_visible_in_tree() and absf(float(d["wrap"].position.y)) > 1.0:
				found = true
				var foot: Vector2 = d["foot"].call(node)
				expect(is_equal_approx(float(d["wrap"].position.y), foot.y), "support %d wrapper at the feet" % k)
				expect(foot.y >= 360.0 and foot.y <= 530.0, "support %d feet are on the street (%.0f)" % [k, foot.y])
		expect(found, "support %d has a figure standing on the street" % k)

	# Mango: the squad stays put in the world when the camera moves.
	demo.load_zone(1)
	demo.feet = Vector2(420, 447)
	demo.refresh()
	demo.set_tuner_support(12)
	demo.activate_support()
	for i in int(2.4 / DT):
		demo._process(DT)
	var m: Node2D = demo.mango.skill
	var before: Array = m.tiles()
	var cam: Node2D = demo.get_node("Camera")
	cam.position.x += 120.0
	await process_frame
	var after: Array = m.tiles()
	var same := before.size() > 0
	for i in mini(before.size(), after.size()):
		if absf(float(before[i][2]) - float(after[i][2])) > 0.5:
			same = false
	expect(same, "Mango's squad doesn't slide when the camera moves")

	if failures == 0:
		print("PASS summon_depth_check")
	else:
		print("FAIL summon_depth_check: %d" % failures)
	quit(1 if failures > 0 else 0)
