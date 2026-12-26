extends RefCounted
# Player 1's remappable controls, saved to user://controls.cfg.
#
# Each action has two keyboard slots and two controller slots. Controller
# bindings are strings: "b:<button index>" for a button, "a:<axis>" for a
# trigger (positive pull). Movement on a controller is always the left stick
# and D-pad, so movement only has keyboard slots.
#
# R (retry), F2 (debug) and Esc are reserved and can't be bound.

const PATH := "user://controls.cfg"
const ACTIONS := ["left", "right", "up", "down", "attack", "special", "support"]
const MOVE_ACTIONS := ["left", "right", "up", "down"]
const LABELS := {
	"left": "Move left", "right": "Move right", "up": "Move up", "down": "Move down",
	"attack": "Attack (combo)", "special": "Special", "support": "Support",
}
const DEFAULT_KEYS := {
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
	"attack": [KEY_J, KEY_SPACE], "special": [KEY_K, KEY_NONE], "support": [KEY_E, KEY_NONE],
}
const DEFAULT_PAD := {
	"attack": ["b:%d" % JOY_BUTTON_A, "b:%d" % JOY_BUTTON_X],
	"special": ["b:%d" % JOY_BUTTON_Y, ""],
	"support": ["a:%d" % JOY_AXIS_TRIGGER_RIGHT, "b:%d" % JOY_BUTTON_RIGHT_SHOULDER],
}
const RESERVED_KEYS := [KEY_R, KEY_F2, KEY_ESCAPE]
const TRIGGER_PULL := 0.4
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_GUIDE: "Home",
	JOY_BUTTON_DPAD_UP: "D-up", JOY_BUTTON_DPAD_DOWN: "D-down",
	JOY_BUTTON_DPAD_LEFT: "D-left", JOY_BUTTON_DPAD_RIGHT: "D-right",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2",
	JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4", JOY_BUTTON_TOUCHPAD: "Touchpad",
}

static var keys := {}
static var pad := {}
static var _loaded := false
static var last_error := ""   # why the last set/clear was refused


static func ensure_loaded() -> void:
	if not _loaded:
		load_saved()


static func reset_defaults() -> void:
	keys = DEFAULT_KEYS.duplicate(true)
	pad = DEFAULT_PAD.duplicate(true)
	_loaded = true
	_sync_input_map()


static func load_saved() -> void:
	reset_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for a in ACTIONS:
		var k = cfg.get_value("keys", a, null)
		if k is Array and k.size() == 2:
			keys[a] = [int(k[0]), int(k[1])]
		if not MOVE_ACTIONS.has(a):
			var p = cfg.get_value("pad", a, null)
			if p is Array and p.size() == 2:
				pad[a] = [str(p[0]), str(p[1])]
	_sync_input_map()


static func save() -> void:
	var cfg := ConfigFile.new()
	for a in ACTIONS:
		cfg.set_value("keys", a, keys[a])
		if not MOVE_ACTIONS.has(a):
			cfg.set_value("pad", a, pad[a])
	cfg.save(PATH)
	_sync_input_map()


# The keyboard keys bound to an action (empty slots left out).
static func keys_for(action: String) -> Array:
	ensure_loaded()
	var out := []
	for k in keys.get(action, []):
		if int(k) != KEY_NONE:
			out.append(int(k))
	return out


static func pad_for(action: String) -> Array:
	ensure_loaded()
	var out := []
	for p in pad.get(action, []):
		if str(p) != "":
			out.append(str(p))
	return out


# Is a controller binding held right now on this pad?
static func pad_held(binding: String, device: int) -> bool:
	if binding.begins_with("b:"):
		return Input.is_joy_button_pressed(device, int(binding.substr(2)))
	if binding.begins_with("a:"):
		return Input.get_joy_axis(device, int(binding.substr(2))) > TRIGGER_PULL
	return false


# Does this event press this binding? (Triggers count when pulled past TRIGGER_PULL.)
static func pad_event_matches(binding: String, event: InputEvent) -> bool:
	if binding.begins_with("b:") and event is InputEventJoypadButton:
		return event.pressed and event.button_index == int(binding.substr(2))
	if binding.begins_with("a:") and event is InputEventJoypadMotion:
		return event.axis == int(binding.substr(2)) and event.axis_value > TRIGGER_PULL
	return false


# The binding a controller event would make, or "" if it can't be bound
# (sticks and Start are kept for moving and menus).
static func binding_from_event(event: InputEvent) -> String:
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START:
			return ""
		return "b:%d" % event.button_index
	if event is InputEventJoypadMotion and event.axis_value > 0.6:
		if event.axis == JOY_AXIS_TRIGGER_LEFT or event.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "a:%d" % event.axis
	return ""


static func key_name(k: int) -> String:
	if k == KEY_NONE:
		return "-"
	match k:
		KEY_SPACE: return "Space"
		KEY_LEFT: return "Left"
		KEY_RIGHT: return "Right"
		KEY_UP: return "Up"
		KEY_DOWN: return "Down"
	return OS.get_keycode_string(k)


static func pad_name(binding: String) -> String:
	if binding == "":
		return "-"
	if binding.begins_with("a:"):
		return "RT" if int(binding.substr(2)) == JOY_AXIS_TRIGGER_RIGHT else "LT"
	return str(PAD_NAMES.get(int(binding.substr(2)), "Btn %s" % binding.substr(2)))


# Short hint for the HUD, e.g. "J" or "E / RT".
static func hint(action: String, with_pad := false) -> String:
	# Android branch: with the touch controls on, name the on-screen button.
	var touch = Engine.get_main_loop().root.get_node_or_null("/root/TouchControls") if Engine.get_main_loop() is SceneTree else null
	if touch != null and bool(touch.get("enabled")) and touch.BUTTONS.has(action):
		return str(touch.BUTTONS[action]["label"])
	var ks := keys_for(action)
	var s := key_name(ks[0]) if not ks.is_empty() else "-"
	if with_pad:
		var ps := pad_for(action)
		if not ps.is_empty():
			s += " / " + pad_name(ps[0])
	return s


# Bind a key to one slot. If another slot already has it, the two swap.
# Returns false for reserved keys.
static func set_key(action: String, slot: int, k: int) -> bool:
	ensure_loaded()
	last_error = ""
	if RESERVED_KEYS.has(k):
		last_error = "R, F2 and Esc are kept for retry, debug and menus."
		return false
	var old: int = int(keys[action][slot])
	if old == k:
		return true
	# Whoever has this key gets our old one; refuse if that leaves them keyless.
	for a in ACTIONS:
		for s2 in 2:
			if (a != action or s2 != slot) and int(keys[a][s2]) == k:
				if a != action and old == KEY_NONE and _key_count(a) <= 1:
					last_error = "%s is the only key for %s." % [key_name(k), LABELS[a]]
					return false
	for a in ACTIONS:
		for s2 in 2:
			if (a != action or s2 != slot) and int(keys[a][s2]) == k:
				keys[a][s2] = old
	keys[action][slot] = k
	return true


static func _key_count(action: String) -> int:
	return keys_for(action).size()


static func set_pad(action: String, slot: int, binding: String) -> bool:
	ensure_loaded()
	if MOVE_ACTIONS.has(action) or binding == "":
		return false
	var old: String = str(pad[action][slot])
	for a in pad:
		for s in 2:
			if (a != action or s != slot) and str(pad[a][s]) == binding:
				pad[a][s] = old
	pad[action][slot] = binding
	return true


static func clear_slot(action: String, slot: int, is_pad: bool) -> bool:
	ensure_loaded()
	last_error = ""
	if is_pad:
		if MOVE_ACTIONS.has(action):
			return false
		pad[action][slot] = ""
		return true
	if int(keys[action][slot]) != KEY_NONE and _key_count(action) <= 1:
		last_error = "%s needs at least one key." % LABELS[action]
		return false
	keys[action][slot] = KEY_NONE
	return true


# The support_summon action follows the support bindings.
static func _sync_input_map() -> void:
	var act := &"support_summon"
	if not InputMap.has_action(act):
		InputMap.add_action(act, TRIGGER_PULL)
	InputMap.action_set_deadzone(act, TRIGGER_PULL)
	InputMap.action_erase_events(act)
	for k in keys_for("support"):
		var e := InputEventKey.new()
		e.keycode = k
		InputMap.action_add_event(act, e)
	for p in pad_for("support"):
		if p.begins_with("a:"):
			var m := InputEventJoypadMotion.new()
			m.device = -1
			m.axis = int(p.substr(2))
			m.axis_value = 1.0
			InputMap.action_add_event(act, m)
		else:
			var b := InputEventJoypadButton.new()
			b.device = -1
			b.button_index = int(p.substr(2))
			InputMap.action_add_event(act, b)
