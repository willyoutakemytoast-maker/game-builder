extends SceneTree
# Level 7's three native backdrops have their blinking lights painted on, and
# Level7/zoneN/lights.gd lists them. Each listed light must sit on its painted
# lamp (the backdrop shows the light's "on" colour there) and above the floor,
# and Master Control's static screens and meters must stay above the floor.

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("l7_lights_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	for z in 3:
		var img: Image = load("res://Level7/zone%d/backdrop.png" % (z + 1)).get_image()
		if img.is_compressed():
			img.decompress()
		expect(img.get_width() == 2560 and img.get_height() == 496, "zone %d backdrop is 2560x496" % (z + 1))
		var lights: Array = load("res://Level7/zone%d/lights.gd" % (z + 1)).LIGHTS
		expect(lights.size() > 0, "zone %d has blinking lights" % (z + 1))
		var off := 0
		for l in lights:
			if l[1] + l[3] > 330 or l[0] < 0 or l[0] + l[2] > 2560:
				off += 1
				continue
			var c := img.get_pixel(l[0], l[1])
			var want := Color(l[4])
			if absf(c.r - want.r) + absf(c.g - want.g) + absf(c.b - want.b) > 0.06:
				off += 1
		expect(off == 0, "zone %d: every light sits on its painted lamp (%d of %d do not)" % [z + 1, off, lights.size()])
	var mc = load("res://Level7/zone2/lights.gd")
	for k in mc.STATIC:
		expect(k[1] + k[3] <= 330, "static screen at x %d is above the floor" % k[0])
	for m in mc.METERS:
		expect(m[4] <= m[1] + m[3] and m[1] + m[3] <= 330, "meter at x %d: baseline inside its glass, above the floor" % m[0])
	print("l7_lights_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
