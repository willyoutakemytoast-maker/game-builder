extends SceneTree
# Rivals (Rivals-Reactions kit): Knife, Blocker, Acrobat, Charger, Bottle.
# Art and layout load per type; each telegraphed attack works; the Blocker's
# guard; hazards end with their owner; attack turns; burns and shocks use the
# rival's own art.

var failures := 0
var demo: Node
const DT := 1.0 / 60.0
const BOUNDS := Vector2(60.0, 900.0)


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("rivals_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in demo.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	demo.enemies.clear()
	demo.corpses.clear()
	demo.rival_gate = 0.0


func _rival(id: String, at: Vector2) -> Sprite2D:
	var e: Sprite2D = demo.spawn_thug(at, 1, 20, false, "right", id)
	e.set_meta("entered", true)
	e.r_cd = 0.0
	return e


# Step one rival against a player standing at `player`; returns hits landed.
func _run_for(e: Sprite2D, player: Vector2, seconds: float) -> int:
	var hits := 0
	var t := 0.0
	while t < seconds:
		demo.rival_gate = maxf(0.0, demo.rival_gate - DT)
		if e.advance(DT, player, player, BOUNDS, true):
			hits += 1
		t += DT
	return hits


func _run() -> void:
	preload("res://demo.gd").smash_off = true   # plain guard break here; smash_check covers the dizzy smash
	demo = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	demo.load_zone(2)

	# Art: every rival loads its own full sheet set at the rivals' layout.
	for id in demo.EnemyArchetypesRef.RIVAL_IDS.filter(func(x): return not demo.EnemyArchetypesRef.is_kit_enemy(x)):   # Level 1 rivals (crabs: level3_check)
		_clear()
		var e := _rival(id, Vector2(600, 447))
		expect(e.has_method("rival_is_active"), "%s spawns as a rival" % id)
		expect(e._fallback_material == null, "%s uses its own sheets (no palette fallback)" % id)
		e.guard()
		expect(e.hframes == 4 and e.vframes == 1 and e.texture.get_size() == Vector2(640, 128), "%s attack sheet is 4x1 of 160x128" % id)
		expect(e.offset == Vector2(0, -61), "%s stands on the foot pivot (80,125)" % id)
		expect(e.shock_sheet != null, "%s has its own shock strip" % id)
		expect(demo._burn_kind(e) == StringName(id.capitalize()), "%s burns with its own art" % id)

	# Knife: warns ~0.78 s, then the knife flies down the lane.
	_clear()
	var k := _rival("knife", Vector2(700, 447))
	var player := Vector2(420, 447)
	_run_for(k, player, 0.1)
	expect(k.r_mode == "warn", "knife: warns before throwing (%s)" % k.r_mode)
	_run_for(k, player, 0.75)
	expect(k.knife_on, "knife: the knife is thrown after the warning")
	var hits := _run_for(k, player, 1.0)
	expect(hits >= 1, "knife: the knife hits a player in its lane")
	_clear()
	k = _rival("knife", Vector2(700, 447))
	_run_for(k, Vector2(420, 447), 0.9)          # warn and throw at the lane
	expect(_run_for(k, Vector2(420, 510), 1.0) == 0, "knife: stepping out of the lane dodges it")

	# Blocker: frontal hero hits are guarded; from behind they land; fire too.
	_clear()
	var b := _rival("blocker", Vector2(600, 447))
	b.flip_h = false                              # faces left
	demo.feet = Vector2(540, 447)                 # in front of him
	demo.refresh()
	demo._hero_strike += 1
	var blocked: bool = not demo.apply_reaction_strike(b, "lean", 1, 1, {"attack_id": demo.next_attack_id("t")})
	demo._hero_strike -= 1
	expect(blocked and int(b.get_meta("life")) == 20, "blocker: a hero hit from the front is guarded")
	demo.feet = Vector2(660, 447)                 # behind him
	demo.refresh()
	demo._hero_strike += 1
	demo.apply_reaction_strike(b, "lean", -1, 1, {"attack_id": demo.next_attack_id("t")})
	demo._hero_strike -= 1
	expect(int(b.get_meta("life")) == 19, "blocker: a hit from behind lands")
	b.reaction.reset()
	b.stunned = 0.0
	demo.feet = Vector2(540, 447)
	demo.refresh()
	demo.fire_strike(b, 2, 1, false)
	expect(int(b.get_meta("life")) == 17, "blocker: fire and supports get through the guard")

	# Guard break: three blocked hits in a row open his guard; the next hit lands.
	_clear()
	var g := _rival("blocker", Vector2(600, 447))
	g.flip_h = false
	demo.feet = Vector2(540, 447)
	demo.refresh()
	var landed := 0
	for i in 4:
		g.r_cd = 99.0          # hold his punch: only the guard is tested here
		_run_for(g, demo.feet, 0.2)
		demo._hero_strike += 1
		if demo.apply_reaction_strike(g, "lean", 1, 1, {"attack_id": demo.next_attack_id("t")}):
			landed += 1
		demo._hero_strike -= 1
		if i == 1:
			expect(g.guard_up(), "blocker: guard still up after two blocks")
		if i == 2:
			expect(not g.guard_up() and g.guard_broken > 0.0, "blocker: the third blocked hit breaks his guard")
	expect(landed == 1 and int(g.get_meta("life")) == 19, "blocker: the hit after a guard break lands (%d landed)" % landed)
	_clear()
	var g2 := _rival("blocker", Vector2(600, 447))
	g2.flip_h = false
	for i in 3:
		g2.r_cd = 99.0
		_run_for(g2, demo.feet, 1.5)   # too slow: the chain resets between blocks
		demo._hero_strike += 1
		demo.apply_reaction_strike(g2, "lean", 1, 1, {"attack_id": demo.next_attack_id("t")})
		demo._hero_strike -= 1
	expect(g2.guard_up() and int(g2.get_meta("life")) == 20, "blocker: spaced-out pokes don't break the guard")

	# Acrobat: marks the spot, leaps onto it and hits.
	_clear()
	var a := _rival("acrobat", Vector2(560, 447))
	hits = _run_for(a, Vector2(420, 447), 1.4)
	expect(hits >= 1, "acrobat: the leap lands on the marked spot and hits")

	# Charger: rushes to the wall and stands winded (the punish window).
	_clear()
	var c := _rival("charger", Vector2(700, 447))
	hits = _run_for(c, Vector2(420, 447), 0.85 + 0.9)
	var saw_winded := false
	for i in 60:
		_run_for(c, Vector2(420, 447), DT)
		saw_winded = saw_winded or c.r_mode == "winded"
	expect(hits >= 1, "charger: the rush hits a player in the lane")
	expect(absf(c.position.x - BOUNDS.x) < 1.0 or saw_winded, "charger: rushes on to the wall")
	expect(saw_winded or c.r_cd > 0.0, "charger: stands winded after the rush")

	# Bottle: lobs at the marked spot; the fire burns there for 1.6 s and ends
	# if the thrower is defeated.
	_clear()
	var bt := _rival("bottle", Vector2(700, 447))
	player = Vector2(440, 447)
	_run_for(bt, player, 0.75 + 0.72 + 0.05)
	expect(bt.fire_on and bt.fire_at.distance_to(player) < 2.0, "bottle: a fire patch lands on the marked spot")
	expect(_run_for(bt, player, 0.5) >= 1, "bottle: the fire hurts a player standing in it")
	expect(_run_for(bt, player + Vector2(120, 0), 0.3) == 0, "bottle: stepping off the fire is safe")
	demo.hit_enemy(bt, 99)
	expect(not bt.fire_on, "bottle: the fire goes out when the thrower is defeated")

	# Attack turns: Zone 1 allows one rival attack at a time, later zones two;
	# starts are at least 0.65 s apart.
	for zone in [1, 2]:
		demo.load_zone(zone)
		_clear()
		var rs: Array = []
		for i in 3:
			rs.append(_rival(["knife", "bottle", "charger"][i], Vector2(700 + i * 30, 447)))
		var max_busy := 0
		var last_start := -10.0
		var min_gap := 99.0
		var t := 0.0
		while t < 8.0:
			demo.rival_gate = maxf(0.0, demo.rival_gate - DT)
			var before_gate: float = demo.rival_gate
			for r in rs:
				r.advance(DT, Vector2(400, 447), Vector2(400, 447), BOUNDS, true)
			if demo.rival_gate > before_gate:
				min_gap = minf(min_gap, t - last_start)
				last_start = t
			var busy := 0
			for r in rs:
				if r.rival_is_active():
					busy += 1
			max_busy = maxi(max_busy, busy)
			t += DT
		var limit: int = 1 if zone == 1 else 2
		expect(max_busy <= limit, "zone %d: at most %d rival attack(s) at once (saw %d)" % [zone, limit, max_busy])
		expect(min_gap >= 0.64, "zone %d: attack starts at least 0.65 s apart (%.2f)" % [zone, min_gap])

	# Burn: own fall art, then the 7-frame face-up get-up over its recovery time.
	demo.load_zone(2)
	_clear()
	var kb := _rival("blocker", Vector2(600, 447))
	demo.fire_strike(kb, 0, 1, false)
	var bn = kb.get_meta("burn_node")
	expect(bn.kind == &"Blocker", "blocker burns with the Blocker art")
	expect(absf(demo.burn_getup_time(kb) - 1.2) < 0.01, "blocker's get-up takes his 1.2 s")
	var tt := 0.0
	while demo.is_burning(kb) and tt < 5.0:
		if kb.reaction.is_active():
			kb.advance_knockdown(DT)
		demo.step_burns(DT)
		tt += DT
	expect(absf(tt - (demo.BURN_TIME + 1.2)) < 0.06, "blocker: burn + get-up runs its full time (%.2f s)" % tt)

	# Shock: the rival's own one-row strip.
	_clear()
	var sk := _rival("knife", Vector2(600, 447))
	expect(sk.apply_shock(false), "knife can be shocked")
	expect(sk.shock_fx.vframes == 1 and sk.shock_fx.texture == sk.shock_sheet, "knife's shock uses its own strip")

	print("RIVALS_CHECK_OK" if failures == 0 else "RIVALS_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
