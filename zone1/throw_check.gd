extends SceneTree
# Record visible poses and damage, not private timer state.
var game
var failures := 0
const DT := 1.0 / 60.0
const ATLAS := "res://SilverCombo/Combo.png"

func _initialize() -> void:
	# These checks cover the old instant BONK; bonk_volley_check covers the barrage.
	load("res://fx/bonk_volley.gd").test_on = false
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

func setup_foe(side: int) -> Sprite2D:
	game.reset_wave()
	game.feet = Vector2(250, 384)
	var arrow := KEY_RIGHT if side == 1 else KEY_LEFT
	key(arrow, true)
	game._process(DT)
	key(arrow, false)
	game.add_thug(game.feet.x + side * 60, 0, 6, true)
	return game.enemies[0]

func silver_frame() -> int:
	return game.hero.frame + 1 if game.hero.texture.resource_path == ATLAS else 0

func chain(side: int, fps: int, taps: bool) -> void:
	var enemy := setup_foe(side)
	var poses := []
	var contacts := []
	var life := 6
	var planted: Vector2 = game.actor.position
	var grounded := true
	var attack := KEY_SPACE if taps else KEY_J
	if not taps:
		key(attack, true)
	for tick in range(2 * fps):
		if taps and tick in [0, 6, 12]:
			# Complete press/release between game updates.
			key(attack, true)
			key(attack, false)
		game._process(1.0 / fps)
		var pose := silver_frame()
		if pose > 0:
			if poses.is_empty() or poses.back() != pose:
				poses.append(pose)
			var offset := Vector2(80 * side, -84)
			grounded = grounded and game.actor.position == planted and game.hero.position == offset and game.hero.flip_h == (side < 0)
		if enemy.get_meta("life") != life:
			life = enemy.get_meta("life")
			contacts.append([pose, life])
		if pose == 24 and not taps:
			key(attack, false)
	key(attack, false)
	print("side=", side, " fps=", fps, " taps=", taps, " poses=", poses.size(), " contacts=", contacts)
	if taps:
		expect(poses == range(1, 25), "three presses: 24 Silver poses in order")
		expect(contacts == [[6,5], [13,4], [21,3]], "one real hit at each contact")
	else:
		# Holding the button is one press: only the first hit of the combo.
		expect(poses == range(1, 9), "holding attack plays only the first hit (poses %s)" % [poses])
		expect(contacts == [[6,5]], "holding attack lands one hit")
	expect(grounded, "both facings pivot on the same feet")
	expect(game.bonk_charges == 3 and silver_frame() == 0 and game.hero.frame == 0, "unlimited standard attack, then guard")

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func play(ticks: int) -> void:
	for _i in ticks:
		game._process(DT)

func boundaries() -> void:
	var foe := setup_foe(1)
	tap(KEY_J)
	play(35)
	expect(silver_frame() == 0 and foe.get_meta("life") == 5, "single tap returns to guard after frame 8")
	tap(KEY_SPACE)
	play(1)
	expect(silver_frame() == 9, "late follow-up inside the link window starts slash")
	play(44)
	expect(silver_frame() == 0 and foe.get_meta("life") == 4, "two taps end after slash")
	tap(KEY_J)
	play(1)
	expect(silver_frame() == 1, "expired chain starts at throw")
	tap(KEY_J)
	tap(KEY_J)
	play(9)
	tap(KEY_R)
	play(1)
	expect(game.feet == Vector2(152,397) and game.hero.frame == 0 and silver_frame() == 0, "R cancels the chain")
	play(38)
	expect(silver_frame() == 0, "reset discards queued presses")

func special_priority() -> void:
	var foe := setup_foe(1)
	for _i in 3:
		tap(KEY_SPACE)
	play(6)
	key(KEY_K, true)
	play(1)
	expect(game.hero.texture.resource_path.ends_with("panda_bonk.png") and game.hero.frame == 0, "K cuts directly to BONK")
	play(65)
	key(KEY_K, false)
	expect(foe.get_meta("life") == 4 and game.bonk_charges == 2, "held K bursts once, no ghost combo damage")
	expect(game.hero.texture == game.THROW_SHEET and game.hero.position == Vector2(0,-52), "BONK restores guard pivot")
	tap(KEY_J)
	play(1)
	expect(silver_frame() == 1, "fresh throw after BONK")

func sweep() -> void:
	game.reset_wave()
	game.feet = Vector2(240, 447)
	game.hero.flip_h = false
	for gap in [Vector2(60,0), Vector2(100,38), Vector2(90,64), Vector2(-70,0), Vector2(280,0)]:
		game.add_thug(240 + gap.x, 1, 6, true)
		var e = game.enemies.back()
		e.position.y += gap.y
		e.walk_speed = 0.0
	var hits := [[], [], [], [], []]
	var pushes := []
	for tick in 96:
		var x: float = game.enemies[0].position.x
		key(KEY_J, true)   # mash: each hit needs its own press
		key(KEY_J, false)
		game._process(DT)
		for i in hits.size():
			if game.enemies[i].get_meta("life") < 6 - hits[i].size():
				hits[i].append(silver_frame())
				if i == 0:
					pushes.append(game.enemies[0].position.x - x)
	expect(hits == [[6,13,21], [13], [], [], []], "slash hits two, not behind or in another lane: %s" % [hits])
	expect(pushes.size() == 3 and pushes[2] > pushes[1] and pushes[2] > pushes[0], "strongest push at impact")
	print("sweep hits=", hits, " pushes=", pushes)

func recovery() -> void:
	game.reset_wave()
	game.feet = Vector2(240, 384)
	game.hero.flip_h = false
	game.hp = 1
	game.add_thug(184, 0, 6, true)
	play(12)
	expect(game.hp == 1, "no damage before the fist extends")
	for _i in 3:
		tap(KEY_J)
	play(8)
	expect(game.hp == 6 and silver_frame() == 0 and game.enemies.size() == 1 and game.feet == Vector2(240,384), "defeat cancels attack without clearing fight")
	play(45)
	expect(silver_frame() == 0, "no queued attacks after defeat")

func repeat_chain() -> void:
	game.reset_wave()
	game.feet = Vector2(200, 384)
	var all_poses: Array = []
	for _tick in 192:
		key(KEY_J, true)   # mash: each hit needs its own press
		key(KEY_J, false)
		play(1)
		if all_poses.is_empty() or all_poses.back() != silver_frame():
			all_poses.append(silver_frame())
	# Mashing loops the combo: slam to straight throw, again and again.
	expect(all_poses.size() >= 48 and all_poses.slice(0, 48) == range(1,25) + range(1,25), "mashing loops from slam to straight throw")
	for i in range(48, all_poses.size()):
		expect(all_poses[i] == i - 48 + 1, "third loop restarts in order")

# Measure one full 24-pose combo and the contact frames from the visible poses.
func combo_speed(fps: int) -> void:
	game.reset_wave()
	game.feet = Vector2(200, 384)
	game.hero.flip_h = false
	var dt := 1.0 / fps
	var elapsed := 0.0
	var stage_at := {}
	var poses := []
	var contacts := []
	var started := false
	for _tick in range(3 * fps):
		# Mash J (each hit needs its own press now).
		key(KEY_J, true)
		key(KEY_J, false)
		game._process(dt)
		var pose := silver_frame()
		if not started:
			if pose == 0:
				continue
			started = true
			elapsed = 0.0
		if pose > 0 and (poses.is_empty() or poses.back() != pose):
			poses.append(pose)
		if poses.size() > 1 and pose == 1 and poses[-2] == 24:
			poses.pop_back()
			break
		if pose in [6, 13, 21] and not stage_at.has(pose):
			stage_at[pose] = elapsed
		elapsed += dt
	key(KEY_J, false)
	game._process(dt)
	var total := elapsed
	# Authored durations at speed 15, before COMBO_SPEED.
	var durations := [1.0,1.4,1.0,0.7,0.65,1.8,0.85,0.9,1.1,0.7,0.7,0.7,1.4,0.7,0.8,0.8,1.1,1.7,0.85,0.55,0.65,1.7,1.0,1.2]
	var base := 0.0
	for d in durations:
		base += d / 15.0
	var expected: float = base / game.silver.COMBO_SPEED
	print("combo fps=", fps, " duration=", snappedf(total, 0.001), " expected=", snappedf(expected, 0.001), " old=", snappedf(base, 0.001), " poses=", poses.size(), " contact times=", stage_at)
	expect(poses == range(1, 25), "all 24 poses at %d fps" % fps)
	expect(absf(total - expected) <= 1.5 / fps, "full combo lasts authored time / 1.10 at %d fps" % fps)
	expect(absf(total / base - 1.0 / 1.10) < 0.02, "combo duration is ~9.09%% shorter at %d fps" % fps)

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	for fps in [30,60,120]:
		chain(1, fps, false)
		chain(-1, fps, true)
	for fps in [30, 60, 120]:
		combo_speed(fps)
	boundaries()
	special_priority()
	sweep()
	recovery()
	repeat_chain()
	print("THROW_OK" if not failures else "THROW_FAIL")
	quit(0 if not failures else 1)
