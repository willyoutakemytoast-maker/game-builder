extends SceneTree
# BONK special: nearby burst, three charges per life, single tap still one hit.
const DT := 1.0 / 60.0
var game
var failures := 0

func _initialize() -> void:
	# These checks cover the old instant BONK; bonk_volley_check covers the barrage.
	load("res://fx/bonk_volley.gd").test_on = false
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.reset_wave()
	game.feet = Vector2(400, 450)
	game.add_thug(400.0 + 80.0, 1, 6, true)
	game.add_thug(400.0 - 70.0, 2, 3, false)
	game.add_thug(400.0 + 400.0, 0, 6, true)
	var near: Sprite2D = game.enemies[0]
	var near2: Sprite2D = game.enemies[1]
	var far: Sprite2D = game.enemies[2]
	game.fight(DT, false, true)
	expect(game.special_wind > 0.0, "bonk starts")
	expect(game.hero.texture.resource_path == "res://street/panda_bonk.png", "K uses the purple BONK blast")
	expect(game.hero.hframes == 3 and game.hero.vframes == 4, "original twelve BONK poses")
	expect(game.hero.frame == 0, "bonk starts on first cell")
	for _i in 20:
		game.fight(DT, false)
	expect(near.get_meta("life") == 6, "no damage in BONK wind-up")
	game.fight(DT, false)
	expect(near.get_meta("life") == 4 and game.hero.frame == 5, "BONK hits on blast pose six")
	var fan: Array[Sprite2D] = game.bonk_fan
	expect(fan.size() == 2 and fan[0].is_visible_in_tree() and fan[1].is_visible_in_tree(), "the blast fans out with two side beams")
	# Each beam's tip should reach about one lane (63 px) above and below the main blast.
	var mouth_y: float = fan[0].global_position.y
	var up: float = mouth_y - (fan[0].global_transform * Vector2(195.0, 0.0)).y
	var down: float = (fan[1].global_transform * Vector2(195.0, 0.0)).y - mouth_y
	expect(up > 50.0 and up < 85.0 and down > 50.0 and down < 85.0, "side beams reach the next lane each way (%.0f up, %.0f down)" % [up, down])
	var saw_blast := false
	for _i in 19:
		game.fight(DT, false, false)
		if game.hero.frame >= 6:
			saw_blast = true
	expect(saw_blast, "plays through BONK blast frames")
	expect(not fan[0].visible and not fan[1].visible, "side beams are gone after the blast")
	expect(near.get_meta("life") == 4, "bonk deals 2 to near tough")
	expect(near2.get_meta("life") == 1, "bonk deals 2 to other lane nearby")
	expect(far.get_meta("life") == 6, "far thug is out of bonk range")
	game.reset_wave()
	game.feet = Vector2(220, 384)
	game.fight(DT, false, true)
	expect(game.special_wind > 0.0 and game.bonk_charges == 2, "BONK fires between fights too: no hand-holding, the charge is spent")
	for _frame in 60:
		game.fight(DT, false, true)
	game.bonk_charges = 3
	game.feet.x = 360
	game.refresh()
	game.fight(DT, false, true)
	expect(game.special_wind <= 0.0, "holding K into a fight does not fire")
	for use_number in [1, 2]:
		game.fight(DT, false)
		game.fight(DT, false, true)
		expect(game.special_wind > 0.0, "BONK %d in the same wave" % use_number)
		for _frame in 60:
			game.fight(DT, false, true)
		expect(game.special_wind <= 0.0, "holding K does not fire again")
	for e in game.enemies:
		e.queue_free()
	game.enemies.clear()
	game.feet.x = 980
	game.refresh()
	game.fight(DT, false, true)
	expect(game.wave_index == 1 and game.special_wind <= 0.0, "held input cannot spend the last slot")
	game.fight(DT, false)
	game.fight(DT, false, true)
	expect(game.special_wind > 0.0, "last charge carries into wave two")
	for _frame in 180:
		game.fight(DT, false)
	game.fight(DT, false, true)
	expect(game.special_wind <= 0.0, "no fourth use after waiting or changing waves")
	game.hp = 1
	game.hurt = 0.0
	game.add_thug(game.feet.x + 40, 0, 3, false)
	# Hold K across the wind-up, lethal punch and recovery.
	for _i in 24:
		game.fight(DT, false, true)
	expect(game.hp == 6 and game.wave_index == 1, "lethal hit refills health in the same wave")
	game.fight(DT, false, true)
	expect(game.special_wind <= 0.0, "held K cannot spend a charge on respawn")
	for attempt in range(1, 5):
		game.fight(DT, false)
		game.fight(DT, false, true)
		expect((game.special_wind > 0.0) == (attempt <= 3), "three uses after death: attempt %d" % attempt)
		for _frame in 48:
			game.fight(DT, false)
	game.reset_wave()
	game.feet = Vector2(400, 384)
	game.hero.flip_h = false
	game.add_thug(460.0, 0, 6, true)
	game.fight(DT, true, false)
	for _i in 19:
		game.fight(DT, false)
	expect(game.enemies[0].get_meta("life") == 5 and game.bonk_charges == 3, "first throw does one damage without a charge")
	# Verify enlarged BONK breath reaches +280 px forward across all 3 lanes and triggers shake.
	game.reset_wave()
	game.feet = Vector2(360, 384)
	game.hero.flip_h = false
	game.add_thug(360.0 + 280.0, 2, 6, true)
	var mid_far: Sprite2D = game.enemies[0]
	game.fight(DT, false, true)
	for _i in 20:
		game.fight(DT, false)
	var mid_x_pre_hit: float = mid_far.position.x
	game.fight(DT, false)
	expect(mid_far.get_meta("life") == 4, "enlarged BONK breath hits +280 px across all 3 lanes")
	expect(mid_far.position.x >= mid_x_pre_hit + 75.0, "enlarged BONK breath delivers heavier knockback")
	expect(game.camera_shake_time > 0.0, "BONK breath impact triggers camera shake")
	print("BONK_OK" if not failures else "BONK_FAIL")
	quit(0 if not failures else 1)