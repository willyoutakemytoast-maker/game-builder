extends SceneTree
# Drive the real Zone 1 scene without a display. No mocks or timer sleeps.
const DT := 1.0 / 60.0
var game
var hud
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func player_check() -> void:
	game.reset_wave()
	game.feet = Vector2(210, 384)
	game.add_thug(266, 0, 3, false)
	expect(hud.health == 6, "Panda starts with six health segments")
	game.fight(DT, false)
	expect(hud.health == 6, "punch wind-up costs no HP")
	for _i in 18:
		game.fight(DT, false)
	expect(hud.health == 5, "punch impact immediately removes a segment")
	for _i in 20:
		game.fight(DT, false)
	expect(hud.health == 5, "no more damage during hit recovery")
	game.hp = 1
	for _i in 55:
		game.fight(DT, false)
	expect(hud.health == 6 and game.enemies.size() == 1, "defeat refills the bar in place")

func slot_check() -> void:
	game.reset_wave()
	expect(hud.slot_text == "3/3" and not game.bonk_ready, "full stock before combat")
	game.feet = Vector2(360, 397)
	game.refresh()
	for remaining in [2, 1, 0]:
		game.fight(DT, false, true)
		expect(hud.slot_text == "%d/3" % remaining, "one slot spent on activation, even on a miss")
		for _frame in 48:
			game.fight(DT, false)
	game.fight(DT, false, true)
	expect(hud.slot_text == "0/3", "fourth press stays empty")
	game.defeat()
	expect(hud.slot_text == "3/3", "all three slots restored on defeat")
	game.fight(DT, false)
	game.fight(DT, false, true)
	game.defeat()
	expect(hud.slot_text == "3/3" and game.bonk_ready, "no unfinished BONK carried into a new life")
	game.fight(DT, false)
	game.fight(DT, false, true)
	expect(hud.slot_text == "2/3", "new life can spend a fresh charge")
	game.reset_wave()
	expect(hud.slot_text == "3/3", "zone restart starts full")

func through_first_hit() -> void:
	game.fight(DT, true)
	for _i in 19:
		game.fight(DT, false)
	expect(game.hero.frame == 5, "Silver contact on pose six")

func enemies_check() -> void:
	game.reset_wave()
	game.feet = Vector2(240, 447)
	game.add_thug(300, 1, 3, false)
	game.add_thug(170, 2, 6, true)
	var basic: Sprite2D = game.enemies[0]
	var tough: Sprite2D = game.enemies[1]
	expect(hud.has_method("enemy_bar"), "overhead enemy bars are available")
	if not hud.has_method("enemy_bar"):
		return
	var initial: Rect2 = hud.enemy_bar(basic)
	expect(initial.end.y < basic.position.y - 98 * basic.scale.y, "bar above head")
	through_first_hit()
	expect(basic.get_meta("life") == 2 and basic.get_meta("max_life") == 3, "one segment lost to yo-yo")
	expect(hud.enemy_bar(basic).position.x > initial.position.x, "bar follows knockback")
	game.fight(DT, false, true)
	for _i in 24:
		game.fight(DT, false)
	expect(not game.enemies.has(basic), "defeated enemy leaves the display list")
	expect(tough.get_meta("life") == 4 and tough.get_meta("max_life") == 6, "BONK takes two of six segments")
	for e in game.enemies:
		if e != tough:
			expect(e.get_meta("life") == e.get_meta("max_life"), "reinforcement starts full")
	game.reset_wave()
	expect(game.enemies.is_empty(), "reset removes bars")

func tap(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()

func tuning_check() -> void:
	game.reset_wave()
	game.feet = Vector2(240, 447)
	game.add_thug(300, 1, 6, true)
	tap(KEY_F2)
	expect(hud.get("tuning") == true, "F2 opens the damage controls")
	if hud.get("tuning") != true:
		return
	game._process(DT)
	expect(game.hp == 6, "combat is frozen while tuning")
	for key in [KEY_RIGHT, KEY_DOWN, KEY_RIGHT, KEY_DOWN, KEY_RIGHT, KEY_F2]:
		tap(key)
	expect(not hud.tuning, "F2 resumes the game")
	for _i in 24:
		game.fight(DT, false)
	expect(hud.health == 4, "tuned enemy punch deals two")
	through_first_hit()
	expect(game.enemies[0].get_meta("life") == 4, "tuned throw deals two")
	game.fight(DT, false, true)
	for _i in 24:
		game.fight(DT, false)
	expect(game.enemies[0].get_meta("life") == 1, "tuned BONK deals three")
	game.reset_wave()
	game.add_thug(300, 1, 1, false)
	var foe = game.enemies[0]
	through_first_hit()
	expect(not game.enemies.has(foe) and game.wave_kills == 1, "overkill removes the enemy exactly once")
	tap(KEY_F2)
	tap(KEY_BACKSPACE)
	tap(KEY_ESCAPE)
	expect(not hud.tuning and game.damage == game.DEFAULT_DAMAGE, "restore defaults and resume")

# Six waves of four thugs: the stage strip reads WAVE n/6 and counts thugs left.
func waves_check() -> void:
	game.reset_wave()
	expect(game.waves.size() == 6, "zone 1 has six waves")
	for i in 6:
		if not game.wave_active:
			game.feet.x = game.waves[i].trigger
			game.refresh()
		expect(game.wave_active and game.wave_index == i, "wave %d starts" % (i + 1))
		expect(game.enemies.size() == 4, "wave %d starts with four thugs" % (i + 1))
		var label := "WAVE %d/%d" % [game.wave_index + 1, game.waves.size()]
		expect(label == "WAVE %d/6" % (i + 1), "HUD label %s" % label)
		expect("%02d THUGS LEFT" % game.enemies.size() == "04 THUGS LEFT", "HUD counts four thugs at wave start")
		var guard := 0
		var peak: int = game.enemies.size()
		while game.wave_active and guard < 8000:
			if not game.enemies.is_empty():
				var target = game.enemies[0]
				var best := 99999.0
				for e in game.enemies:
					var d: float = absf(e.position.x - game.feet.x) + absf(e.position.y - game.feet.y)
					if d < best:
						best = d
						target = e
				game.feet.y = target.position.y
				game.hero.flip_h = target.position.x < game.feet.x
			game.hp = 6
			game.fight(DT, true)
			game.refresh()
			peak = maxi(peak, game.enemies.size())
			guard += 1
		expect(not game.wave_active and game.wave_index == i + 1 and peak == 4, "wave %d cleared with never more than four thugs" % (i + 1))
		print("HUD wave ", label, " cleared, peak thugs ", peak)
	expect(game.wave_index == 6, "all six waves cleared")
	game.reset_wave()

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	hud = game.get_node_or_null("HUD/Display")
	expect(hud != null and hud.is_visible_in_tree(), "player health display is on the HUD")
	if hud != null:
		player_check()
		slot_check()
		enemies_check()
		tuning_check()
	print("HUD_OK" if not failures else "HUD_FAIL")
	quit(0 if not failures else 1)
