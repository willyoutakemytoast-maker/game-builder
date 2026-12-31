extends SceneTree

class MockSupport extends Node:
	var charges := 1
	var host
	var casts := 0
	var consumed := 0
	func can_activate() -> bool:
		return charges > 0 and host != null and not host.enemies.is_empty()
	func consume_charge() -> void:
		charges -= 1
		consumed += 1
	func begin_cast() -> void:
		casts += 1

var apex_count := 0
var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func count_apex() -> void:
	apex_count += 1

# Drop a support pickup at the player's feet and let it land and be collected.
func collect_drop(d, who = null) -> void:
	if who == null:
		who = d.support
	d.spawn_support_drop(d.feet, who)
	d.step_support_drops(1.0)

# Remove drops left on the ground (a refused same-support duplicate).
func clear_drops(d) -> void:
	for dr in d.support_drops.duplicate():
		if is_instance_valid(dr):
			dr.queue_free()
	d.support_drops.clear()

# Kill one enemy through hit_enemy with a forced drop roll.
func kill_with_roll(d, e, roll: float) -> void:
	# Find a seed whose first roll lands on the wanted side of the chance.
	var seed_value := 0
	while true:
		var probe := RandomNumberGenerator.new()
		probe.seed = seed_value
		var v := probe.randf()
		if (roll < 0.10 and v < 0.10) or (roll >= 0.10 and v >= 0.10):
			break
		seed_value += 1
	d.support_rng.seed = seed_value
	d.hit_enemy(e, 99)

func verify() -> void:
	var d = load("res://demo.tscn").instantiate()
	root.add_child(d)
	d.set_process(false)
	var s = d.support
	d.toss.apex.connect(count_apex)

	# 1. Input bindings
	var bindings = InputMap.action_get_events("support_summon")
	expect(bindings.size() == 3 and (bindings[0].keycode == KEY_E or bindings[0].physical_keycode == KEY_E) and bindings[1].axis == JOY_AXIS_TRIGGER_RIGHT and bindings[2].button_index == JOY_BUTTON_RIGHT_SHOULDER, "support_summon bound to E, RT and RB")

	# 2. Pickup, HUD button, click activation and exact apex frame
	d.reset_wave()
	# No guaranteed pre-placed pickup: Support starts empty and drops come from enemies.
	expect(not s.pickup.visible and not s.stored and s.charges == 0 and d.support_drops.is_empty(), "no pre-placed support pickup on startup")
	s.advance(1.0, false)
	expect(not s.pickup.visible and not s.stored, "sidewalk pickup never appears while walking")
	collect_drop(d)
	expect(s.hint.disabled and s.stored and s.charges == 1 and s.portrait.visible and d.support_drops.is_empty(), "dropped pickup stores Rosa charge before combat")
	d.feet.x = 360.0
	d.refresh()
	s.advance(0.02, false)
	expect(not s.hint.disabled and not d.enemies.is_empty(), "Support button enables once enemies appear")
	s.hint.pressed.emit()
	s.advance(0.02, false)
	expect(not s.rose.visible and not d.hero.visible and d.toss.visible and not s.stored and s.hint.disabled and not s.portrait.visible, "click starts coin toss and consumes one charge")
	# Attacks suppressed while coin toss runs
	var bonks_before: int = d.bonk_charges
	d.fight(1.0 / 60.0, true, true)
	expect(d.silver.frame < 0 and d.special_wind <= 0.0 and d.bonk_charges == bonks_before, "yo-yo and BONK suppressed during coin toss")
	s.advance(0.57, false)
	expect(not s.rose.visible, "Rosa does not trigger before apex")
	s.advance(0.02, false)
	expect(s.rose.visible and d.toss.coin == Vector2(34, -156) and s.rose.frame == 0, "Rosa triggers at exact apex frame 0")
	s.advance(0.20, false)
	expect(d.hero.visible and not d.toss.visible, "Panda returns to normal at 0.76s")
	expect(s.rose.texture.get_height() == 736, "Rosa summon atlas height preserved")

	# 3. Left-facing toss, cancel on reset and defeat, single apex across 30/60/120 fps
	for fps in [30, 60, 120]:
		apex_count = 0
		d.reset_wave()
		d.hero.flip_h = true
		collect_drop(d)
		s.advance(1.0, false)
		d.feet.x = 360.0
		d.refresh()
		s.advance(0.21, true)
		expect(d.toss.scale.x == -1.0 and d.toss.visible, "left-facing coin toss mirrors at %d fps" % fps)
		d.reset_wave()
		expect(not d.toss.visible and d.hero.visible and apex_count == 0, "reset cancels toss cleanly at %d fps" % fps)
		# Defeat mid-toss cancels cleanly too
		collect_drop(d)
		s.advance(1.0, false)
		d.feet.x = 360.0
		d.refresh()
		s.advance(0.21, true)
		expect(d.toss.visible and not d.hero.visible, "toss active before defeat at %d fps" % fps)
		d.defeat()
		expect(not d.toss.visible and d.hero.visible and apex_count == 0, "defeat cancels toss without firing apex at %d fps" % fps)
		# Full toss at this framerate
		d.reset_wave()
		d.hero.flip_h = true
		collect_drop(d)
		s.advance(1.0, false)
		d.feet.x = 360.0
		d.refresh()
		for _j in range(fps):
			s.advance(1.0 / fps, true)
			if apex_count == 0:
				expect(not s.rose.visible, "no early summon before apex at %d fps" % fps)
			if d.toss.elapsed == d.toss.PEAK:
				expect(d.toss.coin == Vector2(34, -156) and s.rose.visible and s.rose.frame == 0, "exact apex alignment at %d fps" % fps)
		expect(apex_count == 1 and d.hero.visible and not d.toss.visible, "single apex activation and clean finish at %d fps" % fps)

	# 4. Rosa full 3-second cast, green seal, persistent burn, Zone 1 kill integration, boss/miniboss caps
	d.reset_wave()
	collect_drop(d)
	s.advance(1.0, false)
	expect(s.stored and s.portrait.visible, "Rosa stored on dropped pickup")
	s.advance(0.01, false)
	d.feet = Vector2(360, 397)
	d.refresh()
	var wave1_initial: int = d.enemies.size()
	expect(wave1_initial == 4, "Wave 1 starts with 4 thugs")
	var seal_checked := false
	for i in 226:
		s.advance(1.0 / 60.0, i == 0)
		if i == 146:
			expect(s.rose.visible and not d.enemies[0].has_meta("fire"), "no burn before ignition frame")
		if i == 150:
			expect(s.rose.frame == 15 and d.enemies[0].has_meta("fire"), "green flames ignite at frame 15")
		if i == 214:
			expect(s.rose.visible, "Rosa visible through full 3-second cast")
		if s.rose.frame == 16 and not seal_checked:
			seal_checked = true
			expect(not s.seal.flip_h and s.seal.visible and s.seal.hframes == 16 and s.seal.position == Vector2(80, -82) and s.seal.scale.x > 0.5, "neon green pentagram sigil matches Rosa-Neon offset and scale")
		d.fight(1.0 / 60.0, false)
	expect(seal_checked and not s.stored and not s.rose.visible, "Rosa cast finishes cleanly")
	expect(d.enemies.size() >= 3 and d.enemies[0].has_meta("fire") and d.enemies[0].get_meta("life") == 2, "burn dealt 1 damage tick during cast")
	for _i in 120:
		s.advance(1.0 / 60.0, false)
		d.fight(1.0 / 60.0, false)
	expect(d.wave_kills >= 3 and d.enemies.size() + d.wave_kills == 4, "Rosa burn kills count toward wave_kills without adding reinforcements")

	for rank in ["boss", "miniboss"]:
		var e := Sprite2D.new()
		d.add_child(e)
		e.set_meta("rank", rank)
		e.set_meta("life", 100)
		e.set_meta("max_hp", 100)
		s.ignite(e)
		s.tick(e, 5.0)
		expect(e.get_meta("life") == (95 if rank == "boss" else 85), "%s burn cap preserved" % rank)
		expect(not e.has_meta("fire"), "%s flames extinguish after 5 ticks" % rank)
		e.queue_free()

	# 5. Reusable activation for future equipped support characters and custom callbacks
	d.reset_wave()
	d.feet = Vector2(360, 397)
	d.refresh()
	var future_support := MockSupport.new()
	future_support.host = d
	d.add_child(future_support)
	d.equip_support(future_support)
	expect(d.activate_support(), "future equipped support activates through coin toss")
	expect(future_support.consumed == 1 and future_support.casts == 0 and not s.rose.visible, "future support consumes charge and waits for apex")
	for _i in 35:
		d.step_support(1.0 / 60.0, false)
	expect(future_support.casts == 0, "future support does not fire before apex")
	d.step_support(1.0 / 60.0, false)
	expect(future_support.casts == 1 and not s.rose.visible, "future support fires exactly at apex without triggering Rosa")
	for _i in 15:
		d.step_support(1.0 / 60.0, false)
	expect(future_support.casts == 1 and d.hero.visible and not d.toss.visible, "future support fires once and restores hero")
	expect(not d.activate_support(), "future support with 0 charges cannot activate again")

	# Direct callback reuse
	var cb_hits := [0]
	expect(d.activate_support(func(): cb_hits[0] += 1), "custom callback reuses coin toss")
	for _i in 50:
		d.step_support(1.0 / 60.0, false)
	expect(cb_hits[0] == 1 and d.hero.visible, "custom callback fires once at apex")

	d.equip_support(s)
	d.reset_wave()
	expect(not s.pickup.visible and not s.stored and s.charges == 0 and d.support_drops.is_empty(), "reset clears charges and leaves no pre-placed pickup")

	# 6. Enemy drops: 10% chance, deterministic rolls, clamping, charges, burn kills, cleanup
	d.support_drop_pool = [s]
	expect(is_equal_approx(d.SUPPORT_DROP_CHANCE, 0.10), "SUPPORT_DROP_CHANCE is 10%")
	d.feet = Vector2(360, 397)
	d.refresh()
	expect(d.wave_active and d.enemies.size() == 4, "Wave 1 active for drop tests")
	var before: int = d.support_drops.size()
	kill_with_roll(d, d.enemies[0], 0.5)
	expect(d.support_drops.size() == before, "losing roll on enemy kill drops nothing")
	var victim = d.enemies[0]
	var victim_at: Vector2 = victim.position
	kill_with_roll(d, victim, 0.05)
	expect(d.support_drops.size() == before + 1, "winning roll on enemy kill drops a support pickup")
	var dropped = d.support_drops.back()
	expect(dropped.get_meta("support") == s and dropped.get_meta("ground").distance_to(d.clamp_support_drop(victim_at)) < 0.01, "drop lands at the defeated enemy and belongs to Rosa")
	var wave: Dictionary = d.waves[d.wave_index]
	for at in [Vector2(-300, 200), Vector2(5000, 900), Vector2(wave.max_x + 200.0, 600), Vector2(wave.min_x - 200.0, 300)]:
		var clamped = d.spawn_support_drop(at, s)
		var spot: Vector2 = clamped.get_meta("ground")
		expect(spot.x >= wave.min_x and spot.x <= wave.max_x and spot.y >= 373.0 and spot.y <= 520.0, "drop from %s clamped into walkable bounds (%s)" % [at, spot])
		expect(is_equal_approx(clamped.scale.x, d.depth_scale(spot.y)), "drop depth-scaled on the street")
	d.clear_support_drops()
	d.support_rng.seed = 20261217
	var wins := 0
	for _i in 20000:
		if d.roll_support_drop(Vector2(500, 440)) != null:
			wins += 1
	var rate := float(wins) / 20000.0
	expect(rate > 0.09 and rate < 0.11, "drop rate near 10% over 20000 rolls")
	print("drop rate over 20000 rolls: %.4f" % rate)
	d.reset_wave()
	d.feet = Vector2(360, 397)
	d.refresh()
	expect(not s.stored and d.support_drops.is_empty(), "fresh start has no charges or drops")
	var foe = d.enemies[0]
	kill_with_roll(d, foe, 0.05)
	expect(d.support_drops.size() == 1, "enemy kill drops pickup for collection test")
	d.feet = d.support_drops[0].get_meta("ground")
	d.step_support_drops(0.3)
	expect(d.support_drops.size() == 1 and not s.stored, "pickup cannot be collected before it lands")
	d.step_support_drops(0.5)
	expect(d.support_drops.is_empty() and s.stored and s.charges == 1 and d.equipped_support == s, "collecting enemy drop equips Rosa with one charge")
	s.advance(0.02, true)
	expect(d.toss.visible and not d.hero.visible and not s.stored and s.charges == 0, "E starts Panda's silver coin toss and spends the charge")
	s.advance(0.57, false)
	expect(not s.rose.visible, "Rosa waits for the apex after enemy-drop activation")
	s.advance(0.02, false)
	expect(s.rose.visible and d.toss.coin == Vector2(34, -156), "Rosa triggers at exact apex after enemy-drop activation")
	for _i in 20:
		s.advance(1.0 / 60.0, false)
	expect(d.hero.visible and not d.toss.visible, "coin toss finishes after enemy-drop activation")
	collect_drop(d)
	collect_drop(d)
	expect(s.charges == 1 and s.stored, "same support doesn't stack: still 1 charge (Mark, Dec 30)")
	expect(d.support_drops.size() == 1, "the duplicate stays on the ground")
	clear_drops(d)
	expect(s.portrait.visible, "Rosa ready with her one charge")
	s.consume_charge()
	expect(s.charges == 0 and not s.stored and not s.portrait.visible, "using the last charge empties Support")
	var burn_kills := 0
	var burn_drops := 0
	for attempt in 60:
		if d.enemies.is_empty():
			break
		var burning = d.enemies[0]
		burning.set_meta("life", 1)
		s.ignite(burning)
		var count_before: int = d.support_drops.size()
		s.tick(burning, 1.0)
		if not d.enemies.has(burning):
			burn_kills += 1
		if d.support_drops.size() > count_before:
			burn_drops += 1
			expect(d.support_drops.back().get_meta("support") == s, "burn-kill drop belongs to Rosa")
	expect(burn_kills > 0, "Rosa burn kills run through hit_enemy without errors")
	print("burn kills: %d, burn-kill drops: %d" % [burn_kills, burn_drops])
	d.spawn_support_drop(Vector2(500, 420), s)
	d.spawn_support_drop(Vector2(600, 480), s)
	var live: Array = d.support_drops.duplicate()
	expect(live.size() >= 2, "multiple uncollected drops exist before reset")
	d.reset_wave()
	expect(d.support_drops.is_empty() and s.charges == 0, "reset clears uncollected drops and charges")
	await process_frame
	await process_frame
	var leaked := 0
	for drop in live:
		if is_instance_valid(drop):
			leaked += 1
	expect(leaked == 0, "cleared drops are freed without leaks")

	# 7. Replacement: picking up a different support swaps the single support slot.
	d.equip_support(s)
	d.reset_wave()
	d.feet = Vector2(360, 397)
	d.refresh()
	var support_b := MockSupport.new()
	support_b.host = d
	support_b.charges = 0
	d.add_child(support_b)
	d.support_drop_pool = [s, support_b]
	collect_drop(d, s)
	collect_drop(d, s)
	expect(d.equipped_support == s and s.charges == 1, "same support picked up again doesn't stack (Rosa has 1)")
	clear_drops(d)
	d.spawn_support_drop(d.feet, support_b)
	d.step_support_drops(1.0)
	expect(d.equipped_support == support_b, "picking up Support B replaces equipped Rosa")
	expect(s.charges == 0 and not s.stored, "replaced Rosa's unused charges are cleared")
	expect(support_b.charges == 1, "Support B is equipped with 1 charge")
	expect(d.support_drops.is_empty(), "Support B pickup is consumed")
	d.step_support(0.02, true)
	expect(d.toss.visible and not d.hero.visible and support_b.consumed == 1 and support_b.charges == 0, "Support press starts Panda's coin toss and spends Support B's charge")
	for _i in 34:
		d.step_support(1.0 / 60.0, false)
	expect(support_b.casts == 0 and not s.rose.visible, "Support B waits for the apex")
	d.step_support(1.0 / 60.0, false)
	expect(support_b.casts == 1 and d.toss.coin == Vector2(34, -156) and not s.rose.visible, "Support B triggers at the exact apex, Rosa does not")
	for _i in 15:
		d.step_support(1.0 / 60.0, false)
	expect(support_b.casts == 1 and d.hero.visible and not d.toss.visible, "coin toss finishes after Support B")
	# Swap back: Rosa's icon replaces Support B.
	support_b.charges = 1
	collect_drop(d, s)
	expect(d.equipped_support == s and s.charges == 1 and s.stored and support_b.charges == 0, "picking up Rosa's icon replaces Support B with Rosa (1 charge)")
	expect(s.portrait.visible and s.portrait.texture == s.portrait_texture, "Support portrait shows Rosa again")

	# Mid-toss: a landed drop under the player waits until the toss finishes.
	collect_drop(d, s)
	expect(s.charges == 1, "same-support pickup still doesn't stack")
	clear_drops(d)
	s.advance(0.02, true)
	expect(d.toss.visible and d.equipped_support == s, "toss running for mid-toss pickup test")
	d.spawn_support_drop(d.feet, support_b)
	for _i in 30:
		d.step_support_drops(1.0 / 60.0)
		d.step_support(1.0 / 60.0, false)
	expect(d.support_drops.size() == 1 and d.equipped_support == s and d.toss.visible, "drop is not collected during the coin toss")
	for _i in 20:
		d.step_support(1.0 / 60.0, false)
	expect(not d.toss.visible and s.rose.visible, "toss finished and Rosa summoned")
	d.step_support_drops(0.3)
	expect(d.support_drops.is_empty() and d.equipped_support == support_b and support_b.charges == 1, "drop is collected right after the toss and replaces Rosa")
	expect(s.charges == 0 and not s.stored, "Rosa's leftover charge cleared on replacement after toss")
	var rose_was_visible: bool = s.rose.visible
	for _i in 60:
		d.step_support(1.0 / 60.0, false)
		d.fight(1.0 / 60.0, false)
	expect(rose_was_visible and s.rose.frame > 0, "replaced Rosa's summon keeps playing")
	var burning := false
	for e in d.enemies:
		if e.has_meta("fire"):
			burning = true
	for _i in 150:
		d.step_support(1.0 / 60.0, false)
		d.fight(1.0 / 60.0, false)
	expect(not s.rose.visible and s.cast < 0, "replaced Rosa's summon finishes cleanly in the background")
	for e in d.enemies:
		if e.has_meta("fire"):
			burning = true
	expect(burning, "replaced Rosa's flames still ignite enemies")
	d.support_drop_pool = [s]
	d.equip_support(s)

	print("SUPPORT_OK" if failures == 0 else "SUPPORT_FAIL (%d failures)" % failures)
	quit(0 if failures == 0 else 1)
