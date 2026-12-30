extends SceneTree
# Bones Jangles: crew spawn and walking positions follow each zone's live back limit.
var fails := 0

func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	call_deferred("_run")

func _raise(skill: Node2D, foes: Array, y: float, count: int) -> Array:
	for i in foes.size():
		foes[i].remove_from_group("enemies")
	for i in count:
		var foe: Node2D = foes[i]
		foe.add_to_group("enemies")
		foe.global_position = foe.get_canvas_transform().affine_inverse() * Vector2(400.0 + 60.0 * i, y)
	skill.crew.clear()
	skill.raise_crew()
	var ys := []
	for m in skill.crew:
		ys.append((skill.get_global_transform_with_canvas() * m.home).y)
	return ys

func _verify(skill: Node2D, foes: Array, top: float, tag: String) -> void:
	var enemies := get_nodes_in_group("enemies")
	for e in enemies:
		expect(foes.has(e), tag + ": unexpected enemy in test")
	var inputs := [300.0, 370.0, 373.0, 378.0, top, 410.0, 447.0, 500.0, 518.0, 530.0]
	var offsets := [0.0, 24.0, -28.0, -32.0]
	for y in inputs:
		for count in [1, 4]:
			var ys := _raise(skill, foes, y, count)
			expect(ys.size() == 4, tag + ": four crew members raised")
			if ys.size() != 4:
				continue
			for i in 4:
				var want := clampf(y, top, 518.0)
				if count == 1 and i > 0:
					want = clampf(y + offsets[i], top - 5.0, 520.0)
				expect(absf(float(ys[i]) - want) < 0.01, "%s: %d enemies at y %s, crew %d -> %.2f (want %.2f)" % [tag, count, y, i, ys[i], want])

func _make_foes(parent: Node) -> Array:
	var foes := []
	for i in 4:
		var foe := Node2D.new()
		parent.add_child(foe)
		foes.append(foe)
	return foes

func _clear_enemies(keep: Array) -> void:
	for e in get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		if not keep.has(e):
			e.queue_free()

func _walk_step(skill: Node2D, dt: float) -> void:
	# Keep every crew member in its walking phase so many steps can be checked.
	skill.t = 3.5
	for m in skill.crew:
		m.hits = 0
		m.last = -2.0
	skill._process(dt)

func _verify_walk(skill: Node2D, foes: Array, top: float, tag: String) -> void:
	var dt := 1.0 / 60.0
	var tr := skill.get_global_transform_with_canvas()
	for count in [1, 4]:
		# Spawn in the lane, then move the targets behind the back limit.
		for i in foes.size():
			foes[i].remove_from_group("enemies")
		for i in count:
			foes[i].add_to_group("enemies")
			foes[i].global_position = foes[i].get_canvas_transform().affine_inverse() * Vector2(400.0 + 100.0 * i, 450.0)
		skill.t = 1.1
		skill.crew.clear()
		skill.raise_crew()
		expect(skill.crew.size() == 4, tag + ": four crew members raised for walking")
		var behind := top - 20.0
		for i in count:
			foes[i].global_position = foes[i].get_canvas_transform().affine_inverse() * Vector2(400.0 + 100.0 * i, behind)
		var outside := false
		var worst := 9999.0
		for step in 180:
			_walk_step(skill, dt)
			for m in skill.crew:
				var y: float = (tr * m.p).y
				worst = minf(worst, y)
				if y < top - 0.01 or y > 520.01:
					outside = true
		expect(not outside, "%s: %d enemies at y %s, crew walked outside %s..520 (back-most %.2f)" % [tag, count, behind, top, worst])
		for i in skill.crew.size():
			var y: float = (tr * skill.crew[i].p).y
			expect(absf(y - top) < 0.05, "%s: crew %d at %.2f should stop at back limit %s" % [tag, i, y, top])

		# The front of the street is 520 for every walking crew member.
		for i in count:
			foes[i].global_position = foes[i].get_canvas_transform().affine_inverse() * Vector2(400.0 + 100.0 * i, 535.0)
		outside = false
		for step in 180:
			_walk_step(skill, dt)
			for m in skill.crew:
				var y: float = (tr * m.p).y
				if y < top - 0.01 or y > 520.01:
					outside = true
		expect(not outside, "%s: %d enemies in front, crew walked outside %s..520" % [tag, count, top])

		# In-lane targets keep the original movement on every step.
		for target_y in [425.0, 470.0, 500.0]:
			for i in count:
				foes[i].global_position = foes[i].get_canvas_transform().affine_inverse() * Vector2(400.0 + 100.0 * i, 450.0)
			skill.crew.clear()
			skill.raise_crew()
			var expected := []
			for m in skill.crew:
				expected.append(m.p)
			for i in count:
				foes[i].global_position = foes[i].get_canvas_transform().affine_inverse() * Vector2(400.0 + 100.0 * i, target_y)
			var same := true
			for step in 120:
				for i in skill.crew.size():
					var m: Dictionary = skill.crew[i]
					var goal: Vector2 = skill.to_local(m.target.global_position)
					var direction := 1 if goal.x >= expected[i].x else -1
					var stop: Vector2 = goal - Vector2(51 * direction * m.size, -2 if m.slot < 2 else 19)
					var speed := 235 if m.size < 1 else 205
					expected[i] = expected[i].move_toward(stop, speed * dt)
				_walk_step(skill, dt)
				for i in skill.crew.size():
					if skill.crew[i].p.distance_to(expected[i]) > 0.01:
						same = false
			expect(same, "%s: %d enemies, movement toward in-lane y %s is unchanged" % [tag, count, target_y])
	skill.cancel()
	skill.crew.clear()

func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.set_physics_process(false)
	var skill: Node2D = g.bones.skill
	var foes := _make_foes(root)
	var zones := [Vector2i(1, 2), Vector2i(1, 3), Vector2i(6, 2), Vector2i(2, 1)]
	var tops := [380.0, 373.0, 400.0, 373.0]
	for n in zones.size():
		var k: Vector2i = zones[n]
		g.debug_goto(k.x, k.y)
		await process_frame
		_clear_enemies(foes)
		expect(is_equal_approx(g.STREET_TOP_Y, tops[n]), "L%dZ%d back limit %s" % [k.x, k.y, g.STREET_TOP_Y])
		_verify(skill, foes, tops[n], "L%dZ%d" % [k.x, k.y])

	# Read the live value, rather than a value saved when the support was created.
	g.STREET_TOP_Y = 390.0
	_verify(skill, foes, 390.0, "live change")
	g.STREET_TOP_Y = 373.0

	var empty := _raise(skill, foes, 400.0, 0)
	expect(empty.size() == 4, "crew raised with no enemies")
	if empty.size() == 4:
		for i in 4:
			expect(absf(float(empty[i]) - (400.0 + 100.0 * (1 - i % 2))) < 0.01, "default crew position with no enemies")
	_raise(skill, foes, 400.0, 0)

	# Standalone kit and a support whose host has no back limit use 373/368.
	var plain := Node2D.new()
	root.add_child(plain)
	var plain_foes := _make_foes(plain)
	var standalone = load("res://bones/bones.gd").new()
	plain.add_child(standalone)
	standalone.set_process(false)
	_verify(standalone, plain_foes, 373.0, "standalone fallback")
	_raise(standalone, plain_foes, 400.0, 0)
	var wrapper = load("res://bones/support.gd").new()
	plain.add_child(wrapper)
	_verify(wrapper.skill, plain_foes, 373.0, "host without back limit")
	_raise(wrapper.skill, plain_foes, 400.0, 0)

	# Walking uses the kit's real position and scale during a cast.
	skill.t = -1.0
	skill.crew.clear()
	for n in [0, 1]:
		var k: Vector2i = zones[n]
		g.debug_goto(k.x, k.y)
		await process_frame
		_clear_enemies(foes)
		g.bones.cancel()
		skill.t = -1.0
		expect(g.bones.begin_cast(), "L%dZ%d Bones cast" % [k.x, k.y])
		for e in get_nodes_in_group("enemies"):
			e.remove_from_group("enemies")
		_verify_walk(skill, foes, tops[n], "L%dZ%d walking" % [k.x, k.y])

	# Load a default zone before checking a change during walking.
	g.debug_goto(1, 3)
	await process_frame
	_clear_enemies(foes)

	# A crew member already walking must read a newly changed host limit.
	_raise(skill, foes, 450.0, 1)
	foes[0].global_position = foes[0].get_canvas_transform().affine_inverse() * Vector2(400.0, 350.0)
	_walk_step(skill, 1.0 / 60.0)
	g.STREET_TOP_Y = 395.0
	var live_ok := true
	for step in 120:
		_walk_step(skill, 1.0 / 60.0)
		for m in skill.crew:
			if (skill.get_global_transform_with_canvas() * m.p).y < 394.99:
				live_ok = false
	expect(live_ok, "walking reads the host's back limit after spawn")
	skill.cancel()
	skill.crew.clear()
	g.STREET_TOP_Y = 373.0

	for e in get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
	standalone.position = Vector2(120.0, 180.0)
	standalone.scale = Vector2(0.9, 0.9)
	_verify_walk(standalone, plain_foes, 373.0, "standalone fallback walking")
	standalone.position = Vector2.ZERO
	standalone.scale = Vector2.ONE
	_verify_walk(wrapper.skill, plain_foes, 373.0, "host without back limit walking")

	print("bones_lane_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	for foe in foes:
		foe.free()
	plain.free()
	g.free()
	quit(0 if fails == 0 else 1)
