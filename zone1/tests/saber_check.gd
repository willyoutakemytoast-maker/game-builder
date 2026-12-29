extends SceneTree
# Headless verification for Saber • Pocket Chaos support in Zone 1.

func _initialize() -> void:
	call_deferred("_run")


func _step(demo: Node, seconds: float, dt: float = 1.0 / 60.0) -> void:
	var frames := int(ceil(seconds / dt))
	for _i in frames:
		demo._process(dt)


func _run() -> void:
	var scene := load("res://demo.tscn")
	var demo: Node = scene.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame

	if not demo.support_drop_pool.has(demo.saber):
		push_error("saber_check: saber missing from support_drop_pool")
		quit(1)
		return
	if demo.saber.skill.is_processing():
		push_error("saber_check: saber.skill must have set_process(false) after add_child")
		quit(1)
		return

	demo.set_tuner_support(8)
	if demo.get_tuner_support_index() != 8 or demo.equipped_support != demo.saber:
		push_error("saber_check: tuner index 8 did not equip Saber")
		quit(1)
		return

	demo.start_wave()
	_step(demo, 0.8)
	if demo.enemies.is_empty():
		push_error("saber_check: wave 1 enemies failed to spawn")
		quit(1)
		return

	var boss: Node2D = demo.enemies[0]
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	boss.position = Vector2(620.0, 440.0)
	for i in range(1, demo.enemies.size()):
		demo.enemies[i].position = Vector2(460.0 + i * 75.0, 440.0)

	if not demo.activate_support():
		push_error("saber_check: activate_support() failed")
		quit(1)
		return

	_step(demo, 0.7)
	if not demo.saber.is_active():
		push_error("saber_check: Saber did not activate at coin apex")
		quit(1)
		return
	if demo.saber.skill.bag.size() != 6:
		push_error("saber_check: Saber bag should have 6 unique items, got %d" % demo.saber.skill.bag.size())
		quit(1)
		return
	if not demo.is_support_summon_protected():
		push_error("saber_check: player should be protected while Saber is active")
		quit(1)
		return

	# Advance through full 7.1 s cast.
	_step(demo, 7.5)
	if demo.saber.is_active():
		push_error("saber_check: Saber did not finish cleanly after 7.1 s")
		quit(1)
		return
	if demo.saber._throws_hit < 6:
		push_error("saber_check: expected 6 landed throws, got %d" % demo.saber._throws_hit)
		quit(1)
		return
	var boss_hp_after: int = int(boss.get_meta("life"))
	if boss_hp_after < 95:
		push_error("saber_check: boss per-cast 5%% cap exceeded (hp=%d)" % boss_hp_after)
		quit(1)
		return

	print("saber_check PASS (throws=%d, finishers=%d, boss_hp=%d)" % [demo.saber._throws_hit, demo.saber._finishers_hit, boss_hp_after])
	quit(0)
