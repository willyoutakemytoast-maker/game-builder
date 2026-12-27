extends CanvasLayer
# On-screen controls for phones and tablets (android branch).
#
# Left side: a floating thumb-stick (touch anywhere on the left, drag to move).
# Right side: ATTACK, SPECIAL and SUPPORT buttons, and BACK in the corner.
# Every touch is turned into the same key presses the keyboard makes (the keys
# bound in controls.gd), so the game, the menus and the fail screen all work
# without any touch-specific code.
#
# Shown on touch screens only (or with --touch on the command line for testing).

const Controls := preload("res://controls.gd")
# Key presses made from touches carry this device id. The game's inputs hear a
# touch the moment it lands (touched / held below) instead of waiting a frame
# for the made-up key press, so they ignore the key press itself; menus still
# get it as an ordinary key.
const TOUCH_DEVICE := 32767

const STICK_AREA := 0.42         # left part of the screen that starts the stick
const STICK_RADIUS := 64.0
const STICK_DEAD := 16.0
const BUTTONS := {
	"attack": {"pos": Vector2(872, 452), "r": 50.0, "label": "ATK", "color": Color("ffcf6a")},
	"special": {"pos": Vector2(780, 470), "r": 38.0, "label": "SP", "color": Color("7fe7ff")},
	"support": {"pos": Vector2(880, 352), "r": 36.0, "label": "SUP", "color": Color("b48cff")},
	"back": {"pos": Vector2(928, 74), "r": 22.0, "label": "II", "color": Color("ffffff")},
}

var enabled := false
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick_now := Vector2.ZERO
var _held_dirs := {}             # "left"/"right"/"up"/"down" -> keycode held
var _button_touch := {}          # touch index -> button name
var _canvas: Control


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or OS.get_cmdline_user_args().has("--touch")
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)
	visible = enabled


func _input(event: InputEvent) -> void:
	# Android's back button / gesture acts like Esc (menus go back) instead of quitting.
	if event is InputEventKey and event.keycode == KEY_BACK and not event.is_echo():
		_send_key(KEY_ESCAPE, event.pressed)
		get_viewport().set_input_as_handled()
		return
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var p := _to_view(event.position)
		if event.pressed:
			var b := _button_at(p)
			if b != "":
				_button_touch[event.index] = b
				_press_button(b, true)
			elif p.x < _view_size().x * STICK_AREA and _stick_touch < 0:
				_stick_touch = event.index
				_stick_origin = p
				_stick_now = p
		else:
			if _button_touch.has(event.index):
				_press_button(_button_touch[event.index], false)
				_button_touch.erase(event.index)
			if event.index == _stick_touch:
				_stick_touch = -1
				_set_dirs(Vector2.ZERO)
		get_viewport().set_input_as_handled()
		_canvas.queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _stick_touch:
			_stick_now = _to_view(event.position)
			var d := _stick_now - _stick_origin
			if d.length() > STICK_RADIUS:
				_stick_origin = _stick_now - d.normalized() * STICK_RADIUS   # the stick follows the thumb
			_set_dirs(_stick_now - _stick_origin)
			get_viewport().set_input_as_handled()
			_canvas.queue_redraw()


# The root viewport already hands touches over in game pixels (960 x 540).
func _to_view(p: Vector2) -> Vector2:
	return p


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _button_at(p: Vector2) -> String:
	for name in BUTTONS:
		var b: Dictionary = BUTTONS[name]
		if p.distance_to(b["pos"]) <= float(b["r"]) * 1.25:
			return name
	return ""


func _key_for(action: String) -> int:
	if action == "back":
		return KEY_ESCAPE
	var ks: Array = Controls.keys_for(action)
	return int(ks[0]) if not ks.is_empty() else KEY_NONE


var _held := {}                  # keycode -> true while a touch holds it
var _listeners: Array = []       # weakrefs to PlayerInput objects


# PlayerInput calls this so it hears touches straight away.
func listen(who: Object) -> void:
	_listeners.append(weakref(who))


func held(code: int) -> bool:
	return _held.has(code)


func _send_key(code: int, down: bool) -> void:
	if code == KEY_NONE:
		return
	if down:
		_held[code] = true
	else:
		_held.erase(code)
	if down:
		for w in _listeners.duplicate():
			var who = w.get_ref()
			if who == null:
				_listeners.erase(w)
			elif who.has_method("touched"):
				who.touched(code)
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	ev.device = TOUCH_DEVICE
	Input.parse_input_event(ev)


func _press_button(name: String, down: bool) -> void:
	_send_key(_key_for(name), down)


# 8-way from the stick offset: hold the matching movement keys.
func _set_dirs(d: Vector2) -> void:
	var want := {}
	if d.length() > STICK_DEAD:
		var a := d.angle()
		if cos(a) > 0.38:
			want["right"] = true
		if cos(a) < -0.38:
			want["left"] = true
		if sin(a) > 0.38:
			want["down"] = true
		if sin(a) < -0.38:
			want["up"] = true
	for dir in ["left", "right", "up", "down"]:
		var on: bool = want.has(dir)
		if on and not _held_dirs.has(dir):
			_held_dirs[dir] = _key_for(dir)
			_send_key(_held_dirs[dir], true)
		elif not on and _held_dirs.has(dir):
			_send_key(_held_dirs[dir], false)
			_held_dirs.erase(dir)


func _draw_controls() -> void:
	if not enabled:
		return
	var font := ThemeDB.fallback_font
	# Stick: a faint hint where it rests, the live stick while touched.
	var base := _stick_origin if _stick_touch >= 0 else Vector2(120, 430)
	var knob := _stick_now if _stick_touch >= 0 else base
	var a := 0.55 if _stick_touch >= 0 else 0.25
	_canvas.draw_circle(base, STICK_RADIUS, Color(1, 1, 1, a * 0.25))
	_canvas.draw_arc(base, STICK_RADIUS, 0, TAU, 40, Color(1, 1, 1, a), 2.0)
	_canvas.draw_circle(knob, 26.0, Color(1, 1, 1, a + 0.15))
	for name in BUTTONS:
		var b: Dictionary = BUTTONS[name]
		var held := _button_touch.values().has(name)
		var c: Color = b["color"]
		_canvas.draw_circle(b["pos"], b["r"], Color(c, 0.55 if held else 0.28))
		_canvas.draw_arc(b["pos"], b["r"], 0, TAU, 40, Color(c, 0.9), 2.0)
		var size := 18 if float(b["r"]) > 30.0 else 13
		_canvas.draw_string(font, b["pos"] + Vector2(-float(b["r"]), size * 0.35), b["label"], HORIZONTAL_ALIGNMENT_CENTER, float(b["r"]) * 2.0, size, Color(1, 1, 1, 0.9))
