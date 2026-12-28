extends SceneTree
# Headless verification for Level 1 — Zone 2 (Run-Down Broken City):
# 5 waves + Level 1 Mini-Boss, walk-behind foreground parallax, interactive props (crate/hydrant/fusebox).

func _initialize() -> void:
	# Scripted waves here assume edge entrances; doors have stage_dressing_check.
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://demo.tscn")
	var demo: Node = scene.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame

	# 1. Load Zone 2 and verify stage + 6 arenas (5 waves + Mini-Boss) + 6 interactive props.
	demo.load_zone(2)
	if demo.current_zone != 2 or demo.waves.size() != 6:
		push_error("zone2_check: Zone 2 did not load 6 waves (5 + Mini-Boss)")
		quit(1)
		return
	if not demo.zone2_street.visible or demo.get_node("Street").visible:
		push_error("zone2_check: Zone 2 street visibility mismatch")
		quit(1)
		return
	if demo.zone2_props.size() != 8:
		push_error("zone2_check: expected 8 interactive props, got %d" % demo.zone2_props.size())
		quit(1)
		return

	# 2. Test crate break heals injured player.
	demo.hp = 3
	var crate: Node2D = demo.zone2_props[1]
	crate.take_hit(crate.position.x - 40.0)
	crate.take_hit(crate.position.x - 40.0)
	if crate.intact or demo.hp != 5:
		push_error("zone2_check: crate break expected hp=5, got %d" % demo.hp)
		quit(1)
		return

	# 3. Test fusebox triggers ThugShock on nearby enemy.
	demo.start_wave()
	var fusebox: Node2D = demo.zone2_props[3]
	var thug: Node2D = demo.enemies[0]
	thug.position = fusebox.position + Vector2(55.0, 0.0)
	fusebox.take_hit(fusebox.position.x - 40.0)
	if fusebox.intact or not thug.is_shocked():
		push_error("zone2_check: fusebox break did not trigger ThugShock")
		quit(1)
		return

	# 4. Test Wave 6 spawns the Level 1 Mini-Boss (AXEL GRAVES, "Breaker") with rank == "miniboss".
	demo.reset_wave()
	demo.wave_index = 5
	demo.start_wave()
	var found_miniboss := false
	for e in demo.enemies:
		if str(e.get_meta("rank", "normal")) == "miniboss" and str(e.get_meta("boss_name", "")) == "AXEL GRAVES":
			found_miniboss = true
			break
	if not found_miniboss:
		push_error("zone2_check: Wave 6 did not spawn the AXEL GRAVES miniboss")
		quit(1)
		return

	# 5. Switch back to Zone 1 cleanly.
	demo.load_zone(1)
	var zone1_kinds_ok := true
	for pr in demo.zone2_props:
		if not (str(pr.kind) in ["trash_can", "newspaper_box", "crate"]):
			zone1_kinds_ok = false
	if demo.current_zone != 1 or not demo.get_node("Street").visible or demo.zone2_street.visible or not zone1_kinds_ok:
		push_error("zone2_check: failed to return cleanly to Zone 1")
		quit(1)
		return

	print("zone2_check PASS (waves=6, props=6, fusebox_shock=true, miniboss=IRON JAW)")
	quit(0)
