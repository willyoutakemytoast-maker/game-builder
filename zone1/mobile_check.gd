extends SceneTree
# Touch controls (android branch): the stick and buttons press the same keys
# the keyboard does, so the game moves, attacks, specials and calls supports,
# and the menus can be driven by touch. Hidden on non-touch screens.

var failures := 0
var tc: Node = null


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("mobile_check: " + label)
		print("FAIL: " + label)


func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	tc._input(e)   # (headless runs don't deliver touches; a phone calls this itself)


func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	tc._input(e)


func frames(n: int) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	tc = root.get_node_or_null("TouchControls")
	expect(tc != null, "touch controls are loaded as an autoload")
	if tc == null:
		quit(1)
		return
	expect(not tc.enabled or DisplayServer.is_touchscreen_available(), "hidden on a screen without touch")
	tc.enabled = true
	tc.visible = true

	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await frames(3)
	g.wave_active = false
	g.feet = Vector2(300, 447)
	g.refresh()

	# Stick: touch the left side and drag right -> the hero walks right.
	var x0: float = g.feet.x
	touch(0, Vector2(150, 420), true)
	drag(0, Vector2(210, 420))
	await frames(30)
	expect(Input.is_key_pressed(KEY_D), "dragging the stick right holds the move-right key")
	expect(g.feet.x > x0 + 20.0, "the hero walks right (%.0f -> %.0f)" % [x0, g.feet.x])
	drag(0, Vector2(150, 360))
	await frames(2)
	expect(Input.is_key_pressed(KEY_W) and not Input.is_key_pressed(KEY_D), "dragging up switches to move-up")
	touch(0, Vector2(150, 360), false)
	await frames(2)
	expect(not Input.is_key_pressed(KEY_W) and not Input.is_key_pressed(KEY_D), "letting go stops")

	# Attack button -> an attack starts (a second finger works while the stick is held).
	touch(0, Vector2(150, 420), true)
	touch(1, tc.BUTTONS["attack"]["pos"], true)
	await frames(2)
	expect(g.player_attacking(), "ATK starts a combo while the stick is held")
	touch(1, tc.BUTTONS["attack"]["pos"], false)
	touch(0, Vector2(150, 420), false)
	await frames(40)

	# Touches reach the game the moment they land, and count once.
	var pin = g.player_inputs[0]
	pin.attack_taps = 0
	touch(5, tc.BUTTONS["attack"]["pos"], true)
	expect(pin.attack_taps == 1, "an ATK touch is counted at once, before the next frame (%d)" % pin.attack_taps)
	await frames(3)
	expect(pin.attack_taps <= 1, "and only once: the key press made from it isn't counted again (%d)" % pin.attack_taps)
	touch(5, tc.BUTTONS["attack"]["pos"], false)
	touch(6, Vector2(150, 420), true)
	drag(6, Vector2(210, 420))
	expect(pin.get_move_vector().x > 0.0, "the stick moves the hero in the same frame it is pushed")
	touch(6, Vector2(210, 420), false)
	expect(pin.get_move_vector() == Vector2.ZERO, "and stops the moment it is let go")
	expect(ProjectSettings.get_setting("input_devices/buffering/agile_event_flushing", false), "phones read input more than once a frame (agile flushing)")
	await frames(40)

	# Special button.
	var charges: int = g.bonk_charges
	touch(2, tc.BUTTONS["special"]["pos"], true)
	await frames(3)
	touch(2, tc.BUTTONS["special"]["pos"], false)
	await frames(2)
	expect(g.bonk_charges == charges - 1, "SP fires the special (%d -> %d)" % [charges, g.bonk_charges])

	# Support button.
	await frames(200)
	g.debug_give_support(6)
	await frames(2)
	touch(3, tc.BUTTONS["support"]["pos"], true)
	await frames(3)
	touch(3, tc.BUTTONS["support"]["pos"], false)
	expect(g.is_support_tossing() or g.support_roster()[6].is_active(), "SUP calls the support")

	# Back button sends Esc (menus go back); Android's own back key too.
	touch(4, tc.BUTTONS["back"]["pos"], true)
	await frames(1)
	expect(Input.is_key_pressed(KEY_ESCAPE), "the corner button sends Esc")
	touch(4, tc.BUTTONS["back"]["pos"], false)
	await frames(1)

	# On-screen prompts name the touch buttons, not keyboard keys.
	var Controls = load("res://controls.gd")
	expect(Controls.hint("attack") == "ATK" and Controls.hint("support") == "SUP", "prompts name the touch buttons (%s)" % Controls.hint("attack"))
	tc.enabled = false
	expect(Controls.hint("attack") != "ATK", "keyboard names come back without touch")
	tc.enabled = true

	print("mobile_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
