extends SceneTree
# Soul Return and normal-enemy hit reactions.
#  - Losing a life with lives left plays the Revive: the hero is hidden and
#    can't be hurt, then comes back at frame 39 with full health, special and
#    the respawn shield.
#  - Losing the last life plays Last, then the fail screen opens.
#  - Every hero has both sheets (8 x 6 cells of 192 x 256).
#  - Normal enemies play hit reactions: light hits recoil, heavy hits knock down.

var failures := 0
var g: Node
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("soul_check: " + label)
		print("FAIL: " + label)


func _clear() -> void:
	for e in g.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	g.enemies.clear()
	g.corpses.clear()


func _run() -> void:
	g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.load_zone(1)
	g.wave_active = false

	for key in ["Enter2Credits", "Mags", "Comet-Eclipse", "Bowman", "E-Va", "Kyubi"]:
		for ending in ["Revive", "Last"]:
			var tex: Texture2D = load("res://soul_return/%s-%s.png" % [key, ending])
			expect(tex != null and tex.get_size() == Vector2(1536, 1536), "%s %s sheet loads (8 x 6 of 192 x 256)" % [key, ending])

	# Revive.
	g.select_character("comet_eclipse")
	g.feet = Vector2(300, 447)
	g.refresh()
	g.lives = 3
	g.bonk_charges = 0
	g.defeat(400.0)
	expect(g.soul_returning() and not g.soul.last, "losing a life with lives left plays the Revive")
	expect(g.lives == 2, "a life is spent")
	expect(not g.hero.get_parent().visible and g.soul.visible, "the normal hero is hidden while the soul plays")
	var e: Sprite2D = g.spawn_thug(g.feet + Vector2(40, 0), 1, 40, false, "right", "standard")
	e.set_meta("entered", true)
	var hp_seen: int = g.hp
	var t := 0.0
	while g.soul_returning() and t < 6.0:
		e.next_attack = 0.0
		e.position = g.feet + Vector2(40, 0)
		g._process(DT)
		t += DT
	expect(g.hp == hp_seen or g.hp == g.MAX_HP, "no damage while the soul plays")
	expect(not g.soul_returning() and absf(t - 39.0 / 12.0) < 0.1, "control comes back on the guard frame (%.2f s)" % t)
	expect(g.hero.get_parent().visible and not g.soul.visible, "the hero is back")
	expect(g.hp == g.MAX_HP and g.bonk_charges == g.MAX_BONKS, "health and special refilled")
	expect(g.respawn_guard > 0.0 and not g.game_over, "respawn shield is up, no fail screen")
	_clear()

	# Last life.
	g.respawn_guard = 0.0
	g.lives = 1
	g.defeat(400.0)
	expect(g.soul_returning() and g.soul.last and g.lives == 0, "the last life plays Last")
	t = 0.0
	while not g.game_over and t < 6.0:
		g._process(DT)
		t += DT
	expect(g.game_over and t >= 48.0 / 12.0, "the fail screen opens after the soul has left (%.2f s)" % t)
	expect(g.soul.visible, "the body stays down under the fail screen")
	g.resolve_game_over(0)
	expect(not g.soul_returning() and g.hero.get_parent().visible and g.lives == 3, "continue brings the hero back")
	g.wave_active = false
	_clear()

	# Continuing as any fighter shows that fighter, and only that one.
	var fighters := {
		"enter2credits": g.hero, "mags_noctis": g.mags_sprite, "comet_eclipse": g.comet_sprite,
		"bowman": g.bowman_sprite, "e_va": g.eva_sprite, "dark_kyubi": g.kyubi_sprite,
	}
	for from_id in fighters:
		for to_id in fighters:
			g.select_character(from_id)
			g.respawn_guard = 0.0
			g.continues_left = 1
			g.lives = 1
			g.defeat(400.0)
			g.finish_soul_return()   # skip to the fail screen; the body stays down
			g.continue_with(to_id)
			for id in fighters:
				expect(fighters[id].is_visible_in_tree() == (id == to_id), "%s continues as %s: %s is %s" % [from_id, to_id, id, "shown" if id == to_id else "hidden"])
			g.wave_active = false
			_clear()

	# Switching fighter in the middle of a Revive ends it cleanly.
	g.select_character("comet_eclipse")
	g.respawn_guard = 0.0
	g.lives = 3
	g.defeat(400.0)
	g.select_character("bowman")
	expect(not g.soul_returning() and not g.game_over, "switching fighter ends the Revive")
	expect(g.bowman_sprite.is_visible_in_tree() and not g.comet_sprite.visible, "the new fighter is shown after the switch")
	expect(g.hurt <= 0.0 and g.respawn_guard > 0.0, "the respawn shield is up after the switch")
	g.select_character("comet_eclipse")
	_clear()

	# Hit reactions from normal enemies.
	g.respawn_guard = 0.0
	var kinds := {
		"punch": ["jab", "cross"], "kick": ["hammer"] if g.KICKS_KNOCK_DOWN else ["jab", "cross"], "knife": ["cross"], "fire": ["earthbreaker"],
		"blocker": ["hammer"], "acrobat": ["hammer"], "charger": ["backhand"],
	}
	var probe: Sprite2D = g.spawn_thug(g.feet + Vector2(300, 0), 1, 40, false, "right", "standard")
	for k in kinds:
		probe.last_contact = k
		expect(kinds[k].has(g.enemy_hit_reaction(probe)), "%s hit plays %s (got %s)" % [k, kinds[k], g.enemy_hit_reaction(probe)])
	_clear()
	# A real thug punch plays a recoil; the hero gets the reaction sprite.
	g.hp = g.MAX_HP
	g.hurt = 0.0
	var thug: Sprite2D = g.spawn_thug(g.feet + Vector2(40, 0), 1, 40, false, "right", "standard")
	thug.set_meta("entered", true)
	var reacted := ""
	for i in 240:
		thug.next_attack = 0.0
		thug.position = g.feet + Vector2(40, 0)
		g._process(DT)
		if g.hero_react.active():
			reacted = g.hero_react.clip
			break
	expect(reacted != "", "a thug's hit plays a hero reaction (%s)" % reacted)

	print("soul_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
