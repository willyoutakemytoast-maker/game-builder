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
		"layers": [{"file": "sky.png", "x": 0, "y": 0, "scroll": 0.5}, {"file": "sky.png", "x": 0, "y": 0, "scroll": 0.5, "drift": 10.0, "wrap": 400.0}],
		"ripple": [{"file": "backdrop_v2.png", "x": 0, "y": 0}],
		"sway": [{"file": "sky.png", "x": 100, "y": 0, "amp": 1.0, "speed": 1.3}],
		"pulse": [{"file": "sky.png", "x": 0, "y": 0}],
		"spotlight": {"file": "sky.png", "y": 0, "from": 200, "to": 2000, "time": 6.0, "every": [1.0, 1.0]},
	}, "res://street")
	expect(n.layers.size() == 2, "two layers built")
	n.set_view(800.0)
	var l0: Sprite2D = n.layers[0]["sprite"]
	expect(l0.position.x == 400.0, "scroll 0.5 trails the camera: x=%s" % l0.position.x)
	for i in 30:
		n.step(0.1)
	var l1: Sprite2D = n.layers[1]["sprite"]
	expect(l1.position.x >= -400.0 and l1.position.x <= 0.0, "wrapped drift stays in one wrap: %s" % l1.position.x)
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
	print("living_bg_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
