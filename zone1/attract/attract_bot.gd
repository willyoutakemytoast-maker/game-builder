extends Node
# Attract mode (arcade demo): a bot plays the real game for DEMO_TIME seconds
# with a DEMO PLAY / PRESS START banner. Any button or tap goes to the title;
# at the end (or a fail) the intro plays again. Nothing is saved: the demo
# only reads controls and never writes them.
const DEMO_TIME := 26.0
const MENU := "res://menu/menu.tscn"
const INTRO := "res://intro/intro.tscn"
const GameState := preload("res://game_state.gd")

class BotInput extends RefCounted:
	var move := Vector2.ZERO
	var attack_taps := 0
	var special_tapped := false
	var support_tapped := false
	var player_index := 0
	func get_move_vector() -> Vector2: return move
	func is_attack_pressed() -> bool: return false
	func is_special_pressed() -> bool: return false
	func consume_support_pressed() -> bool: return false
	func handle_event(_e) -> void: pass
	func clear_taps() -> void: attack_taps = 0
	func reload_controls() -> void: pass

var host: Node = null
var bot := BotInput.new()
var t := 0.0
var tap_cd := 0.0
var sp_cd := 0.0
var leaving := false
var banner: CanvasLayer
var label: Label
var level := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	host = get_parent()
	host.player_inputs[0] = bot
	level = randi_range(1, 8)
	host.call_deferred("debug_goto", level, 1)
	banner = CanvasLayer.new()
	banner.layer = 50
	add_child(banner)
	label = Label.new()
	label.text = "DEMO PLAY   -   PRESS START"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 500)
	label.size = Vector2(960, 30)
	label.add_theme_color_override("font_color", Color("ffcb78"))
	label.add_theme_color_override("font_outline_color", Color("100d20"))
	label.add_theme_constant_override("outline_size", 6)
	banner.add_child(label)


func _leave(to: String) -> void:
	if leaving:
		return
	leaving = true
	GameState.attract = false
	GameState.chosen_hero = GameState.hero_before_demo   # the player's own pick
	get_tree().change_scene_to_file.call_deferred(to)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		_leave(MENU)


func _process(dt: float) -> void:
	if leaving:
		return
	t += dt
	tap_cd -= dt
	sp_cd -= dt
	label.visible = int(t * 2.0) % 2 == 0
	if t >= DEMO_TIME or bool(host.get("game_over")):
		_leave(INTRO)
		return
	if host.get("god_mode") != null:
		host.god_mode = false
	_drive()


func _drive() -> void:
	var feet: Vector2 = host.feet
	var best = null
	var best_d := 1e9
	for e in host.enemies:
		if not is_instance_valid(e) or not e.visible:
			continue
		if e.has_meta("entered") and not e.get_meta("entered"):
			continue
		var d := absf(e.position.x - feet.x) + 2.0 * absf(e.position.y - feet.y)
		if d < best_d:
			best = e
			best_d = d
	var mv := Vector2.ZERO
	if best == null:
		mv.x = 1.0
		if absf(feet.y - 450.0) > 10.0:
			mv.y = signf(450.0 - feet.y)
	else:
		var ep: Vector2 = best.position
		var side := -1.0 if ep.x > feet.x else 1.0
		var dx := ep.x + side * 78.0 - feet.x
		var dy := ep.y - feet.y
		if absf(dx) > 10.0:
			mv.x = signf(dx)
		if absf(dy) > 8.0:
			mv.y = signf(dy)
		if absf(ep.y - feet.y) < 18.0 and absf(ep.x - feet.x) < 118.0:
			if absf(dx) < 26.0:
				mv.x = 0.0
			if host.player_facing() != int(signf(ep.x - feet.x)):
				mv.x = signf(ep.x - feet.x)
			if tap_cd <= 0.0:
				host.yo_taps += 1
				tap_cd = 0.16
		var near := 0
		for e in host.enemies:
			if is_instance_valid(e) and e.position.distance_to(feet) < 260.0:
				near += 1
		if sp_cd <= 0.0 and host.bonk_charges > 0 and near >= 3:
			host.bonk_tapped = true
			sp_cd = 3.0
	bot.move = mv
