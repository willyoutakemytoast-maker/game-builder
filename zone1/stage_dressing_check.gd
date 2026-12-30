extends SceneTree
# Stage dressing: foreground cutouts (sorted in front, dim over the hero) and
# door entrances (one enemy per wave, same HP and AI).
const SD := preload("res://fx/stage_dressing.gd")
var g; var n := 0; var fails := 0

func _initialize():
	g = load("res://demo.tscn").instantiate(); root.add_child(g)

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1; print("FAIL ", msg)

func _png(path: String, w: int, h: int) -> void:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8); img.fill(Color(0.2, 0.1, 0.1, 1.0)); img.save_png(path)

func _process(d):
	n += 1
	if n == 5:
		DirAccess.make_dir_recursive_absolute("user://stage_test")
		_png("user://stage_test/fg_a.png", 36, 168)
		_png("user://stage_test/door_open.png", 90 * 6, 150)
		_png("user://stage_test/door_front.png", 90, 150)
		_png("user://stage_test/amb.png", 40 * 4, 30)
		var data := {"ambient": [{"file": "amb.png", "x": 300, "y": 100, "frames": 4, "fps": 8}],
			"foreground": [{"file": "fg_a.png", "x": 600, "y": 476}],
			"doors": [{"id": "T", "open": "door_open.png", "front": "door_front.png", "rect": [500, 190, 90, 150], "exit": [545, 345], "face": "right"}]}
		var f := FileAccess.open("user://stage_test/zone1.json", FileAccess.WRITE); f.store_string(JSON.stringify(data)); f.close()
		SD.level_dirs[2] = "user://stage_test"
		check(SD.foreground_on == false, "foreground props are off by default (Mark, Dec 30)")
		SD.foreground_on = true   # test the feature itself
		SD.doors_on = true
		SD.door_chance = 1.0
		g.debug_goto(2, 1); g.god_mode = true
		for x in g.enemies.duplicate(): g.hit_enemy(x, 99)
		g.enemies.clear(); g.wave_active = false
		var ds = g.dressing
		check(ds.pieces.size() == 1, "one foreground piece (%d)" % ds.pieces.size())
		check(ds.doors.size() == 1, "one door (%d)" % ds.doors.size())
		check(ds.ambient.size() == 1 and ds.ambient[0]["sprite"].hframes == 4, "one ambient loop")
		if ds.ambient.size() == 1:
			var seen_f := {}
			for k in 40:
				ds.step(1.0 / 60.0, Rect2()); seen_f[ds.ambient[0]["sprite"].frame] = true
			check(seen_f.size() >= 3, "ambient loop animates (%s)" % [seen_f.keys()])
		if ds.pieces.size() == 1:
			var p: Sprite2D = ds.pieces[0]
			check(p.get_parent() == g.get_node("Actors"), "foreground sorts with the fighters")
			check(p.position.y > 520.0, "foreground base is in front of every lane (%s)" % p.position.y)
			# The hero overlapping it dims it; away it comes back.
			for i in 20: ds.step(1.0 / 60.0, Rect2(Vector2(590, 400), Vector2(60, 120)))
			check(absf(p.modulate.a - SD.DIM) < 0.01, "dims over the hero (%s)" % p.modulate.a)
			for i in 20: ds.step(1.0 / 60.0, Rect2(Vector2(100, 400), Vector2(60, 120)))
			check(p.modulate.a > 0.99, "comes back when the hero leaves")
		if ds.doors.size() == 1:
			var dd: Dictionary = ds.doors[0]
			check(dd["sprite"].hframes == 6, "door strip has 6 frames")
			check(not ds.free_door(0, 960, 1).is_empty(), "door free on screen")
			check(ds.free_door(1000, 1900, 1).is_empty(), "door off screen not offered")
			ds.open_door(dd, 1)
			var seen := {}
			for i in 120:
				ds.step(1.0 / 60.0, Rect2())
				seen[dd["sprite"].frame] = true
			check(seen.has(4) and seen.has(5) and dd["sprite"].frame == 0, "door opens, holds, closes (%s)" % [seen.keys()])
			check(ds.free_door(0, 960, 1).is_empty(), "one use per wave")
			# Real wave start: exactly one enemy comes out of the door.
			g.wave_index = 0
			var before: int = g.enemies.size()
			g.start_wave()
			var from_door := 0; var lives_ok := true
			for e in g.enemies:
				if e.has_meta("door"): from_door += 1
			check(from_door == 1, "one enemy per wave uses the door (%d)" % from_door)
			check(g.enemies.size() - before == g.waves[0].thugs.size(), "same number of enemies")
			var de = null
			for e in g.enemies:
				if e.has_meta("door"): de = e
			if de != null:
				check(not de.visible, "door enemy hidden while the door is closed")
				check(de.position.y >= 377.0 and de.position.y < 400.0, "door enemy starts at the doorway foot (%s)" % de.position.y)
				for i in 20: ds.step(1.0 / 60.0, Rect2())
				check(de.visible, "door enemy shows once the door is open")
	if n == 8:
		SD.level_dirs.erase(2)
		SD.doors_on = true
		SD.door_chance = 0.5
		print("stage_dressing_check: fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
