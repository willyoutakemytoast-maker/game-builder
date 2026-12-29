extends SceneTree
# Arcade loop: intro plays Kane's shots and hands over to the title; the
# attract demo is a bot playing the real game that never saves and gives the
# player's hero back; any button leaves it.
const GS := preload("res://game_state.gd")
var n := 0; var fails := 0; var g; var bot
func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1; print("FAIL ", msg)
var intro
func _initialize():
	intro = load("res://intro/intro.tscn").instantiate(); root.add_child(intro)
func _process(_d):
	n += 1
	if n == 2:
		check(intro.layered, "intro plays Kane's production draw lists")
		check(intro.shots.size() == 12, "6 story shots + 6 cast cards (%d)" % intro.shots.size())
		var cast: Array = intro.shots.filter(func(x): return x.has("hero"))
		check(cast.size() == 6 and cast.all(func(x): return is_equal_approx(float(x["seconds"]), 1.5)), "cast reel: 6 heroes, 1.5 s each")
		check(intro.frame_list(intro.shots[0], 0.0).size() > 0 and intro.frame_list(intro.shots[0], 99.0) == intro.shots[0]["frames"][-1], "shots animate frame by frame and hold the last frame")
		var total := 0.0
		for s in intro.shots: total += float(s["seconds"])
		check(total > 24.0 and total < 28.0, "intro + cast reel runs about 26 s (%.1f)" % total)
		check(GS.intro_seen, "intro marks itself seen")
		intro.set_process(false); intro.set_process_unhandled_input(false); intro.queue_free()
		GS.chosen_hero = "mags_noctis"; GS.hero_before_demo = "mags_noctis"; GS.attract = true
		g = load("res://demo.tscn").instantiate(); root.add_child(g)
		return false
	if n < 3: return false
	if n == 10:
		bot = null
		for c in g.get_children():
			if c.get_script() == preload("res://attract/attract_bot.gd"): bot = c
		check(bot != null, "attract bot is running")
		check(g.player_inputs[0] is RefCounted and g.player_inputs[0].has_method("get_move_vector"), "bot drives player 1")
	if n == 200:
		check(bot != null and not bot.leaving, "demo keeps playing on its own")
		var mtime := FileAccess.get_modified_time("user://controls.cfg") if FileAccess.file_exists("user://controls.cfg") else 0
		set_meta("mtime", mtime)
		var ev := InputEventKey.new(); ev.keycode = KEY_ENTER; ev.pressed = true
		bot._input(ev)
		check(bot.leaving, "any button leaves the demo")
		check(not GS.attract, "attract flag cleared")
		check(GS.chosen_hero == "mags_noctis", "the player's hero is given back (%s)" % GS.chosen_hero)
	if n == 210:
		var m2 := FileAccess.get_modified_time("user://controls.cfg") if FileAccess.file_exists("user://controls.cfg") else 0
		check(m2 == int(get_meta("mtime")), "demo saved nothing")
		print("attract_check: fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
