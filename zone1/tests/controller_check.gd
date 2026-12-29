extends SceneTree
# Controller support button: RT (pulled past 40%) or RB calls the support;
# a light pull does nothing; holding doesn't call it twice; any pad works in
# single player; keyboard E still works.

var failures := 0
var g: Node


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("controller_check: " + label)
		print("FAIL: " + label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func rt(v: float, dev := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = dev
	e.axis = JOY_AXIS_TRIGGER_RIGHT
	e.axis_value = v
	Input.parse_input_event(e)


func rb(p: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = JOY_BUTTON_RIGHT_SHOULDER
	e.pressed = p
	Input.parse_input_event(e)


func key_e(p: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_E
	e.physical_keycode = KEY_E
	e.pressed = p
	Input.parse_input_event(e)


func idle(who) -> void:
	var n := 0
	while (who.is_active() or g.is_support_tossing()) and n < 3000:
		n += 1
		g.feet = Vector2(300, 447)
		g.hp = g.MAX_HP
		await process_frame


func ready_cora():
	var who = g.support_roster()[6]
	await idle(who)
	g.debug_give_support(6)
	await frames(2)
	return who


func _run() -> void:
	g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	g.feet = Vector2(300, 447)
	g.refresh()

	var who = await ready_cora()
	for v in [0.2, 0.45, 0.7, 1.0]:
		rt(v)
		await frames(1)
	await frames(2)
	expect(g.is_support_tossing(), "a full RT pull calls the support")
	await idle(who)
	g.debug_give_support(6)
	await frames(10)
	expect(not g.is_support_tossing(), "holding RT doesn't call it again")
	rt(0.0)
	await frames(2)

	who = await ready_cora()
	rt(0.3)
	await frames(3)
	expect(not g.is_support_tossing(), "a light RT pull (30%) does nothing")
	rt(0.5)
	await frames(3)
	expect(g.is_support_tossing(), "RT past 40% calls the support")
	rt(0.0)

	who = await ready_cora()
	rb(true)
	await frames(3)
	expect(g.is_support_tossing(), "RB calls the support")
	rb(false)

	who = await ready_cora()
	rt(1.0, 1)
	await frames(3)
	expect(g.is_support_tossing(), "a second controller's RT works in single player")
	rt(0.0, 1)

	who = await ready_cora()
	key_e(true)
	await frames(3)
	expect(g.is_support_tossing(), "keyboard E still calls the support")
	key_e(false)

	print("controller_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
