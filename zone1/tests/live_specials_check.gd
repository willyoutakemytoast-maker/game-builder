extends SceneTree
# Live demo.tscn playthrough: Bowman, E-Va, Mags and Dark Kyubi walk into Wave 1,
# press K to cast their special, and let enemies take every tick, die and recover.
# Run: godot --headless --path zone1 -s live_specials_check.gd
# Then confirm the output has no "SCRIPT ERROR" / "ERROR:" lines (Godot still exits 0 on them).
const Characters := preload("res://characters.gd")

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _tap_k() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	ev.keycode = KEY_K
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_K
	up.keycode = KEY_K
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)

func _run() -> void:
	var chars := [Characters.BOWMAN_ID, Characters.EVA_ID, Characters.MAGS_NOCTIS_ID, Characters.DARK_KYUBI_ID] if "DARK_KYUBI_ID" in Characters else [Characters.BOWMAN_ID, Characters.EVA_ID, Characters.MAGS_NOCTIS_ID]
	for cid in chars:
		var game = load("res://demo.tscn").instantiate()
		root.add_child(game)
		await _frames(5)
		print("LIVE select ", cid, " -> ", game.select_character(cid))
		# walk right to trigger wave 1
		Input.action_press("ui_right")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_D
		ev.keycode = KEY_D
		ev.pressed = true
		Input.parse_input_event(ev)
		var t := 0
		while not game.wave_active and t < 1200:
			await _frames(1)
			t += 1
		var up := InputEventKey.new()
		up.physical_keycode = KEY_D
		up.keycode = KEY_D
		up.pressed = false
		Input.parse_input_event(up)
		Input.action_release("ui_right")
		print("LIVE wave_active=", game.wave_active, " feet=", game.feet, " enemies=", game.enemies.size())
		t = 0
		while t < 900:
			var any_entered := false
			for e in game.enemies:
				if e.get_meta("entered", false):
					any_entered = true
			if any_entered:
				break
			await _frames(1)
			t += 1
		await _frames(60)
		print("LIVE before cast enemies=", game.enemies.size(), " charges=", game.bonk_charges)
		for round_i in 3:
			game.bonk_charges = 3
			await _tap_k()
			for f in 300:
				await _frames(1)
				if f % 30 == 0:
					print("LIVE ", cid, " round ", round_i, " f=", f, " enemies=", game.enemies.size(), " corpses=", game.corpses.size(), " hp=", game.enemies.map(func(e): return e.get_meta("life")))
			if game.enemies.is_empty():
				print("LIVE ", cid, " wave cleared")
		print("LIVE done ", cid)
		game.queue_free()
		await _frames(3)
	print("LIVE_SPECIALS_CHECK DONE")
	quit()
