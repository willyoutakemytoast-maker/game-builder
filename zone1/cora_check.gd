extends SceneTree
# Headless verification for Cora Carina • Bullet Hail support in Zone 1.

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

	# 1. Verify Cora is in drop pool, F2 tuner index 7, and not auto-processing (no 2x speed bug).
	if not demo.support_drop_pool.has(demo.cora):
		push_error("cora_check: cora missing from support_drop_pool")
		quit(1)
		return
	if demo.cora.skill.is_processing():
		push_error("cora_check: cora.skill must have set_process(false) after add_child")
		quit(1)
		return

	demo.set_tuner_support(7)
	if demo.get_tuner_support_index() != 7 or demo.equipped_support != demo.cora:
		push_error("cora_check: tuner index 7 did not equip Cora")
		quit(1)
		return

	# Spawn wave 1 and step until thugs are on screen.
	demo.start_wave()
	_step(demo, 0.8)
	if demo.enemies.is_empty():
		push_error("cora_check: wave 1 enemies failed to spawn")
		quit(1)
		return

	# Give one enemy boss metadata + high HP to verify per-cast 5% cap across 10 pulses.
	var boss: Node2D = demo.enemies[0]
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 100)
	boss.set_meta("life", 100)
	boss.position = Vector2(560.0, 440.0)
	# Place a normal thug on screen too.
	var thug: Node2D = demo.enemies[1]
	thug.position = Vector2(360.0, 440.0)

	# Activate Cora (silver coin toss -> apex -> cast).
	if not demo.activate_support():
		push_error("cora_check: activate_support() failed")
		quit(1)
		return
	if not demo.is_support_summon_protected():
		push_error("cora_check: player should be protected during coin toss")
		quit(1)
		return

	# Advance past coin toss apex into active cast.
	_step(demo, 0.7)
	if not demo.cora.is_active():
		push_error("cora_check: Cora did not activate at coin apex")
		quit(1)
		return
	if not demo.is_support_summon_protected():
		push_error("cora_check: player should be protected while Cora is active")
		quit(1)
		return

	# Advance through full 5.65 s volley + fade.
	_step(demo, 6.0)
	if demo.cora.is_active():
		push_error("cora_check: Cora did not finish cleanly after 5.65 s")
		quit(1)
		return
	if demo.cora._pulses_hit <= 0:
		push_error("cora_check: Cora landed 0 pulses")
		quit(1)
		return
	var boss_hp_after: int = int(boss.get_meta("life"))
	if boss_hp_after != 95:
		push_error("cora_check: boss per-cast 5%% cap failed (expected 95 HP, got %d)" % boss_hp_after)
		quit(1)
		return

	print("cora_check PASS (pulses=%d, finishers=%d, boss_hp=%d)" % [demo.cora._pulses_hit, demo.cora._finishers_hit, boss_hp_after])
	quit(0)
