extends SceneTree
# Specials and supports work on an empty screen: no enemies needed.
# A charge spent with nobody around is the player's call — the game doesn't stop it.

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("nofoes_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	game.enemies.clear()
	game.corpses.clear()


# Step the game by hand, plus every scripted node the engine would process
# itself (some support kits run their own _process).
func _run_for(seconds: float) -> void:
	for i in int(seconds / DT):
		game._process(DT)
		var stack: Array = game.get_children()
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if is_instance_valid(n) and n.is_inside_tree():
				if n.get_script() != null and n.is_processing() and n.has_method("_process"):
					n._process(DT)
				stack.append_array(n.get_children())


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
		game.feet = Vector2(260.0, 447.0)
		game.refresh()
		game.bonk_charges = 2
		_run_for(0.3)
		expect(game.enemies.is_empty(), hero + ": screen is empty")
		expect(game.bonk_ready, hero + ": special is ready with no enemies")
		game.fight(DT, false, true)
		game.fight(DT, false, false)
		expect(game.bonk_charges == 1, hero + ": special spent a charge with no enemies (charges %d)" % game.bonk_charges)
		_run_for(9.5)
		expect(not game.is_mags_bonk_rain_active() and not game.is_comet_beast_active() and not game.is_bowman_holy_light_active() and not game.is_eva_null_rift_active() and not game.is_kyubi_legion_active() and game.special_wind <= 0.0, hero + ": special finished on an empty screen")

	game.select_character("enter2credits")
	game.feet = Vector2(260.0, 447.0)
	game.refresh()
	var roster: Array = game.support_roster()
	for i in roster.size():
		_clear()
		var who = roster[i]
		game.debug_give_support(i)
		var name: String = game.support_name(who) if game.has_method("support_name") else str(i)
		expect(who.can_activate(), name + ": can activate with no enemies")
		var before: int = game.support_charge_count(who)
		var ok: bool = game.activate_support()
		expect(ok, name + ": activation accepted with no enemies")
		var seen_active := false
		for f in int(12.0 / DT):
			# Raelin's stomp can launch the hero; keep them parked away from wave triggers.
			game.feet = Vector2(260.0, 447.0)
			game.hp = game.MAX_HP
			_run_for(DT)
			if who.has_method("is_active") and who.is_active():
				seen_active = true
		if who.has_method("is_active"):
			expect(seen_active, name + ": the support actually appeared and cast")
		expect(game.enemies.is_empty(), name + ": screen stayed empty")
		expect(game.support_charge_count(who) < before, name + ": charge was spent (%d -> %d)" % [before, game.support_charge_count(who)])
		expect(not (who.has_method("is_active") and who.is_active()) and not game.is_support_tossing(), name + ": cast finished on an empty screen")

	print("nofoes_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
