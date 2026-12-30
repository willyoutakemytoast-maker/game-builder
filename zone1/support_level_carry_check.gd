extends SceneTree
# Mark, Dec 30: the equipped support and its charges carry into the next
# level; support drops left on the ground do not (they still carry between zones).
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: " + label)
func _run() -> void:
	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.load_zone(3)
	game.collect_support_drop(game.spawn_support_drop(game.feet, game.nodoka))
	game.grant_support_charge(game.nodoka)
	expect(game.support_charge_count(game.nodoka) == 2, "holding Nodoka x2 before the level ends")
	game.spawn_support_drop(Vector2(game.feet.x + 400.0, game.feet.y), game.cora)
	game.start_level(2)
	expect(game.current_level == 2 and game.current_zone == 1, "on to level 2 zone 1")
	expect(game.equipped_support == game.nodoka, "still holding Nodoka in the next level")
	expect(game.support_charge_count(game.nodoka) == 2, "Nodoka keeps both charges (%d)" % game.support_charge_count(game.nodoka))
	var left := 0
	for d in game.support_drops:
		if is_instance_valid(d):
			left += 1
	expect(left == 0, "drops left on the ground stay behind (%d carried)" % left)
	# No stacking: the same support with charges left stays on the ground.
	var dup = game.spawn_support_drop(game.feet, game.nodoka)
	game.collect_support_drop(dup)
	expect(game.support_charge_count(game.nodoka) == 2 and game.support_drops.has(dup), "the same support doesn't stack; the duplicate stays")
	print("SUPPORT_LEVEL_CARRY_OK" if failures == 0 else "SUPPORT_LEVEL_CARRY_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
