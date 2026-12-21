extends SceneTree
# Headless verification for Jes Maid • Blessing support in Zone 1.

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

	if not demo.support_drop_pool.has(demo.jes):
		push_error("jes_check: jes missing from support_drop_pool")
		quit(1)
		return
	if demo.jes.skill.is_processing():
		push_error("jes_check: jes.skill must have set_process(false) after add_child")
		quit(1)
		return

	demo.set_tuner_support(10)
	if demo.get_tuner_support_index() != 10 or demo.equipped_support != demo.jes:
		push_error("jes_check: tuner index 10 did not equip Jes")
		quit(1)
		return

	# Verify HatSocket exists under actor and updates for all playable characters.
	demo.jes._ensure_hat_socket()
	var sock: Node = demo.actor.get_node_or_null("HatSocket")
	if not (sock is Marker2D):
		push_error("jes_check: HatSocket Marker2D missing under actor")
		quit(1)
		return
	for info in demo.get_registered_characters():
		var cid: String = str(info["id"])
		if not demo.jes.HAT_SOCKETS.has(cid):
			push_error("jes_check: missing HAT_SOCKETS entry for %s" % cid)
			quit(1)
			return

	# Verify healing works between waves (no enemies needed), restores full HP at 3.18 s, no special charge change.
	demo.hp = 2
	demo.bonk_charges = 1
	if not demo.activate_support():
		push_error("jes_check: activate_support() failed")
		quit(1)
		return

	_step(demo, 0.7)
	if not demo.jes.is_active():
		push_error("jes_check: Jes did not activate at coin apex")
		quit(1)
		return
	if not demo.is_support_summon_protected():
		push_error("jes_check: player should be protected while Jes is active")
		quit(1)
		return
	if demo.hp != 2:
		push_error("jes_check: healed too early before 3.18 s (hp=%d)" % demo.hp)
		quit(1)
		return

	# Advance past 3.18 s heal moment (into 2-second hat wear window).
	_step(demo, 3.4)
	if demo.hp != demo.MAX_HP:
		push_error("jes_check: expected full HP (%d), got %d" % [demo.MAX_HP, demo.hp])
		quit(1)
		return
	if demo.bonk_charges != 1:
		push_error("jes_check: Jes must not alter special charges (got %d)" % demo.bonk_charges)
		quit(1)
		return
	if demo.jes._blessed_count != 1 or int(demo.jes._last_restored) != (demo.MAX_HP - 2):
		push_error("jes_check: unexpected blessed count=%d restored=%s" % [demo.jes._blessed_count, str(demo.jes._last_restored)])
		quit(1)
		return
	if not demo.jes.skill.hat.visible:
		push_error("jes_check: pirate hat should be visible on player during 2 s wear window")
		quit(1)
		return

	# Advance through fade & finish (5.65 s total).
	_step(demo, 2.8)
	if demo.jes.is_active():
		push_error("jes_check: Jes did not finish cleanly after 5.65 s")
		quit(1)
		return

	print("jes_check PASS (restored=%d, hp=%d/%d, hat_sockets=%d)" % [int(demo.jes._last_restored), demo.hp, demo.MAX_HP, demo.jes.HAT_SOCKETS.size()])
	quit(0)
