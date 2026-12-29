extends SceneTree
# Remappable controls: rebinding, swapping on conflicts, reserved keys, at
# least one key per action, save/load, the game following new bindings, and
# the menu's controls screen capturing a key and a controller button.

const Controls := preload("res://controls.gd")
const PlayerInput := preload("res://player_input.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("controls_check: " + label)
		print("FAIL: " + label)


func key(k: int, p := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = p
	return e


func btn(b: int, p := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = p
	return e


func trig(axis: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = v
	return e


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Controls.PATH))
	Controls.load_saved()
	expect(Controls.keys_for("attack") == [KEY_J, KEY_SPACE] and Controls.pad_for("support").size() == 2, "defaults load")

	# Rebind and swap.
	expect(Controls.set_key("attack", 0, KEY_L), "attack can move to L")
	expect(Controls.keys_for("attack") == [KEY_L, KEY_SPACE], "attack is L / Space")
	Controls.set_key("attack", 0, KEY_K)
	expect(Controls.keys_for("attack")[0] == KEY_K and Controls.keys_for("special")[0] == KEY_L, "binding a used key swaps the two")
	expect(not Controls.set_key("attack", 0, KEY_R) and not Controls.set_key("special", 0, KEY_F2) and not Controls.set_key("up", 0, KEY_ESCAPE), "R, F2 and Esc are reserved")
	expect(not Controls.clear_slot("special", 0, false) and Controls.keys_for("special") == [KEY_L], "can't clear an action's only key")
	expect(not Controls.set_key("support", 1, KEY_L) and Controls.keys_for("special") == [KEY_L], "can't take an action's only key into an empty slot")
	expect(Controls.set_key("up", 0, KEY_L) and Controls.keys_for("special") == [KEY_W] and Controls.keys_for("up")[0] == KEY_L, "swapping a key for another is fine")
	Controls.set_key("up", 0, KEY_W)
	Controls.set_pad("special", 0, "b:%d" % JOY_BUTTON_RIGHT_SHOULDER)
	expect(Controls.pad_for("special") == ["b:%d" % JOY_BUTTON_RIGHT_SHOULDER] and Controls.pad_for("support").has("b:%d" % JOY_BUTTON_Y), "pad bindings swap too")
	Controls.set_pad("attack", 1, "a:%d" % JOY_AXIS_TRIGGER_LEFT)
	expect(not Controls.set_pad("left", 0, "b:%d" % JOY_BUTTON_A), "movement stays on the stick and D-pad")

	# Saved and loaded.
	Controls.save()
	Controls.reset_defaults()
	Controls.load_saved()
	expect(Controls.keys_for("attack")[0] == KEY_K and Controls.pad_for("attack").has("a:%d" % JOY_AXIS_TRIGGER_LEFT), "bindings survive save and load")

	# The game follows the new bindings.
	var p = PlayerInput.create_default(0, false)
	p.handle_event(key(KEY_J))
	expect(p.attack_taps == 0, "J no longer attacks")
	p.handle_event(key(KEY_K))
	expect(p.attack_taps == 1, "K attacks now")
	p.handle_event(btn(JOY_BUTTON_RIGHT_SHOULDER))
	expect(p.special_tapped, "RB fires the special now")
	p.clear_taps()
	for v in [0.3, 0.6, 0.9, 1.0]:
		p.handle_event(trig(JOY_AXIS_TRIGGER_LEFT, v))
	expect(p.attack_taps == 1, "one LT pull is one attack (%d)" % p.attack_taps)
	p.handle_event(trig(JOY_AXIS_TRIGGER_LEFT, 0.0))
	p.handle_event(trig(JOY_AXIS_TRIGGER_LEFT, 1.0))
	expect(p.attack_taps == 2, "pulling LT again attacks again")
	expect(InputMap.action_get_events("support_summon").size() == Controls.keys_for("support").size() + Controls.pad_for("support").size(), "support_summon follows the support bindings")

	# The menu's controls screen captures a key and a controller button.
	Controls.reset_defaults()
	Controls.save()
	var m = load("res://menu/menu.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.screen = "controls"
	m.ctrl_row = Controls.ACTIONS.find("special")
	m.ctrl_col = 0
	m._unhandled_input(key(KEY_ENTER))
	expect(m.capturing, "Enter starts waiting for a key")
	m._unhandled_input(key(KEY_ENTER, false))
	m._unhandled_input(key(KEY_O))
	expect(not m.capturing and Controls.keys_for("special")[0] == KEY_O, "pressing O binds Special to O")
	m.ctrl_col = 3
	m._unhandled_input(btn(JOY_BUTTON_A))
	expect(m.capturing, "A starts waiting for a controller button")
	m._unhandled_input(btn(JOY_BUTTON_LEFT_SHOULDER))
	expect(Controls.pad_for("special").has("b:%d" % JOY_BUTTON_LEFT_SHOULDER), "LB becomes Special's alt pad button")
	m.ctrl_col = 0
	m._unhandled_input(key(KEY_ENTER))
	m._unhandled_input(key(KEY_ESCAPE))
	expect(not m.capturing and Controls.keys_for("special")[0] == KEY_O, "Esc cancels without changing anything")
	var cfg := ConfigFile.new()
	expect(cfg.load(Controls.PATH) == OK and int(cfg.get_value("keys", "special")[0]) == KEY_O, "the menu saves the change")
	m.ctrl_row = Controls.ACTIONS.size()
	m._unhandled_input(key(KEY_ENTER))
	expect(Controls.keys_for("special")[0] == KEY_K and Controls.pad_for("special") == ["b:%d" % JOY_BUTTON_Y], "RESET TO DEFAULTS restores everything")

	# Leave no saved bindings behind for the other checks.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Controls.PATH))
	Controls.reset_defaults()
	print("controls_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
