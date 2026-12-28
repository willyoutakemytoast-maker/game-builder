extends SceneTree
# Prop surprises: off without Kane's art; with it, a boom hurts and launches
# enemies close by, a pop hits the nearest enemy in the eye (1 damage, stun).
var g; var n := 0; var t0 := 0; var fails := 0; var near; var far; var Demo
func _initialize():
	preload("res://fx/stage_dressing.gd").doors_on = false
	g = load("res://demo.tscn").instantiate(); root.add_child(g); Demo = g.get_script()
func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1; print("FAIL ", msg)
func _process(_d):
	n += 1
	if n == 5:
		g.debug_goto(1, 2); g.god_mode = true
		for x in g.enemies.duplicate(): g.hit_enemy(x, 99)
		g.enemies.clear(); g.wave_active = false
		var art := ResourceLoader.exists("res://props/surprise_boom.png")
		check(g.surprises_ready() == art, "surprises only with the art")
		Demo.surprises_force = true
		var at := Vector2(800, 440)
		near = g.spawn_thug(at + Vector2(60, 0), 0, 9, false, "right", "standard"); near.set_meta("entered", true)
		far = g.spawn_thug(at + Vector2(330, 0), 0, 9, false, "right", "standard"); far.set_meta("entered", true)
		g.surprise_roll = func() -> float: return 0.05
		var l0: int = near.get_meta("life"); var f0: int = far.get_meta("life")
		check(g._prop_surprise("crate", at) == "boom", "low roll = boom")
		check(int(near.get_meta("life")) == l0 - 2, "boom hits a close enemy for 2 (%d -> %d)" % [l0, near.get_meta("life")])
		check(int(far.get_meta("life")) == f0, "boom leaves a far enemy alone")
		check(g._prop_surprise("hydrant", at) == "", "hydrant keeps its own effect")
		g.surprise_roll = func() -> float: return 0.9
		check(g._prop_surprise("crate", at) == "", "high roll = nothing")
		g.surprise_roll = func() -> float: return 0.2
		g.set_meta("pop_life", int(far.get_meta("life")))
		check(g._prop_surprise("crate", at + Vector2(300, 0)) == "pop", "middle roll = pop")
		t0 = Time.get_ticks_msec()
	if n > 5 and Time.get_ticks_msec() - t0 > 900 and t0 > 0:
		check(int(far.get_meta("life")) == int(g.get_meta("pop_life")) - 1, "pop hits the nearest enemy for 1")
		Demo.surprises_force = false
		print("prop_surprise_check: fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
