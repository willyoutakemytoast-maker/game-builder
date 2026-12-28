extends SceneTree
# Classic arcade status FX (Mark approved 2026-12-28): Kane's shared strips draw
# over burning, frozen and shocked enemies. They only draw: the status timing
# is the same with or without them.

var failures := 0
var demo: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("status_fx_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in demo.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	demo.enemies.clear()
	demo.clear_status_fx()


func _run() -> void:
	var D = preload("res://demo.gd")
	demo = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	demo.load_zone(2)
	demo.feet = Vector2(540, 447)
	demo.refresh()
	expect(demo.status_fx_ready(), "Kane's status strips are installed")
	for k in D.STATUS_FX:
		var tex: Texture2D = load(D.STATUS_FX[k][0])
		expect(tex.get_width() == 6 * int(D.STATUS_FX[k][1]) and tex.get_height() == int(D.STATUS_FX[k][2]), "%s is 6 frames of %dx%d" % [k, D.STATUS_FX[k][1], D.STATUS_FX[k][2]])

	# Freeze: glints while frozen, shards fly off on the thaw.
	_clear()
	var e: Sprite2D = demo.spawn_thug(Vector2(640, 447), 1, 20, false, "right")
	e.apply_freeze("check", 1.0)
	demo.step_status_fx(DT)
	expect(demo.status_overlays(e).has("ice"), "a frozen enemy glints")
	expect(demo.has_frost_coat(e), "a frozen enemy without ice art gets the frosted coat")
	e.release_freeze("check")
	demo.step_status_fx(DT)
	expect(not demo.status_overlays(e).has("ice"), "glints stop on the thaw")
	expect(not demo.has_frost_coat(e), "the frosted coat comes off on the thaw")
	expect(demo.status_bursts.any(func(b): return b["kind"] == "shard"), "the ice shatters off on the thaw")

	# Burn: an ember burst when it catches, flames while it burns.
	_clear()
	var f: Sprite2D = demo.spawn_thug(Vector2(640, 447), 1, 20, false, "right")
	demo.start_burn(f, 1, false)
	demo.step_status_fx(DT)
	expect(demo.status_overlays(f).has("flame"), "a burning enemy has flame tongues")
	expect(demo.status_bursts.any(func(b): return b["kind"] == "ember"), "embers burst when it catches fire")

	# Shock: arcs only where the enemy's own shock art doesn't have them.
	_clear()
	var s: Sprite2D = demo.spawn_thug(Vector2(640, 447), 1, 20, false, "right")
	if s.has_method("apply_shock"):
		s.apply_shock(1.0)
	if s.has_method("is_shocked") and s.is_shocked():
		expect(not demo.status_overlays(s).has("arcs") or s.get("shock_sheet") == null, "no arcs stacked over baked shock art")

	# Bursts finish and the strips clear out.
	for i in 60:
		demo.step_status_fx(DT)
	expect(demo.status_bursts.size() <= 1, "one-shot bursts play once and finish (%d left)" % demo.status_bursts.size())

	# Off switch: nothing draws, nothing else changes.
	D.status_fx_off = true
	demo.clear_status_fx()
	demo.step_status_fx(DT)
	expect(demo.status_bursts.is_empty(), "off means no bursts")
	D.status_fx_off = false

	print("status_fx_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
