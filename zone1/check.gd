extends SceneTree
func _initialize() -> void:
	call_deferred("check")

func lanes_used(demo) -> int:
	var seen := {}
	for e in demo.enemies:
		seen[e.get_meta("lane")] = true
	return seen.size()

func aim(demo) -> void:
	if demo.enemies.is_empty():
		return
	var target = demo.enemies[0]
	var best := 99999.0
	for e in demo.enemies:
		var d: float = absf(e.position.x - demo.feet.x) + absf(e.position.y - demo.feet.y)
		if d < best:
			best = d
			target = e
	demo.feet.y = target.position.y
	demo.hero.flip_h = target.position.x < demo.feet.x
	demo.hp = 6

func fight_until_clear(demo) -> int:
	var frames := 0
	while demo.enemies.size() > 0 and frames < 8000:
		aim(demo)
		demo.fight(1.0/60.0, true)
		demo.refresh()
		frames += 1
	return frames

func check() -> void:
	var demo = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	assert(demo.hero.hframes * demo.hero.vframes == 12)
	demo.fight(1.0 / 60.0, true)
	for _i in 19:
		demo.fight(1.0 / 60.0, false)
	assert(demo.hero.frame == 5 and demo.hero.hframes * demo.hero.vframes == 24)
	demo.reset_wave()
	assert(demo.hero.frame == 0 and demo.hero.texture == demo.THROW_SHEET)
	var s = demo.get_node("Street")
	var expected := [3, 2, 3, 4]
	var triggers := [360.0, 980.0, 1450.0, 1880.0]
	for i in 4:
		demo.feet = Vector2(triggers[i], 394)
		demo.hero.flip_h = false
		demo.refresh()
		assert(demo.wave_active)
		assert(demo.wave_index == i)
		assert(demo.enemies.size() == expected[i])
		assert(lanes_used(demo) >= 2)
		for e in demo.enemies:
			assert(e.position.y >= 373 and e.position.y <= 520)
		if i == 0:
			var before: int = demo.enemies.size()
			var guard := 0
			while demo.wave_kills == 0 and guard < 2000:
				aim(demo)
				demo.fight(1.0/60.0, true)
				guard += 1
			assert(demo.wave_kills == 1)
			assert(demo.behind_spawned)
			assert(demo.enemies.size() == before - 1 + 3)
			var behind := 0
			for e in demo.enemies:
				if e.position.x < demo.feet.x:
					behind += 1
			assert(behind >= 3)
		if i == 1 or i == 2:
			var guard := 0
			while demo.wave_kills == 0 and guard < 2000:
				aim(demo)
				demo.fight(1.0/60.0, true)
				guard += 1
			assert(demo.behind_spawned)
			assert(not demo.sides_spawned)
			guard = 0
			while not demo.sides_spawned and demo.enemies.size() > 0 and guard < 4000:
				aim(demo)
				demo.fight(1.0/60.0, true)
				guard += 1
			assert(demo.sides_spawned)
			var left_side := 0
			var right_side := 0
			var cam: float = demo.waves[i].camera
			for e in demo.enemies:
				if e.position.x < cam + 480.0:
					left_side += 1
				else:
					right_side += 1
			assert(left_side >= 1 and right_side >= 1)
		if i == 3:
			assert(not demo.behind_spawned)
		var frames := fight_until_clear(demo)
		assert(demo.enemies.is_empty())
		assert(demo.wave_index == i + 1)
		assert(not demo.wave_active)
		if i == 3:
			assert(not demo.sides_spawned)
		print("wave ", i + 1, " cleared in ", frames, " kills ", demo.wave_kills, " behind ", demo.behind_spawned, " sides ", demo.sides_spawned)
	assert(demo.wave_index == 4)
	for x in range(54, 2187):
		demo.feet = Vector2(x, 600)
		demo.refresh()
		var left = demo.get_node("Camera").position.x - 480
		for layer in [s.far, s.shops, s.floor_art]:
			assert(layer.position.x <= left and layer.position.x + layer.texture.get_width() >= left + 960)
		assert(demo.feet.y <= 520)
	assert(demo.reached)
	demo.wave_index = 1
	demo.wave_active = false
	demo.feet = Vector2(980, 394)
	demo.hero.flip_h = false
	demo.refresh()
	assert(demo.wave_index == 1 and demo.wave_active and demo.enemies.size() == 2)
	var stayed_at: float = demo.feet.x
	var thugs_before: int = demo.enemies.size()
	demo.hp = 1
	demo.hurt = 0.0
	demo.add_thug(demo.feet.x + 30.0, 0, 3, false)
	demo.fight(1.0 / 60.0, false)
	assert(demo.wave_index == 1)
	assert(demo.hp == 6)
	assert(demo.feet.x == stayed_at)
	assert(demo.wave_active and demo.wave_kills == 0 and demo.enemies.size() == thugs_before + 1)
	print("Defeat refills health without restarting wave 2")
	print("Street and reinforcement checks passed")
	quit()