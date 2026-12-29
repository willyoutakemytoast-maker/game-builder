extends SceneTree
# Levels 2, 6 and 7 each have four breakable props per zone (Kane's art), all
# before x 1600. Breaking one heals 2, heals 3 or drops a support, by kind.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("props267_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for lv in [2, 6, 7]:
		for z in [1, 2, 3]:
			g.debug_goto(lv, z)
			for i in 3:
				await process_frame
			var props: Array = g.zone2_props
			expect(props.size() == 4, "Level %d zone %d has 4 props (%d)" % [lv, z, props.size()])
			for p in props:
				expect(p.position.x < 1600.0, "Level %d zone %d prop at x %d is clear of the zone end" % [lv, z, int(p.position.x)])
	g.debug_goto(6, 3)
	for i in 3:
		await process_frame
	g.hp = 1
	g._on_zone2_prop_broken(g.zone2_props[1], "bone_pile", Vector2(800, 450))
	expect(g.hp == 3, "a bone pile heals 2 (hp %d)" % g.hp)
	g._on_zone2_prop_broken(g.zone2_props[0], "obsidian_shard", Vector2(800, 450))
	expect(g.hp == 6, "an obsidian shard heals 3 (hp %d)" % g.hp)
	var before: int = g.support_drops.size()
	g._on_zone2_prop_broken(g.zone2_props[2], "soul_lantern", Vector2(800, 450))
	expect(g.support_drops.size() == before + 1, "a soul lantern drops a support")
	print("props267_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
