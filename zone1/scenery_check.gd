extends SceneTree
# Breakable scenery (Mark approved 2026-12-28): an enemy knocked through the
# air, or smashed into the background, shatters a marked prop (Level 2
# champagne bucket, Level 4 citrus crate, Level 8 muffin crate) with the prop's
# own break art. No extra enemy damage. Unmarked props and walking don't.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("scenery_check: " + label)
		print("FAIL: " + label)


func _prop(g, kind: String) -> Node2D:
	for p in g.zone2_props:
		if is_instance_valid(p) and str(p.kind) == kind and p.intact:
			return p
	return null


func _clear(g) -> void:
	for e in g.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	g.enemies.clear()
	g.corpses.clear()
	g.clear_smashes()


func _run() -> void:
	var D = preload("res://demo.gd")
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)

	for case in [[4, 1, "citrus_crate"], [8, 1, "muffin_crate"], [2, 1, "champagne_bucket"]]:
		g.debug_goto(case[0], case[1])
		await process_frame
		_clear(g)
		var p := _prop(g, case[2])
		expect(p != null, "Level %d has a %s" % [case[0], case[2]])
		if p == null:
			continue
		# Walking past doesn't break it.
		var w: Sprite2D = g.spawn_thug(p.position + Vector2(10, 0), 1, 20, false, "right")
		w.set_meta("entered", true)
		g._step_zone2_props(DT, false)
		expect(p.intact, "%s: an enemy just standing there doesn't break it" % case[2])
		# Knocked through the air into it: it shatters, no extra damage.
		var life_before := int(w.get_meta("life"))
		g.apply_reaction_strike(w, "launch", 1, 0, {"attack_id": g.next_attack_id("t")})
		var broke := false
		for i in 30:
			g._step_zone2_props(DT, false)
			if not p.intact:
				broke = true
				break
		expect(broke, "%s: an enemy flung into it shatters it" % case[2])
		expect(int(w.get_meta("life")) == life_before, "%s: the crash does no extra damage" % case[2])

	# An unmarked prop doesn't shatter from a flung enemy.
	g.debug_goto(4, 1)
	await process_frame
	_clear(g)
	var other := _prop(g, "sugar")
	if other == null:
		other = _prop(g, "lemon_stand")
	if other != null:
		var w2: Sprite2D = g.spawn_thug(other.position, 1, 20, false, "right")
		w2.set_meta("entered", true)
		g.apply_reaction_strike(w2, "launch", 1, 0, {"attack_id": g.next_attack_id("t2")})
		for i in 30:
			g._step_zone2_props(DT, false)
		expect(other.intact, "an unmarked prop is not broken by a flung enemy")

	# Smashed into the background through a marked prop: it shatters.
	D.smash_force = true
	g.debug_goto(4, 1)
	await process_frame
	_clear(g)
	var c := _prop(g, "citrus_crate")
	if c != null:
		var b: Sprite2D = g.spawn_thug(c.position + Vector2(-20, 0), 1, 20, false, "right", "blocker")
		b.set_meta("entered", true)
		g.make_dizzy(b)
		g._hero_strike += 1
		g.apply_reaction_strike(b, "lean", 1, 1, {"attack_id": g.next_attack_id("s")})
		g._hero_strike -= 1
		var broke2 := false
		for i in 20:
			g.step_smashes(DT)
			g._step_zone2_props(DT, false)
			if not c.intact:
				broke2 = true
				break
		expect(broke2, "a dizzy smash through a citrus crate shatters it")
	D.smash_force = false

	print("scenery_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
