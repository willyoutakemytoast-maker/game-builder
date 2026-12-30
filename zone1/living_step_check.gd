extends SceneTree
# Level 2+ streets advance living backgrounds even when the zone has no sky cloud.
const SD := preload("res://fx/stage_dressing.gd")
const DIR := "user://living_step_check"
var fails := 0

func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	call_deferred("_run")

func write_file(name: String, text: String) -> void:
	var f := FileAccess.open(DIR.path_join(name), FileAccess.WRITE)
	f.store_string(text)
	f.close()

func tick(s: Node2D, count: int) -> void:
	# Like the engine, only call _process while the street has processing enabled.
	for i in count:
		if s.is_processing():
			s._process(0.25)

func _run() -> void:
	# Keep fixture configs in user:// so the real zone files are never changed.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var full := {
		"dir": "res://street",
		"layers": [
			{"file": "sky.png", "x": 300, "y": 0, "scroll": 1.0, "drift": 20.0},
			{"file": "sky.png", "x": 0, "y": 0, "scroll": 1.0, "frames": 2, "fps": 2.0}],
		"events": [{"file": "sky.png", "x": 100, "y": 0, "every": [0.5, 0.5], "time": 2.0}]
	}
	for z in [1, 3]:
		write_file("zone%d.json" % z, JSON.stringify({"living": full}))
	write_file("zone2.json", JSON.stringify({"living": full}))
	var lb_source := FileAccess.get_file_as_string("res://fx/living_bg.gd")
	lb_source = lb_source.replace('3: "res://stage/level3"', '3: "%s"' % DIR)
	lb_source = lb_source.replace('var dir: String = LEVEL_DIRS[level].path_join(str(cfg.get("dir", "living")))', 'var dir: String = "res://street"')
	write_file("living_bg.gd", lb_source)
	var street_source := FileAccess.get_file_as_string("res://level2/street.gd")
	street_source = street_source.replace('preload("res://fx/living_bg.gd")', 'preload("%s/living_bg.gd")' % DIR)
	write_file("street.gd", street_source)

	var old_on: bool = SD.living_on
	SD.living_on = false
	var script = load(DIR.path_join("street.gd"))
	if script == null:
		print("living_step_check: FAIL (street script did not load)")
		SD.living_on = old_on
		quit(1)
		return
	var s = script.new()
	root.add_child(s)
	await process_frame
	SD.living_on = true

	for z in [1, 3]:
		s.set_level_zone(3, z)
		expect(s.living != null, "L3Z%d has a living node" % z)
		expect(not s.sky_cloud.visible and not s.far_sky.visible, "L3Z%d has no sky cloud" % z)
		if s.living == null:
			continue
		expect(s.is_processing(), "L3Z%d processes its living layers without a sky cloud" % z)
		s.living.set_view(0.0)
		var drift: Sprite2D = s.living.layers[0]["sprite"]
		var anim: Sprite2D = s.living.layers[1]["sprite"]
		var ev: Sprite2D = s.living.events[0]["sprite"]
		var x0 := drift.position.x
		var f0 := anim.frame
		tick(s, 2)
		expect(drift.position.x == x0 + 10.0, "L3Z%d drifting layer advances 10 px in 0.5 s: %s -> %s" % [z, x0, drift.position.x])
		expect(anim.frame != f0, "L3Z%d animated layer changes frame" % z)
		expect(ev.visible, "L3Z%d event starts after its wait" % z)

	# Actual engine frames must advance the layer too.
	s.set_level_zone(3, 1)
	if s.living != null:
		var n = s.living
		await process_frame
		await process_frame
		await process_frame
		expect(n._clock > 0.0, "L3Z1 living layers advance during engine frames")

	# Existing L3Z2 sky cloud, with and without living layers.
	SD.living_on = false
	s.set_level_zone(3, 2)
	expect(s.living == null, "living backgrounds off leave the plain L3Z2 sky")
	expect(s.sky_cloud.visible and s.is_processing(), "L3Z2 sky cloud still enables processing")
	var c0: float = s.cloud_x
	tick(s, 1)
	expect(is_equal_approx(s.cloud_x, c0 - s.cloud_speed * 0.25), "L3Z2 sky cloud drifts at its original speed")

	SD.living_on = true
	s.set_level_zone(3, 2)
	expect(s.living != null and s.is_processing(), "L3Z2 with living layers processes")
	expect(not s.sky_cloud.visible, "L3Z2 living layers hide the old sky cloud")
	if s.living != null:
		var n = s.living
		tick(s, 1)
		expect(is_equal_approx(n._clock, 0.25), "L3Z2 living layers advance once per tick")

	# Leaving a processed zone for one with neither must stop processing.
	SD.living_on = false
	s.set_level_zone(3, 1)
	expect(s.living == null and not s.is_processing(), "a zone with no cloud and no living layers does not process")

	SD.living_on = old_on
	s.free()
	for name in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	print("living_step_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
