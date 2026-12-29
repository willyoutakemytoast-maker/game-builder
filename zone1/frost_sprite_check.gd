extends SceneTree
# Mark (Dec 29): every enemy with a freeze sheet shows Kane's ice-on-legs
# frost sprite (fx/status/frost/<enemy>_frost.png) instead of the ice block.

var failures := 0


func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("frost_sprite_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var ids: Array = []
	for f in DirAccess.get_files_at("res://fx/status/frost"):
		if f.ends_with("_frost.png"):
			ids.append(f.trim_suffix("_frost.png"))
	expect(ids.size() == 46, "46 frost sprites installed (%d)" % ids.size())
	for id in ids:
		var e = g.spawn_thug(Vector2(500, 450), 1, 30, false, "right", id)
		await process_frame
		var tex: Texture2D = null
		if e.get("crab") == true:
			tex = e.crab_sheets.get("freeze")
		else:
			tex = e.freeze_sheet
		expect(tex != null and tex.resource_path.ends_with("fx/status/frost/%s_frost.png" % id), "%s freezes with Kane's frost sprite (%s)" % [id, tex.resource_path if tex else "none"])
		e.queue_free()
		g.enemies.erase(e)
	print("frost_sprite_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
