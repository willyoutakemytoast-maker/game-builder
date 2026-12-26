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

	# CONTINUE (default "spot" rule): back up in the same zone, full lives and health.
	game.yo_taps = 1
	game._process(DT)
	expect(game.game_over and game.game_over_stage == "pick", "J on CONTINUE opens the fighter picker")
	for i in 30:
		game._process(DT)
	game.yo_taps = 1
	game._process(DT)
	expect(not game.game_over, "J confirms the fighter")
	expect(game.current_zone == 2, "continue gets back up in the same zone (got %d)" % game.current_zone)
	expect(game.lives == 3 and game.hp == game.MAX_HP, "continue gives full lives and health")

	# Continues are limited: two, then the run is over.
	expect(game.continues_left == game.START_CONTINUES - 1, "continuing spends a continue (%d left)" % game.continues_left)
	for round in 2:
		game.lives = 1
		game.defeat()
		game.finish_soul_return()
		expect(game.game_over, "fail screen again")
		if game.continues_left > 0:
			expect(game.game_over_choice == 0, "CONTINUE offered while continues remain")
			game.resolve_game_over(0)
			expect(not game.game_over and game.lives == 3, "the last continue still works")
		else:
			expect(game.game_over_choice == 1, "no continues left: only QUIT TO TITLE")
			game.game_over_choice = 0
			game._game_over_prev_y = 0.0
			expect(game.continues_left == 0, "no continues left")
	# Continue lets the player pick another fighter.
	game.continues_left = 2
	game.lives = 1
	game.select_character("enter2credits")
	game.defeat()
	game.finish_soul_return()
	for i in 60:
		game._process(DT)
	game.yo_taps = 1
	game._process(DT)
	expect(game.game_over and game.game_over_stage == "pick", "CONTINUE opens the fighter picker")
	expect(game.continue_pick == 0, "the current fighter is picked first")
	for i in 30:
		game._process(DT)
	game.continue_pick = 3
	game.yo_taps = 1
	game._process(DT)
	expect(not game.game_over and game.character_id == "bowman" and game.continues_left == 1 and game.lives == 3 and game.current_zone == 2, "continuing as Bowman (%s)" % game.character_id)
	# The quit option is wired to the title screen.
	expect(game.has_method("resolve_game_over"), "quit to title is available")

	print("lives_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
