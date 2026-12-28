extends SceneTree
# Level 6 zone 1 (the Boneyard) uses the redrawn full-width backdrop and its own
# moving layers (lava flow, volcano flow, eruption, dragons, embers), pinned to
# spots on the backdrop. The other two zones keep the parallax sky.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("boneyard_v2_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var bd: Texture2D = load("res://Level6/zone1/backdrop.png")
	expect(bd.get_width() == 2560 and bd.get_height() == 496, "Boneyard backdrop is 2560x496")
	var sizes := {"lava_flow": Vector2i(2440, 1180), "volcano_flow": Vector2i(1672, 730), "eruption": Vector2i(912, 950),
		"dragon": Vector2i(640, 288), "embers": Vector2i(768, 240)}
	for id in sizes:
		var t: Texture2D = load("res://Level6/zone1/motion/%s.png" % id)
		expect(t != null and Vector2i(t.get_width(), t.get_height()) == sizes[id], "%s atlas is %s" % [id, str(sizes[id])])
	var Sky := load("res://Level6/inferno_sky.gd")
	for layer in Sky.BONEYARD_LOOPS:
		var t: Texture2D = load("res://Level6/zone1/motion/%s.png" % layer[0])
		expect(t.get_width() == layer[2].x * 4 and t.get_height() == layer[2].y * 5, "%s frames are %s in a 4x5 grid" % [layer[0], str(layer[2])])
		expect(layer[1].x + layer[2].x <= 2560, "%s stays on the backdrop" % layer[0])
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.debug_goto(6, 1)
	for i in 30:
		await process_frame
	print("boneyard_v2_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
