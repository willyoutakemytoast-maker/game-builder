extends SceneTree
# Bosses can't be held forever: if a freeze, rift, legion grab or shock is ever
# left stuck, the boss drops it after LOCK_LIMIT seconds and fights on.
# Also: the burn plays at BurnScript.FPS (faster than the original 12 fps).

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("boss_lock_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.load_zone(2)
	game.feet = Vector2(300, 447)
	game.refresh()
	game.spawn_breaker()
	var b = game.breaker
	expect(b != null, "Breaker spawned")
	# A stuck hold: a legion grab that never times out.
	b.legion_grab_sources["stuck"] = 999.0
	var held := 0.0
	for i in 60 * 6:
		b.legion_grab_sources["stuck"] = maxf(float(b.legion_grab_sources.get("stuck", 0.0)), 0.0) if b.legion_grab_sources.has("stuck") else 0.0
		b.boss_step(DT, game.feet, Vector2(0, 2000))
		if b.is_locked():
			held += DT
		else:
			break
	expect(not b.is_locked(), "Breaker drops a stuck hold")
	expect(held <= b.LOCK_LIMIT + 0.1, "within %.1f s (held %.2f s)" % [b.LOCK_LIMIT, held])
	# Normal holds still work: a 1.5 s freeze lasts its full time.
	b.apply_freeze("test", 1.5)
	var froze := 0.0
	for i in 60 * 3:
		b.boss_step(DT, game.feet, Vector2(0, 2000))
		if not b.is_locked():
			break
		froze += DT
	expect(froze >= 1.4 and froze <= 1.6, "a normal 1.5 s freeze still holds 1.5 s (%.2f)" % froze)

	# Faster burn.
	var Burn = load("res://burn/burn.gd")
	expect(Burn.FPS > 12.0 and is_equal_approx(game.BURN_TIME, 24.0 / Burn.FPS), "burn plays faster than 12 fps (%.1f s total)" % game.BURN_TIME)
	expect(game.BURN_AIR_TIME < 1.2, "burning enemies are in the air under 1.2 s (%.2f)" % game.BURN_AIR_TIME)

	print("boss_lock_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
