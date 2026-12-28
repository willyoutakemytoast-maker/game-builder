extends SceneTree
# Mid-range yo-yo: reach is two character spaces, and the Silver art ends there too.
var game
var failures := 0
const DT := 1.0 / 60.0
const ATLAS := "res://SilverCombo/Combo.png"
const PIVOT_X := 80

func _initialize() -> void:
	# Scripted waves here assume edge entrances; doors have stage_dressing_check.
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func tap(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

# Taps once per stage so the whole chain plays, and reports life lost.
func swing(side: int, lane_y: float, ahead: float) -> int:
	game.reset_wave()
	game.feet = Vector2(700, lane_y)
	game.hero.flip_h = side < 0
	game.add_thug(700 + side * ahead, 0, 6, true)
	var foe = game.enemies[0]
	foe.position = Vector2(700 + side * ahead, lane_y)
	foe.walk_speed = 0.0
	var before: int = foe.get_meta("life")
	for stage in 3:
		tap(KEY_J)
		for _t in 40:
			game._process(DT)
			if not game.enemies.has(foe):
				return before
			foe.position = Vector2(700 + side * ahead, lane_y)
	return before - foe.get_meta("life")

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	# Character width: opaque bounds of the guard pose.
	var guard: Image = game.THROW_SHEET.get_image()
	var cell := guard.get_region(Rect2i(0, 0, guard.get_width() / 3, guard.get_height() / 4))
	var width := cell.get_used_rect().size.x
	print("guard width=", width, " reach=", game.REACH)
	# The art may differ by an edge pixel after cleanup (Kane's hero pass took a
	# soft pixel off the left edge: 75 -> 74); reach is set by CHARACTER_WIDTH.
	expect(width >= 74 and width <= 75, "guard pose is about 75 px wide (%d)" % width)
	expect(is_equal_approx(game.CHARACTER_WIDTH, 75.0), "character width stays 75")
	for r in game.REACH:
		expect(is_equal_approx(r, game.CHARACTER_WIDTH * 2.0), "reach is two character spaces")

	# Art: no Silver frame reaches past 150 px from the feet pivot.
	var atlas: Image = load(ATLAS).get_image()
	for k in 24:
		var frame := atlas.get_region(Rect2i((k % 4) * 320, (k / 4) * 192, 320, 192))
		var right := frame.get_used_rect().end.x - 1
		expect(right - PIVOT_X <= int(game.CHARACTER_WIDTH) * 2, "frame %d art ends within two spaces (tip %d)" % [k + 1, right - PIVOT_X])
	for k in [5, 12, 20]:
		var frame := atlas.get_region(Rect2i((k % 4) * 320, (k / 4) * 192, 320, 192))
		var tip := frame.get_used_rect().end.x - 1 - PIVOT_X
		print("contact frame ", k + 1, " tip=", tip)
		expect(tip >= width * 2 - 2, "contact frame %d reaches the full two spaces" % (k + 1))

	for lane_y in [384.0, 447.0, 510.0]:
		# The disc tip is two character spaces out; a hit lands once the tip
		# reaches the front of the thug's body (tip + its half body width).
		var reach: float = width * 2.0 * game.depth_scale(lane_y) + game.ENEMY_BODY_HALF * game.depth_scale(lane_y)
		for side in [1, -1]:
			var inside := swing(side, lane_y, reach - 4.0)
			var outside := swing(side, lane_y, reach + 6.0)
			print("lane_y=", lane_y, " side=", side, " reach=", snappedf(reach, 0.1), " inside hits=", inside, " outside hits=", outside)
			expect(inside == 3, "thug whose body the disc reaches takes all three hits")
			expect(outside == 0, "thug just beyond the disc tip + body is not hit")
	print("YOYO_RANGE_OK" if failures == 0 else "YOYO_RANGE_FAIL")
	quit(0 if failures == 0 else 1)
