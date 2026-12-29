extends SceneTree
# Enemy art, pursuit and timing checks, with the real combat scene.
const DT := 1.0 / 60.0
var game
var failures := 0

func _initialize() -> void:
	# Scripted waves here assume edge entrances; doors have stage_dressing_check.
	preload("res://fx/stage_dressing.gd").doors_on = false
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
	game.yo_taps += 1; game.fight(DT, true)
	# The 10% faster yo-yo reaches contact pose 6 on update 18 instead of 20.
	for _i in 15:
		game.fight(DT, false)
	expect(tough.punch_time >= 0.0 and tough.get_meta("life") == 6, "punch starts before the yo-yo arrives")
	for _i in 3:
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
	# Wave 1 enters right, left, bottom, right: compare the two right-side thugs.
	var front: Sprite2D = game.enemies[0]
	var follower: Sprite2D = game.enemies[3]
	expect(front.position.x > game.feet.x and follower.position.x > front.position.x, "lead and follower approach from the right")
	expect(follower.position.x - front.position.x > 40, "space behind the lead thug")
	var initial := follower.position
	game.hit_enemy(front, 3)
	for _i in 65:
		game.fight(DT, false)
	expect(follower.position.x < initial.x - 35 and absf(follower.position.y - game.feet.y) < 18, "next thug closes in when the lead drops")
	var left_thug: Sprite2D = game.enemies[0]
	expect(left_thug.get_meta("entry") == "left" and left_thug.position.x < game.feet.x and left_thug.flip_h, "left-side entry faces the player from behind")
	expect(game.enemies.size() == 3 and game.wave_kills == 1, "killing a thug brings no reinforcements")
	game.feet.y = 510
	for _i in 126:
		game.fight(DT, false)
	expect(absf(follower.position.y - game.feet.y) < 18, "lead thug closes the distance across the street")

# While Enter2Credits attacks, thugs in front arc around to the side behind
# the player and punch from there. Idle players are approached normally.
func flank_check() -> void:
	for facing in [1, -1]:
		game.reset_wave()
		game.feet = Vector2(480, 447)
		game.hero.flip_h = facing < 0
		game.feet.x = 360.0
		game.refresh()
		for e in game.enemies:
			e.queue_free()
		game.enemies.clear()
		game.feet = Vector2(480, 447)
		expect(game.wave_active, "wave 1 locked for the flank test")
		for lane in [0, 1, 2]:
			var t = game.spawn_thug(Vector2(480 + facing * (110 + 30 * lane), game.lane_y(0, lane)), lane, 30, false, "right")
			t.set_meta("entered", true)
		var foes: Array = game.enemies.duplicate()
		var reached_behind := {}
		var hit_from_behind := false
		var max_lane_gap := 0.0
		var last_hp: int = game.hp
		for i in 420:
			game.hp = 6
			game.yo_taps += 1; game.fight(DT, true)
			for e in foes:
				var rel: float = (e.position.x - game.feet.x) * facing
				if rel > 0.0:
					max_lane_gap = maxf(max_lane_gap, absf(e.position.y - game.feet.y))
				if rel < 0.0:
					reached_behind[e] = true
				if e.get_meta("entered"):
					expect(e.position.x >= game.waves[0].min_x and e.position.x <= game.waves[0].max_x, "flanking thug stays inside wave bounds")
			if game.hp < 6 and not reached_behind.is_empty():
				for e in foes:
					if (e.position.x - game.feet.x) * facing < 0.0 and e.punch_time >= 0.0:
						hit_from_behind = true
		var behind := 0
		for e in foes:
			if (e.position.x - game.feet.x) * facing < 0.0:
				behind += 1
		print("flank facing=", facing, " reached behind=", reached_behind.size(), " behind at end=", behind, " max lane gap while in front=", snappedf(max_lane_gap, 0.1), " punched from behind=", hit_from_behind)
		expect(reached_behind.size() == 3, "all front thugs move behind the attacking player facing %d" % facing)
		expect(behind >= 2, "thugs stay behind and attack from behind facing %d" % facing)
		expect(max_lane_gap > 24.0, "thugs steer off the yo-yo lane while circling facing %d" % facing)
		expect(hit_from_behind, "a thug punches from behind while the player attacks facing %d" % facing)
	# Not attacking: thugs close in from the front as before.
	game.reset_wave()
	game.feet = Vector2(360, 447)
	game.hero.flip_h = false
	game.refresh()
	for e in game.enemies:
		e.queue_free()
	game.enemies.clear()
	game.feet = Vector2(480, 447)
	var calm = game.spawn_thug(Vector2(700, 447), 1, 30, false, "right")
	calm.set_meta("entered", true)
	for i in 200:
		game.hp = 6
		game.fight(DT, false)
	expect(calm.position.x > game.feet.x and calm.position.x - game.feet.x < 70, "idle player is approached from the front")
	game.wave_active = false

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	pursuit()
	punches()
	group_check()
	flank_check()
	print("THUG_OK" if not failures else "THUG_FAIL")
	quit(0 if not failures else 1)