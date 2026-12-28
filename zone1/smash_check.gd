extends SceneTree
# Dizzy + background smash (Mark, 2026-12-28): a guard break leaves the
# Blocker dizzy; the hero's next combo hit smashes him into the background.
# Regulars are knocked out, heavies hurt and drop back in, bosses immune,
# specials don't smash. Off until Kane's art is in (smash_ready()).

var failures := 0
var demo: Node
const DT := 1.0 / 60.0
const BOUNDS := Vector2(60.0, 900.0)


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("smash_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in demo.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	demo.enemies.clear()
	demo.corpses.clear()
	demo.clear_smashes()
	demo.rival_gate = 0.0


func _blocker(at: Vector2, life: int = 20) -> Sprite2D:
	var e: Sprite2D = demo.spawn_thug(at, 1, life, false, "right", "blocker")
	e.set_meta("entered", true)
	e.r_cd = 99.0
	e.flip_h = false
	return e


func _hero_hit(e: Sprite2D) -> bool:
	demo._hero_strike += 1
	var ok: bool = demo.apply_reaction_strike(e, "lean", 1, 1, {"attack_id": demo.next_attack_id("t")})
	demo._hero_strike -= 1
	return ok


func _break_guard(e: Sprite2D) -> void:
	for i in 3:
		for k in 12:
			demo.rival_gate = 0.0
			e.advance(DT, demo.feet, demo.feet, BOUNDS, true)
		_hero_hit(e)


func _step(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		demo.step_smashes(DT)
		t += DT


func _run() -> void:
	var D = preload("res://demo.gd")
	demo = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	demo.load_zone(2)
	demo.feet = Vector2(540, 447)
	demo.refresh()

	# Without Kane's art the feature stays off: the guard break is as before.
	if not (ResourceLoader.exists(D.DIZZY_STARS_PATH) and ResourceLoader.exists(D.SMASH_CRASH_PATH)):
		_clear()
		var p := _blocker(Vector2(600, 447))
		_break_guard(p)
		expect(not demo.is_dizzy(p), "no dizzy state until the art is in")
	D.smash_force = true

	# Guard break -> dizzy, no attacking.
	_clear()
	var b := _blocker(Vector2(600, 447))
	_break_guard(b)
	expect(demo.is_dizzy(b), "the guard break leaves him dizzy")
	expect(b._status_busy(), "a dizzy enemy can't attack")

	# A special or support hit doesn't smash.
	demo._special_strike += 1
	demo._hero_strike += 1
	demo.apply_reaction_strike(b, "lean", 1, 0, {"attack_id": demo.next_attack_id("s")})
	demo._hero_strike -= 1
	demo._special_strike -= 1
	expect(demo.smashes.is_empty(), "a special hit doesn't smash")

	# Regular enemy: the combo hit smashes him into the background and KOs him.
	_clear()
	var r := _blocker(Vector2(600, 447))
	_break_guard(r)
	var kills_before: int = demo.wave_kills
	expect(_hero_hit(r), "the hero's hit on a dizzy enemy lands")
	expect(demo.smashes.size() == 1 and not demo.enemies.has(r), "he is smashed and out of the fight")
	expect(is_instance_valid(demo.smash_pose) and demo.smash_pose.visible and demo.smash_pose.frame == demo.SMASH_POSE_FROM, "the hero plays Kane's smash move from its contact frame")
	var hv = demo._hero_visual()[0]
	expect(is_equal_approx(hv.self_modulate.a, 0.0), "the hero's own sprite steps aside for the smash move")
	var y0: float = r.position.y
	var s0: float = absf(r.scale.y)
	_step(demo.SMASH_TIME * 0.5)
	expect(is_instance_valid(r) and r.position.y < y0 and absf(r.scale.y) < s0, "he flies back into the scenery, shrinking")
	_step(demo.SMASH_TIME * 0.6)
	expect(demo.smashes.is_empty() and demo.crashes.size() == 1, "he crashes against the back wall")
	expect(not demo.smash_pose.visible and is_equal_approx(hv.self_modulate.a, 1.0), "the smash move ends and the hero is back")
	for id in demo.SMASH_POSES:
		var tex: Texture2D = load(demo.SMASH_POSES[id])
		expect(tex != null and tex.get_width() % 5 == 0, "%s has a 5-frame smash sheet" % id)
	expect(demo.wave_kills >= kills_before, "the KO counts")
	await process_frame
	expect(not is_instance_valid(r), "a smashed regular is gone")

	# Heavy: hurt, comes back.
	_clear()
	var h := _blocker(Vector2(600, 447), 20)
	h.set_meta("tough", true)
	_break_guard(h)
	expect(demo.is_dizzy(h), "heavies go dizzy too")
	_hero_hit(h)
	expect(int(h.get_meta("life")) == 20 - demo.SMASH_HEAVY_DMG, "a heavy takes %d (life %d)" % [demo.SMASH_HEAVY_DMG, int(h.get_meta("life"))])
	_step(demo.SMASH_TIME + 0.05)
	expect(is_instance_valid(h) and demo.enemies.has(h) and not h.get_meta("smashing", false), "the heavy drops back into the fight")
	expect(is_equal_approx(h.rotation, 0.0) and h.position.y > demo.STREET_TOP_Y, "he lands upright on the street")

	# Dizziness wears off.
	_clear()
	var w := _blocker(Vector2(600, 447))
	_break_guard(w)
	_step(demo.DIZZY_TIME + 0.1)
	expect(not demo.is_dizzy(w), "the daze wears off after %.1f s" % demo.DIZZY_TIME)

	# Floor attack: a hero's stomp hit on a downed enemy plays Kane's floor move.
	_clear()
	demo.smash_pose_t = -1.0
	var f: Sprite2D = demo.spawn_thug(Vector2(600, 447), 1, 20, false, "right")
	f.set_meta("entered", true)
	demo.apply_reaction_strike(f, "knockdown", 1, 1, {"attack_id": demo.next_attack_id("k"), "duration": 1.2})
	var waited := 0.0
	while waited < 1.0 and not (f.reaction != null and f.reaction.can_accept_stomp()):
		f.advance(DT, demo.feet, demo.feet, BOUNDS, true)
		waited += DT
	expect(f.reaction != null and f.reaction.can_accept_stomp(), "the enemy is down and can be stomped")
	demo._hero_strike += 1
	var stomped: bool = demo.apply_reaction_strike(f, "stomp", 1, 1, {"attack_id": demo.next_attack_id("st")})
	demo._hero_strike -= 1
	expect(stomped and demo.smash_pose.visible and str(demo.smash_pose.texture.resource_path).ends_with("_floor_attack.png"), "the hero plays Kane's floor attack on a downed enemy")
	_step(0.4)
	expect(not demo.smash_pose.visible, "the floor attack ends")
	for id in demo.FLOOR_POSES:
		var ft: Texture2D = load(demo.FLOOR_POSES[id])
		expect(ft != null and ft.get_width() % 5 == 0, "%s has a 5-frame floor attack" % id)

	D.smash_force = false
	print("smash_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
