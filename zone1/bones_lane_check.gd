extends SceneTree
# Bones Jangles: crew spawn positions follow each zone's live back limit.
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

	print("bones_lane_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	for foe in foes:
		foe.free()
	plain.free()
	g.free()
	quit(0 if fails == 0 else 1)
