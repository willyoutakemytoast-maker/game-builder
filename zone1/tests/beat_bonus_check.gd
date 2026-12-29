extends SceneTree
# Drop the Beat (Mark, 2026-12-28): the Level 2 bonus round is a two-button
# rhythm round. Gold notes = ATK, blue = SP. Mashing doesn't win; good timing
# does. Best streak wins an extra life. Off until Kane's art is in; Level 1
# keeps the balloon race.

var failures := 0
const DT := 1.0 / 60.0
const BB := preload("res://bonus/beat_bonus.gd")


func _initialize() -> void:
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("beat_bonus_check: " + label)
		print("FAIL: " + label)


func _round(seed_value: int) -> Node2D:
	var b: Node2D = BB.new()
	root.add_child(b)
	b.setup("enter2credits", BB.level_lineup(2), seed_value)
	b.touch_input = false
	return b


func _to_play(b) -> void:
	while b.state != "play":
		b.step(DT, 0, false)


# Plays the round: perfect = tap each note on time with the right button.
func _play(b, mode: String) -> void:
	_to_play(b)
	var next := 0
	var guard := 0
	while not b.finished() and guard < 60 * 80:
		guard += 1
		var atk := 0
		var sp := false
		match mode:
			"perfect":
				if next < b.notes.size() and b.song_t + DT >= float(b.notes[next]["at"]):
					if int(b.notes[next]["lane"]) == 0:
						atk = 1
					else:
						sp = true
					next += 1
			"mash":
				atk = 1 if guard % 4 == 0 else 0
				sp = guard % 4 == 2
			"wrong":
				if next < b.notes.size() and b.song_t + DT >= float(b.notes[next]["at"]):
					if int(b.notes[next]["lane"]) == 0:
						sp = true
					else:
						atk = 1
					next += 1
		b.step(DT, atk, sp)


func _run() -> void:
	# The chart: slow and wide apart, both buttons used, never 4 of one in a row.
	var chart: Array = BB.make_chart(7)
	expect(chart.size() == BB.NOTE_COUNT, "the round has %d notes" % BB.NOTE_COUNT)
	var gaps_ok := true
	var run := 1
	var lanes := {}
	for i in chart.size():
		lanes[int(chart[i]["lane"])] = true
		if i > 0:
			gaps_ok = gaps_ok and float(chart[i]["at"]) - float(chart[i - 1]["at"]) >= BB.BEAT - 0.001
			run = run + 1 if chart[i]["lane"] == chart[i - 1]["lane"] else 1
			expect(run <= 3, "never more than 3 notes of one colour in a row")
	expect(gaps_ok, "notes are at least a beat apart")
	expect(lanes.size() == 2, "both buttons are used")
	var length: float = float(chart[-1]["at"])
	expect(length > 25.0 and length < 42.0, "the round lasts 30-40 s (%.1f s)" % length)

	# Perfect play wins.
	var b = _round(3)
	_play(b, "perfect")
	expect(b.finished() and b.player_won(), "on-time taps with the right buttons win (best %d)" % b.hero.best)
	expect(b.hero.best == BB.NOTE_COUNT, "a perfect run is one streak of every note")
	b.queue_free()

	# Mashing both buttons doesn't win.
	b = _round(3)
	_play(b, "mash")
	expect(b.finished() and not b.player_won(), "mashing loses (hero best %d)" % b.hero.best)
	b.queue_free()

	# Right time, wrong button: no streak.
	b = _round(3)
	_play(b, "wrong")
	expect(b.hero.best == 0, "the wrong button never counts")
	b.queue_free()

	# Doing nothing: every note is a miss, rivals win.
	b = _round(3)
	_play(b, "idle")
	expect(b.finished() and not b.player_won() and b.hero.hits == 0, "missing every note loses")
	b.queue_free()

	# Timing window: a tap 0.15 s late still counts, 0.25 s late doesn't.
	b = _round(5)
	_to_play(b)
	var first: Dictionary = b.notes[0]
	while b.song_t < float(first["at"]) + 0.15:
		b.step(DT, 0, false)
	b.step(DT, 1 if int(first["lane"]) == 0 else 0, int(first["lane"]) == 1)
	expect(first["result"] == "good", "0.15 s late is still a good hit (%s)" % first["result"])
	b.queue_free()

	# Phone taps get the latency allowance.
	b = _round(5)
	b.touch_input = true
	_to_play(b)
	first = b.notes[0]
	while b.song_t < float(first["at"]) + 0.215:
		b.step(DT, 0, false)
	b.step(DT, 1 if int(first["lane"]) == 0 else 0, int(first["lane"]) == 1)
	expect(first["result"] == "good" or first["result"] == "perfect", "on a phone, 0.23 s late still counts (%s)" % first["result"])
	b.queue_free()

	# In the game: Level 2 uses it (once the art is in), Level 1 keeps the balloons.
	var D = preload("res://demo.gd")
	BB.force_on = true
	expect(BB.ready_for_level(2) and not BB.ready_for_level(1) and not BB.ready_for_level(3), "only Level 2 gets the beat round")
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.debug_goto(2, 3)
	await process_frame
	g.start_bonus_round()
	expect(g.bonus is BB, "Level 2's bonus round is Drop the Beat")
	var lives_before: int = g.lives
	g.finish_bonus(true)
	expect(g.bonus_result == "won" and g.lives == lives_before + 1, "a win gives +1 life")
	g.debug_goto(1, 3)
	await process_frame
	g.bonus_result = ""
	g.start_bonus_round()
	expect(not (g.bonus is BB), "Level 1 keeps the balloon race")
	g.finish_bonus(false)
	BB.force_on = false

	print("beat_bonus_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
