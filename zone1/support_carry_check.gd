extends SceneTree
# Supports earned in one zone carry into the next: the held support keeps its
# charges, and drops still on the ground are waiting at the next zone's start.
# A fresh level start resets.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("support_carry_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)

	for step in [[1, 2], [2, 3]]:
		game.load_zone(step[0])
		# The player holds Nodoka with 2 charges; a mini-boss drop (Cora) and a
		# second drop (Bones) are still lying on the street.
		game.collect_support_drop(game.spawn_support_drop(game.feet, game.nodoka))
		game.grant_support_charge(game.nodoka)
		expect(game.equipped_support == game.nodoka and game.support_charge_count(game.nodoka) == 2, "zone %d: holding Nodoka x2" % step[0])
		game.spawn_support_drop(Vector2(game.feet.x + 400.0, game.feet.y), game.cora)
		game.spawn_support_drop(Vector2(game.feet.x + 500.0, game.feet.y), game.bones)

		game.load_zone(step[1], true)
		var tag := "zone %d -> %d" % step
		expect(game.current_zone == step[1], tag + ": moved on")
		expect(game.equipped_support == game.nodoka, tag + ": still holding Nodoka")
		expect(game.support_charge_count(game.nodoka) == 2, tag + ": Nodoka keeps both charges (%d)" % game.support_charge_count(game.nodoka))
		var whos: Array = []
		for d in game.support_drops:
			if is_instance_valid(d):
				whos.append(d.get_meta("support"))
				var ahead: float = d.get_meta("ground").x - game.feet.x
				expect(ahead > 0.0 and ahead < 300.0, tag + ": a carried drop waits just ahead of the start (%.0f px)" % ahead)
		expect(whos.has(game.cora) and whos.has(game.bones) and whos.size() == 2, tag + ": both ground drops came along (%d)" % whos.size())
		# Walking onto one picks it up as normal (swaps the held support).
		var cora_drop: Sprite2D = null
		for d in game.support_drops:
			if is_instance_valid(d) and d.get_meta("support") == game.cora:
				cora_drop = d
		game.feet = cora_drop.get_meta("ground")
		game.step_support_drops(1.0 / 60.0)
		expect(game.equipped_support == game.cora, tag + ": a carried drop can be picked up")

	# A fresh level start doesn't carry anything.
	game.load_zone(1)
	expect(game.support_drops.is_empty(), "fresh start: no drops carried")
	expect(game.support_charge_count(game.cora) == 0, "fresh start: charges reset")

	print("SUPPORT_CARRY_OK" if failures == 0 else "SUPPORT_CARRY_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
