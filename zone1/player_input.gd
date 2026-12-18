extends RefCounted
# Independent per-player input mapping for single-player and local multiplayer.
# Each player slot owns its own keyboard keys, joypad device, and edge-buffered taps
# so multiple playable characters can operate independently without conflicting.

var player_index: int = 0
var left_keys: Array = []
var right_keys: Array = []
var up_keys: Array = []
var down_keys: Array = []
var attack_keys: Array = []
var special_keys: Array = []
var support_keys: Array = []
var support_action: StringName = &""
var joypad_device: int = -1 # -1 = any connected pad (solo mode), >= 0 = dedicated pad index

var attack_taps: int = 0
var special_tapped: bool = false
var support_tapped: bool = false

static func create_default(slot: int = 0, multiplayer: bool = false) -> RefCounted:
	var cfg = load("res://player_input.gd").new()
	cfg.player_index = slot
	if slot == 0:
		cfg.left_keys = [KEY_A] if multiplayer else [KEY_A, KEY_LEFT]
		cfg.right_keys = [KEY_D] if multiplayer else [KEY_D, KEY_RIGHT]
		cfg.up_keys = [KEY_W] if multiplayer else [KEY_W, KEY_UP]
		cfg.down_keys = [KEY_S] if multiplayer else [KEY_S, KEY_DOWN]
		cfg.attack_keys = [KEY_J, KEY_SPACE]
		cfg.special_keys = [KEY_K]
		cfg.support_keys = [KEY_E]
		cfg.support_action = &"support_summon"
		cfg.joypad_device = 0 if multiplayer else -1
	else:
		cfg.left_keys = [KEY_LEFT]
		cfg.right_keys = [KEY_RIGHT]
		cfg.up_keys = [KEY_UP]
		cfg.down_keys = [KEY_DOWN]
		cfg.attack_keys = [KEY_KP_1, KEY_U]
		cfg.special_keys = [KEY_KP_2, KEY_I]
		cfg.support_keys = [KEY_KP_3, KEY_O]
		cfg.support_action = &""
		cfg.joypad_device = slot
	return cfg

func clear_taps() -> void:
	attack_taps = 0
	special_tapped = false
	support_tapped = false

func _matches_pad(device: int) -> bool:
	return joypad_device < 0 or joypad_device == device

func handle_event(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if support_action != &"" and event.is_action_pressed(support_action):
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion) or _matches_pad(event.device):
			support_tapped = true
	if event is InputEventKey:
		if event.keycode in attack_keys:
			attack_taps += 1
		elif event.keycode in special_keys:
			special_tapped = true
		elif event.keycode in support_keys:
			support_tapped = true
	elif event is InputEventJoypadButton and _matches_pad(event.device):
		if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]:
			attack_taps += 1
		elif event.button_index == JOY_BUTTON_Y:
			special_tapped = true

func _any_key_pressed(keys: Array) -> bool:
	for k in keys:
		if Input.is_key_pressed(k):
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
	if joypad_device < 0:
		move += Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	else:
		for pad in _pads():
			var lx := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
			var ly := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
			if absf(lx) > 0.2:
				move.x += lx
			if absf(ly) > 0.2:
				move.y += ly
	return move

func is_attack_pressed() -> bool:
	if _any_key_pressed(attack_keys):
		return true
	for pad in _pads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_X):
			return true
	return false

func is_special_pressed() -> bool:
	if _any_key_pressed(special_keys):
		return true
	for pad in _pads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_Y):
			return true
	return false

func consume_support_pressed() -> bool:
	var pressed := support_tapped or _any_key_pressed(support_keys)
	if support_action != &"" and joypad_device < 0:
		pressed = pressed or Input.is_action_pressed(support_action)
	support_tapped = false
	return pressed
