extends SceneTree
# Title -> menu -> character select -> Level 1 as the chosen hero.
var failures := 0
var m: Node


func _initialize() -> void:
	# The arcade intro plays before the first title; this check is about the menu itself.
	preload("res://game_state.gd").intro_seen = true
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("menu_check: " + label)
		print("FAIL: " + label)


func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	m._unhandled_input(e)


func _run() -> void:
	var GameState = load("res://game_state.gd")
	GameState.chosen_hero = ""
	expect(ProjectSettings.get_setting("application/run/main_scene") == "res://menu/menu.tscn", "the game opens on the title screen")
	m = load("res://menu/menu.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	await process_frame
	expect(m.screen == "title" and not m.pressed_start, "starts on the title")
	_key(KEY_ENTER)
	expect(m.pressed_start, "Enter shows the menu")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	expect(m.screen == "controls", "CONTROLS opens the controls page")
	_key(KEY_ESCAPE)
	expect(m.screen == "title", "Esc goes back")
	_key(KEY_UP)
	_key(KEY_ENTER)
	expect(m.screen == "select", "START opens character select")
	var roster: Array = load("res://characters.gd").all()
	for i in roster.size():
		m.hero_i = i
		m._update_preview()
		expect(m.preview.visible and m.preview.texture != null, "%s has an animated preview" % roster[i]["id"])
	m.hero_i = 0
	_key(KEY_LEFT)
	expect(m.hero_i == roster.size() - 1, "Left wraps round the roster")
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	var want: String = roster[2]["id"]
	_key(KEY_ENTER)
	expect(GameState.chosen_hero == want, "Enter picks the hero (%s)" % GameState.chosen_hero)
	var waited := 0
	while waited < 600 and (current_scene == m or current_scene == null):
		await process_frame
		waited += 1
	var game: Node = current_scene
	expect(game != null and game.name == "Demo", "Level 1 starts after the READY fade")
	if game != null:
		await process_frame
		expect(str(game.get("character_id")) == want, "and the player is the chosen hero (%s)" % str(game.get("character_id")))
	GameState.chosen_hero = ""
	print("MENU_CHECK_OK" if failures == 0 else "MENU_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
