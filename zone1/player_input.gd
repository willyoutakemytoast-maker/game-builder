extends RefCounted
# Independent per-player input mapping for single-player and local multiplayer.
# Each player slot owns its own keyboard keys, joypad device, and edge-buffered taps
# so multiple playable characters can operate independently without conflicting.
#
# Player 1 in single player uses the remappable bindings in controls.gd.
# Controller bindings are "b:<button>" or "a:<trigger axis>" (see controls.gd);
# a trigger counts as one press each time it is pulled past the threshold.

const Controls := preload("res://controls.gd")

var player_index: int = 0
var left_keys: Array = []
var right_keys: Array = []
var up_keys: Array = []
var down_keys: Array = []
var attack_keys: Array = []
var special_keys: Array = []
var support_keys: Array = []
var attack_pad: Array = []
var special_pad: Array = []
var support_pad: Array = []
var support_action: StringName = &""
var joypad_device: int = -1 # -1 = any connected pad (solo mode), >= 0 = dedicated pad index
var uses_controls := false   # true: bindings come from controls.gd (Player 1, single player)

var attack_taps: int = 0
var special_tapped: bool = false
var support_tapped: bool = false
var _trigger_down := {}      # "device:axis" -> pulled past the threshold

static func create_default(slot: int = 0, multiplayer: bool = false) -> RefCounted:
	var cfg = load("res://player_input.gd").new()
	cfg.player_index = slot
	cfg.attack_pad = ["b:%d" % JOY_BUTTON_A, "b:%d" % JOY_BUTTON_X]
	cfg.special_pad = ["b:%d" % JOY_BUTTON_Y]
	cfg.support_pad = ["a:%d" % JOY_AXIS_TRIGGER_RIGHT, "b:%d" % JOY_BUTTON_RIGHT_SHOULDER]
	if slot == 0 and not multiplayer:
		cfg.uses_controls = true
		cfg.support_action = &"support_summon"
		cfg.joypad_device = -1
		cfg.reload_controls()
	elif slot == 0:
		cfg.left_keys = [KEY_A]
		cfg.right_keys = [KEY_D]
		cfg.up_keys = [KEY_W]
		cfg.down_keys = [KEY_S]
		cfg.attack_keys = [KEY_J, KEY_SPACE]
		cfg.special_keys = [KEY_K]
		cfg.support_keys = [KEY_E]
		cfg.joypad_device = 0
	else:
		cfg.left_keys = [KEY_LEFT]
		cfg.right_keys = [KEY_RIGHT]
		cfg.up_keys = [KEY_UP]
		cfg.down_keys = [KEY_DOWN]
		cfg.attack_keys = [KEY_KP_1, KEY_U]
		cfg.special_keys = [KEY_KP_2, KEY_I]
		cfg.support_keys = [KEY_KP_3, KEY_O]
		cfg.joypad_device = slot
	return cfg

# Re-read Player 1's bindings (after the controls screen changes them).
func reload_controls() -> void:
	if not uses_controls:
		return
	Controls.ensure_loaded()
	left_keys = Controls.keys_for("left")
	right_keys = Controls.keys_for("right")
	up_keys = Controls.keys_for("up")
	down_keys = Controls.keys_for("down")
	attack_keys = Controls.keys_for("attack")
	special_keys = Controls.keys_for("special")
	support_keys = Controls.keys_for("support")
	attack_pad = Controls.pad_for("attack")
	special_pad = Controls.pad_for("special")
	support_pad = Controls.pad_for("support")

func clear_taps() -> void:
	attack_taps = 0
	special_tapped = false
	support_tapped = false

func _matches_pad(device: int) -> bool:
	return joypad_device < 0 or joypad_device == device

# A pad event presses a binding: buttons on press, triggers once per pull.
func _pad_pressed(bindings: Array, event: InputEvent) -> bool:
	for b in bindings:
		if Controls.pad_event_matches(b, event):
			if event is InputEventJoypadMotion:
				var id := "%d:%d" % [event.device, event.axis]
				if _trigger_down.get(id, false):
					return false
				_trigger_down[id] = true
			return true
	return false

# Touch controls (android branch): a touch reaches us the moment it lands, so
# the key press made from it is not counted again.
const TOUCH_DEVICE := 32767
var _touch: Node = null


func _touch_controls() -> Node:
	if _touch == null or not is_instance_valid(_touch):
		var loop := Engine.get_main_loop()
		_touch = loop.root.get_node_or_null("/root/TouchControls") if loop is SceneTree else null
		if _touch != null and _touch.has_method("listen"):
			_touch.listen(self)
	return _touch


func touched(code: int) -> void:
	if code in attack_keys:
		attack_taps += 1
	elif code in special_keys:
		special_tapped = true
	elif code in support_keys:
		support_tapped = true


func handle_event(event: InputEvent) -> void:
	if event is InputEventKey and event.device == TOUCH_DEVICE and _touch_controls() != null:
		return
	if event is InputEventJoypadMotion and _matches_pad(event.device):
		# Track trigger release so the next pull counts again.
		if event.axis_value <= Controls.TRIGGER_PULL:
			_trigger_down.erase("%d:%d" % [event.device, event.axis])
		else:
			if _pad_pressed(attack_pad, event):
				attack_taps += 1
			elif _pad_pressed(special_pad, event):
				special_tapped = true
			elif _pad_pressed(support_pad, event):
				support_tapped = true
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		if event.keycode in attack_keys:
			attack_taps += 1
		elif event.keycode in special_keys:
			special_tapped = true
		elif event.keycode in support_keys:
			support_tapped = true
	elif event is InputEventJoypadButton and _matches_pad(event.device):
		if _pad_pressed(attack_pad, event):
			attack_taps += 1
		elif _pad_pressed(special_pad, event):
			special_tapped = true
		elif _pad_pressed(support_pad, event):
			support_tapped = true

func _any_key_pressed(keys: Array) -> bool:
	var touch := _touch_controls()
	for k in keys:
		if Input.is_key_pressed(k):
			return true
		if touch != null and touch.has_method("held") and touch.held(k):
			return true
	return false

func _any_pad_held(bindings: Array) -> bool:
	for pad in _pads():
		for b in bindings:
			if Controls.pad_held(b, pad):
				return true
	return false

func _pads() -> Array[int]:
	var pads: Array[int] = []
	for pad in Input.get_connected_joypads():
		if _matches_pad(pad):
			pads.append(pad)
	return pads

func get_move_vector() -> Vector2:
	var x := int(_any_key_pressed(right_keys)) - int(_any_key_pressed(left_keys))
	var y := int(_any_key_pressed(down_keys)) - int(_any_key_pressed(up_keys))
	var move := Vector2(x, y)
	# Controllers always move with the left stick or the D-pad.
	for pad in _pads():
		var lx := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		var ly := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		if absf(lx) > 0.2:
			move.x += lx
		if absf(ly) > 0.2:
			move.y += ly
		move.x += float(int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT)))
		move.y += float(int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP)))
	return move

func is_attack_pressed() -> bool:
	return _any_key_pressed(attack_keys) or _any_pad_held(attack_pad)

func is_special_pressed() -> bool:
	return _any_key_pressed(special_keys) or _any_pad_held(special_pad)

func consume_support_pressed() -> bool:
	var pressed := support_tapped or _any_key_pressed(support_keys) or _any_pad_held(support_pad)
	support_tapped = false
	return pressed
