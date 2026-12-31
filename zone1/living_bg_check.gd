extends SceneTree
# Living backgrounds: each reusable piece works, and nothing appears without art.
const LB := preload("res://fx/living_bg.gd")
var fails := 0
func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)
func _initialize() -> void:
	var n: Node2D = LB.new()
	root.add_child(n)
	n.build({}, "res://street")
	expect(n.get_child_count() == 0, "empty config draws nothing")
	n.build({"layers": [{"file": "missing.png"}]}, "res://street")
	expect(n.layers.is_empty(), "a missing file is skipped")
	n.build({
		"layers": [{"file": "sky.png", "x": 0, "y": 0, "scroll": 0.5}, {"file": "sky.png", "x": 300, "y": 0, "scroll": 0.55, "drift": 10.0, "wrap": 2600.0}],
		"ripple": [{"file": "backdrop_v2.png", "x": 0, "y": 0}],
		"sway": [{"file": "sky.png", "x": 100, "y": 0, "amp": 1.0, "speed": 1.3}],
		"pulse": [{"file": "sky.png", "x": 0, "y": 0}],
		"spotlight": {"file": "sky.png", "y": 0, "from": 200, "to": 2000, "time": 6.0, "every": [1.0, 1.0]},
	}, "res://street")
	expect(n.layers.size() == 2, "two layers built")
	var lw: Sprite2D = n.layers[1]["sprite"]
	n.set_view(0.0)
	expect(lw.position.x == 300.0, "a wrapped layer starts at its json x at camera 0: %s" % lw.position.x)
	for l in n.layers:
		expect(l["sprite"].z_index == 0, "living layers stay at the backdrop's layer (z 0), under the L1Z3 gate doors")
	n.set_view(800.0)
	var l0: Sprite2D = n.layers[0]["sprite"]
	expect(l0.position.x == 400.0, "scroll 0.5 trails the camera: x=%s" % l0.position.x)
	for i in 30:
		n.step(0.1)
	var l1: Sprite2D = n.layers[1]["sprite"]
	var w1: float = l1.texture.get_width()
	var span: float = maxf(2600.0, 960.0 + w1)
	var seen := 0
	for v in range(0, 1281, 40):
		n.set_view(float(v))
		var x := l1.position.x
		expect(x >= v - w1 - 1.0 and x < v - w1 + span + 1.0, "wrapped layer stays within one wrap of the view (cam %d: %s)" % [v, x])
		if x < v + 960.0 and x + w1 > v:
			seen += 1
	expect(seen > 0, "a drifting layer crosses the visible screen at some camera")
	n.set_view(800.0)
	var sw: Sprite2D = n.sways[0]["sprite"]
	expect(abs(sw.position.x - 100.0) <= 1.0 and sw.position.x == roundf(sw.position.x), "sway is whole pixels within 1 px")
	var rip: Sprite2D = null
	for c in n.get_children():
		if c is Sprite2D and c.material is ShaderMaterial and (c.material as ShaderMaterial).shader.code.contains("wave"):
			rip = c
	expect(rip != null, "ripple shader on the water sprite")
	expect(n.spot != null and n.spot.visible, "spotlight sweeping after its wait")
	for i in 42:
		n.step(0.1)
	expect(n.spot_t < 0.0 and not n.spot.visible, "spotlight hides after its sweep and waits again")
	expect(n.spot.material is CanvasItemMaterial and (n.spot.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD, "spotlight is additive")
	var z3src := FileAccess.get_file_as_string("res://zone3/street.gd")
	expect(z3src.contains("door_l.z_index = 1") and not z3src.contains("z_index = 20"), "L1Z3 gate doors one layer above the backdrop, below dressing and fighters")
	var lj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://stage/level1/zone1.json"))["living"]
	var names: Array = []
	for l in lj["layers"]:
		names.append(str(l["file"]))
	expect(names.find("z1_river_haze_light.png") > names.find("z1_far_skyline.png") and names.find("z1_river_haze_light.png") < names.find("z1_mid_world.png"), "L1Z1 haze sits between skyline and mid world")
	# Animated strip on a parallax layer, a scrolled pulse, and a rare event.
	n.build({"layers": [{"file": "sky.png", "x": 0, "y": 0, "scroll": 0.65, "frames": 2, "fps": 10.0},
		{"file": "sky.png", "x": 0, "y": 0, "scroll": 0.65, "pulse": 0.2}],
		"events": [{"file": "sky.png", "x": 100, "y": 0, "scroll": 0.35, "every": [1.0, 1.0], "time": 0.4, "blend": "add"}]}, "res://street")
	var anim: Sprite2D = n.layers[0]["sprite"]
	n.set_view(800.0)
	expect(anim.position.x == 280.0, "animated strip follows its layer's scroll: %s" % anim.position.x)
	var f0 := anim.frame
	n.step(0.12)
	expect(anim.frame != f0, "animated strip changes frame")
	expect(n.layers[1]["sprite"].material is ShaderMaterial, "a layer can carry the light pulse")
	var ev: Sprite2D = n.events[0]["sprite"]
	expect(not ev.visible, "rare event hidden at start")
	for i in 10:
		n.step(0.1)
	expect(ev.visible, "rare event plays after its wait")
	expect(ev.position.x == 620.0, "rare event placed at its scroll: %s" % ev.position.x)
	for i in 4:
		n.step(0.1)
	expect(not ev.visible, "rare event hides after it plays")
	# QA fix request: a 2-frame strip wraps by one frame's width, on both edges.
	n.build({"layers": [{"file": "sky.png", "x": 0, "y": 0, "scroll": 0.0, "drift": -1.0, "wrap": 100.0, "frames": 2, "fps": 10.0}],
		"events": [{"file": "sky.png", "x": 100, "y": 0, "every": [1.0, 1.0], "time": 0, "frames": 2}]}, "res://street")
	var wrapped: Dictionary = n.layers[0]
	var ws: Sprite2D = wrapped["sprite"]
	var fw: float = float(ws.texture.get_width()) / 2.0
	for v in [0.0, 800.0]:
		n.set_view(v)
		wrapped["off"] = -fw + 10.0
		n.set_view(v)
		expect(ws.position.x == v - fw + 10.0, "2-frame strip stays until its frame leaves the left edge (cam %s: %s)" % [v, ws.position.x])
		wrapped["off"] = -fw - 10.0
		n.set_view(v)
		expect(ws.position.x == v + 950.0, "2-frame strip leaving the left edge wraps by its frame width (cam %s: %s)" % [v, ws.position.x])
		wrapped["off"] = 970.0
		n.set_view(v)
		expect(ws.position.x == v - fw + 10.0, "2-frame strip leaving the right edge wraps by its frame width (cam %s: %s)" % [v, ws.position.x])
	# QA fix request: a time-0 event still plays and hides without NaN.
	var ze: Dictionary = n.events[0]
	var zs: Sprite2D = ze["sprite"]
	n.step(1.0)
	expect(zs.visible, "time-0 event plays after its wait")
	n.step(0.0)
	expect(is_finite(zs.modulate.a), "time-0 event alpha is finite with no elapsed time: %s" % zs.modulate.a)
	n.step(0.001)
	expect(zs.visible and is_finite(zs.modulate.a) and zs.frame >= 0 and zs.frame < zs.hframes, "time-0 event plays without NaN: alpha %s, frame %s" % [zs.modulate.a, zs.frame])
	n.step(0.1)
	expect(not zs.visible and ze["t"] < 0.0 and ze["wait"] > 0.0 and is_finite(zs.modulate.a), "time-0 event hides after playing and waits again without NaN")
	print("living_bg_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
