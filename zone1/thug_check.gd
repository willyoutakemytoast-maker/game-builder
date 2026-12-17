extends SceneTree
# Enemy art, pursuit and timing checks, with the real combat scene.
const DT := 1.0 / 60.0
var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func spawn(x: float, lane: int, tough := false) -> Sprite2D:
	game.reset_wave()
	game.feet = Vector2(300, 510)
	game.refresh()
	game.add_thug(x, lane, 6 if tough else 3, tough)
	return game.enemies[0]

func pursuit() -> void:
	for side in [-1, 1]:
		var e := spawn(300 + side * 245, 0, side > 0)
		var frames := []
		var before := e.position
		for i in 90:
			game.fight(DT, false)
			if frames.is_empty() or frames.back() != e.frame:
				frames.append(e.frame)
		expect(e.texture.resource_path.ends_with("thug_walk.png"), "uses authored walk sheet")
		expect(e.hframes == 4 and e.vframes == 2 and frames.slice(0, 9) == [0,1,2,3,4,5,6,7,0], "eight walk poses loop in order")
		expect(e.flip_h == (side < 0), "faces player on approach")
		expect((e.position.x - before.x) * side < -40 and e.position.y > before.y + 30, "approaches on both axes")
		expect(is_equal_approx(e.scale.y, game.depth_scale(e.position.y)), "scales with actual depth")
		var bar: Rect2 = game.get_node("HUD/Display").enemy_bar(e)
		var clearance: float = e.position.y - e.scale.y * 98 - bar.end.y
		expect(clearance > 0 and clearance < 14, "HP bar just above a single cell, not whole atlas")
		before = e.position
		game.feet = Vector2(e.position.x + side * 200, 373)
		for i in 30:
			game.fight(DT, false)
		expect(e.flip_h == (side > 0) and e.position.y < before.y and (e.position.x - before.x) * side > 0, "turns and changes depth with player")
		print("walk side=", side, " frames=", frames, " turn=", before, " -> ", e.position)

func punches() -> void:
	for side in [-1, 1]:
		var e := spawn(300 + side * 56, 2, side < 0)
		var poses := []
		var impact := -1
		var start := e.position
		var hp_before: int = game.hp
		for i in 48:
			game.fight(DT, false)
			if e.texture.resource_path.ends_with("thug_punch.png") and (poses.is_empty() or poses.back() != e.frame):
				poses.append(e.frame)
			if game.hp != hp_before and impact < 0:
				impact = e.frame
		expect(poses.slice(0, 8) == range(8), "punch plays all eight poses")
		expect(impact == 4 and game.hp == hp_before - 1, "single hit on fifth pose, not contact")
		expect(e.flip_h == (side < 0) and e.position.distance_to(start) < 4.0, "planted punch on both sides")
		print("punch side=", side, " poses=", poses, " impact=", impact)
	for escape in [Vector2(0,-76), Vector2(110,0), Vector2(-125,0)]:
		var e := spawn(356, 2)
		for _i in 8:
			game.fight(DT, false)
		game.feet += escape
		for _i in 17:
			game.fight(DT, false)
		expect(game.hp == 6 and not e.flip_h, "committed punch can miss: %s" % escape)
		var old := e.position
		for _i in 30:
			game.fight(DT, false)
		expect(e.flip_h == (escape.x > 0), "faces the new position after a miss")
		if escape.x == 110:
			expect(e.position == old, "turns in place when player crosses into opposite punch range")
		else:
			expect(e.position.distance_to(game.feet) < old.distance_to(game.feet), "resumes pursuit after a miss")
	# Start the throw as the thug approaches; it must be winding up at contact.
	var tough := spawn(370, 2, true)
	game.hero.flip_h = false
	game.fight(DT, true)
	for _i in 18:
		game.fight(DT, false)
	expect(tough.punch_time >= 0.0 and tough.get_meta("life") == 6, "punch starts before the yo-yo arrives")
	game.fight(DT, false)
	expect(tough.punch_time < 0.0 and tough.stunned > 0.0, "throw cancels the pending punch")
	for _i in 20:
		game.fight(DT, false)
	expect(tough.get_meta("life") == 5 and game.hp == 6, "yo-yo interrupts the wind-up")
	expect(tough.modulate.is_equal_approx(Color(1.0, 0.55, 0.42)), "tough enemy retains tint after recovery")

func group_check() -> void:
	game.reset_wave()
	game.feet = Vector2(360, 397)
	game.refresh()
	for _i in 45:
		game.fight(DT, false)
	var phases := {}
	for e in game.enemies:
		phases[e.frame] = true
	expect(phases.size() > 1, "the wave should not march in lockstep")
	for _i in 420:
		game.fight(DT, false)
	var front: Sprite2D = game.enemies[0]
	var follower: Sprite2D = game.enemies[1]
	expect(follower.position.x - front.position.x > 40, "space behind the lead thug")
	var initial := follower.position
	game.hit_enemy(front, 3)
	for _i in 65:
		game.fight(DT, false)
	expect(follower.position.x < initial.x - 35 and absf(follower.position.y - game.feet.y) < 18, "next thug closes in when the lead drops")
	expect(game.behind_spawned and game.enemies.back().flip_h, "reinforcements face the player from behind")
	game.feet.y = 510
	for _i in 126:
		game.fight(DT, false)
	expect(absf(follower.position.y - game.feet.y) < 18, "lead thug closes the distance across the street")

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	pursuit()
	punches()
	group_check()
	print("THUG_OK" if not failures else "THUG_FAIL")
	quit(0 if not failures else 1)