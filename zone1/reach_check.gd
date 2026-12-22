extends SceneTree
# Hero reach: one rule for every playable character. A hit lands once the
# weapon's tip (measured from the attack art) reaches the FRONT of the enemy's
# body; an enemy pressed up against the hero counts; an enemy clearly behind,
# beyond the tip, or off the lane does not. The lane is never tighter than the
# thugs' own punch lane. Breakables follow each hero's own reach; Bowman's
# daggers break them in flight. Kyubi hits all round inside his fox orbit.

var failures := 0
var game: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("reach_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	game.enemies.clear()
	game.corpses.clear()
	game.kyubi_struck.clear()


func _foe(at: Vector2) -> Sprite2D:
	var e: Sprite2D = game.spawn_thug(at, 1, 20, false, "right", "standard")
	e.position = at
	game.apply_depth_scale(e, at.y)
	e.set_meta("entered", true)
	return e


func _strike(hero: String, n: int) -> void:
	match hero:
		"enter2credits": game.silver_hit(n - 1)
		"mags_noctis": game.mags_hit(n)
		"comet_eclipse": game.comet_hit(n)
		"e_va": game.eva_hit(n)
		"dark_kyubi": game.kyubi_strike(n, game.kyubi_sprite.HEIGHT_PX * 0.5 * n)


func _tip_world(hero: String, y: float) -> float:
	var sc: float = game.depth_scale(y)
	if hero == "enter2credits":
		return game.REACH[0] * sc
	return game.hero_tip(1) * sc


func _run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.load_zone(1)

	for hero in ["enter2credits", "mags_noctis", "comet_eclipse", "e_va"]:
		game.select_character(hero)
		for lane_y in [384.0, 447.0, 510.0]:
			for side in [1, -1]:
				_clear()
				game.feet = Vector2(900.0, lane_y)
				game.hero.flip_h = side < 0
				game.refresh()
				var sc: float = game.depth_scale(lane_y)
				var half: float = game.ENEMY_BODY_HALF * sc
				var tip := _tip_world(hero, lane_y)
				var edge := _foe(Vector2(900.0 + side * (tip + half - 3.0), lane_y))
				var beyond := _foe(Vector2(900.0 + side * (tip + half + 8.0), lane_y))
				var hugging := _foe(Vector2(900.0 - side * (half * 0.5), lane_y))
				var behind := _foe(Vector2(900.0 - side * (half + 12.0), lane_y))
				var lane_ok := _foe(Vector2(900.0 + side * tip * 0.5, lane_y + 20.0))
				var lane_off := _foe(Vector2(900.0 + side * tip * 0.5, lane_y + 70.0))
				_strike(hero, 1)
				var tag := "%s lane %d side %d" % [hero, int(lane_y), side]
				expect(int(edge.get_meta("life")) < 20, tag + ": tip reaching the front of the body hits")
				expect(int(beyond.get_meta("life")) == 20, tag + ": just beyond tip + body misses")
				expect(int(hugging.get_meta("life")) < 20, tag + ": an enemy pressed against the hero is hit")
				expect(int(behind.get_meta("life")) == 20, tag + ": an enemy clearly behind is not hit")
				expect(int(lane_ok.get_meta("life")) < 20, tag + ": 20 px off the lane still hits (thugs punch within 18)")
				expect(int(lane_off.get_meta("life")) == 20, tag + ": the next lane over is not hit")

	# Kyubi: the fox orbit, all round him.
	game.select_character("dark_kyubi")
	for n in [1, 2, 3]:
		_clear()
		game.feet = Vector2(900.0, 447.0)
		game.refresh()
		var sc: float = game.depth_scale(447.0)
		var half: float = game.ENEMY_BODY_HALF * sc
		var r: float = game.kyubi_sprite.HEIGHT_PX * 0.5 * n * sc
		var across: float = r + game.KYUBI_FOX_HALF * sc + half
		var front := _foe(Vector2(900.0 + across - 3.0, 447.0))
		var back := _foe(Vector2(900.0 - across + 3.0, 447.0))
		var far := _foe(Vector2(900.0 + across + 8.0, 447.0))
		var other_lane := _foe(Vector2(900.0, 447.0 + r * 0.38 + 22.0 + 10.0))
		game.kyubi_struck.clear()
		_strike("dark_kyubi", n)
		expect(int(front.get_meta("life")) < 20 and int(back.get_meta("life")) < 20, "kyubi stage %d: foxes hit in front and behind at the orbit edge" % n)
		expect(int(far.get_meta("life")) == 20, "kyubi stage %d: beyond the orbit misses" % n)
		expect(int(other_lane.get_meta("life")) == 20, "kyubi stage %d: outside the orbit's depth misses" % n)
	# Kyubi stage 1 hits a thug at normal fighting distance (thugs stop at 58 px).
	_clear()
	var close := _foe(Vector2(900.0 + 58.0, 447.0))
	game.kyubi_struck.clear()
	_strike("dark_kyubi", 1)
	expect(int(close.get_meta("life")) < 20, "kyubi stage 1 reaches a thug at its punching distance")

	# Bosses are wider than thugs: the reach rule uses their own body width.
	game.select_character("mags_noctis")
	for pair in [["Menoga", game.MenogaScript, 53.0], ["Axel Graves", game.BreakerScript, 46.0]]:
		_clear()
		game.feet = Vector2(900.0, 447.0)
		game.hero.flip_h = false
		game.refresh()
		var boss: Sprite2D = pair[1].new()
		boss.setup(game, 1)
		game.get_node("Actors").add_child(boss)
		game.apply_depth_scale(boss, 447.0)
		game.enemies.append(boss)
		var sc: float = game.depth_scale(447.0)
		var bh: float = float(pair[2]) * absf(boss.scale.x)
		expect(absf(game.enemy_body_half(boss) - bh) < 0.01, "%s has its own body width (%.1f)" % [pair[0], game.enemy_body_half(boss)])
		var tip: float = game.hero_tip(1) * sc
		boss.position = Vector2(900.0 + tip + bh - 3.0, 447.0)
		expect(game.targets_in_forward_box(game.feet, 1, game.hero_tip(1), 18.0).has(boss), "%s: the sword reaching the front of her/his body hits" % pair[0])
		boss.position = Vector2(900.0 + tip + bh + 8.0, 447.0)
		expect(not game.targets_in_forward_box(game.feet, 1, game.hero_tip(1), 18.0).has(boss), "%s: beyond the body misses" % pair[0])
		game.enemies.erase(boss)
		boss.queue_free()

	# Breakables: each hero's own reach; Bowman's daggers break them in flight.
	game.load_zone(1)
	_clear()
	for hero in ["enter2credits", "mags_noctis", "comet_eclipse", "e_va", "dark_kyubi"]:
		game.select_character(hero)
		var p: Node2D = null
		for q in game.zone2_props:
			if is_instance_valid(q) and q.intact:
				p = q
				break
		expect(p != null, "zone 1 has a breakable")
		if p == null:
			continue
		var ph: float = p.intact_half_width()
		var sc: float = game.depth_scale(p.position.y)
		var tip: float = (game.kyubi_sprite.HEIGHT_PX * 0.5 + game.KYUBI_FOX_HALF) * sc if hero == "dark_kyubi" else _tip_world(hero, p.position.y)
		game.feet = Vector2(p.position.x - (tip + ph - 4.0), p.position.y)
		game.hero.flip_h = false
		game.refresh()
		expect(game.hero_reaches_prop(p), "%s reaches a breakable at the tip of its attack" % hero)
		game.feet = Vector2(p.position.x - (tip + ph + 10.0), p.position.y)
		game.refresh()
		expect(not game.hero_reaches_prop(p), "%s doesn't reach a breakable beyond its attack" % hero)
	game.select_character("bowman")
	var target: Node2D = null
	for q in game.zone2_props:
		if is_instance_valid(q) and q.intact:
			target = q
			break
	var hp_before: int = int(target.hp) if "hp" in target else -1
	game.feet = Vector2(target.position.x - 220.0, target.position.y)
	game.hero.flip_h = false
	game.refresh()
	game.bowman_fire(1)
	for i in 90:
		game.step_daggers(DT)
	var hp_after: int = int(target.hp) if "hp" in target else -1
	expect(not target.intact or hp_after < hp_before, "Bowman's daggers break props they fly into (hp %d -> %d)" % [hp_before, hp_after])

	print("REACH_CHECK_OK" if failures == 0 else "REACH_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
