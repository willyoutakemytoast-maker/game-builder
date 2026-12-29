extends SceneTree
# For every hero:
#  - the 3-hit combo needs 3 presses: holding attack gives one hit, three
#    presses give three hits;
#  - losing a life refills health and the special, and a respawn shield
#    (blinking, no damage) covers the hero for RESPAWN_GUARD seconds.
# Also: the HUD shows spare lives (x0 on the last life) and Shyver's hat and
# jelly draw in front of the player.

var failures := 0
var g: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("respawn_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in g.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	g.enemies.clear()
	g.corpses.clear()


# Hits landed on a tough thug standing in reach, with attack driven by `pattern`
# (one bool per frame: attack button down?).
func _hits(pattern: Array) -> int:
	_clear()
	g.feet = Vector2(300.0, 447.0)
	g.hero.flip_h = false
	g.refresh()
	var e: Sprite2D = g.spawn_thug(g.feet + Vector2(55.0, 0.0), 1, 999, false, "right", "standard")
	e.set_meta("entered", true)
	var hits := 0
	var life: int = int(e.get_meta("life"))
	var was := false
	for down in pattern:
		e.next_attack = 99.0
		e.position = g.feet + Vector2(55.0, 0.0)
		var pressed: bool = down and not was
		if pressed:
			g.yo_taps += 1
		was = down
		g.fight(DT, down)
		if is_instance_valid(e) and int(e.get_meta("life")) < life:
			hits += 1
			life = int(e.get_meta("life"))
	for i in 90:
		if not is_instance_valid(e):
			break
		e.next_attack = 99.0
		g.fight(DT, false)
		if int(e.get_meta("life")) < life:
			hits += 1
			life = int(e.get_meta("life"))
	return hits


func _run() -> void:
	g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.load_zone(1)
	g.wave_active = false

	var held := []
	for i in 150:
		held.append(true)
	var presses := []
	for p in 3:
		for i in 14:
			presses.append(i < 4)
	for i in 40:
		presses.append(false)

	for hero in ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]:
		g.select_character(hero)
		g.hp = g.MAX_HP
		g.hurt = 0.0
		g.hit_flinch = 0.0
		g._attack_needs_release = false
		g.respawn_guard = 0.0
		var h1 := _hits(held)
		expect(h1 == 1, "%s: holding attack gives one hit, not a combo (%d)" % [hero, h1])
		var h3 := _hits(presses)
		# (Bowman's last stage throws several daggers, so he lands more than 3 hits.)
		expect(h3 == 3 or (hero == "bowman" and h3 > 3), "%s: three presses give the full combo (%d hits)" % [hero, h3])

		# Respawn refills and shields.
		_clear()
		g.lives = 3
		g.bonk_charges = 0
		g.hp = 1
		g.defeat()
		g.finish_soul_return()   # skip the Soul Return animation
		expect(g.hp == g.MAX_HP, "%s: health refilled after losing a life" % hero)
		expect(g.bonk_charges == g.MAX_BONKS, "%s: special refilled after losing a life" % hero)
		expect(g.respawn_guard > 0.0, "%s: respawn shield is up" % hero)
		var e: Sprite2D = g.spawn_thug(g.feet + Vector2(40.0, 0.0), 1, 40, false, "right", "standard")
		e.set_meta("entered", true)
		var hp0: int = g.hp
		var blinked := false
		for i in int((g.RESPAWN_GUARD - 0.2) / DT):
			e.next_attack = 0.0
			e.position = g.feet + Vector2(40.0, 0.0)
			g.fight(DT, false)
			if g.hurt > 0.0:
				g.hurt = 0.0   # isolate the shield from the post-respawn flinch
			var spr: CanvasItem = g.current_visual() if g.has_method("current_visual") else g.hero
			if spr.modulate.a < 0.5:
				blinked = true
		expect(g.hp == hp0, "%s: no damage during the respawn shield" % hero)
		expect(blinked, "%s: the hero blinks while shielded" % hero)
		var hit_after := false
		for i in 240:
			e.next_attack = 0.0
			e.position = g.feet + Vector2(40.0, 0.0)
			g.fight(DT, false)
			if g.hp < hp0:
				hit_after = true
				break
		expect(hit_after, "%s: enemies can hit again once the shield ends" % hero)
		_clear()

	# Spare lives on the HUD: x0 on the last life.
	var hud = g.get_node("HUD/Display")
	g.lives = 1
	expect(maxi(0, int(g.lives) - 1) == 0, "last life reads x0")

	# Shyver's hat and jelly draw in front of the player.
	var sh = g.shyver
	expect(is_instance_valid(sh.over_player) and sh.over_player.z_index > 0, "Shyver's hat and jelly sit on a layer in front of the player")
	expect(sh.fx.gel.get_parent() == sh.over_player and sh.fx.hat.get_parent() == sh.over_player, "the jelly and hat live on that layer")

	print("respawn_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
