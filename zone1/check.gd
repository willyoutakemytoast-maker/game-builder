extends SceneTree
func _initialize() -> void:
	# Scripted waves here assume edge entrances; doors have stage_dressing_check.
	preload("res://fx/stage_dressing.gd").doors_on = false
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
	# Rivals keep their distance (knife, bottle, charger): close in on them.
	# A guarding Blocker is beaten from behind: step round to his back.
	if target.has_method("guard_up") and target.guard_up():
		demo.feet.x = move_toward(demo.feet.x, target.position.x - target.facing_dir() * 60.0, 6.0)
	elif absf(target.position.x - demo.feet.x) > 110.0:
		demo.feet.x = move_toward(demo.feet.x, target.position.x, 4.0)
	demo.hero.flip_h = target.position.x < demo.feet.x
	demo.hp = 6

func fight_until_clear(demo) -> int:
	var frames := 0
	while demo.enemies.size() > 0 and frames < 8000:
		aim(demo)
		demo.yo_taps += 1; demo.fight(1.0/60.0, true)
		demo.refresh()
		frames += 1
	return frames

func check() -> void:
	var demo = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	assert(demo.hero.hframes * demo.hero.vframes == 12)
	demo.yo_taps += 1; demo.fight(1.0 / 60.0, true)
	for _i in 19:
		demo.fight(1.0 / 60.0, false)
	assert(demo.hero.frame == 5 and demo.hero.hframes * demo.hero.vframes == 24)
	demo.reset_wave()
	assert(demo.hero.frame == 0 and demo.hero.texture == demo.THROW_SHEET)
	var s = demo.get_node("Street")
	var triggers := []
	var cameras := []
	for w in demo.waves:
		triggers.append(w.trigger)
		cameras.append(w.camera)
	assert(demo.waves.size() == 6)
	assert(cameras == [0.0, 256.0, 512.0, 768.0, 1024.0, 1280.0])
	var entries_seen := {"left": false, "right": false, "bottom": false}
	for i in 6:
		demo.feet = Vector2(triggers[i], 394)
		demo.hero.flip_h = false
		demo.refresh()
		assert(demo.wave_active)
		assert(demo.wave_index == i)
		assert(demo.enemies.size() == 4)
		assert(lanes_used(demo) >= 2)
		var cam: float = demo.waves[i].camera
		var kinds := {}
		for e in demo.enemies:
			var entry: String = e.get_meta("entry")
			kinds[entry] = true
			entries_seen[entry] = true
			if entry == "bottom":
				assert(e.position.y > 540.0 and e.position.y <= 630.0)
				assert(e.position.x > cam and e.position.x < cam + 960.0)
			elif entry == "left":
				assert(e.position.x < cam)
				assert(e.position.y >= 373 and e.position.y <= 520)
			else:
				assert(e.position.x > cam + 960.0)
				assert(e.position.y >= 373 and e.position.y <= 520)
		assert(kinds.has("bottom") and (kinds.has("left") or kinds.has("right")))
		assert(kinds.size() >= 2)
		# Bottom entries walk up smoothly into the street band.
		var bottom_prev := {}
		for step in 240:
			for e in demo.enemies:
				if e.get_meta("entry") == "bottom":
					bottom_prev[e] = e.position.y
			demo.fight(1.0/60.0, false)
			for e in bottom_prev:
				if is_instance_valid(e) and demo.enemies.has(e):
					assert(e.position.y <= bottom_prev[e] + 0.001)
					assert(bottom_prev[e] - e.position.y < 4.0)
		for e in demo.enemies:
			if e.get_meta("entry") == "bottom":
				assert(e.position.y >= 373 and e.position.y <= 520 and e.get_meta("entered"))
		var peak: int = demo.enemies.size()
		var frames := fight_until_clear(demo)
		assert(demo.enemies.is_empty())
		assert(demo.wave_index == i + 1)
		assert(not demo.wave_active)
		assert(demo.wave_kills == 4)
		print("wave ", i + 1, "/6 cleared in ", frames, " kills ", demo.wave_kills, " entries ", kinds.keys(), " peak thugs ", peak)
	assert(entries_seen.left and entries_seen.right and entries_seen.bottom)
	assert(demo.wave_index == 6)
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
	demo.feet = Vector2(940, 394)
	demo.hero.flip_h = false
	demo.refresh()
	assert(demo.wave_index == 1 and demo.wave_active and demo.enemies.size() == 4)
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
	print("Six waves of four thugs, side and bottom entries passed")
	quit()