extends SceneTree
# BONK V2 barrage (Mark, Dec 29; test only until Kane's cast sheet): 12
# fireballs from alternating hands home on every enemy on screen; each enemy
# takes BONK's damage once per cast. Off by default, so the old BONK ships.
var failures := 0
func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("bonk_volley_check: " + label)
		print("FAIL: " + label)
var hits := 0
var firsts := 0
func _initialize() -> void:
	call_deferred("_run")
func _on_hit(e, first) -> void:
	hits += 1
	if first:
		firsts += 1
func _run() -> void:
	var BV := preload("res://fx/bonk_volley.gd")
	expect(BV.test_on == true, "the barrage is on for playtest builds")
	expect(BV.native_cast == true, "uses Kane's native cast sheet")
	expect(BV.available(), "Kane's barrage art is in the project")
	BV.test_on = true
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 20:
		await process_frame
	g.debug_goto(1, 1)
	for i in 20:
		await process_frame
	for e in g.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	g.enemies.clear()
	g.select_character("enter2credits")
	g.feet = Vector2(260, 450)
	g.refresh()
	for p in [Vector2(520, 450), Vector2(700, 405), Vector2(760, 490), Vector2(880, 430)]:
		var e = g.spawn_thug(p, 3, 30, false, "right")
		e.set_meta("entered", true)
	g.bonk_volley.fireball_hit.connect(_on_hit)
	var hp0 := []
	for e in g.enemies:
		hp0.append(int(e.get_meta("life", -1)))
	print("volley on: ", g.bonk_volley_on())
	g.fight(1.0 / 60.0, false, true)
	for i in 900:
		await process_frame
	var hp1 := []
	for e in g.enemies:
		hp1.append(int(e.get_meta("life", -1)) if is_instance_valid(e) else -9)
	print("fireball hits ", hits, " first-per-enemy ", firsts, " life ", hp0, " -> ", hp1, " balls left ", g.bonk_volley.balls.size())
	expect(hits == 12, "all 12 fireballs reach a target (%d)" % hits)
	expect(firsts == 4, "every one of the 4 on-screen enemies is hit (%d)" % firsts)
	var same := true
	for i in hp0.size():
		if hp0[i] - hp1[i] != hp0[0] - hp1[0] or hp0[i] - hp1[i] <= 0:
			same = false
	expect(same, "each enemy takes the same damage %s -> %s" % [str(hp0), str(hp1)])
	expect(hp0[0] - hp1[0] == 4, "on par with the other specials: 4 per enemy per cast (%d)" % (hp0[0] - hp1[0]))
	print("bonk_volley_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
