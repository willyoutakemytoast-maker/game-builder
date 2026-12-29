extends SceneTree
# CONTINUE (fail screen) follows demo.continue_from:
#   "spot" (default): right where you fell, in the same zone and wave, with the
#     remaining enemies and any boss damage kept; full lives, health and
#     specials; the respawn shield; a burst that knocks nearby enemies down
#     (no damage), shoves a boss back and clears thrown things and hazards.
#   "zone": the start of the zone you fell in, full lives.
#   "level": Zone 1 of the level, full lives (the old rule).
# Each continue uses one up; switching fighter on the picker works on the spot.

const DT := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("continue_check: " + label)
		print("FAIL: " + label)


func fall(g) -> void:
	# Lose the last life and reach the fail screen.
	g.lives = 1
	g.hurt = 0.0
	g.respawn_guard = 0.0
	g.defeat(g.feet.x)
	g.finish_soul_return()
	for i in 5:
		g._process(DT)


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	expect(g.CONTINUE_FROM == "spot", "the default is to continue on the spot")

	# --- On the spot, mid-wave in Level 3 Zone 2.
	g.debug_goto(3, 2)
	g.feet = Vector2(1180, 450)
	g.wave_index = 1
	g.refresh()                       # wave 2 of 3 starts
	expect(g.wave_active, "a wave is on")
	var wave_before: int = g.wave_index
	var near = null
	var far = null
	for e in g.enemies:
		e.set_meta("entered", true)
	if g.enemies.size() >= 2:
		near = g.enemies[0]
		far = g.enemies[1]
		near.position = g.feet + Vector2(80, 0)
		far.position = g.feet + Vector2(600, 0)
	var count: int = g.enemies.size()
	var near_life: int = int(near.get_meta("life")) if near else 0
	g.bonk_charges = 0
	var spot: Vector2 = g.feet
	fall(g)
	expect(g.game_over, "the fail screen is up")
	expect(g.continue_rule_text().begins_with("Get back up right here"), "the fail screen says you'll get back up right here")
	var left: int = g.continues_left
	g.resolve_game_over(0)
	expect(not g.game_over and g.continues_left == left - 1, "continue uses one up")
	expect(g.current_level == 3 and g.current_zone == 2 and g.wave_index == wave_before and g.wave_active, "same level, zone and wave")
	expect(g.feet.distance_to(spot) < 2.0, "the hero gets up where they fell")
	expect(g.lives == g.START_LIVES and g.hp == g.MAX_HP and g.bonk_charges == g.MAX_BONKS, "full lives, health and specials")
	expect(g.respawn_guard > 0.0, "with the respawn shield")
	expect(g.enemies.size() == count, "the remaining enemies are still there")
	if near:
		expect(int(near.get_meta("life")) == near_life, "the burst does no damage")
		expect(near.reaction != null and near.reaction.is_active(), "the burst knocks nearby enemies down")
		expect(not far.reaction.is_active() if far.reaction != null else true, "enemies far away are left alone")
	expect(g.level2_street.coast.is_empty(), "hazards are cleared")
	expect(g.hero.get_parent().visible, "the hero is visible again")

	# --- On the spot at a boss: the boss keeps its damage.
	g.debug_goto(1, 2)
	g.spawn_breaker()
	var b = g.breaker
	b.set_meta("life", int(b.get_meta("life")) - 10)
	var boss_life: int = int(b.get_meta("life"))
	g.feet = b.position + Vector2(-60, 0)
	var bx: float = b.position.x
	fall(g)
	g.resolve_game_over(0)
	expect(is_instance_valid(b) and int(b.get_meta("life")) == boss_life, "the boss keeps the damage you did")
	expect(absf(b.position.x - bx) > 50.0, "and is shoved back by the burst")

	# --- Switching fighter on the picker, on the spot.
	g.continues_left = 2
	fall(g)
	g.continue_with("bowman")
	expect(g.character_id == "bowman" and not g.game_over, "the picked fighter continues on the spot")

	# --- The other rules.
	g.continue_from = "zone"
	g.debug_goto(2, 2)
	g.feet = Vector2(1500, 430)
	g.continues_left = 2
	fall(g)
	expect(g.continue_rule_text().begins_with("Restart this zone"), "zone rule: the fail screen says so")
	g.resolve_game_over(0)
	expect(g.current_level == 2 and g.current_zone == 2 and g.wave_index == 0 and g.feet.x < 400.0, "zone rule: back to the start of the zone")
	expect(g.lives == g.START_LIVES, "zone rule: full lives")
	g.continue_from = "level"
	g.continues_left = 2
	fall(g)
	g.resolve_game_over(0)
	expect(g.current_level == 2 and g.current_zone == 1, "level rule: back to Zone 1 of the level")
	g.continue_from = g.CONTINUE_FROM

	# --- No continues left: only quit.
	g.continues_left = 0
	fall(g)
	expect(not g.has_continue(), "no continues left")

	print("continue_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
