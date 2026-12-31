extends SceneTree
# Kane's living strips wider than 8192 px load on every phone: the game re-stacks
# their frames into rows no wider than 8192, pixel-identical, same frame order.
const LB := preload("res://fx/living_bg.gd")
var fails := 0

func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var wide := 0
	for lv in [1, 2, 3, 4, 5, 7, 8]:
		for zn in [1, 2, 3]:
			var p := "res://stage/level%d/zone%d.json" % [lv, zn]
			if not FileAccess.file_exists(p):
				continue
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(d) != TYPE_DICTIONARY or not d.has("living"):
				continue
			var dir := "res://stage/level%d/%s" % [lv, str(d["living"].get("dir", "living"))]
			for l in d["living"].get("layers", []):
				var path := dir.path_join(str(l["file"]))
				if not LB._has_art(path):
					continue
				var frames := maxi(1, int(l.get("frames", 1)))
				var st: Array = LB.strip_texture(path, frames)
				var tex: Texture2D = st[0]
				expect(tex != null, "%s loads" % path)
				if tex == null:
					continue
				expect(tex.get_width() <= LB.MAX_TEX and tex.get_height() <= LB.MAX_TEX,
					"%s is %dx%d, over %d" % [path, tex.get_width(), tex.get_height(), LB.MAX_TEX])
				if int(st[2]) == 1:
					continue
				wide += 1
				# Every frame of the stacked texture equals the same frame of Kane's strip.
				var r = load(path)
				var src: Image = r if r is Image else (r as Texture2D).get_image()
				var got := tex.get_image()
				var cw := src.get_width() / frames
				var h := src.get_height()
				var cols := int(st[1])
				for i in frames:
					var a := src.get_region(Rect2i(i * cw, 0, cw, h))
					var b := got.get_region(Rect2i((i % cols) * cw, (i / cols) * h, cw, h))
					b.convert(a.get_format())
					expect(a.get_data() == b.get_data(), "%s frame %d differs after stacking" % [path, i])
				# The sprite shows the right cell for each frame number.
				var lbn: Node2D = LB.new()
				lbn.build({"layers": [l]}, dir)
				var s: Sprite2D = lbn.layers[0]["sprite"]
				expect(s.hframes * s.vframes >= frames and s.get_meta("count") == frames, "%s grid holds %d frames" % [path, frames])
				lbn.step(1.0 / float(l.get("fps", 8)) * float(frames - 1) + 0.001)
				expect(s.frame == frames - 1, "%s reaches its last frame (got %d)" % [path, s.frame])
				lbn.step(1.0 / float(l.get("fps", 8)))
				expect(s.frame == 0, "%s loops back to frame 0 (got %d)" % [path, s.frame])
				lbn.free()
	expect(wide == 5, "expected the 5 wide strips (L5Z2 churns, L7Z1 cable packets), found %d" % wide)
	print("wide strips checked: ", wide, " fails: ", fails)
	quit(1 if fails > 0 else 0)
