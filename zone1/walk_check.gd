extends SceneTree
# Walk sheet while moving. Throw sheet while attacking or standing.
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

func walking() -> bool:
	return game.hero.hframes == 4 and game.hero.vframes == 2

func changes_until(count: int) -> Array:
	var seen: Array = []
	for _i in 160:
		game._process(DT)
		if seen.is_empty() or seen.back() != game.hero.frame:
			seen.append(game.hero.frame)
		if seen.size() == count:
			return seen
	return seen

func movement_pace() -> void:
	# Half a second of input, clear of street edges and wave triggers.
	for fps in [30, 60, 120]:
		game.reset_wave()
		game.feet = Vector2(152, 397)
		game.add_thug(710, 1, 3, false)
		var foe: Sprite2D = game.enemies[0]
		var distance := 0.0
		var start: Vector2 = game.feet
		for code in [KEY_D, KEY_DOWN]:
			key(code, true)
			for _tick in range(fps >> 1):
				var before := foe.position
				game._process(1.0 / fps)
				distance += before.distance_to(foe.position)
			key(code, false)
		var moved: Vector2 = game.feet - start
		print("fps=", fps, " player px/s=", moved * 2.0, " thug px/s=", distance)
		expect(moved.distance_to(Vector2(110.5, 61.625)) < 0.05, "player pace on both axes")
		expect(absf(distance - 79.9) < 0.05, "thug pursuit pace")

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	expect(game.hero.hframes * game.hero.vframes == 12 and game.hero.frame == 0, "idle ready pose")
	key(KEY_RIGHT, true)
	var right := changes_until(9)
	expect(right == [0, 1, 2, 3, 4, 5, 6, 7, 0], "right cycle got %s" % [right])
	expect(walking() and not game.hero.flip_h, "right-facing walk sheet")
	key(KEY_RIGHT, false)
	game._process(DT)
	expect(game.hero.hframes * game.hero.vframes == 12 and game.hero.frame == 0 and not game.hero.flip_h, "stop returns to ready")
	key(KEY_LEFT, true)
	var left := changes_until(9)
	key(KEY_LEFT, false)
	expect(left == [0, 1, 2, 3, 4, 5, 6, 7, 0], "left cycle got %s" % [left])
	game._process(DT)
	expect(game.hero.flip_h, "standing still does not turn around")
	var facing: bool = game.hero.flip_h
	key(KEY_W, true)
	var climbed := false
	for _i in 30:
		var before: int = game.hero.frame
		game._process(DT)
		expect(walking() and game.hero.flip_h == facing, "vertical walk keeps facing")
		climbed = climbed or game.hero.frame != before
	key(KEY_W, false)
	expect(climbed, "vertical movement advances the walk")
	game.reset_wave()
	game.feet = Vector2(300, 384)
	game.hero.flip_h = false
	key(KEY_D, true)
	game._process(DT)
	game.add_thug(game.feet.x + 125.0, 0, 6, true)
	var foe: Sprite2D = game.enemies[0]
	var start: Vector2 = game.feet
	key(KEY_J, true)
	var thrown: Array = []
	for i in 34:
		game._process(DT)
		if i == 0:
			key(KEY_J, false)
		if thrown.is_empty() or thrown.back() != game.hero.frame:
			thrown.append(game.hero.frame)
		expect(not walking(), "throw replaces the walk")
		var pivot: Vector2 = game.hero.position + Vector2(-80, 84)
		expect(pivot == Vector2.ZERO and game.actor.position == game.feet.round(), "attack pivot stays at feet")
	expect(game.feet == start, "planted for the whole throw, got %s" % [game.feet])
	expect(thrown == range(8), "full throw while planted, got %s" % [thrown])
	expect(foe.get_meta("life") == 5, "one hit during the planted throw")
	expect(not game.hero.flip_h, "attack keeps the facing it started with")
	var resumed := false
	for _i in 4:
		game._process(DT)
		resumed = resumed or (walking() and game.feet.x > start.x and game.hero.position == Vector2(0, -52))
	expect(resumed, "walk resumes after the throw")
	key(KEY_D, false)
	key(KEY_A, true)
	game._process(DT)
	key(KEY_A, false)
	expect(game.hero.flip_h, "turns left before the special")
	var planted: Vector2 = game.feet
	key(KEY_D, true)
	key(KEY_K, true)
	for _i in 44:
		game._process(DT)
		expect(game.feet == planted and game.hero.flip_h, "BONK stays planted and facing")
	key(KEY_K, false)
	var moved := false
	for _i in 4:
		game._process(DT)
		moved = moved or (not game.hero.flip_h and game.feet.x > planted.x)
	expect(moved, "movement returns after BONK")
	key(KEY_D, false)
	movement_pace()
	print("WALK_OK" if not failures else "WALK_FAIL")
	quit(0 if not failures else 1)