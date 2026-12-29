extends SceneTree
# Bonus round (bonus/balloon_bonus.gd): balloon pump race after the boss.
# Mashing wins and gives one extra life; doing nothing or mashing slowly loses
# to the level's rivals; presses before PUMP! and held buttons don't count.

const BalloonBonus := preload("res://bonus/balloon_bonus.gd")
const Characters := preload("res://characters.gd")
const DT := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("balloon_check: " + label)
		print("FAIL: " + label)


func make(hero_id: String) -> Node2D:
	var b = BalloonBonus.new()
	root.add_child(b)
	b.setup(hero_id, BalloonBonus.level_lineup(1), 7)
	return b


# Run the race with the hero pressing `rate` times a second. Returns seconds
# of pumping until a balloon popped.
func race(b, rate: float, max_s: float = 20.0) -> float:
	var acc := 0.0
	var n := 0
	while b.state != "result" and b.state != "done" and n < int(max_s / DT):
		var presses := 0
		if b.state == "pump":
			acc += rate * DT
			presses = int(acc)
			acc -= presses
		b.step(DT, presses)
		n += 1
	return b.pump_t


func _clear_street(g) -> void:
	g.waves = []
	for e in g.enemies.duplicate():
		g.hit_enemy(e, 99)
	g.enemies.clear()


func _run() -> void:
	# --- the race on its own
	var b = make(Characters.ENTER2CREDITS_ID)
	expect(b.racers.size() == 3 and b.racers[2].is_hero, "kit lineup: Axel, Menoga, then the hero")
	expect(b.racers[0].name == "AXEL GRAVES" and b.racers[1].name == "MENOGA", "Level 1 rivals: Axel Graves and Menoga")
	# Presses during the intro and the count don't pump.
	for i in int((b.INTRO_TIME + b.COUNT_TIME) / DT) - 2:
		b.step(DT, 3)
	expect(b.state == "count" and b.hero_racer.air == 0.0, "presses before PUMP! don't count")
	var secs := race(b, 8.0)
	expect(b.player_won(), "mashing 8 a second wins (popped after %.1f s)" % secs)
	expect(b.hero_racer.popped and not b.racers[1].popped, "the winner's balloon pops first")
	for i in int(b.RESULT_TIME / DT) + 2:
		b.step(DT, 0)
	expect(b.racers[0].popped and b.racers[1].popped, "the others pop a moment later")
	expect(b.finished(), "the round finishes after the result")
	b.queue_free()

	b = make(Characters.MAGS_NOCTIS_ID)
	secs = race(b, 0.0)
	expect(not b.player_won() and b.winner != null, "doing nothing loses")
	expect(b.winner.name == "MENOGA", "Menoga is the faster rival (%s won after %.1f s)" % [b.winner.name, secs])
	expect(secs > 5.0 and secs < 8.5, "a rival pops in 5 to 8.5 s (%.1f)" % secs)
	b.queue_free()

	b = make(Characters.BOWMAN_ID)
	race(b, 4.0)
	expect(not b.player_won(), "mashing 4 a second is too slow")
	b.queue_free()

	b = make(Characters.EVA_ID)
	race(b, 6.0)
	expect(b.player_won(), "a steady 6 a second beats both rivals")
	b.queue_free()

	# Stopping lets air leak out.
	b = make(Characters.COMET_ECLIPSE_ID)
	for i in int((b.INTRO_TIME + b.COUNT_TIME) / DT) + 2:
		b.step(DT, 0)
	for i in 10:
		b.step(DT, 1)
	var full: float = b.hero_racer.air
	for i in 60:
		b.step(DT, 0)
	expect(b.hero_racer.air < full, "air leaks out when you stop pumping")
	b.queue_free()

	# Every contestant has the kit's art and layout.
	expect(BalloonBonus.roster().size() >= 8, "roster.json loads")
	for id in Characters.ids():
		b = make(id)
		for r in b.racers:
			expect(r.pump_tex != null and r.cheer_tex != null and r.lose_tex != null and r.balloon_tex != null, "%s: pump, cheer, lose and balloon art" % r.key)
			expect(BalloonBonus.roster().has(r.key), "%s is in roster.json" % r.key)
			expect(r.pump_tex.get_width() == r.cell.x * 4 and r.pump_tex.get_height() == r.cell.y, "%s: 4-frame pump strip matches its cell" % r.key)
		b.queue_free()

	# --- in the game: after walking into the club
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	for won in [true, false]:
		g.load_zone(3, true)
		_clear_street(g)
		g.bonus_result = ""
		g.lives = 2
		g.gate_state = "open"
		g.zone3_street.set_open(1.0)
		g.feet = Vector2(g.zone3_street.GATE_X, g.STREET_TOP_Y)
		var done := [false]
		var cb := func(): done[0] = true
		g.level_completed.connect(cb)
		g._process(DT)
		expect(g.bonus_active() and g.gate_state == "bonus", "reaching the open doors starts the bonus round")
		expect(not done[0], "the results wait for the bonus round")
		var t0: float = g.level_time
		var acc := 0.0
		var n := 0
		while g.bonus_active() and n < 30 * 60:
			if g.bonus.racing():
				acc += (8.0 if won else 0.0) * DT
				g.yo_taps = int(acc)
				acc -= int(acc)
			g._process(DT)
			n += 1
		expect(g.gate_state == "entering", "after the race the hero walks in")
		for i in 150:
			g._process(DT)
		expect(g.gate_state == "complete" and done[0], "the results follow the bonus round")
		expect(g.level_time - t0 < 3.0, "the level clock stops during the bonus round (%.1f s)" % (g.level_time - t0))
		if won:
			expect(g.lives == 3 and g.bonus_result == "won", "winning gives an extra life (lives %d)" % g.lives)
		else:
			expect(g.lives == 2 and g.bonus_result == "lost", "losing gives nothing (lives %d)" % g.lives)
		expect(g.bonus_layer == null, "the bonus scene is cleaned up")
		g.level_completed.disconnect(cb)
	# Restarting the zone does not offer the race again.
	g.load_zone(3, true)
	_clear_street(g)
	g.gate_state = "open"
	g.feet = Vector2(g.zone3_street.GATE_X, g.STREET_TOP_Y)
	g._process(DT)
	expect(not g.bonus_active() and g.gate_state == "entering", "one race per level: no replay for more lives")
	# A new run from the results screen starts fresh.
	g.load_zone(1)
	expect(g.bonus_result == "" and g.lives == g.START_LIVES, "a new run starts with the usual lives")

	print("balloon_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
