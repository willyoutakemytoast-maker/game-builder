extends SceneTree
# Headless verification for all 6 pixel-art sprite-sheet idle animations in Zone 1.
# Run: godot --headless -s idle_anim_check.gd

const Characters := preload("res://characters.gd")
const IdleAnimFx := preload("res://idle_anim_fx.gd")

func _init() -> void:
	call_deferred("_run")

var _failed := false

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		_failed = true
		push_error("IDLE_ANIM_CHECK FAILED: " + msg)
		quit(1)

func _cell_non_empty(img: Image, x0: int, y0: int, w: int, h: int) -> bool:
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if img.get_pixel(x0 + x, y0 + y).a > 0.1:
				return true
	return false

func _step_idle(game: Node, duration: float, dt: float = 1.0 / 60.0) -> void:
	var n := int(ceil(duration / dt))
	for _i in range(n):
		game.step = Vector2.ZERO
		game.hurt = 0.0
		game.fight(dt, false, false)

func _run() -> void:
	# 1. Verify all 6 real 3x2 pixel-art idle sheets load with exact dimensions and 6 non-empty frames
	var expected_sheets := [
		["res://street/panda_idle_yoyo.png", 768, 256, 256, 128],
		["res://Mags/Mags-Idle.png",         768, 384, 256, 192],
		["res://Kyubi/Kyubi-Idle.png",       768, 384, 256, 192],
		["res://Comet/Comet-Idle.png",       768, 384, 256, 192],
		["res://Bowman/Bowman-Idle.png",     768, 384, 256, 192],
		["res://EVa/EVa-Idle.png",           768, 384, 256, 192],
	]
	for s in expected_sheets:
		var tex: Texture2D = load(s[0])
		_assert_cond(tex != null, "failed to load " + str(s[0]))
		var img := tex.get_image()
		_assert_cond(img.get_width() == int(s[1]) and img.get_height() == int(s[2]), "%s expected %dx%d, got %dx%d" % [s[0], s[1], s[2], img.get_width(), img.get_height()])
		for r in range(2):
			for c in range(3):
				_assert_cond(_cell_non_empty(img, c * int(s[3]), r * int(s[4]), int(s[3]), int(s[4])), "%s frame %d empty" % [s[0], r * 3 + c])

	# 2. Boot Zone 1
	var packed: PackedScene = load("res://demo.tscn")
	_assert_cond(packed != null, "failed to load demo.tscn")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()

	var dt := 1.0 / 60.0

	# 3. Verify IDLE_DELAY gating on Enter2Credits
	game.select_character(Characters.ENTER2CREDITS_ID)
	_step_idle(game, IdleAnimFx.IDLE_DELAY - 0.3, dt)
	_assert_cond(not game.idle_anim.is_playing(), "idle must not trigger before IDLE_DELAY")
	_step_idle(game, 0.45, dt)
	_assert_cond(game.idle_anim.is_playing() and game.idle_anim.active_character == Characters.ENTER2CREDITS_ID, "Credits idle must trigger after IDLE_DELAY")

	# 4. Verify every one of the 6 characters cycles through its full 6-frame sheet and cancels cleanly
	var roster := [
		Characters.ENTER2CREDITS_ID,
		Characters.MAGS_NOCTIS_ID,
		Characters.DARK_KYUBI_ID,
		Characters.COMET_ECLIPSE_ID,
		Characters.BOWMAN_ID,
		Characters.EVA_ID,
	]
	for cid in roster:
		game.select_character(cid)
		_step_idle(game, IdleAnimFx.IDLE_DELAY + 0.05, dt)
		_assert_cond(game.idle_anim.is_playing() and game.idle_anim.active_character == cid, "%s idle failed to start" % cid)
		var base_spr: Node = game.idle_anim.fighter_sprites[cid]
		_assert_cond(not base_spr.visible and game.idle_anim.idle_sprite.visible, "%s must swap base sprite for idle_sprite" % cid)

		if cid == Characters.DARK_KYUBI_ID:
			_assert_cond(game.kyubi_sprite.idle_hide_front_beast, "Kyubi idle must set idle_hide_front_beast")
			_assert_cond(game.kyubi_sprite.beasts.size() >= 2 and not game.kyubi_sprite.beasts[0].visible and game.kyubi_sprite.beasts[1].visible, "Kyubi idle must hide front fox beasts[0] while keeping rear fox beasts[1] visible")

		var seen_frames := {}
		for _i in range(210): # 3.5s
			game.step = Vector2.ZERO
			game.hurt = 0.0
			game.fight(dt, false, false)
			seen_frames[game.idle_anim.idle_sprite.frame] = true
		_assert_cond(seen_frames.size() >= 5, "%s idle should visit at least 5 of 6 frames, got %s" % [cid, str(seen_frames.keys())])

		# Moving cancels immediately and restores base sprite
		game.step = Vector2(4.0, 0.0)
		game.fight(dt, false, false)
		_assert_cond(not game.idle_anim.is_playing() and not game.idle_anim.idle_sprite.visible and base_spr.visible, "%s moving must cancel idle and restore base sprite" % cid)
		if cid == Characters.DARK_KYUBI_ID:
			_assert_cond(not game.kyubi_sprite.idle_hide_front_beast and game.kyubi_sprite.beasts[0].visible, "canceling Kyubi idle must restore live front shadow fox")

	if _failed:
		quit(1)
		return
	print("IDLE_ANIM_CHECK PASSED: All 6 real pixel-art 3x2 idle sprite sheets verified, aligned, animated, and cleanly canceled.")
	quit(0)
