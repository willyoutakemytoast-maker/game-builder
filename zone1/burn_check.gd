extends SceneTree
# Dragon Burn: fire hits play the burn reaction (orange for Nodoka & Sayoko and
# the brazier, green for Rosa), hide only the enemy's own sprite, pick the sheet
# by enemy type, last 2 s, then hand back to the enemy's own get-up. Bosses and
# mini-bosses take the damage without the burn.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("burn_check: " + label)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	demo.load_zone(1)
	demo.feet = Vector2(200, 447)
	demo.refresh()
	for kind in ["standard", "speed", "heavy"]:
		var e: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 6, kind == "heavy", "right", kind)
		e.set_meta("entered", true)
		var life := int(e.get_meta("life"))
		demo.fire_strike(e, 2, 1, false)
		expect(int(e.get_meta("life")) == life - 2, "%s takes the fire damage" % kind)
		expect(demo.is_burning(e), "%s burns" % kind)
		var b: Node2D = e.get_meta("burn_node")
		expect(str(b.kind) == kind.capitalize(), "%s uses the %s sheets (%s)" % [kind, kind.capitalize(), str(b.kind)])
		expect(e.self_modulate.a == 0.0 and e.visible, "%s: only its own sprite is hidden" % kind)
		expect(e.reaction.is_active(), "%s is knocked down under the burn" % kind)
		demo.fire_strike(e, 2, 1, false)
		expect(int(e.get_meta("life")) == life - 4, "%s: a second fire hit just deals damage" % kind)
		for i in int(2.05 / DT):
			demo.step_burns(DT)
		expect(not demo.is_burning(e) and e.self_modulate.a == 1.0, "%s: burn ends after 2 s and the sprite comes back" % kind)
		demo.enemies.erase(e)
		e.queue_free()

	# Rosa's fire is green.
	var g: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 6, false, "right", "standard")
	g.set_meta("entered", true)
	demo.fire_strike(g, 0, -1, true)
	var gb: Node2D = g.get_meta("burn_node")
	expect(gb.green and gb.scale.x < 0.0, "green burn, mirrored for a hit from the right")
	demo.clear_burns()
	expect(not demo.is_burning(g) and g.self_modulate.a == 1.0, "restart clears burns")

	# Bosses: damage, no burn.
	var mb: Sprite2D = demo.spawn_thug(Vector2(500, 447), 1, 18, true, "right", "heavy", "miniboss")
	mb.set_meta("entered", true)
	demo.fire_strike(mb, 2, 1, false)
	expect(not demo.is_burning(mb) and int(mb.get_meta("life")) == 16, "mini-boss: damage without the burn")

	# Mags' flame sword: the finishing slash burns (orange); slashes 1-2 don't.
	demo.select_character("mags_noctis")
	var m: Sprite2D = demo.spawn_thug(Vector2(260, 447), 1, 8, false, "right", "standard")
	m.set_meta("entered", true)
	demo.feet = Vector2(220, 447)
	demo.hero.flip_h = false
	demo.refresh()
	m.position = Vector2(demo.feet.x + 40.0, demo.feet.y)
	demo.mags_hit(1)
	expect(not demo.is_burning(m), "Mags slash 1 doesn't burn")
	m.reaction.reset() if m.reaction.has_method("reset") else null
	demo.mags_hit(3)
	expect(demo.is_burning(m) and not m.get_meta("burn_node").green, "Mags' finishing slash burns in orange")
	demo.clear_burns()
	demo.select_character("enter2credits")

	# Rosa in play: ignition gives every regular enemy the green burn.
	demo.reset_wave()
	demo.start_wave()
	for i in 20:
		demo._process(DT)
	demo.set_tuner_support(1)
	demo.activate_support()
	var any_green := false
	for i in int(4.0 / DT):
		demo._process(DT)
		demo.hp = demo.MAX_HP
		for e2 in demo.enemies:
			if demo.is_burning(e2) and e2.get_meta("burn_node").green:
				any_green = true
	expect(any_green, "Rosa's ignition plays green burns")

	if failures == 0:
		print("PASS burn_check")
	else:
		print("FAIL burn_check: %d" % failures)
	quit(1 if failures > 0 else 0)
