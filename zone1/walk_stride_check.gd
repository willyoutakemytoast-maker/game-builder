extends SceneTree
# Verifies Mags Noctis, Comet Eclipse and Bowman walk at Enter2Credits' speed with
# a shared distance-based walk cadence (one frame per 22 px traveled), and that
# Enter2Credits advances one frame per his own WALK_STRIDE (11.6 px, Mark Dec 31:
# matched to the real foot travel of his walk at mid-lane scale),
# while E-Va keeps her 7 FPS time-based walk and (140, 90) movement.
# Run: godot --headless --path zone1 --script res://walk_stride_check.gd

const STRIDE := 22.0
var game
var failures := 0

func _initialize() -> void:
	# Scripted waves here assume edge entrances; doors have stage_dressing_check.
	preload("res://fx/stage_dressing.gd").doors_on = false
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

func sprite_for(id: String) -> Node:
	match id:
		"mags_noctis": return game.mags_sprite
		"comet_eclipse": return game.comet_sprite
		"bowman": return game.bowman_sprite
		"e_va": return game.eva_sprite
	return game.hero

func frame_of(id: String) -> int:
	return sprite_for(id).frame

func setup(id: String) -> void:
	key(KEY_D, false)
	key(KEY_DOWN, false)
	game.reset_wave()
	game.select_character(id)
	game.feet = Vector2(300, 447)
	game.step = Vector2.ZERO
	game.refresh()
	game.fight(1.0 / 60.0, false)

# Hold a key for n ticks; returns [distance traveled, frame sequence, flip sequence].
func hold(id: String, code: Key, n: int, dt: float) -> Array:
	key(code, true)
	var dist := 0.0
	var frames: Array = []
	var flips: Array = []
	for _i in n:
		var before: Vector2 = game.feet
		game._process(dt)
		dist += before.distance_to(game.feet)
		frames.append(frame_of(id))
		flips.append(sprite_for(id).flip_h)
	key(code, false)
	return [dist, frames, flips]

func speed_test(id: String, fps: int) -> Vector2:
	var dt: float = 1.0 / fps
	setup(id)
	var right: Array = hold(id, KEY_D, fps / 2, dt)
	var down: Array = hold(id, KEY_DOWN, fps / 2, dt)
	return Vector2(right[0] * 2.0, down[0] * 2.0)

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame

	var ids := ["enter2credits", "mags_noctis", "comet_eclipse", "bowman"]
	for fps in [30, 60, 120]:
		var ref := Vector2.ZERO
		for id in ids:
			var v := speed_test(id, fps)
			if id == "enter2credits":
				ref = v
			expect(v.distance_to(ref) < 0.01, "%s speed %s matches Enter2Credits %s at %d fps" % [id, v, ref, fps])
			expect(v.distance_to(game.PLAYER_SPEED) < 0.05, "%s speed %s equals PLAYER_SPEED %s" % [id, v, game.PLAYER_SPEED])
			print("fps=", fps, " ", id, " px/s (x, depth)=", v)
		var eva := speed_test("e_va", fps)
		expect(eva.distance_to(Vector2(140.0, 90.0)) < 0.05, "E-Va keeps (140, 90), got %s" % eva)
		print("fps=", fps, " e_va px/s (x, depth)=", eva)

	# Enter2Credits: one walk frame per WALK_STRIDE px (11.6).
	expect(is_equal_approx(game.WALK_STRIDE, 11.6), "Enter2Credits WALK_STRIDE is 11.6 (got %s)" % game.WALK_STRIDE)
	for fps in [30, 60, 120]:
		var dt: float = 1.0 / fps
		setup("enter2credits")
		var c: Array = hold("enter2credits", KEY_D, fps * 2, dt)
		var traveled := 0.0
		var changes := 0
		for i in c[1].size():
			traveled += c[0] / c[1].size()
			if i > 0 and c[1][i] != c[1][i - 1]:
				changes += 1
				expect(c[1][i] == int(traveled / game.WALK_STRIDE) % 8, "enter2credits frame %d after %.2f px" % [c[1][i], traveled])
		expect(changes >= 16, "enter2credits walk advances about twice per 22 px (%d changes)" % changes)
	# Frame-by-frame: Mags, Comet and Bowman share one cadence, changing every 22 px.
	for fps in [30, 60, 120]:
		var dt: float = 1.0 / fps
		setup("bowman")
		var ref_right: Array = hold("bowman", KEY_D, fps * 2, dt)
		setup("bowman")
		var ref_left: Array = hold("bowman", KEY_A, fps * 2, dt)
		for id in ["mags_noctis", "comet_eclipse", "bowman"]:
			setup(id)
			var r: Array = hold(id, KEY_D, fps * 2, dt)
			expect(r[1] == ref_right[1], "%s right walk frames match Bowman at %d fps: %s vs %s" % [id, fps, r[1], ref_right[1]])
			expect(not r[2].has(true), "%s faces right while walking right" % id)
			var uniq := {}
			for f in r[1]:
				uniq[f] = true
			expect(uniq.size() == 8, "%s visits all 8 walk frames (%d)" % [id, uniq.size()])
			# Each frame change happens after STRIDE px of travel.
			var changes := 0
			var traveled := 0.0
			for i in r[1].size():
				traveled += r[0] / r[1].size()
				if i > 0 and r[1][i] != r[1][i - 1]:
					changes += 1
					var expected := int(traveled / STRIDE) % 8
					expect(r[1][i] == expected, "%s frame %d after %.2f px" % [id, r[1][i], traveled])
			expect(changes >= 8, "%s walk cycle advances (%d changes)" % [id, changes])
			var per_frame: float = r[0] / maxf(1.0, float(changes))
			setup(id)
			var l: Array = hold(id, KEY_A, fps * 2, dt)
			expect(l[1] == ref_left[1], "%s left walk frames match Bowman at %d fps" % [id, fps])
			expect(not l[2].has(false), "%s mirrors when facing left" % id)
			# Depth walk uses the same distance cadence.
			setup("bowman")
			var ref_down: Array = hold("bowman", KEY_DOWN, fps, dt)
			setup(id)
			var d: Array = hold(id, KEY_DOWN, fps, dt)
			expect(d[1] == ref_down[1], "%s depth walk frames match Bowman at %d fps" % [id, fps])
			# Stopping returns to idle frame 0 and restarts the stride.
			game._process(dt)
			var s = sprite_for(id)
			expect(s.animation == &"idle" and s.frame == 0, "%s returns to idle when stopped" % id)
			var again: Array = hold(id, KEY_D, 1, dt)
			expect(again[1][0] == 0, "%s restarts walk at frame 0" % id)
			print("fps=", fps, " ", id, " stride px/frame~", snappedf(per_frame, 0.01), " right frames=", r[1].slice(0, 24))

	# E-Va keeps her 7 FPS time-based walk.
	expect(is_equal_approx(game.eva_sprite.WALK_FPS, 7.0), "E-Va WALK_FPS stays 7")
	expect(game.eva_sprite.move_speed == Vector2(140.0, 90.0), "E-Va move_speed stays (140, 90)")
	for fps in [30, 60, 120]:
		var dt: float = 1.0 / fps
		setup("e_va")
		key(KEY_D, true)
		var t := 0.0
		var ok := true
		for _i in fps:
			game._process(dt)
			t += dt
			var expected := int(floor(t * 7.0)) % 8
			if game.eva_sprite.frame != expected:
				ok = false
		key(KEY_D, false)
		expect(ok, "E-Va walk stays time-based at 7 FPS at %d fps" % fps)

	print("WALK_STRIDE_OK" if failures == 0 else "WALK_STRIDE_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
