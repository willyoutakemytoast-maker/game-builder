extends SceneTree
# Nodoka & Sayoko (support 17): wired like every support, the breath hits each
# visible enemy in the two outer lanes once, leaves the middle lane alone,
# respects the boss caps, follows the camera and ends at 4.15 s.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("nodoka_check: " + label)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	var n: Node = demo.nodoka
	expect(demo.support_drop_pool.has(n), "in the drop pool")
	expect(demo.support_key(n) == "nodoka", "gacha key")
	demo.set_tuner_support(17)
	expect(demo.equipped_support == n and demo.get_tuner_support_index() == 17, "tuner slot 17")

	demo.load_zone(1)
	demo.feet = Vector2(300, 447)
	demo.refresh()
	demo.start_wave()
	for i in 20:
		demo._process(DT)
	var view: Rect2 = demo.bonk_rain_screen_rect()
	var lanes := [384.0, 447.0, 510.0]
	var placed: Array = []
	for j in demo.enemies.size():
		var e: Sprite2D = demo.enemies[j]
		e.position = Vector2(view.position.x + 380.0 + (j % 3) * 150.0, lanes[j % 3])
		e.set_meta("entered", true)
		e.set_meta("life", 50)
		e.set_meta("max_life", 50)
		placed.append(e)
	var start_life := {}
	for e in placed:
		start_life[e] = int(e.get_meta("life"))
	demo.set_tuner_support(17)
	expect(demo.activate_support(), "casts")
	var t := 0.0
	var started := false
	while t < 8.0:
		for e in placed:
			if is_instance_valid(e) and e.reaction != null and not e.reaction.is_active():
				e.position.y = lanes[placed.find(e) % 3]
		demo._process(DT)
		demo.hp = demo.MAX_HP
		t += DT
		if n.is_active():
			started = true
		elif started:
			break
	expect(started, "the breath ran")
	var outer_total := 0
	var outer_hit := 0
	var middle_hit := 0
	for e in placed:
		if not is_instance_valid(e):
			continue
		var lost: int = start_life[e] - int(e.get_meta("life"))
		if placed.find(e) % 3 == 1:
			middle_hit += 1 if lost > 0 else 0
		else:
			outer_total += 1
			outer_hit += 1 if lost > 0 else 0
			expect(lost == n.enemy_damage, "outer-lane enemy hit exactly once (lost %d)" % lost)
	expect(outer_total >= 2 and outer_hit == outer_total, "every outer-lane enemy takes the fire (%d of %d)" % [outer_hit, outer_total])
	expect(middle_hit == 0, "the middle lane is safe (%d hit)" % middle_hit)
	expect(not n.skill.visible and not n.skill_b.visible, "hidden after the cast")
	expect(n._wraps.size() == 2 and n._wraps[0].get_parent() == demo.get_node("Actors"), "each dragon sorts with her lane")

	if failures == 0:
		print("PASS nodoka_check")
	else:
		print("FAIL nodoka_check: %d" % failures)
	quit(1 if failures > 0 else 0)
