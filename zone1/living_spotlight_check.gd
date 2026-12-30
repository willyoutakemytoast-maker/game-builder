extends SceneTree
# QA fix request: a spotlight with time 0 still sweeps and hides without NaN.
const LB := preload("res://fx/living_bg.gd")
var fails := 0
func expect(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)
func _initialize() -> void:
	var n: Node2D = LB.new()
	root.add_child(n)
	n.build({"spotlight": {"file": "sky.png", "y": 0, "from": 200, "to": 2000, "time": 0, "every": [1.0, 1.0]}}, "res://street")
	expect(n.spot != null, "spotlight built")
	if n.spot != null:
		var sp: Sprite2D = n.spot
		expect(not sp.visible and n.spot_t < 0.0, "time-0 spotlight hidden at start")
		n.step(1.0)
		expect(sp.visible and n.spot_t == 0.0, "time-0 spotlight starts its sweep after its wait")
		n.step(0.0)
		expect(sp.visible and sp.position.is_finite() and is_finite(sp.modulate.a), "time-0 spotlight is finite with no elapsed time: pos %s, alpha %s" % [sp.position, sp.modulate.a])
		for i in 2:
			n.step(0.002)
			expect(sp.visible and n.spot_t > 0.0 and sp.position.is_finite() and is_finite(sp.modulate.a), "time-0 spotlight sweeps without NaN: pos %s, alpha %s" % [sp.position, sp.modulate.a])
		expect(sp.position.x > 200.0 and sp.position.x < 2000.0, "time-0 spotlight moves during its sweep: x=%s" % sp.position.x)
		n.step(0.01)
		expect(not sp.visible and n.spot_t < 0.0 and is_equal_approx(n.spot_wait, 1.0), "time-0 spotlight hides after its sweep and waits again")
		expect(sp.position.is_finite() and is_finite(sp.modulate.a), "time-0 spotlight stays finite when it hides: pos %s, alpha %s" % [sp.position, sp.modulate.a])
		n.step(0.5)
		expect(not sp.visible and n.spot_t < 0.0 and is_equal_approx(n.spot_wait, 0.5), "time-0 spotlight stays hidden during its next wait")
		n.step(0.5)
		expect(sp.visible and n.spot_t == 0.0, "time-0 spotlight sweeps again after its next wait")
	print("living_spotlight_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
