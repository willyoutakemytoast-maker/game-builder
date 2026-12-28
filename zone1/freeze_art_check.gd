extends SceneTree
# The Level 6 and 7 casts have drawn freeze strips: 4 frames of the enemy in ice,
# with a shimmer that loops while it is frozen, and no blue tint on top. Other
# kit enemies keep showing their last freeze frame. The Overbaked's attack row
# has its redrawn spit wind-up and spit in slots 2 and 4. Enemies with a drawn
# get-up strip play it while recovering from a knockdown.

const L6 := ["pearl", "pip", "collector", "lockjaw", "brimstone"]
const L7 := ["snap", "feedback", "dead_air", "big_rig", "cut"]

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("freeze_art_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	for n in L6 + L7:
		var img: Image = load("res://enemies/%s/freeze.png" % n).get_image()
		var cw := 224 if L6.has(n) else 192
		expect(img.get_width() == cw * 4 and img.get_height() == 160, "%s freeze strip is 4 cells of %dx160 (%dx%d)" % [n, cw, img.get_width(), img.get_height()])
		var low := 0
		for x in img.get_width():
			for y in range(140, 160):
				if img.get_pixel(x, y).a > 0.5:
					low = maxi(low, y)
		expect(low <= 145, "%s stands on the foot line (lowest pixel %d)" % [n, low])
	for n in L6 + L7:
		var gu: Image = load("res://enemies/%s/getup.png" % n).get_image()
		var gcw := 224 if L6.has(n) else 192
		expect(gu.get_width() == gcw * 4 and gu.get_height() == 160, "%s get-up strip is 4 cells of %dx160" % [n, gcw])
		var glow := 0
		for x in range(gcw * 3, gcw * 4):
			for y in range(130, 160):
				if gu.get_pixel(x, y).a > 0.5:
					glow = maxi(glow, y)
		expect(glow == 143, "%s ends its get-up on the walk foot line y 143 (%d)" % [n, glow])
	for n in L6 + L7:
		var ln: Image = load("res://enemies/%s/lean.png" % n).get_image()
		var lcw := 224 if L6.has(n) else 192
		expect(ln.get_width() == lcw * 2 and ln.get_height() == 160, "%s stomach-hit strip is 2 cells of %dx160" % [n, lcw])
		expect(ln.get_region(Rect2i(0, 0, lcw, 160)).get_data() != ln.get_region(Rect2i(lcw, 0, lcw, 160)).get_data(), "%s has two different stomach-hit frames" % n)
	# Level 3 crabs: 160x128 cells, walk foot line y 124.
	for n in ["red_snapper", "blue_shell", "sand_creeper", "coconut", "fiddler", "ghost"]:
		var cg: Image = load("res://enemies/%s/getup.png" % n).get_image()
		var cl: Image = load("res://enemies/%s/lean.png" % n).get_image()
		expect(cg.get_width() == 640 and cg.get_height() == 128, "%s get-up strip is 4 cells of 160x128" % n)
		expect(cl.get_width() == 320 and cl.get_height() == 128, "%s recoil strip is 2 cells of 160x128" % n)
		expect(cl.get_region(Rect2i(0, 0, 160, 128)).get_data() != cl.get_region(Rect2i(160, 0, 160, 128)).get_data(), "%s has two different recoil frames" % n)
		var clow := 0
		for x in range(480, 640):
			for y in range(110, 128):
				if cg.get_pixel(x, y).a > 0.5:
					clow = maxi(clow, y)
		expect(clow == 124, "%s ends its get-up on y 124 (%d)" % [n, clow])
	# Levels 4 and 5 (192x160 cells, walk foot line y 143): the get-up ends on walk frame 1.
	for n in ["lemon_head", "punk", "zester", "pucker", "rolling", "squeeze", "drop", "stick", "toast", "spreader", "whip", "belle", "bruiser", "croissant"]:
		var mg: Image = load("res://enemies/%s/getup.png" % n).get_image()
		var ml: Image = load("res://enemies/%s/lean.png" % n).get_image()
		var mw: Image = load("res://enemies/%s/walk.png" % n).get_image()
		expect(mg.get_width() == 768 and mg.get_height() == 160, "%s get-up strip is 4 cells of 192x160" % n)
		expect(ml.get_width() == 384 and ml.get_height() == 160, "%s stomach-hit strip is 2 cells of 192x160" % n)
		expect(ml.get_region(Rect2i(0, 0, 192, 160)).get_data() != ml.get_region(Rect2i(192, 0, 192, 160)).get_data(), "%s has two different stomach-hit frames" % n)
		expect(mg.get_region(Rect2i(576, 0, 192, 160)).get_data() == mw.get_region(Rect2i(0, 0, 192, 160)).get_data(), "%s ends its get-up on walk frame 1" % n)
	var obl: Image = load("res://enemies/overbaked/lean.png").get_image()
	expect(obl.get_region(Rect2i(0, 0, 192, 160)).get_data() != obl.get_region(Rect2i(192, 0, 192, 160)).get_data(), "the Overbaked has two different stomach-hit frames")
	var atk: Image = load("res://enemies/overbaked/attack.png").get_image()
	expect(atk.get_width() == 768 and atk.get_height() == 160, "Overbaked attack row is 768x160")
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.debug_goto(7, 1)
	await process_frame
	var e = g.spawn_thug(Vector2(600, 450), 1, 50, false, "right", "snap")
	expect(e != null and e.freeze_art_drawn, "snap is marked as having drawn freeze art")
	e.apply_freeze("check", 9.0)
	var seen := {}
	for i in 60:
		await physics_frame
		await process_frame
		seen[e.frame] = true
	expect(seen.size() >= 3, "a frozen snap loops its freeze strip (%d frames seen)" % seen.size())
	expect(e.modulate.b < 1.01 and absf(e.modulate.r - e.modulate.b) < 0.05, "a frozen snap is not tinted blue (%s)" % str(e.modulate))
	# A drawn get-up strip plays through the recovery (the Overbaked has one).
	g.debug_goto(8, 1)
	await process_frame
	var ob = g.spawn_overbaked(Vector2(820, 450))
	ob.summon_t = 0.0
	await process_frame
	ob.reaction.start_knockdown(1)
	var getup_frames := {}
	for i in 120:
		await physics_frame
		await process_frame
		if ob.reaction.is_recovering() and ob.texture == ob.crab_sheets.get("getup"):
			getup_frames[ob.frame] = true
	expect(getup_frames.size() >= 3, "the Overbaked plays its get-up frames while recovering (%d seen)" % getup_frames.size())
	# Level 1 cast (also Level 2's): drawn freeze, get-up and shock strips, 160x128 cells, feet y 117.
	for n in ["bottle", "knife", "speed", "heavy", "acrobat", "charger", "blocker"]:
		for k in ["freeze", "getup", "shock"]:
			var li: Image = load("res://enemies/%s/%s.png" % [n, k]).get_image()
			expect(li.get_width() == 640 and li.get_height() == 128, "%s %s strip is 4 cells of 160x128" % [n, k])
	g.debug_goto(1, 1)
	await process_frame
	var b = g.spawn_thug(Vector2(600, 450), 1, 50, false, "right", "bottle")
	await process_frame
	b.apply_freeze("check", 9.0)
	var bseen := {}
	for i in 60:
		await physics_frame
		await process_frame
		if b.texture == b.freeze_sheet:
			bseen[b.frame] = true
	expect(bseen.size() >= 3, "a frozen bottle loops its drawn freeze strip (%d frames seen)" % bseen.size())
	expect(absf(b.modulate.r - b.modulate.b) < 0.05, "a frozen bottle is not tinted blue (%s)" % str(b.modulate))
	b.release_freeze("check")
	b.reaction.start_knockdown(1)
	var gseen := {}
	for i in 90:
		await physics_frame
		await process_frame
		if b.texture == b.getup_sheet:
			gseen[b.frame] = true
	expect(gseen.size() >= 3, "a knocked-down bottle plays its drawn get-up (%d frames seen)" % gseen.size())
	print("freeze_art_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
