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

func verify() -> void:
	var d = load("res://demo.tscn").instantiate()
	root.add_child(d)
	d.set_process(false)
	var s = d.support
	d.toss.apex.connect(count_apex)

	# 1. Input bindings
	var bindings = InputMap.action_get_events("support_summon")
	expect(bindings.size() == 2 and bindings[0].physical_keycode == KEY_E and bindings[1].axis == JOY_AXIS_TRIGGER_RIGHT, "support_summon bound to E and RT")

	# 2. Pickup, HUD button, click activation and exact apex frame
	d.reset_wave()
	d.feet = s.drop
	s.advance(1.0, false)
	expect(s.hint.disabled and s.stored and s.portrait.visible, "pickup stores Rosa charge before combat")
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
		d.feet = s.drop
		s.advance(1.0, false)
		d.feet.x = 360.0
		d.refresh()
		s.advance(0.21, true)
		expect(d.toss.scale.x == -1.0 and d.toss.visible, "left-facing coin toss mirrors at %d fps" % fps)
		d.reset_wave()
		expect(not d.toss.visible and d.hero.visible and apex_count == 0, "reset cancels toss cleanly at %d fps" % fps)
		# Defeat mid-toss cancels cleanly too
		d.feet = s.drop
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
		d.feet = s.drop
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
	d.feet = s.drop
	s.advance(1.0, true)
	expect(s.stored and s.portrait.visible, "Rosa stored on pickup")
	s.advance(0.01, false)
	d.feet = Vector2(360, 397)
	d.refresh()
	var wave1_initial: int = d.enemies.size()
	expect(wave1_initial == 3, "Wave 1 starts with 3 thugs")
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
			expect(s.seal.flip_h and s.seal.visible and s.seal.position == Vector2(48, -82) and s.seal.frame == 4, "green arc seal matches original offset and frame")
		d.fight(1.0 / 60.0, false)
	expect(seal_checked and not s.stored and not s.rose.visible, "Rosa cast finishes cleanly")
	expect(d.enemies.size() >= 3 and d.enemies[0].has_meta("fire") and d.enemies[0].get_meta("life") == 2, "burn dealt 1 damage tick during cast")
	for _i in 120:
		s.advance(1.0 / 60.0, false)
		d.fight(1.0 / 60.0, false)
	expect(d.wave_kills >= 3 and d.behind_spawned, "Rosa burn kills trigger Zone 1 wave_kills and reinforcements")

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
	expect(s.pickup.visible and not s.stored, "reset restores Rosa pickup")

	print("SUPPORT_OK" if failures == 0 else "SUPPORT_FAIL (%d failures)" % failures)
	quit(0 if failures == 0 else 1)
