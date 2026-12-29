extends Node2D
# Club Tartarus: title screen, character select and controls, then Level 1.
# Keyboard (arrows / WASD, Enter / Space / J, Esc) and gamepad (D-pad or
# stick, A / Start, B / Back) both work everywhere.

const Characters := preload("res://characters.gd")
const IdleFx := preload("res://idle_anim_fx.gd")
const GameState := preload("res://game_state.gd")
const Controls := preload("res://controls.gd")
const CLUB := preload("res://zone3/backdrop.png")
const DOORS := preload("res://zone3/gate_doors.png")
const STREET := preload("res://street/backdrop_v2.png")
const GAME_SCENE := "res://demo.tscn"
const INTRO_SCENE := "res://intro/intro.tscn"
const ATTRACT_IDLE := 20.0          # seconds on the title with no input -> demo
var attract_idle := 0.0

const W := 960.0
const H := 540.0
const GATE_X := 2080.0            # gate centre in the club backdrop (zone3/street.gd)
const DOORS_AT := Vector2(1848, 134)   # doors' top-left in backdrop pixels
const SIGN := Rect2(1806, 48, 548, 64)   # the club's own neon sign in the backdrop
const INK := Color("100d20")
const GOLD := Color("ffcb78")
const PAPER := Color("fff3dd")
const DIM := Color("b8afcd")
const NEON := Color("ff3b4e")
# VIP Guest List select screen (Kane's idea 004, Mark approved 2026-12-28).
const VIP_ROPE := preload("res://menu/vip/vip_velvet_rope.png")          # 560x108, pivot (280,107), in front of the hero
const VIP_CLIPBOARD := preload("res://menu/vip/vip_guest_list_clipboard.png")   # 300x380, writing rect (36,77,228,192)
const VIP_SPOT := preload("res://menu/vip/vip_spotlight_cone.png")       # 392x388, pivot (196,387), behind the hero
const VIP_STAMP := preload("res://menu/vip/vip_admitted_stamp.png")      # 5 x 232x82 at 12 fps, on confirm
const VIP_HERO_FEET := Vector2(270, 410)
const VIP_BOARD_AT := Vector2(610, 44)
const INK_DARK := Color("1d1424")
var rope_layer := Node2D.new()
const MINT := Color("48efb8")

var screen := "title"             # title, select, controls, options, licenses
var t := 0.0
var fade := 1.0                    # 1 = black; fades in on start
var leaving := -1.0               # >= 0 while fading out into the game
var pressed_start := false
var menu_items := ["START", "CONTROLS", "OPTIONS", "QUIT"]
# Options screen: up/down picks a row, left/right moves a volume slider.
var options_items := ["FLASH", "MUSIC", "SFX", "LICENSES", "BACK"]
var options_i := 0
var license_scroll := 0
var _license_lines: PackedStringArray = []
const VOLUME_STEP := 0.1
const LICENSE_ROWS := 21
var menu_i := 0
var hero_i := 0
var ready_t := -1.0
var idle_t := 0.0
var preview := Sprite2D.new()
var title_font := FontVariation.new()
var body_font: Font = ThemeDB.fallback_font
var _axis_lock := false
var sign_glow := Node2D.new()         # additive copy of the neon sign: it lights up
var _pan_left := 0.0
# Controls screen: rows are the actions, then RESET and BACK; columns are
# key, alt key, pad, alt pad. Picking a cell waits for the new input.
var ctrl_row := 0
var ctrl_col := 0
var capturing := false
var capture_t := 0.0
var ctrl_msg := ""
var ctrl_msg_t := 0.0


func _ready() -> void:
	GameState.ensure_settings()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title_font.base_font = body_font
	title_font.variation_embolden = 1.0
	title_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.18, 1), Vector2.ZERO)
	preview.hframes = 3
	preview.vframes = 2
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.visible = false
	add_child(preview)
	rope_layer.name = "VipRope"
	rope_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(rope_layer)   # after the preview: the velvet rope sits in front of the hero
	rope_layer.draw.connect(_draw_vip_rope)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sign_glow.material = add
	sign_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sign_glow.draw.connect(_draw_sign_glow)
	add_child(sign_glow)
	Controls.ensure_loaded()
	# Arcade boot: the intro plays once before the first title.
	if not GameState.intro_seen:
		get_tree().change_scene_to_file.call_deferred(INTRO_SCENE)
		return
	if GameState.chosen_hero != "":
		hero_i = Characters.index_of(GameState.chosen_hero)


func _process(dt: float) -> void:
	t += dt
	fade = maxf(0.0, fade - dt * 2.0) if leaving < 0.0 else minf(1.0, fade + dt * 2.5)
	if leaving >= 0.0:
		leaving += dt
		if fade >= 1.0:
			get_tree().change_scene_to_file(GAME_SCENE)
			return
	if ready_t >= 0.0:
		ready_t += dt
		if ready_t >= 0.6 and leaving < 0.0:
			leaving = 0.0
	idle_t += dt
	# Attract mode: left alone on the title, a bot demo plays (random hero).
	if screen == "title" and leaving < 0.0 and ready_t < 0.0:
		attract_idle += dt
		if attract_idle >= ATTRACT_IDLE:
			attract_idle = 0.0
			GameState.attract = true
			GameState.hero_before_demo = GameState.chosen_hero
			GameState.chosen_hero = Characters.get_by_index(randi() % Characters.count())["id"]
			get_tree().change_scene_to_file(GAME_SCENE)
			return
	else:
		attract_idle = 0.0
	ctrl_msg_t = maxf(0.0, ctrl_msg_t - dt)
	if capturing:
		capture_t += dt
		if capture_t > 6.0:
			capturing = false
			_ctrl_say("Nothing pressed: kept the old binding.")
	_update_preview()
	sign_glow.visible = screen != "select" and screen != "licenses"
	sign_glow.queue_redraw()
	queue_redraw()
	rope_layer.queue_redraw()


# ------------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed():
		attract_idle = 0.0
	if leaving >= 0.0 or ready_t >= 0.0:
		return
	if screen == "controls" and _controls_input(event):
		get_viewport().set_input_as_handled()
		return
	var dir := _direction(event)
	var ok := _is(event, ["ui_accept"], [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J], [JOY_BUTTON_A, JOY_BUTTON_START])
	var back := _is(event, ["ui_cancel"], [KEY_ESCAPE, KEY_BACKSPACE], [JOY_BUTTON_B, JOY_BUTTON_BACK])
	if dir == Vector2i.ZERO and not ok and not back:
		return
	get_viewport().set_input_as_handled()
	match screen:
		"title":
			if not pressed_start:
				if ok:
					pressed_start = true
				return
			if dir.y != 0:
				menu_i = wrapi(menu_i + dir.y, 0, menu_items.size())
			elif ok:
				match menu_items[menu_i]:
					"START":
						screen = "select"
						idle_t = 0.0
					"CONTROLS":
						screen = "controls"
						ctrl_row = 0
						ctrl_col = 0
						capturing = false
					"OPTIONS":
						screen = "options"
						options_i = 0
					"QUIT":
						get_tree().quit()
			elif back:
				pressed_start = false
		"select":
			if dir.x != 0:
				hero_i = wrapi(hero_i + dir.x, 0, Characters.count())
				idle_t = 0.0
			elif ok:
				GameState.chosen_hero = Characters.get_by_index(hero_i)["id"]
				ready_t = 0.0
			elif back:
				screen = "title"
		"controls":
			pass
		"options":
			_options_input(dir, ok, back)
		"licenses":
			if dir.y != 0:
				license_scroll = clampi(license_scroll + dir.y * 4, 0, maxi(0, license_lines().size() - LICENSE_ROWS))
			elif back or ok:
				screen = "options"


func _options_input(dir: Vector2i, ok: bool, back: bool) -> void:
	var item: String = options_items[options_i]
	if dir.y != 0:
		options_i = wrapi(options_i + dir.y, 0, options_items.size())
	elif dir.x != 0 and (item == "MUSIC" or item == "SFX"):
		change_volume(item, dir.x * VOLUME_STEP)
	elif ok:
		match item:
			"FLASH":
				GameState.reduced_flash = not GameState.reduced_flash
				GameState.save_settings()
			"MUSIC", "SFX":
				change_volume(item, VOLUME_STEP if get_volume(item) < 0.999 else -1.0)
			"LICENSES":
				screen = "licenses"
				license_scroll = 0
			"BACK":
				screen = "title"
	elif back:
		screen = "title"


func get_volume(item: String) -> float:
	return GameState.music_volume if item == "MUSIC" else GameState.sfx_volume


func change_volume(item: String, delta: float) -> void:
	var v := clampf(snappedf(get_volume(item) + delta, 0.1), 0.0, 1.0)
	if item == "MUSIC":
		GameState.music_volume = v
	else:
		GameState.sfx_volume = v
	GameState.apply_audio()
	GameState.save_settings()


# Godot's MIT license (required in the game) and the third-party parts the
# engine bundles, read from the engine itself so they stay right on upgrades.
func license_lines() -> PackedStringArray:
	if not _license_lines.is_empty():
		return _license_lines
	var out := PackedStringArray()
	out.append("CLUB TARTARUS")
	out.append("Code: Claude (Anthropic). Art: Kane. Music: Mark (placeholder loop until his track).")
	out.append("Sound effects synthesized for this game.")
	out.append("")
	out.append("This game uses Godot Engine, available under the following license:")
	out.append("")
	for line in Engine.get_license_text().split("\n"):
		out.append(line)
	out.append("")
	out.append("Godot Engine includes these third-party components:")
	for info in Engine.get_copyright_info():
		var names := PackedStringArray()
		for part in info.get("parts", []):
			for c in part.get("copyright", []):
				names.append(str(c))
			var lic := str(part.get("license", ""))
			if lic != "":
				names.append("License: " + lic)
		out.append("- " + str(info.get("name", "")) + (" (" + "; ".join(names) + ")" if names.size() > 0 else ""))
	out.append("")
	out.append("Full license texts: godotengine.org/license")
	# Wrap long lines so they fit the panel.
	var wrapped := PackedStringArray()
	for line in out:
		var rest: String = line
		while rest.length() > 96:
			var cut := rest.rfind(" ", 96)
			if cut <= 0:
				cut = 96
			wrapped.append(rest.substr(0, cut))
			rest = "  " + rest.substr(cut).strip_edges()
		wrapped.append(rest)
	_license_lines = wrapped
	return _license_lines


func _is(event: InputEvent, actions: Array, keys: Array, pads: Array) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey:
		return keys.has(event.keycode) or keys.has(event.physical_keycode)
	if event is InputEventJoypadButton:
		return pads.has(event.button_index)
	for a in actions:
		if InputMap.has_action(a) and event.is_action_pressed(a):
			return true
	return false


func _direction(event: InputEvent) -> Vector2i:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		match event.keycode:
			KEY_LEFT, KEY_A: return Vector2i(-1, 0)
			KEY_RIGHT, KEY_D: return Vector2i(1, 0)
			KEY_UP, KEY_W: return Vector2i(0, -1)
			KEY_DOWN, KEY_S: return Vector2i(0, 1)
	if event is InputEventJoypadButton and event.is_pressed():
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: return Vector2i(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: return Vector2i(1, 0)
			JOY_BUTTON_DPAD_UP: return Vector2i(0, -1)
			JOY_BUTTON_DPAD_DOWN: return Vector2i(0, 1)
	if event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		var v: float = event.axis_value
		if absf(v) < 0.5:
			_axis_lock = false
			return Vector2i.ZERO
		if _axis_lock:
			return Vector2i.ZERO
		_axis_lock = true
		var s := 1 if v > 0.0 else -1
		return Vector2i(s, 0) if event.axis == JOY_AXIS_LEFT_X else Vector2i(0, s)
	return Vector2i.ZERO


# -------------------------------------------------------------- hero preview

func _update_preview() -> void:
	preview.visible = screen == "select"
	if not preview.visible:
		return
	var id: String = Characters.get_by_index(hero_i)["id"]
	var spec: Dictionary = IdleFx.IDLE_SPECS[id]
	preview.texture = spec["tex"]
	var vs: float = float(IdleFx.CHARACTER_VISUAL_SCALES.get(id, 1.0)) * 2.0
	preview.scale = Vector2(vs, vs)
	preview.offset = spec["offset"]
	preview.position = Vector2(270, 410)
	preview.frame = _idle_frame(spec, idle_t)
	var flash := ready_t >= 0.0 and ready_t < 0.12
	preview.modulate = Color(1.6, 1.6, 1.6, 1.0 - fade) if flash else Color(1, 1, 1, 1.0 - fade)


func _idle_frame(spec: Dictionary, at: float) -> int:
	var intro: Array = spec["intro"]
	var loop: Array = spec["loop"]
	var tt := at
	for step in intro:
		if tt < float(step[1]):
			return int(step[0])
		tt -= float(step[1])
	var total := 0.0
	for step in loop:
		total += float(step[1])
	tt = fmod(tt, maxf(total, 0.01))
	for step in loop:
		if tt < float(step[1]):
			return int(step[0])
		tt -= float(step[1])
	return int(loop[0][0])


# ------------------------------------------------------------------- drawing

func _text(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font: Font = null) -> void:
	var f: Font = font if font != null else title_font
	draw_string(f, pos + Vector2(0, 2), s, align, width, size, Color(0, 0, 0, col.a * 0.8))
	draw_string(f, pos, s, align, width, size, col)


func _neon(pos: Vector2, s: String, size: int, col: Color, width := W) -> void:
	# Soft glow, then the tube, then a hot core.
	for r in [6.0, 4.0, 2.0]:
		for o in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r), Vector2(0, r)]:
			draw_string(title_font, pos + o, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(col, 0.07))
	draw_string(title_font, pos + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0, 0, 0, 0.7))
	draw_string(title_font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)
	draw_string(title_font, pos + Vector2(0, -1), s, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(1, 1, 1, 0.25 * col.a))


func _draw() -> void:
	match screen:
		"title": _draw_title()
		"select": _draw_select()
		"controls":
			_draw_title_backdrop()
			_draw_controls()
		"options":
			_draw_title_backdrop()
			_draw_options()
		"licenses":
			_draw_title_backdrop()
			_draw_licenses()
	if fade > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, fade))


# 0..1 brightness of the club's neon sign.
func sign_power() -> float:
	if t < 0.5:
		return 0.0
	if t < 1.3:                                    # switching on: stutter
		var k := (t - 0.5) / 0.8
		return k if fmod(t * 23.0, 1.0) < 0.35 + 0.6 * k else 0.0
	var ph := fmod(t - 1.3, 5.3)
	if (ph > 4.6 and ph < 4.72) or (ph > 4.8 and ph < 4.86):
		return 0.15
	return 0.85 + 0.15 * sin(t * 9.0)


func _draw_sign_glow() -> void:
	var p := sign_power() * (1.0 - fade)
	if p <= 0.0:
		return
	var at := Vector2(SIGN.position.x - _pan_left, SIGN.position.y + 22.0)
	# Halo: the sign blurred out by offset copies, then the tubes themselves.
	for o in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
		draw_texture_rect_region_on(sign_glow, at + o, Color(0.9, 0.25, 0.25, 0.18 * p))
	draw_texture_rect_region_on(sign_glow, at, Color(1.0, 0.55, 0.5, 0.75 * p))


func draw_texture_rect_region_on(node: CanvasItem, at: Vector2, col: Color) -> void:
	node.draw_texture_rect_region(CLUB, Rect2(at, SIGN.size), SIGN, col)


func _draw_title_backdrop() -> void:
	# The club entrance from Zone 3, panning gently, doors shut.
	var left := GATE_X - W * 0.5 + sin(t * 0.15) * 60.0
	_pan_left = left
	draw_texture_rect_region(CLUB, Rect2(0, 22, W, 496), Rect2(left, 0, W, 496))
	draw_texture(DOORS, DOORS_AT - Vector2(left, 0) + Vector2(0, 22))
	draw_rect(Rect2(0, 0, W, 22), Color("07040f"))
	draw_rect(Rect2(0, 518, W, 22), Color("07040f"))
	draw_rect(Rect2(0, 0, W, H), Color(0.03, 0.01, 0.06, 0.38))
	# With the power off the sign goes dark.
	var dark := 1.0 - sign_power()
	if dark > 0.0:
		draw_rect(Rect2(SIGN.position.x - left, SIGN.position.y + 22.0, SIGN.size.x, SIGN.size.y), Color(0.02, 0.0, 0.04, 0.45 * dark))


func item_label(item: String) -> String:
	if item == "FLASH":
		return "FLASH: REDUCED" if GameState.reduced_flash else "FLASH: FULL"
	if item == "MUSIC" or item == "SFX":
		return "%s: %d%%" % [item, int(round(get_volume(item) * 100.0))]
	return item


func _draw_options() -> void:
	draw_rect(Rect2(270, 150, 420, 330), Color(0.05, 0.03, 0.1, 0.94))
	draw_rect(Rect2(270, 150, 420, 3), GOLD)
	_text(Vector2(0, 190), "OPTIONS", 26, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
	for i in options_items.size():
		var item: String = options_items[i]
		var y := 248.0 + i * 44.0
		var sel := i == options_i
		if sel:
			draw_rect(Rect2(300, y - 27, 360, 36), Color(0.1, 0.06, 0.18, 0.9))
			draw_rect(Rect2(300, y - 27, 4, 36), MINT)
		_text(Vector2(0, y), item_label(item), 20, GOLD if sel else Color(PAPER, 0.8), HORIZONTAL_ALIGNMENT_CENTER, W)
		if item == "MUSIC" or item == "SFX":
			var v := get_volume(item)
			draw_rect(Rect2(380, y + 4, 200, 4), Color(DIM, 0.35))
			draw_rect(Rect2(380, y + 4, 200.0 * v, 4), MINT if sel else Color(MINT, 0.6))
	_text(Vector2(0, 500), "Up/Down: choose   Left/Right: volume   Enter: select   Esc: back", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER, W, body_font)


func _draw_licenses() -> void:
	draw_rect(Rect2(60, 40, 840, 468), Color(0.04, 0.02, 0.08, 0.96))
	draw_rect(Rect2(60, 40, 840, 3), GOLD)
	_text(Vector2(0, 72), "LICENSES", 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
	var lines := license_lines()
	for r in LICENSE_ROWS:
		var i := license_scroll + r
		if i >= lines.size():
			break
		draw_string(body_font, Vector2(84, 100 + r * 18), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 800, 12, Color(PAPER, 0.9))
	_text(Vector2(0, 528), "Up/Down: scroll   Esc: back   (%d / %d)" % [mini(license_scroll + LICENSE_ROWS, lines.size()), lines.size()], 12, DIM, HORIZONTAL_ALIGNMENT_CENTER, W, body_font)


func _draw_title() -> void:
	_draw_title_backdrop()
	# The club's own neon sign is the logo (lit by sign_glow); a plate under it.
	var plate_a := clampf((t - 1.3) / 0.4, 0.0, 1.0)
	draw_rect(Rect2(330, 136, 300, 24), Color(0.03, 0.01, 0.07, 0.8 * plate_a))
	draw_rect(Rect2(330, 136, 300, 1), Color(GOLD, 0.7 * plate_a))
	draw_rect(Rect2(330, 159, 300, 1), Color(GOLD, 0.7 * plate_a))
	_text(Vector2(0, 154), "LEVEL 1  •  THE GATE", 14, Color(PAPER, plate_a), HORIZONTAL_ALIGNMENT_CENTER, W)
	if not pressed_start:
		if t > 1.5 and fmod(t, 1.0) < 0.62:
			_text(Vector2(0, 430), "PRESS ENTER", 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
			_text(Vector2(0, 454), "or START", 13, DIM, HORIZONTAL_ALIGNMENT_CENTER, W, body_font)
	else:
		for i in menu_items.size():
			var y := 398.0 + i * 36.0
			var sel := i == menu_i
			if sel:
				draw_rect(Rect2(350, y - 26, 260, 34), Color(0.06, 0.03, 0.12, 0.85))
				draw_rect(Rect2(350, y - 26, 4, 34), MINT)
			_text(Vector2(0, y), item_label(menu_items[i]), 22, GOLD if sel else Color(PAPER, 0.75), HORIZONTAL_ALIGNMENT_CENTER, W)
	_text(Vector2(14, 534), "ENTER2CREDITS PRESENTS", 11, Color(DIM, 0.8), HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)


const CTRL_COLS := [404.0, 504.0, 614.0, 714.0]
const CTRL_ROW_Y := 214.0
const CTRL_ROW_H := 27.0


func _ctrl_rows() -> int:
	return Controls.ACTIONS.size() + 2     # + RESET, BACK


func _ctrl_is_move(row: int) -> bool:
	return row < Controls.ACTIONS.size() and Controls.MOVE_ACTIONS.has(Controls.ACTIONS[row])


func _ctrl_say(msg: String) -> void:
	ctrl_msg = msg
	ctrl_msg_t = 3.0


# Returns true when the event was used by the controls screen.
func _controls_input(event: InputEvent) -> bool:
	if capturing:
		return _capture(event)
	var dir := _direction(event)
	var ok := _is(event, ["ui_accept"], [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J], [JOY_BUTTON_A, JOY_BUTTON_START])
	var back := _is(event, [], [KEY_ESCAPE], [JOY_BUTTON_B, JOY_BUTTON_BACK])
	var clear := _is(event, [], [KEY_DELETE, KEY_BACKSPACE], [JOY_BUTTON_X])
	if dir == Vector2i.ZERO and not ok and not back and not clear:
		return false
	var n := _ctrl_rows()
	if back:
		screen = "title"
		return true
	if dir.y != 0:
		ctrl_row = wrapi(ctrl_row + dir.y, 0, n)
	if dir.x != 0 and ctrl_row < Controls.ACTIONS.size():
		ctrl_col = wrapi(ctrl_col + dir.x, 0, 2 if _ctrl_is_move(ctrl_row) else 4)
	if _ctrl_is_move(ctrl_row) and ctrl_col > 1:
		ctrl_col = 1
	if ctrl_row >= Controls.ACTIONS.size():
		if ok:
			if ctrl_row == Controls.ACTIONS.size():
				Controls.reset_defaults()
				Controls.save()
				_ctrl_say("Controls reset to defaults.")
			else:
				screen = "title"
		return true
	var action: String = Controls.ACTIONS[ctrl_row]
	if clear:
		if Controls.clear_slot(action, ctrl_col % 2, ctrl_col >= 2):
			Controls.save()
			_ctrl_say("Cleared.")
		else:
			_ctrl_say(Controls.last_error)
	elif ok:
		capturing = true
		capture_t = 0.0
	return true


func _capture(event: InputEvent) -> bool:
	var action: String = Controls.ACTIONS[ctrl_row]
	var slot := ctrl_col % 2
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_ESCAPE:
			capturing = false
			_ctrl_say("Cancelled.")
			return true
		if ctrl_col >= 2:
			_ctrl_say("Press a controller button or trigger (Esc cancels).")
			return true
		if not Controls.set_key(action, slot, event.keycode):
			_ctrl_say(Controls.last_error)
			return true
		Controls.save()
		capturing = false
		_ctrl_say("%s: %s" % [Controls.LABELS[action], Controls.key_name(event.keycode)])
		return true
	if ctrl_col >= 2 and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		var binding := Controls.binding_from_event(event)
		if binding == "":
			if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
				_ctrl_say("Start is kept for menus.")
			return true
		Controls.set_pad(action, slot, binding)
		Controls.save()
		capturing = false
		_ctrl_say("%s: %s" % [Controls.LABELS[action], Controls.pad_name(binding)])
		return true
	return true   # swallow everything else while waiting


func _draw_controls() -> void:
	draw_rect(Rect2(130, 118, 700, 404), Color(0.05, 0.03, 0.1, 0.94))
	draw_rect(Rect2(130, 118, 700, 3), GOLD)
	_text(Vector2(0, 152), "CONTROLS", 26, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
	var heads := ["KEY", "ALT KEY", "PAD", "ALT PAD"]
	for c in 4:
		_text(Vector2(CTRL_COLS[c], 184), heads[c], 12, DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	for r in Controls.ACTIONS.size():
		var action: String = Controls.ACTIONS[r]
		var y := CTRL_ROW_Y + r * CTRL_ROW_H
		var row_sel := r == ctrl_row
		if row_sel:
			draw_rect(Rect2(150, y - 19, 660, 25), Color(0.1, 0.06, 0.18, 0.9))
		_text(Vector2(170, y), Controls.LABELS[action], 16, PAPER if row_sel else Color(PAPER, 0.8))
		for c in 4:
			var text := ""
			if c < 2:
				text = Controls.key_name(int(Controls.keys[action][c]))
			elif _ctrl_is_move(r):
				if c == 2:
					text = "Stick / D-pad"
			else:
				text = Controls.pad_name(str(Controls.pad[action][c - 2]))
			var cell_sel := row_sel and c == ctrl_col
			if cell_sel:
				var cw := 96.0
				var blink := capturing and fmod(t, 0.5) < 0.25
				draw_rect(Rect2(CTRL_COLS[c] - 8, y - 18, cw, 23), Color(1.0, 0.8, 0.45, 0.25 if blink else 0.14))
				draw_rect(Rect2(CTRL_COLS[c] - 8, y - 18, cw, 23), GOLD, false, 2.0)
				if capturing:
					text = "press..."
			var col := GOLD if cell_sel else (Color(DIM, 0.7) if text == "-" or text == "Stick / D-pad" else Color(GOLD, 0.85))
			_text(Vector2(CTRL_COLS[c], y), text, 14, col, HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	var extra := ["RESET TO DEFAULTS", "BACK"]
	for i in 2:
		var r := Controls.ACTIONS.size() + i
		var y := CTRL_ROW_Y + 12.0 + r * CTRL_ROW_H
		var sel := r == ctrl_row
		if sel:
			draw_rect(Rect2(380, y - 20, 200, 27), Color(0.1, 0.06, 0.18, 0.9))
			draw_rect(Rect2(380, y - 20, 4, 27), MINT)
		_text(Vector2(0, y), extra[i], 16, GOLD if sel else Color(PAPER, 0.75), HORIZONTAL_ALIGNMENT_CENTER, W)
	var help := "Enter / A  change     Delete / X  clear     Esc / B  back"
	if capturing:
		help = ("Press a key" if ctrl_col < 2 else "Press a controller button or trigger") + "   (Esc cancels)"
	_text(Vector2(0, 486), help, 13, MINT if capturing else DIM, HORIZONTAL_ALIGNMENT_CENTER, W, body_font)
	if ctrl_msg_t > 0.0 and ctrl_msg != "":
		_text(Vector2(0, 506), ctrl_msg, 13, Color(GOLD, minf(1.0, ctrl_msg_t)), HORIZONTAL_ALIGNMENT_CENTER, W, body_font)
	else:
		_text(Vector2(0, 506), "Fixed: R retry   F2 debug   Esc menus", 12, Color(DIM, 0.7), HORIZONTAL_ALIGNMENT_CENTER, W, body_font)


func _range_pips(reach: float) -> int:
	if reach >= 300.0: return 5
	if reach >= 150.0: return 4
	if reach >= 120.0: return 3
	if reach >= 100.0: return 2
	return 2


func _draw_select() -> void:
	# Zone 1 street behind, dimmed; a spotlight for the fighter.
	var left := 600.0 + sin(t * 0.12) * 80.0
	draw_texture_rect_region(STREET, Rect2(0, 22, W, 496), Rect2(left, 0, W, 496))
	draw_rect(Rect2(0, 0, W, H), Color(0.03, 0.01, 0.07, 0.62))
	draw_rect(Rect2(0, 0, W, 22), Color("07040f"))
	draw_rect(Rect2(0, 518, W, 22), Color("07040f"))
	var info: Dictionary = Characters.get_by_index(hero_i)
	_text(Vector2(40, 62), "TONIGHT'S GUEST LIST", 26, GOLD)
	# Kane's gold spotlight behind the hero (the preview sprite is a child, drawn after).
	draw_texture(VIP_SPOT, VIP_HERO_FEET - Vector2(196, 387), Color(1, 1, 1, 0.6))
	# The guest-list clipboard with the hero's details written on it.
	draw_texture(VIP_CLIPBOARD, VIP_BOARD_AT)
	var wx := VIP_BOARD_AT.x + 36.0
	var wy := VIP_BOARD_AT.y + 77.0
	_text(Vector2(wx, wy + 26), str(info["hud_name"]), 22, INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, 228.0)
	_text(Vector2(wx, wy + 56), "WEAPON", 11, Color(INK_DARK, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	_text(Vector2(wx + 72, wy + 56), str(info["weapon"]), 14, INK_DARK)
	_text(Vector2(wx, wy + 84), "STYLE", 11, Color(INK_DARK, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	_text(Vector2(wx, wy + 102), str(info["style"]), 12, INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, 228.0, body_font)
	_text(Vector2(wx, wy + 138), "RANGE", 11, Color(INK_DARK, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	var pips := _range_pips(float(info.get("reach", 100.0)))
	for i in 5:
		draw_rect(Rect2(wx + 72 + i * 26, wy + 128, 20, 11), Color("2f8f6a") if i < pips else Color(INK_DARK, 0.18))
	_text(Vector2(wx, wy + 176), "GUEST %d OF %d" % [hero_i + 1, Characters.count()], 11, Color(INK_DARK, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	# Roster cards along the bottom.
	var n := Characters.count()
	var card_w := 120.0
	var gap := 12.0
	var x0 := (W - (n * card_w + (n - 1) * gap)) * 0.5
	for i in n:
		var c: Dictionary = Characters.get_by_index(i)
		var sel := i == hero_i
		var y := 440.0 - (8.0 if sel else 0.0)
		var x := x0 + i * (card_w + gap)
		draw_rect(Rect2(x, y, card_w, 70), Color(0.08, 0.05, 0.14, 0.95) if sel else Color(0.05, 0.03, 0.1, 0.8))
		draw_rect(Rect2(x, y, card_w, 70), GOLD if sel else Color("4a3960"), false, 2.0 if sel else 1.0)
		var reg: Rect2 = c["portrait_region"]
		draw_texture_rect_region(c["portrait_texture"], Rect2(x + 8, y + 9, 52, 52), reg, Color.WHITE if sel else Color(0.6, 0.6, 0.7))
		var name_parts: PackedStringArray = str(c["hud_name"]).split(" ")
		if name_parts.size() == 1 and name_parts[0].length() > 7:
			var nm: String = name_parts[0]
			name_parts = PackedStringArray([nm.substr(0, 6), nm.substr(6)])   # ENTER2 / CREDITS
		for li in mini(2, name_parts.size()):
			_text(Vector2(x + 64, y + 30 + li * 18), name_parts[li], 12, GOLD if sel else DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, body_font)
	if fmod(t, 0.9) < 0.6:
		_text(Vector2(x0 - 30, 482), "<", 24, GOLD)
		_text(Vector2(W - x0 + 14, 482), ">", 24, GOLD)
	_text(Vector2(0, 534), "Left / Right   Choose        Enter   Fight        Esc   Back", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER, W, body_font)
	if ready_t >= 0.0:
		# ADMITTED stamp lands on the clipboard on the confirm press (no extra step).
		var sf := mini(4, int(ready_t * 12.0))
		draw_texture_rect_region(VIP_STAMP, Rect2(VIP_BOARD_AT + Vector2(34, 269), Vector2(232, 82)), Rect2(sf * 232, 0, 232, 82))


func _draw_vip_rope() -> void:
	if screen != "select":
		return
	rope_layer.draw_texture(VIP_ROPE, VIP_HERO_FEET + Vector2(-280, 8 - 107))
