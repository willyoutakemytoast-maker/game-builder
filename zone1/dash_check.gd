extends SceneTree
# Dash, dash attack and combo cancel (hero_dash.gd), through the real controls:
#   - double-tap a direction: a 0.22 s dash of about 105 px (lanes: scaled by the
#     slower up/down speed), facing the dash; 0.3 s before the next one;
#   - taps further apart than the window, or a single tap: no dash;
#   - mid combo, double-tap opposite the facing: the combo ends, the hero turns
#     round and stands in the guard; double-tapping the facing direction does nothing;
#   - attack during a dash: dash attack where the hero has the strip, otherwise
#     the dash stops and the normal combo starts;
#   - a hit during a dash ends it.
# Every hero.
const HeroDash := preload("res://hero_dash.gd")
const HEROES := ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]
const DT := 1.0 / 60.0
var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	game._input(ev)

func ticks(n: int) -> void:
	for _i in n:
		game._process(DT)

func tap(code: Key, hold_ticks: int = 3) -> void:
	key(code, true)
	ticks(hold_ticks)
	key(code, false)

func double_tap(code: Key, gap_ticks: int = 4) -> void:
	tap(code)
	ticks(gap_ticks)
	key(code, true)
	ticks(1)

func setup(id: String) -> void:
	for k in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_J]:
		key(k, false)
	game.reset_wave()
	game.select_character(id)
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	game.enemies.clear()
	game.wave_active = false
	game.wave_index = game.waves.size()      # no wave starts mid-test
	game.feet = Vector2(600, 447)
	game.step = Vector2.ZERO
	game.hit_flinch = 0.0
	game.hurt = 0.0
	game.refresh()
	game.fight(DT, false)
	game.stop_dash()
	game.dash.cooldown = 0.0
	game.dash.clear_taps()
	ticks(30)

func hero_attacking() -> bool:
	return game.player_combo_attacking()

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	game.debug_goto(1, 1)
	await process_frame
	var speed: Vector2 = game.current_move_speed()
	var lane_dist := HeroDash.DASH_DIST * speed.y / speed.x
	for id in HEROES:
		# --- dash right, then left
		setup(id)
		var x0: float = game.feet.x
		double_tap(KEY_D)
		expect(game.dash.dashing, "%s: double-tapping right starts a dash" % id)
		key(KEY_D, false)
		ticks(int(HeroDash.DASH_TIME / DT) + 2)
		var moved: float = game.feet.x - x0
		# the first tap walked a little; the dash adds its 105 px
		expect(moved > HeroDash.DASH_DIST - 2.0 and moved < HeroDash.DASH_DIST + 40.0, "%s: dash right covers about 105 px (moved %.1f)" % [id, moved])
		expect(not game.dash.active(), "%s: the dash ends after 0.22 s" % id)
		expect(game.player_facing() == 1, "%s: faces right after dashing right" % id)
		ticks(30)
		x0 = game.feet.x
		double_tap(KEY_A)
		key(KEY_A, false)
		ticks(int(HeroDash.DASH_TIME / DT) + 2)
		expect(game.player_facing() == -1, "%s: dashing left turns the hero left" % id)
		expect(x0 - game.feet.x > HeroDash.DASH_DIST - 2.0, "%s: dash left covers about 105 px (moved %.1f)" % [id, x0 - game.feet.x])
		# --- cooldown: an immediate second dash is refused
		double_tap(KEY_A)
		key(KEY_A, false)
		expect(not game.dash.dashing, "%s: no second dash inside the 0.3 s cooldown" % id)
		# --- lanes
		setup(id)
		var y0: float = game.feet.y
		double_tap(KEY_W)
		key(KEY_W, false)
		ticks(int(HeroDash.DASH_TIME / DT) + 2)
		var dy: float = y0 - game.feet.y
		expect(dy > lane_dist - 2.0 and dy < lane_dist + 25.0, "%s: dash up the lanes covers about %.0f px (moved %.1f)" % [id, lane_dist, dy])
		# --- slow taps and a single tap: no dash
		setup(id)
		tap(KEY_D)
		ticks(int(HeroDash.TAP_WINDOW / DT) + 6)
		key(KEY_D, true)
		ticks(1)
		expect(not game.dash.dashing, "%s: taps further apart than the window do not dash" % id)
		key(KEY_D, false)
		# --- combo cancel: facing right, mid combo, double-tap left
		setup(id)
		tap(KEY_D, 2)
		ticks(20)
		key(KEY_J, true)
		ticks(2)
		key(KEY_J, false)
		ticks(3)
		expect(hero_attacking(), "%s: attack starts a combo" % id)
		var cx: float = game.feet.x
		double_tap(KEY_A, 2)
		key(KEY_A, false)
		expect(not hero_attacking(), "%s: reverse double tap cancels the combo" % id)
		expect(game.player_facing() == -1, "%s: reverse double tap turns the hero round" % id)
		expect(not game.dash.active(), "%s: the combo cancel is a turn, not a dash" % id)
		expect(absf(game.feet.x - cx) < 10.0, "%s: the turn is not a dash (moved %.1f px: at most a walk step while the key is held)" % [id, absf(game.feet.x - cx)])
		key(KEY_J, true)
		ticks(2)
		key(KEY_J, false)
		ticks(2)
		expect(hero_attacking(), "%s: a fresh combo starts after the turn" % id)
		# same-direction double tap mid combo: nothing
		setup(id)
		tap(KEY_D, 2)
		ticks(20)
		key(KEY_J, true)
		ticks(2)
		key(KEY_J, false)
		ticks(3)
		double_tap(KEY_D, 2)
		key(KEY_D, false)
		expect(game.player_facing() == 1 and not game.dash.active(), "%s: double-tapping the facing way mid combo does nothing" % id)
		# --- attack during a dash
		setup(id)
		double_tap(KEY_D)
		key(KEY_D, false)
		ticks(2)
		key(KEY_J, true)
		ticks(1)
		key(KEY_J, false)
		var strip: bool = game.hero_react.has_clip(&"dash_attack")
		if strip:
			expect(game.dash.attacking, "%s: attack during the dash starts the dash attack" % id)
		else:
			expect(not game.dash.active(), "%s: without dash-attack art the dash stops on attack" % id)
		ticks(40)
		expect(not game.dash.active(), "%s: dash / dash attack is over" % id)
		# --- a hit during the dash ends it
		setup(id)
		double_tap(KEY_D)
		key(KEY_D, false)
		ticks(1)
		game.break_player_combo()
		expect(not game.dash.active(), "%s: a hit stops the dash" % id)
		game.hit_flinch = 0.0
	# --- Credits' dash attack hits an enemy in front (only when the strip is installed)
	setup("enter2credits")
	if game.hero_react.has_clip(&"dash_attack"):
		var enemy: Sprite2D = game.spawn_thug(Vector2(game.feet.x + 110.0, game.feet.y), 1, 6, false, "right", "standard")
		enemy.set_meta("entered", true)
		var life0 := int(enemy.get_meta("life"))
		var ex0: float = enemy.position.x
		double_tap(KEY_D)
		key(KEY_D, false)
		ticks(2)
		key(KEY_J, true)
		ticks(1)
		key(KEY_J, false)
		var shown := []
		for _i in 30:
			game._process(DT)
			if game.hero_react.visible:
				shown.append("%s:%d" % [game.hero_react.animation, game.hero_react.frame])
		expect(int(enemy.get_meta("life")) < life0, "Credits' dash attack hits an enemy in reach (life %d -> %d)" % [life0, int(enemy.get_meta("life"))])
		expect(enemy.position.x > ex0, "the dash attack pushes the enemy back")
		expect("dash:0" in shown or "dash_attack:0" in shown, "Kane's strips are on screen during the dash (%s)" % [shown])
		expect("dash_attack:1" in shown and "dash_attack:3" in shown, "the dash attack plays its strike and recovery frames")
		expect(not game.hero_react.visible and not game.dash.active(), "the hero is back in the guard after the dash attack")
		print("dash_check: Credits dash strips present, dash attack tested")
	else:
		print("dash_check: no dash strip installed; heroes dash with their walk cycle")
	print("dash_check: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(1 if failures > 0 else 0)
