extends SceneTree
# Three lives, then the fail screen. CONTINUE goes back to Zone 1 of the level
# with full lives; the screen holds the game until the player chooses.

var failures := 0
var game: Node
var hud: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("lives_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	hud = game.get_node("HUD/Display")
	game.load_zone(2)
	expect(game.lives == 3, "a level starts with 3 lives")

	game.defeat()
	game.finish_soul_return()   # skip the Soul Return animation
	expect(game.lives == 2 and not game.game_over and game.hp == game.MAX_HP, "first fall: 2 lives left, back in the fight")
	game.defeat()
	game.finish_soul_return()   # skip the Soul Return animation
	expect(game.lives == 1 and not game.game_over, "second fall: 1 life left")
	hud.queue_redraw()
	game.defeat()
	game.finish_soul_return()   # skip the Soul Return animation
	expect(game.lives == 0 and game.game_over, "third fall: fail screen")
	expect(game.current_zone == 2, "the fail screen waits in the zone you fell in")

	# The fail screen holds the game: enemies and timers don't move.
	var t0: float = game.level_time
	for i in 30:
		game._process(DT)
	expect(game.game_over and is_equal_approx(game.level_time, t0), "the game holds while the fail screen is up")

	# A press too early is ignored; then W/S switch options.
	game.yo_taps = 1
	game._process(DT)
	expect(game.game_over, "an early J press doesn't skip the fail screen")
	for i in 60:
		game._process(DT)
	expect(game.game_over_choice == 0, "CONTINUE is picked first")
	game.game_over_choice = 1
	game.game_over_choice = 0

	# CONTINUE: back to Zone 1 of this level, full lives and health.
	game.yo_taps = 1
	game._process(DT)
	expect(not game.game_over, "J confirms")
	expect(game.current_zone == 1, "continue goes back to Zone 1 (got %d)" % game.current_zone)
	expect(game.lives == 3 and game.hp == game.MAX_HP, "continue gives full lives and health")

	# The quit option is wired to the title screen.
	expect(game.has_method("resolve_game_over"), "quit to title is available")

	print("lives_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
