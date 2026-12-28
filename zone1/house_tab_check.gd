extends SceneTree
# Close the House Tab (Mark approved 2026-12-28): the level-clear screen is a
# nightclub receipt with the hero and the numbers the game already keeps, and
# Kane's PAID IN BONKS stamp slams into the footer. Same press to go on.

var failures := 0


func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("house_tab_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var hud = g.get_node("HUD/CombatHud") if g.has_node("HUD/CombatHud") else null
	if hud == null:
		for n in g.find_children("*", "Control", true, false):
			if n.has_method("house_tab_rows"):
				hud = n
				break
	expect(hud != null, "the HUD has the house tab")
	if hud == null:
		quit(1)
		return
	expect(hud.RECEIPT.get_width() == 360 and hud.RECEIPT.get_height() == 420, "Kane's receipt is 360x420")
	for path in hud.ROW_ICONS:
		expect(ResourceLoader.exists(path) and load(path).get_width() == 42, "row icon %s is in (42x42)" % path)
	expect(hud.PAID_STAMP.get_width() == 1000 and hud.PAID_STAMP.get_height() == 90, "the stamp is 5 frames of 200x90")

	g.debug_goto(2, 1)
	await process_frame
	g.level_time = 125.0
	g.level_falls = 1
	g.level_kos = 17
	var before: int = g.level_props
	# Breaking a prop runs up the tab.
	for p in g.zone2_props:
		if is_instance_valid(p) and p.intact:
			p.hp = 1
			p.take_hit(p.position.x - 10.0)
			break
	expect(g.level_props == before + 1, "a broken prop is counted (%d -> %d)" % [before, g.level_props])
	var rows: Array = hud.house_tab_rows()
	expect(rows.size() == 3 and rows[0][1] == "2:05" and rows[1][1] == "1" and rows[2][1] == str(g.level_props), "rows show time, falls and props (%s)" % [rows])
	g.bonus_result = "won"
	expect(str(hud.house_tab_rows()[2][1]).ends_with("WON +1 LIFE"), "a won bonus round shows on the tab")
	g.bonus_result = ""

	# Stamp: nothing, then the slam, then it holds on the last frame.
	expect(hud.house_tab_stamp_frame(0.2) == -1, "no stamp at first")
	expect(hud.house_tab_stamp_frame(hud.STAMP_FROM + 0.01) == 0, "the stamp starts")
	expect(hud.house_tab_stamp_frame(hud.STAMP_FROM + 0.25) == 2, "it hits on frame 3")
	expect(hud.house_tab_stamp_frame(5.0) == 4, "and holds on the last frame")

	# A new level starts a new tab.
	g.debug_goto(3, 1)
	await process_frame
	expect(g.level_props == 0, "the tab resets for the next level")

	print("house_tab_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
