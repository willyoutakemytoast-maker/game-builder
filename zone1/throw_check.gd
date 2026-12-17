extends SceneTree
# Exercise the real Zone 1 sprite, controls and damage logic at fixed steps.
const DT := 1.0 / 60.0
var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var hero: Sprite2D = game.hero
	expect(hero.hframes * hero.vframes == 12, "twelve authored throw poses")
	if failures:
		quit(1)
		return
	expect(hero.frame == 0, "ready pose")
	for part in game.actor.get_children():
		expect(not (part is Line2D), "no procedural string over painted cord")
	for side in [1, -1]:
		game.reset_wave()
		game.feet = Vector2(235, 384)
		var move_key := KEY_RIGHT if side == 1 else KEY_LEFT
		var hit_key := KEY_J if side == 1 else KEY_SPACE
		key(move_key, true)
		game._process(DT)
		key(move_key, false)
		game.add_thug(game.feet.x + 60 * side, 0, 6, true)
		var foe: Sprite2D = game.enemies[0]
		var poses := []
		var start: Vector2 = game.actor.position
		var origin := hero.position
		key(hit_key, true)
		for i in 18:
			game._process(DT)
			if i == 0:
				key(hit_key, false)
			if poses.is_empty() or poses.back() != hero.frame:
				poses.append(hero.frame)
			expect(hero.flip_h == (side < 0), "facing matches movement")
			expect(game.actor.position == start and hero.position == origin, "no extra sprite lunge or foot slide")
			expect(foe.get_meta("life") == 5, "one contact per throw with original timing")
		expect(poses == range(12), "all 12 frames play in order")
		print("side=",side," frames=",poses," enemy_hp=",foe.get_meta("life"))
		game._process(DT)
		expect(hero.frame == 0, "single tap recovers to ready")
	game.reset_wave()
	var peaks := 0
	var previous := -1
	for i in 54:
		game.fight(DT,true)
		if hero.frame == 6 and previous != 6:
			peaks += 1
		previous = hero.frame
	expect(peaks == 3, "repeat attack cadence")
	game.reset_wave()
	expect(hero.frame == 0, "reset clears throw")
	game.fight(DT,true)
	game.fight(0.12,false)
	expect(hero.frame == 6, "peak at 120 ms")
	key(KEY_R,true)
	game._process(DT)
	key(KEY_R,false)
	expect(hero.frame == 0 and game.cooldown <= 0, "R interrupts throw")
	game.hp = 1
	game.feet = Vector2(240,384)
	game.add_thug(184,0,6,true)
	# The foe behind us winds up before hitting mid-throw.
	for _i in 12:
		game.fight(DT, false)
	expect(game.hp == 1, "no damage before the fist extends")
	game.fight(DT,true)
	for _i in 8:
		game.fight(DT, false)
	expect(game.hp == 6 and hero.frame == 0 and game.enemies.size() == 1 and game.feet == Vector2(240, 384), "defeat refills health without clearing the fight")
	print("THROW_OK" if not failures else "THROW_FAIL")
	quit(0 if not failures else 1)
