extends SceneTree
# Game Builder QA fix request (1:10 PM ET, f2940e4): living ambient_replace and
# ambient_add apply only when the zone's living background actually attaches.
const SD := preload("res://fx/stage_dressing.gd")
const LB := preload("res://fx/living_bg.gd")
const DIR := "user://ambient_replace_check"
var fails := 0

func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	call_deferred("_run")

func real_loops(level: int, zone: int, living: bool) -> Array:
	var dir := "res://stage/level%d" % level
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("zone%d.json" % zone)))
	var amb: Array = data.get("ambient", []).duplicate(true)
	if living:
		var lv: Dictionary = data.get("living", {})
		var rep: Dictionary = lv.get("ambient_replace", {})
		for a in amb:
			if rep.has(str(a["file"])):
				a["file"] = rep[str(a["file"])]
		amb = amb.filter(func(a): return not str(a["file"]).is_empty())
		amb.append_array(lv.get("ambient_add", []))
	var out: Array = []
	for a in amb:
		out.append([dir.path_join(str(a["file"])), Vector2(float(a["x"]), float(a["y"]) + SD.TOP), int(a.get("frames", 1)), float(a.get("fps", 8))])
	return out

func snapshot(dr: Node2D) -> Array:
	var out: Array = []
	for a in dr.ambient:
		var sp: Sprite2D = a["sprite"]
		var tex: String = sp.texture.resource_path
		if tex.is_empty():
			tex = "width %d" % sp.texture.get_width()
		out.append([tex, sp.position, sp.hframes, float(a["fps"])])
	return out

func check_real(level: int, zone: int, installed: bool) -> void:
	for dressing_first in [true, false]:
		var host := Node2D.new()
		root.add_child(host)
		var backdrop := Sprite2D.new()
		host.add_child(backdrop)
		var actors := Node2D.new()
		host.add_child(actors)
		var dr := SD.new()
		host.add_child(dr)
		var living: Node2D = null
		if dressing_first:
			dr.build(level, zone, actors)
			living = LB.attach(host, backdrop, level, zone, null)
		else:
			living = LB.attach(host, backdrop, level, zone, null)
			dr.build(level, zone, actors)
		var label := "L%dZ%d (living_on %s, %s first)" % [level, zone, SD.living_on, "dressing" if dressing_first else "living background"]
		expect((living != null) == installed, label + ": living background attachment")
		expect(backdrop.visible == not installed, label + ": flat backdrop visibility")
		var want := real_loops(level, zone, installed)
		var got := snapshot(dr)
		expect(got == want, label + ": ambient loops\n  got  %s\n  want %s" % [got, want])
		host.free()

func write_file(name: String, text: String) -> void:
	var f := FileAccess.open(DIR.path_join(name), FileAccess.WRITE)
	f.store_string(text)
	f.close()

func png(name: String, width: int) -> void:
	var img := Image.create(width, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.save_png(DIR.path_join(name))

func fixture(fsd, flb, data: Dictionary, want_widths: Array, attached: bool, label: String) -> void:
	write_file("zone1.json", JSON.stringify(data))
	fsd.living_on = SD.living_on
	var host := Node2D.new()
	root.add_child(host)
	var actors := Node2D.new()
	host.add_child(actors)
	var backdrop := Sprite2D.new()
	host.add_child(backdrop)
	var dr = fsd.new()
	host.add_child(dr)
	dr.build(3, 1, actors)
	var n: Node2D = flb.attach(host, backdrop, 3, 1, null)
	expect((n != null) == attached, label + ": living background attachment")
	var widths: Array = []
	for a in dr.ambient:
		widths.append(a["sprite"].texture.get_width())
	expect(widths == want_widths, label + ": got loop widths %s, want %s" % [widths, want_widths])
	host.free()

func _run() -> void:
	var old_on: bool = SD.living_on
	var old_doors: bool = SD.doors_on
	SD.doors_on = false
	SD.living_on = true
	for k in [[1, 2], [1, 3], [2, 1], [2, 2]]:
		# Once a zone's approved art is installed, it must switch to its new loops.
		check_real(k[0], k[1], not LB.zone_config(k[0], k[1]).is_empty())
	check_real(1, 1, true)
	expect(real_loops(1, 1, true) != real_loops(1, 1, false), "L1Z1 defines living ambient changes")
	SD.living_on = false
	for k in [[1, 1], [1, 2], [1, 3], [2, 1], [2, 2]]:
		check_real(k[0], k[1], false)
	SD.living_on = true

	# Fixtures keep the missing-art case covered after the real zones get art.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	png("original_a.png", 10)
	png("original_b.png", 11)
	png("original_c.png", 12)
	png("replacement.png", 20)
	png("added.png", 30)
	var lb_source := FileAccess.get_file_as_string("res://fx/living_bg.gd")
	lb_source = lb_source.replace('3: "res://stage/level3"', '3: "%s"' % DIR)
	lb_source = lb_source.replace('var dir: String = LEVEL_DIRS[level].path_join(str(cfg.get("dir", "living")))', 'var dir: String = "res://stage/level1/living"')
	write_file("living_bg.gd", lb_source)
	var sd_source := FileAccess.get_file_as_string("res://fx/stage_dressing.gd")
	sd_source = sd_source.replace('"res://fx/living_bg.gd"', '"%s/living_bg.gd"' % DIR)
	write_file("stage_dressing.gd", sd_source)
	var fsd = load(DIR.path_join("stage_dressing.gd"))
	var flb = load(DIR.path_join("living_bg.gd"))
	if fsd == null or flb == null:
		expect(false, "fixture scripts did not load")
	else:
		fsd.level_dirs[3] = DIR
		fsd.doors_on = false
		var data := {
			"ambient": [
				{"file": "original_a.png", "x": 0, "y": 0},
				{"file": "original_b.png", "x": 20, "y": 0},
				{"file": "original_c.png", "x": 40, "y": 0}],
			"living": {
				"layers": [{"file": "z1_far_sky.png"}, {"file": "missing.png"}],
				"ambient_replace": {"original_a.png": "missing_replacement.png", "original_b.png": "", "original_c.png": "replacement.png"},
				"ambient_add": [{"file": "added.png", "x": 60, "y": 0}]}
		}
		fixture(fsd, flb, data, [10, 11, 12], false, "partially missing living art")
		data["living"]["layers"] = [{"file": "missing.png"}]
		fixture(fsd, flb, data, [10, 11, 12], false, "missing living art")
		data["living"]["layers"] = []
		fixture(fsd, flb, data, [10, 11, 12], false, "no living layers")
		data["living"]["layers"] = [{"file": "z1_far_sky.png"}, {"file": "z1_cloud_wisp.png"}]
		data["living"]["ambient_replace"]["original_a.png"] = "replacement.png"
		fixture(fsd, flb, data, [20, 20, 30], true, "installed living art replaces, retires and adds loops")
		SD.living_on = false
		fixture(fsd, flb, data, [10, 11, 12], false, "living backgrounds off")
		SD.living_on = true

	SD.living_on = old_on
	SD.doors_on = old_doors
	for name in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	print("ambient_replace_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
