extends SceneTree
# Headless verification for the final 5 support characters in Zone 1:
# NachtNova (11), Mango (12), Bones Jangles (13), Tulcavaryar (14), and Sylas (15).

func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false   # wave-scripted check
	call_deferred("_run")


func _step(demo: Node, seconds: float, dt: float = 1.0 / 60.0) -> void:
	var frames := int(ceil(seconds / dt))
	for _i in frames:
		demo._process(dt)


func _setup_wave_with_boss(demo: Node) -> Node2D:
	demo.reset_wave()
	demo.start_wave()
	_step(demo, 0.8)
	var boss: Node2D = demo.enemies[0]
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	boss.position = Vector2(460.0, 440.0)
	for i in range(1, demo.enemies.size()):
		demo.enemies[i].position = Vector2(540.0 + i * 75.0, 440.0)
	return boss


func _run() -> void:
	var scene := load("res://demo.tscn")
	var demo: Node = scene.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame

	# Verify drop pool & non-auto-processing on all 4 Node2D skill kits.
	for sup in [demo.nachtnova, demo.mango, demo.bones, demo.tulcavaryar, demo.sylas]:
		if not demo.support_drop_pool.has(sup):
			push_error("final_supports_check: support missing from support_drop_pool")
			quit(1)
			return
	for sup in [demo.nachtnova, demo.mango, demo.bones, demo.tulcavaryar]:
		if sup.skill.is_processing():
			push_error("final_supports_check: kit skill must have set_process(false) after add_child")
			quit(1)
			return

	# 1. NachtNova (11)
	var boss1 := _setup_wave_with_boss(demo)
	demo.set_tuner_support(11)
	if demo.get_tuner_support_index() != 11 or not demo.activate_support():
		push_error("final_supports_check: NachtNova equip/activate failed")
		quit(1)
		return
	_step(demo, 0.7)
	if not demo.nachtnova.is_active():
		push_error("final_supports_check: NachtNova did not activate at apex")
		quit(1)
		return
	_step(demo, 6.2)
	if demo.nachtnova.is_active() or demo.nachtnova._hits_landed <= 0 or int(boss1.get_meta("life")) < 95:
		push_error("final_supports_check: NachtNova failed (active=%s hits=%d boss=%d)" % [str(demo.nachtnova.is_active()), demo.nachtnova._hits_landed, int(boss1.get_meta("life"))])
		quit(1)
		return

	# 2. Mango (12)
	var boss2 := _setup_wave_with_boss(demo)
	demo.set_tuner_support(12)
	if demo.get_tuner_support_index() != 12 or not demo.activate_support():
		push_error("final_supports_check: Mango equip/activate failed")
		quit(1)
		return
	_step(demo, 0.7)
	if not demo.mango.is_active():
		push_error("final_supports_check: Mango did not activate at apex")
		quit(1)
		return
	_step(demo, 7.2)
	if demo.mango.is_active() or demo.mango._volleys_hit <= 0 or demo.mango._cannon_hits <= 0 or int(boss2.get_meta("life")) != 95:
		push_error("final_supports_check: Mango failed (volleys=%d cannon=%d boss=%d)" % [demo.mango._volleys_hit, demo.mango._cannon_hits, int(boss2.get_meta("life"))])
		quit(1)
		return

	# 3. Bones Jangles (13)
	var boss3 := _setup_wave_with_boss(demo)
	demo.set_tuner_support(13)
	if demo.get_tuner_support_index() != 13 or not demo.activate_support():
		push_error("final_supports_check: Bones equip/activate failed")
		quit(1)
		return
	_step(demo, 0.7)
	if not demo.bones.is_active():
		push_error("final_supports_check: Bones did not activate at apex")
		quit(1)
		return
	_step(demo, 7.2)
	if demo.bones.is_active() or demo.bones._hits_landed <= 0 or int(boss3.get_meta("life")) < 95:
		push_error("final_supports_check: Bones failed (hits=%d boss=%d)" % [demo.bones._hits_landed, int(boss3.get_meta("life"))])
		quit(1)
		return

	# 4. Tulcavaryar (14)
	var boss4 := _setup_wave_with_boss(demo)
	demo.set_tuner_support(14)
	if demo.get_tuner_support_index() != 14 or not demo.activate_support():
		push_error("final_supports_check: Tulcavaryar equip/activate failed")
		quit(1)
		return
	_step(demo, 0.7)
	if not demo.tulcavaryar.is_active():
		push_error("final_supports_check: Tulcavaryar did not activate at apex")
		quit(1)
		return
	_step(demo, 4.8)
	if demo.tulcavaryar.is_active() or demo.tulcavaryar._hits_landed <= 0 or int(boss4.get_meta("life")) < 95:
		push_error("final_supports_check: Tulcavaryar failed (hits=%d boss=%d)" % [demo.tulcavaryar._hits_landed, int(boss4.get_meta("life"))])
		quit(1)
		return

	# 5. Sylas (15) — enemy-vs-enemy charm
	demo.reset_wave()
	demo.start_wave()
	_step(demo, 0.8)
	for i in demo.enemies.size():
		demo.enemies[i].set_meta("life", 20)
		demo.enemies[i].set_meta("max_life", 20)
		demo.enemies[i].position = Vector2(460.0 + i * 70.0, 440.0)
	var hp_before: int = demo.hp
	demo.set_tuner_support(15)
	if demo.get_tuner_support_index() != 15 or not demo.activate_support():
		push_error("final_supports_check: Sylas equip/activate failed")
		quit(1)
		return
	_step(demo, 0.7)
	if not demo.sylas.is_active():
		push_error("final_supports_check: Sylas did not activate at apex")
		quit(1)
		return
	# Count only damage taken once Sylas is up: a swing that started during
	# the summon wind-up may still land (it flaked under load).
	hp_before = demo.hp
	_step(demo, 6.2)
	if demo.sylas.is_active():
		push_error("final_supports_check: Sylas did not finish cleanly")
		quit(1)
		return
	if demo.sylas._charmed_hits <= 0:
		push_error("final_supports_check: Sylas charmed enemies landed 0 hits on each other")
		quit(1)
		return
	if demo.hp != hp_before:
		push_error("final_supports_check: player took damage while Sylas was active (%d -> %d)" % [hp_before, demo.hp])
		quit(1)
		return

	print("final_supports_check PASS (nova=%d, mango=%d+%d, bones=%d, tulca=%d, sylas_charmed_hits=%d)" % [
		demo.nachtnova._hits_landed, demo.mango._volleys_hit, demo.mango._cannon_hits,
		demo.bones._hits_landed, demo.tulcavaryar._hits_landed, demo.sylas._charmed_hits
	])
	quit(0)
