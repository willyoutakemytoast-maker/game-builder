extends SceneTree
# AXEL GRAVES ("Breaker"), Zone 2 mini-boss: spawns in wave 6, every move hits
# or misses correctly, he picks up and throws real props, sheds the vest at
# half HP, reacts to hydrant / fusebox / launches, and drops a lucky crate.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("breaker_check: " + label)


func _step(demo: Node, s: float) -> void:
	for _i in int(ceil(s / DT)):
		demo._process(DT)


func _until(demo: Node, cond: Callable, max_s: float) -> bool:
	var n := 0
	while not cond.call() and n < int(max_s / DT):
		demo._process(DT)
		n += 1
	return cond.call()


func _arrange(demo: Node, b: Sprite2D, bp: Vector2, pp: Vector2) -> void:
	for e in demo.enemies.duplicate():
		if e != b:
			demo.enemies.erase(e)
			e.queue_free()
	b.position = bp
	b._enter("idle")
	b.play("guard")
	b.cooldown = 99.0
	b.flip_h = pp.x > bp.x
	demo.feet = pp
	demo.hp = demo.MAX_HP
	demo.hurt = 0.0
	demo.player_launch_time = 0.0
	if demo.hero_react.active():
		demo.hero_react.cancel()
	demo.refresh()


func _move(demo: Node, b: Sprite2D, s: String, clip: String) -> void:
	b._enter(s)
	b.play(clip)
	_until(demo, func(): return b.state == "rest" or b.state == "idle", 4.0)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	demo.load_zone(2)
	demo.wave_index = 5
	demo.feet = Vector2(2170, 447)
	demo.refresh()
	var b: Sprite2D = demo.breaker
	expect(is_instance_valid(b) and b.is_boss_body(), "wave 6 spawns Breaker")
	expect(str(b.get_meta("rank")) == "miniboss" and str(b.get_meta("boss_name")) == "AXEL GRAVES", "mini-boss AXEL GRAVES")
	expect(b.texture.get_size() == Vector2(224, 192) and b.clip == "vest_guard", "starts in vest_guard with 224 x 192 frames")

	# Steel Knuckles: 1 + 1 + 2, heavy knocks down.
	_arrange(demo, b, Vector2(2000, 447), Vector2(1935, 447))
	_move(demo, b, "knuckles", "steel_knuckles")
	expect(demo.hp == demo.MAX_HP - 4, "Steel Knuckles deals 1 + 1 + 2 (hp %d)" % demo.hp)
	_arrange(demo, b, Vector2(2000, 447), Vector2(1935, 510))
	_move(demo, b, "knuckles", "steel_knuckles")
	expect(demo.hp == demo.MAX_HP, "Steel Knuckles misses another lane")

	# Shoulder Check: 3 once, moving forward between charge and stop.
	_arrange(demo, b, Vector2(2300, 447), Vector2(2120, 447))
	var start_x: float = b.position.x
	b.charge_hit = false
	_move(demo, b, "charge", "shoulder_check")
	expect(demo.hp == demo.MAX_HP - 3, "Shoulder Check deals 3 once (hp %d)" % demo.hp)
	expect(start_x - b.position.x > 100.0, "he charges forward (%.0f px)" % (start_x - b.position.x))

	# Concrete Crusher: oval shockwave 44 px ahead.
	_arrange(demo, b, Vector2(2000, 447), Vector2(1900, 460))
	_move(demo, b, "crusher", "concrete_crusher")
	expect(demo.hp == demo.MAX_HP - 3, "Concrete Crusher hits inside the oval (hp %d)" % demo.hp)
	_arrange(demo, b, Vector2(2000, 447), Vector2(1900, 510))
	_move(demo, b, "crusher", "concrete_crusher")
	expect(demo.hp == demo.MAX_HP, "Concrete Crusher misses outside the oval")

	# Headbutt: grab on contact, 2 on release; miss cancels.
	_arrange(demo, b, Vector2(2000, 447), Vector2(1945, 447))
	b._enter("headbutt")
	b.play("headbutt")
	_step(demo, 0.2)
	expect(demo.boss_holding and demo.hero_react.mode == "held", "headbutt grabs on contact")
	_until(demo, func(): return b.state == "rest", 2.0)
	expect(demo.hp == demo.MAX_HP - 2 and not demo.boss_holding, "headbutt deals 2 and lets go (hp %d)" % demo.hp)
	_arrange(demo, b, Vector2(2000, 447), Vector2(1850, 447))
	b._enter("headbutt")
	b.play("headbutt")
	_step(demo, 0.2)
	expect(not demo.boss_holding and b.state == "rest", "missed grab cancels")

	# Barrel / crate toss: walks to a real prop, it vanishes on lift, the throw hits for 2.
	_arrange(demo, b, Vector2(1780, 447), Vector2(2150, 447))
	var crate: Node2D = demo.breaker_find_prop(b.position, 400.0)
	expect(crate != null, "finds a crate or barrel in the arena")
	if crate != null:
		var kind: String = str(crate.kind)
		b.target_prop = crate
		b._enter("fetch")
		expect(_until(demo, func(): return b.state == "toss", 4.0), "walks to the %s and starts the toss" % kind)
		_until(demo, func(): return not is_instance_valid(crate) or not demo.zone2_props.has(crate), 2.0)
		expect(not demo.zone2_props.has(crate), "lifted prop leaves the street")
		demo.feet = Vector2(b.position.x + float(b.facing()) * 200.0, b.position.y)
		demo.refresh()
		_until(demo, func(): return demo.hp < demo.MAX_HP, 3.0)
		expect(demo.hp == demo.MAX_HP - 2, "thrown %s hits for 2 (hp %d)" % [kind, demo.hp])

	# Reactions: hydrant -> stagger, fusebox -> shock, finisher -> launch then land.
	_arrange(demo, b, Vector2(2000, 447), Vector2(1700, 390))
	demo.apply_reaction_strike(b, "lean", 1, 0, {"attack_id": demo.next_attack_id("hydrant_jet")})
	expect(b.state == "stagger", "hydrant jet staggers him")
	_arrange(demo, b, Vector2(2000, 447), Vector2(1700, 390))
	b.apply_shock(true)
	expect(b.state == "shock" and b.clip.ends_with("shock"), "fusebox shocks him")
	_arrange(demo, b, Vector2(2000, 447), Vector2(1700, 390))
	b.launch_immune = 0.0
	demo.apply_reaction_strike(b, "launch", 1, 0, {"attack_id": demo.next_attack_id("fin")})
	expect(b.state == "launch", "finisher launches him")
	expect(_until(demo, func(): return b.state == "land", 1.5), "lands after the launch")
	demo.apply_reaction_strike(b, "launch", 1, 0, {"attack_id": demo.next_attack_id("fin")})
	expect(b.state != "launch", "no second launch right away")

	# Half HP: sheds the vest and switches to rage clips.
	_arrange(demo, b, Vector2(2000, 447), Vector2(1700, 390))
	b.set_meta("life", 12)
	_step(demo, 0.05)
	expect(b.state == "shed" and b.clip == "vest_shed_vest", "sheds the vest at half HP")
	_until(demo, func(): return b.state != "shed", 3.0)
	expect(b.rage and b.clip.begins_with("rage_"), "rage clips after the vest comes off (%s)" % b.clip)

	# KO: rage_defeat plays once and drops a lucky crate.
	_arrange(demo, b, Vector2(2000, 447), Vector2(1700, 390))
	var before := 0
	for p in demo.zone2_props:
		if is_instance_valid(p) and str(p.kind) == "lucky_crate":
			before += 1
	demo.hit_enemy(b, 999)
	expect(b.is_dead and b.clip == "rage_defeat", "plays rage_defeat")
	_step(demo, 2.0)
	var after := 0
	for p in demo.zone2_props:
		if is_instance_valid(p) and str(p.kind) == "lucky_crate" and p.intact:
			after += 1
	expect(after == before + 1, "drops a lucky crate on KO")
	expect(demo.support_drops.is_empty(), "no extra support drop on top of the lucky crate")

	if failures == 0:
		print("PASS breaker_check")
	else:
		print("FAIL breaker_check: %d" % failures)
	quit(1 if failures > 0 else 0)
