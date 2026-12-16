extends SceneTree
# Regression checks for the Zone 1 yo-yo combo, knockback, hurt reaction and reset.
# Run: godot --headless --path zone1 --script combo_check.gd   (exit code 1 on any failure)

const DT := 1.0 / 60.0
var failures := 0
var passes := 0

func _initialize() -> void:
	call_deferred("run")

func ok(cond: bool, name: String) -> void:
	if cond:
		passes += 1
		print("PASS  ", name)
	else:
		failures += 1
		print("FAIL  ", name)

func fresh(lane := 1, x := 600.0):
	var demo = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	demo.feet = Vector2(x, demo.lane_y(x, lane))
	demo.hero.flip_h = false
	return demo

func done(demo) -> void:
	root.remove_child(demo)
	demo.free()

func step(demo, attack: bool, frames := 1) -> void:
	for i in frames:
		demo.fight(DT, attack)

# Runs one held-attack session and records each new connected combo_step value.
func run() -> void:
	test_hold_chain()
	test_cycle_back_to_one()
	test_timed_taps()
	test_buffered_tap()
	test_miss_does_not_build()
	test_miss_breaks_chain()
	test_chain_expires()
	test_one_damage_per_swing()
	test_tough_thug_60px()
	test_no_cross_lane_or_backwards()
	test_knockback()
	test_finisher_distinct()
	test_hurt_invuln_recovery()
	test_death_resets()
	test_reset_clears_state()
	test_dead_zone()
	test_preserved_api()
	print("combo_check: %d passed, %d failed" % [passes, failures])
	quit(1 if failures > 0 else 0)

func test_hold_chain() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	var seen := []
	var last := 0
	for i in 60:
		step(demo, true)
		if demo.combo_step != last:
			seen.append(demo.combo_step)
			last = demo.combo_step
	ok(seen.slice(0, 3) == [1, 2, 3], "hold-to-chain connects 1 -> 2 -> 3 (seen %s)" % [seen])
	done(demo)

func test_cycle_back_to_one() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	var e = demo.enemies[0]
	var seen := []
	var last := 0
	for i in 90:
		# keep the dummy parked in range so every swing can connect
		e.position.x = demo.feet.x + 60.0
		e.set_meta("kb", 0.0)
		step(demo, true)
		if demo.combo_step != last:
			seen.append(demo.combo_step)
			last = demo.combo_step
	ok(seen.slice(0, 5) == [1, 2, 3, 1, 2], "after the finisher the chain cycles back to 1 (seen %s)" % [seen])
	done(demo)

func test_timed_taps() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	var seen := []
	for tap in 3:
		step(demo, true)          # one-frame tap
		step(demo, false, 23)     # release, ~0.38 s between taps
		seen.append(demo.combo_step)
	ok(seen == [1, 2, 3], "timed taps chain 1 -> 2 -> 3 (seen %s)" % [seen])
	done(demo)

func test_buffered_tap() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	step(demo, true)
	step(demo, false, 5)
	step(demo, true)              # early tap mid-swing
	step(demo, false, 30)
	ok(demo.combo_step == 2, "a slightly early tap is buffered into hit 2 (combo_step %d)" % demo.combo_step)
	done(demo)

func test_miss_does_not_build() -> void:
	var demo = fresh()
	var max_step := 0
	var swings := 0
	var last_id := 0
	for i in 120:
		step(demo, true)
		max_step = maxi(max_step, demo.combo_step)
		if demo.swing_id != last_id:
			swings += 1
			last_id = demo.swing_id
	ok(swings >= 5 and max_step == 0, "whiffing %d swings never raises combo_step" % swings)
	done(demo)

func test_miss_breaks_chain() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	step(demo, true)
	step(demo, false, 20)
	ok(demo.combo_step == 1, "first tap connects (combo_step 1)")
	demo.enemies[0].position.x = demo.feet.x + 400.0   # target gone: next swing misses
	step(demo, true)
	step(demo, false, 12)
	ok(demo.combo_step == 0, "a missed swing drops the chain to 0 (combo_step %d)" % demo.combo_step)
	demo.enemies[0].position.x = demo.feet.x + 60.0
	demo.enemies[0].set_meta("delay", 1.0)
	step(demo, false, 10)
	step(demo, true)
	step(demo, false, 3)
	ok(demo.combo_step == 1, "the next connect after a miss restarts at 1 (combo_step %d)" % demo.combo_step)
	done(demo)

func test_chain_expires() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	step(demo, true)
	demo.enemies[0].set_meta("delay", 5.0)   # thug stays stunned: only the timer can end the chain
	var t := DT
	var still_at_half := false
	var expired_at := -1.0
	while t < 1.5:
		step(demo, false)
		t += DT
		if absf(t - 0.5) < DT / 2.0:
			still_at_half = demo.combo_step == 1
		if demo.combo_step == 0 and expired_at < 0.0:
			expired_at = t
	ok(still_at_half, "chain is still alive 0.5 s after a hit")
	ok(expired_at > 0.0 and expired_at <= 1.0, "interrupted chain expires within 1 s (%.2f s)" % expired_at)
	done(demo)

func test_one_damage_per_swing() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 40.0, 1, 10, false)
	demo.add_thug(demo.feet.x + 90.0, 1, 10, false)
	var a = demo.enemies[0]
	var b = demo.enemies[1]
	step(demo, true)
	for i in 30:
		# hold both inside the window for the whole swing (and keep them from punching back)
		a.position.x = demo.feet.x + 40.0
		b.position.x = demo.feet.x + 90.0
		a.set_meta("delay", 1.0)
		b.set_meta("delay", 1.0)
		step(demo, false)
	ok(a.get_meta("life") == 9 and b.get_meta("life") == 9, "one swing = exactly one damage per enemy (lives %d, %d)" % [a.get_meta("life"), b.get_meta("life")])
	ok(demo.combo_step == 1, "hitting two thugs in one swing still counts as one combo step")
	done(demo)

func test_tough_thug_60px() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 6, true)
	var e = demo.enemies[0]
	var start_feet: Vector2 = demo.feet
	var hits := []
	var last := 0
	for i in 70:
		step(demo, true)
		if demo.combo_step != last and demo.combo_step > 0:
			hits.append(demo.combo_step)
		last = demo.combo_step
	ok(hits.slice(0, 3) == [1, 2, 3], "stationary player lands 1-2-3 on a tough thug 60 px ahead (seen %s)" % [hits])
	ok(e.get_meta("life") == 3, "tough thug took exactly three damage (life %d)" % e.get_meta("life"))
	ok(demo.feet == start_feet and demo.hp == 6, "player never moved and was not hit during the combo")
	done(demo)

func test_no_cross_lane_or_backwards() -> void:
	var demo = fresh(1)
	demo.add_thug(demo.feet.x + 60.0, 0, 3, false)   # lane above
	demo.add_thug(demo.feet.x + 60.0, 2, 3, false)   # lane below
	demo.add_thug(demo.feet.x - 60.0, 1, 3, false)   # same lane, behind
	for e in demo.enemies:
		e.set_meta("delay", 5.0)
	step(demo, true, 40)
	var lives := []
	for e in demo.enemies:
		lives.append(e.get_meta("life"))
	ok(lives == [3, 3, 3], "no cross-lane or backwards hits (lives %s)" % [lives])
	ok(demo.combo_step == 0, "those whiffs leave combo_step at 0")
	ok(demo.hero.flip_h == false, "attacking never turns the player (turning is movement only)")
	done(demo)

func knock_test(flip: bool) -> Array:
	var demo = fresh()
	demo.hero.flip_h = flip
	var dir := -1.0 if flip else 1.0
	demo.add_thug(demo.feet.x + dir * 60.0, 1, 50, true)
	var e = demo.enemies[0]
	var x0: float = e.position.x
	step(demo, true)
	var first_frame: float = (e.position.x - x0) * dir
	step(demo, false, 15)
	var total: float = (e.position.x - x0) * dir
	done(demo)
	return [first_frame, total]

func test_knockback() -> void:
	var right := knock_test(false)
	var left := knock_test(true)
	ok(right[1] > 10.0 and left[1] > 10.0, "knockback pushes away in the throw direction (right %.1f, left %.1f px)" % [right[1], left[1]])
	ok(right[0] > 0.0 and right[0] < right[1] * 0.5, "knockback is applied over time, not in one frame (%.1f of %.1f px)" % [right[0], right[1]])
	# compare displacement of hit 1 and hit 3
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	var e = demo.enemies[0]
	var pushes := {}
	var last := 0
	var x0: float = e.position.x
	for i in 80:
		var before: float = e.position.x
		step(demo, true)
		if demo.combo_step != last and demo.combo_step > 0:
			x0 = before
		last = demo.combo_step
		if demo.combo_step > 0:
			pushes[demo.combo_step] = e.position.x - x0
		if pushes.has(3) and demo.combo_step == 0:
			break
	ok(pushes.has(1) and pushes.has(3) and pushes[3] > pushes[1] * 2.0, "third hit knocks back harder (hit1 %.1f, hit3 %.1f px)" % [pushes.get(1, 0.0), pushes.get(3, 0.0)])
	done(demo)

func test_finisher_distinct() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	var e = demo.enemies[0]
	var lens := {}
	var stun := {}
	var flinched := false
	for i in 60:
		if demo.combo_step == 3:
			break
		step(demo, true)
		if demo.swing_stage > 0:
			lens[demo.swing_stage] = demo.swing_len
		if demo.combo_step == 3 and not stun.has(3):
			stun[3] = e.get_meta("delay")
		if demo.combo_step == 1 and not stun.has(1):
			stun[1] = e.get_meta("delay")
			flinched = e.modulate != Color(e.get_meta("base")) and e.rotation != 0.0
	ok(lens.get(3, 0.0) > lens.get(1, 0.0), "finisher swing is longer than hits 1-2")
	ok(stun.get(3, 0.0) > stun.get(1, 0.0), "finisher stuns longer")
	ok(flinched, "hit thug flashes and leans (flinch visible)")
	step(demo, false, 12)
	ok(e.modulate != Color(e.get_meta("base")), "flinch flash is sustained, still showing 12 frames after the finisher")
	step(demo, false, 40)
	ok(e.modulate == Color(e.get_meta("base")) and e.rotation == 0.0, "thug recovers its normal look after flinch")
	done(demo)

func test_hurt_invuln_recovery() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 40.0, 1, 3, false)
	var e = demo.enemies[0]
	step(demo, false)
	ok(demo.hp == 5 and demo.hurt > 0.0, "thug in reach damages the player once")
	ok(demo.hero.modulate != Color.WHITE and demo.hero.position.x < 0.0, "player shows a hit reaction (flash + recoil away from thug)")
	step(demo, true)
	ok(demo.swing_id == 0 and demo.combo_step == 0, "player cannot attack during the short stagger")
	var lowest: int = demo.hp
	var frames := 0
	while demo.hurt > 2.0 * DT and frames < 200:
		e.set_meta("delay", 0.0)    # force the thug to keep swinging
		e.position.x = demo.feet.x + 40.0
		step(demo, false)
		lowest = mini(lowest, demo.hp)
		frames += 1
	ok(lowest == 5, "invulnerable while hurt: no extra damage for %d frames" % frames)
	e.set_meta("delay", 5.0)
	e.position.x = demo.feet.x + 300.0
	step(demo, false, 2)
	ok(demo.hero.modulate == Color.WHITE and demo.hero.rotation == 0.0 and demo.hero.position == Vector2(0, -52), "player recovers cleanly after invulnerability")
	e.position.x = demo.feet.x + 60.0
	step(demo, true)
	ok(demo.combo_step == 1, "player can attack again after recovering")
	done(demo)

func test_death_resets() -> void:
	var demo = fresh()
	demo.hp = 1
	demo.add_thug(demo.feet.x + 40.0, 1, 3, false)
	step(demo, false)
	ok(demo.hp == 6 and demo.enemies.is_empty() and demo.feet == Vector2(152, 397) and demo.hurt == 0.0, "zero health resets the zone with full health and no hurt state")
	done(demo)

func test_reset_clears_state() -> void:
	var demo = fresh()
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	demo.add_thug(demo.feet.x + 30.0, 1, 50, false)
	step(demo, true, 25)
	demo.hurt = 0.7
	demo.hero.rotation = 0.2
	demo.reset_wave()
	var clean: bool = demo.combo_step == 0 and demo.combo_timer == 0.0 and demo.cooldown == 0.0 \
		and demo.hurt == 0.0 and demo.swing_stage == 0 and not demo.swing_open and demo.swing_hits == 0 \
		and demo.attack_buffer == 0.0 and not demo.attack_held and demo.hp == 6 and demo.enemies.is_empty() \
		and demo.wave_index == 0 and not demo.wave_active and demo.hero.modulate == Color.WHITE \
		and demo.hero.rotation == 0.0 and demo.hero.position == Vector2(0, -52) \
		and demo.yoyo_disc.position.distance_to(demo.hand_point()) < 1.0
	ok(clean, "reset_wave() clears combo, swing, hurt, enemies and visuals")
	demo.reset_zone()
	ok(demo.feet == Vector2(152, 397) and demo.hero.flip_h == false, "reset_zone() (R / Start) also returns the player to the start")
	done(demo)

func test_dead_zone() -> void:
	var demo = fresh()
	ok(demo.apply_dead_zone(Vector2(0.2, 0.1), 0.25) == Vector2.ZERO, "stick inside the dead zone is ignored")
	ok(absf(demo.apply_dead_zone(Vector2(1, 0), 0.25).x - 1.0) < 0.001, "full stick still gives full speed")
	ok(demo.apply_dead_zone(Vector2(0, -0.6), 0.25).y < 0.0, "stick outside the dead zone moves in its direction")
	done(demo)

func test_preserved_api() -> void:
	var demo = fresh()
	ok(demo.has_method("fight") and demo.has_method("refresh") and demo.has_method("add_thug") and demo.has_method("reset_wave"), "fight / refresh / add_thug / reset_wave still exist")
	ok(typeof(demo.combo_step) == TYPE_INT and demo.combo_step == 0, "combo_step is an int and 0 when idle")
	ok(demo.has_signal("zone_two_requested"), "zone_two_requested signal still exists")
	var values := {demo.combo_step: true}
	demo.add_thug(demo.feet.x + 60.0, 1, 50, true)
	var e = demo.enemies[0]
	for i in 120:
		e.position.x = demo.feet.x + 60.0
		step(demo, true)
		values[demo.combo_step] = true
	e.position.x = demo.feet.x + 500.0
	for i in 40:
		step(demo, true)   # whiffs drop back to 0
		values[demo.combo_step] = true
	var keys := values.keys()
	keys.sort()
	ok(keys == [0, 1, 2, 3], "combo_step only takes values 0..3 (seen %s)" % [keys])
	done(demo)
