extends SceneTree
# Headless verification for J.C. • Orbital Strike support in Zone 1.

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

	if not demo.support_drop_pool.has(demo.jc):
		push_error("jc_check: jc missing from support_drop_pool")
		quit(1)
		return
	if demo.jc.skill.is_processing():
		push_error("jc_check: jc.skill must have set_process(false) after add_child")
		quit(1)
		return

	demo.set_tuner_support(9)
	if demo.get_tuner_support_index() != 9 or demo.equipped_support != demo.jc:
		push_error("jc_check: tuner index 9 did not equip J.C.")
		quit(1)
		return

	demo.start_wave()
	_step(demo, 0.8)
	if demo.enemies.size() < 2:
		push_error("jc_check: wave 1 enemies failed to spawn")
		quit(1)
		return

	var boss: Node2D = demo.enemies[0]
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	boss.position = Vector2(460.0, 440.0)
	for i in range(1, demo.enemies.size()):
		demo.enemies[i].position = Vector2(540.0 + i * 75.0, 440.0)

	if not demo.activate_support():
		push_error("jc_check: activate_support() failed")
		quit(1)
		return

	_step(demo, 0.7)
	if not demo.jc.is_active():
		push_error("jc_check: J.C. did not activate at coin apex")
		quit(1)
		return
	if not demo.is_support_summon_protected():
		push_error("jc_check: player should be protected while J.C. is active")
		quit(1)
		return

	# Advance past 1.90 s lock phase, verify locks created.
	_step(demo, 2.0)
	if demo.jc.skill.locks.size() < 2:
		push_error("jc_check: expected >= 2 orbital locks at t>1.9s, got %d" % demo.jc.skill.locks.size())
		quit(1)
		return

	# Advance through full 6.0 s cast.
	_step(demo, 4.6)
	if demo.jc.is_active():
		push_error("jc_check: J.C. did not finish cleanly after 6.0 s")
		quit(1)
		return
	if demo.jc._strikes_hit < 2:
		push_error("jc_check: expected >= 2 orbital strikes, got %d" % demo.jc._strikes_hit)
		quit(1)
		return
	var boss_hp_after: int = int(boss.get_meta("life"))
	if boss_hp_after != 95:
		push_error("jc_check: boss 5%% cap failed (expected 95 HP, got %d)" % boss_hp_after)
		quit(1)
		return

	print("jc_check PASS (strikes=%d, boss_hp=%d)" % [demo.jc._strikes_hit, boss_hp_after])
	quit(0)
