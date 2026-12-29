extends SceneTree
# Every hero has Kane's dazed loop (Snap's camera flash) and pulled stumble
# (Feedback's cable, the Collector's hook), and play_hit shows them.

var failures := 0
const HEROES := ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("hero_moves_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for h in HEROES:
		g.character_id = h
		var r = g.hero_react
		expect(r.has_clip(&"dazed") and r.has_clip(&"pulled"), "%s has dazed and pulled clips" % h)
		for c in ["dazed", "pulled"]:
			expect(r.play_hit(c, g.feet.x + 50.0), "%s plays %s" % [h, c])
			await process_frame
			expect(r.animation == StringName(c), "%s shows its %s strip (%s)" % [h, c, r.animation])
	var total := 0.0
	for tile in g.hero_react.TIMELINES["dazed"]["tiles"]:
		total += float(tile[1])
	expect(absf(total - g.FLASH_STUN) < 0.01, "the dazed loop lasts the flash stun (%.2f s)" % total)
	print("hero_moves_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
