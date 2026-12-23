extends SceneTree
# An enemy hit breaks the hero's combo, for every hero: the chain stops at
# once and a short flinch eats attack presses before the hero can swing again.

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("combo_break_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	game.enemies.clear()
	game.corpses.clear()


func _run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.load_zone(1)
	await process_frame

	for hero in ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]:
		_clear()
		game.select_character(hero)
		game.feet = Vector2(300.0, 447.0)
		game.hero.flip_h = false
		game.refresh()
		game.hp = game.MAX_HP
		game.hurt = 0.0
		game.hit_flinch = 0.0
		game.wave_active = false
		# Start a combo.
		game.fight(DT, true)
		for i in 3:
			game.fight(DT, false)
		expect(game.player_attacking(), hero + ": combo started")
		# A thug lands a hit mid-combo.
		var dx := 40.0
		var e: Sprite2D = game.spawn_thug(game.feet + Vector2(dx, 0.0), 1, 40, false, "right", "standard")
		e.set_meta("entered", true)
		var hp0: int = game.hp
		var hit := false
		for i in 240:
			e.next_attack = 0.0
			game.fight(DT, false)
			if game.hp < hp0:
				hit = true
				break
		expect(hit, hero + ": the thug's hit landed")
		expect(not game.player_attacking(), hero + ": the hit broke the combo")
		expect(game.hit_flinch > 0.0, hero + ": the hero flinches")
		e.queue_free()
		game.enemies.erase(e)
		# Attack pressed during the flinch does nothing.
		game.fight(DT, true)
		expect(not game.player_attacking(), hero + ": can't swing during the flinch")
		for i in int(game.HIT_FLINCH / DT) + 2:
			game.fight(DT, false)
		game.hurt = 0.0
		game.fight(DT, true)
		game.fight(DT, false)
		expect(game.player_attacking(), hero + ": swings again after the flinch")

	print("combo_break_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
