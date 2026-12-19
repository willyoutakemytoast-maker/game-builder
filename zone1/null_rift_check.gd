extends SceneTree
# Headless verification for E-Va's NULL RIFT V2 special in Zone 1.
# Run: godot --headless -s null_rift_check.gd

const Characters := preload("res://characters.gd")
const WALK_SHA := "f7a3e80dc76374d2096e35ab352212c58eb46e28d83ea474ba521a7c8564472b"

func _init() -> void:
	call_deferred("_run")

var failures := 0

func _assert_cond(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("NULL_RIFT_CHECK FAILED: " + msg)

func _cell_bbox(img: Image, x0: int, y0: int, w: int, h: int) -> Rect2i:
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x0 + x, y0 + y).a > 0.01:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)

func _life(e) -> int:
	return int(e.get_meta("life"))

func _setup(game, facing: int) -> void:
	game.reset_wave()
	game.select_character(Characters.EVA_ID)
	game.feet = Vector2(220.0 if facing > 0 else 720.0, 440.0)
	game.hero.flip_h = facing < 0
	game.eva_sprite.flip_h = facing < 0
	game.refresh()
	for e in game.enemies.duplicate():
		game.enemies.erase(e)
		e.queue_free()
	game.wave_active = true

func _spawn(game, at: Vector2, life: int):
	var e = game.spawn_thug(at, 1, life, false, "right")
	e.set_meta("entered", true)
	return e

func _run() -> void:
	var dt := 1.0 / 60.0

	# 0. E-Va walk sheet untouched.
	_assert_cond(FileAccess.get_sha256("res://EVa/EVa-Walk.png") == WALK_SHA, "EVa-Walk.png SHA256 changed")

	# 1. Sprite sheet metadata.
	var reach: Texture2D = load("res://reactions/Thug-Rift-Reach.png")
	_assert_cond(reach != null, "Thug-Rift-Reach.png missing")
	var rimg := reach.get_image()
	_assert_cond(rimg.get_width() == 384 and rimg.get_height() == 288, "Thug-Rift-Reach.png must be 384x288")
	for r in 2:
		for c in 3:
			var bb := _cell_bbox(rimg, c * 128, r * 144, 128, 144)
			_assert_cond(bb.size.x > 0, "reach frame %d empty" % (r * 3 + c))
			_assert_cond(bb.position.y + bb.size.y == 144, "reach frame %d bottom pivot must be 144" % (r * 3 + c))
	var rift_tex: Texture2D = load("res://EVa/EVa-Rift.png")
	_assert_cond(rift_tex != null and rift_tex.get_width() == 384 and rift_tex.get_height() == 112, "EVa-Rift.png must be 384x112 (3 x 128x112)")
	var sf: SpriteFrames = load("res://EVa/EVa.tres")
	_assert_cond(sf.has_animation(&"null_rift") and sf.get_frame_count(&"null_rift") == 3, "EVa.tres needs 3-frame null_rift animation")
	_assert_cond(sf.has_animation(&"walk") and sf.has_animation(&"combo") and sf.has_animation(&"summon"), "existing E-Va animations preserved")

	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	_assert_cond(game.select_character(Characters.EVA_ID), "select E-Va")
	_assert_cond(bool(Characters.get_by_id(Characters.EVA_ID).get("has_bonk", false)), "E-Va registry has_bonk")
	_assert_cond(game.eva_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "E-Va nearest filter")
	var hud_layer: CanvasLayer = game.get_node_or_null("HUD")
	_assert_cond(hud_layer != null and hud_layer.layer >= 1, "HUD above world effects")
	var ctrl = game.eva_null_rift
	_assert_cond(ctrl._portals_fx.z_index < 0 and ctrl._portals_fx.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "portals below actors, nearest")
	_assert_cond(ctrl.skill.HIT_TIMES == [0.75, 1.20, 1.65, 2.10], "tick times")
	_assert_cond(is_equal_approx(ctrl.skill.DURATION, 3.54) and is_equal_approx(ctrl.skill.SINK, 0.92), "duration 3.54 / sink 0.92")

	# 2. Both facing directions: input edge, hold-repeat, timing, holds, ticks,
	#    mixed HP (1, 2, 3, 4 die on ticks 1..4; 5 and 9 survive), reactions, recovery.
	for facing in [1, -1]:
		_setup(game, facing)
		var xs := [330.0, 410.0, 490.0, 570.0, 650.0, 730.0] if facing > 0 else [630.0, 550.0, 470.0, 390.0, 310.0, 230.0]
		var hps := [1, 2, 3, 4, 5, 9]
		var mobs := []
		for i in 6:
			mobs.append(_spawn(game, Vector2(xs[i], 420.0 + 8.0 * float(i % 3)), hps[i]))
		# Truly off screen: past the right edge of the camera and outside the wave
		# walls, still walking in (entered=false so it is not clamped into the walls).
		var off = _spawn(game, Vector2(1500.0, 440.0), 3)
		off.set_meta("entered", false)
		_assert_cond(game.bonk_ready, "E-Va bonk_ready with on-screen enemies (facing %d)" % facing)
		_assert_cond(game.bonk_charges == 3, "3 charges at start")

		game.fight(dt, false, true)
		_assert_cond(game.is_eva_null_rift_active(), "Null Rift starts on K press (facing %d)" % facing)
		_assert_cond(game.bonk_charges == 2, "one charge per cast")
		_assert_cond(game.eva_sprite.animation == &"null_rift" and game.eva_sprite.offset == Vector2(0, -56), "rift pose uses 128x112 pivot offset")
		_assert_cond(game.eva_sprite.flip_h == (facing < 0), "pose flip matches facing")

		var poses := {}
		var elapsed := dt
		var finished_at := -1.0
		var swallowed_at := {}
		var removed_at := {}
		var tick_seen := {}
		var prev_life := {}
		for e in mobs:
			prev_life[e.get_instance_id()] = _life(e)
		var tick_times := []
		var saw_lean := false
		var saw_flash := false
		var held_pos := {}
		var kills_before: int = game.wave_kills
		var died_standard := false

		for i in range(1, 260):
			game.fight(dt, false, true) # keep holding: must not recast
			elapsed += dt
			if game.is_eva_null_rift_active():
				poses[game.eva_sprite.frame] = true
			elif finished_at < 0.0:
				finished_at = elapsed
			for e in mobs:
				if is_instance_valid(e) and game.enemies.has(e) and e.reaction != null and e.reaction.flash_timer > 0.0:
					saw_flash = true
			for e in mobs:
				var id: int = e.get_instance_id()
				if is_instance_valid(e) and not e.is_queued_for_deletion():
					if _life(e) < int(prev_life[id]) and game.enemies.has(e):
						tick_times.append(elapsed)
						prev_life[id] = _life(e)
					if game.corpses.has(e):
						died_standard = true
				if game._rift_sinking.has(id) and not swallowed_at.has(id):
					swallowed_at[id] = elapsed
				if swallowed_at.has(id) and not removed_at.has(id) and (not is_instance_valid(e) or e.is_queued_for_deletion()):
					removed_at[id] = elapsed
			if i == 15: # t ~ 0.27: before hold
				_assert_cond(not mobs[0].is_rift_held(), "not held before 0.32s")
			if i == 22: # t ~ 0.38
				for e in mobs:
					_assert_cond(e.is_rift_held(), "on-screen enemies held at 0.38s")
					held_pos[e.get_instance_id()] = e.position
				_assert_cond(not off.is_rift_held(), "off-screen enemy not targeted")
			if i == 40: # t ~ 0.68: before first tick
				for k in 6:
					_assert_cond(_life(mobs[k]) == hps[k], "no damage before 0.75s")
			# check shortly after each tick
			for tk in [[46, 1], [73, 2], [100, 3], [127, 4]]:
				if i == tk[0]:
					var n: int = tk[1]
					tick_seen[n] = true
					for k in 6:
						var e = mobs[k]
						var expect: int = maxi(0, hps[k] - n)
						if expect > 0:
							_assert_cond(_life(e) == expect, "facing %d tick %d enemy hp %d expected %d got %d" % [facing, n, hps[k], expect, _life(e)])
							_assert_cond(e.is_rift_held(), "survivor still held after tick %d" % n)
							_assert_cond(e.position.distance_to(held_pos[e.get_instance_id()]) < 0.01, "held enemy stays in place")
							if e.reaction != null and e.reaction.is_leaning():
								saw_lean = true
							if e.reaction != null and e.reaction.flash_timer > 0.0:
								saw_flash = true
						else:
							_assert_cond(not game.enemies.has(e), "enemy with hp %d consumed by tick %d" % [hps[k], n])
							_assert_cond(swallowed_at.has(e.get_instance_id()), "consumed enemy is sinking")
			if i == 140:
				_assert_cond(game.hp == game.MAX_HP, "held enemies / rift deal no damage to players (no friendly fire)")
			if i == 150: # t ~ 2.52: survivors released
				pass
			if i == 156: # t ~ 2.62
				for k in [4, 5]:
					_assert_cond(not mobs[k].is_rift_held(), "survivor released at 2.52s")

		for n in [1, 2, 3, 4]:
			_assert_cond(tick_seen.has(n), "tick %d checked" % n)
		_assert_cond(not died_standard, "consumed enemies never enter the standard death (corpses)")
		_assert_cond(saw_lean, "rift ticks trigger EnemyReaction lean while held")
		_assert_cond(saw_flash, "rift ticks trigger hit flash while held")
		_assert_cond(poses.size() == 3, "all 3 rift poses play, got %s" % str(poses.keys()))
		_assert_cond(finished_at >= 3.50 and finished_at <= 3.60, "cast duration ~3.54s, got %.3f" % finished_at)
		_assert_cond(game.bonk_charges == 2, "holding K does not spend another charge")
		_assert_cond(not game.is_eva_null_rift_active(), "holding K does not recast")
		_assert_cond(game.eva_sprite.animation == &"idle" and game.eva_sprite.offset == Vector2(0, -84), "E-Va returns to idle")
		for k in 4:
			var id: int = mobs[k].get_instance_id()
			_assert_cond(swallowed_at.has(id), "hp %d enemy swallowed" % hps[k])
			if swallowed_at.has(id):
				var st: float = swallowed_at[id]
				var expect_t: float = [0.75, 1.20, 1.65, 2.10][k]
				_assert_cond(absf(st - expect_t) <= dt + 0.001, "hp %d swallowed at tick time %.2f, got %.3f" % [hps[k], expect_t, st])
			_assert_cond(removed_at.has(id), "swallowed enemy removed after sink")
			if swallowed_at.has(id) and removed_at.has(id):
				var d: float = removed_at[id] - swallowed_at[id]
				_assert_cond(d >= 0.90 and d <= 0.97, "sink lasts 0.92s, got %.3f" % d)
		_assert_cond(game.wave_kills - kills_before == 4, "kill credit exactly once per consumed enemy (got %d)" % (game.wave_kills - kills_before))
		_assert_cond(game.enemies.has(mobs[4]) and game.enemies.has(mobs[5]), "survivors remain")
		_assert_cond(_life(mobs[4]) == 1 and _life(mobs[5]) == 5, "survivors keep remaining HP (got %d, %d)" % [_life(mobs[4]), _life(mobs[5])])
		_assert_cond(not mobs[4].is_rift_held() and not mobs[5].is_rift_held(), "survivors not held after cast")
		var sp: Vector2 = mobs[5].position
		for _s in 30:
			game.fight(dt, false, false)
		_assert_cond(mobs[5].position.distance_to(sp) > 2.0, "survivors resume moving")
		_assert_cond(_life(off) == 3, "off-screen enemy untouched")
		print("facing ", facing, " tick events ", tick_times.size(), " finished ", finished_at)

	# 3. Charges: three casts, fourth refused; visible entry targeting.
	_setup(game, 1)
	var dummy = _spawn(game, Vector2(450.0, 440.0), 30)
	for use_i in 3:
		game.fight(dt, false, false)
		game.fight(dt, false, true)
		_assert_cond(game.is_eva_null_rift_active(), "charge %d casts" % (use_i + 1))
		_assert_cond(not game.cast_eva_null_rift(), "no double cast while active")
		for _s in 230:
			game.fight(dt, false, false)
	_assert_cond(game.bonk_charges == 0 and not game.cast_eva_null_rift(), "0 charges prevents cast")
	_assert_cond(_life(dummy) == 18, "3 casts x 4 = 12 damage (30 -> 18), got %d" % _life(dummy))

	# 4. Player hits a held enemy; held enemy killed by a player falls into the portal.
	_setup(game, 1)
	var held_hit = _spawn(game, Vector2(420.0, 440.0), 8)
	var held_kill = _spawn(game, Vector2(520.0, 440.0), 8)
	game.cast_eva_null_rift()
	for _s in 30:
		game.fight(dt, false, false)
	_assert_cond(held_hit.is_rift_held(), "held before player hit")
	var struck: bool = game.apply_reaction_strike(held_hit, "lean", 1, 2, {"attack_id": "nr_player_hit", "duration": 0.25, "lean_level": 1})
	_assert_cond(struck and _life(held_hit) == 6, "players can attack held enemies")
	game.apply_reaction_strike(held_kill, "lean", 1, 20, {"attack_id": "nr_player_kill", "duration": 0.25})
	_assert_cond(not game.enemies.has(held_kill) and game._rift_sinking.has(held_kill.get_instance_id()), "held enemy killed by player is swallowed by the rift")
	_assert_cond(not game.corpses.has(held_kill), "player-killed held enemy skips standard death")
	var sink_spr: Sprite2D = ctrl.get_sink_sprite(held_kill)
	_assert_cond(sink_spr != null and sink_spr.texture == load("res://reactions/Thug-Rift-Reach.png"), "sink uses Thug-Rift-Reach.png")
	_assert_cond(not held_kill.visible, "original enemy sprite hidden during sink (no duplicate body)")
	var frames_seen := {}
	var anchor: Vector2 = held_kill.position
	var last_h := 999
	var monotonic := true
	for _s in 70:
		game.fight(dt, false, false)
		var ss: Sprite2D = ctrl.get_sink_sprite(held_kill)
		if ss != null and ss.visible:
			frames_seen[int(ss.get_meta("reach_frame", -1))] = true
			var vh := int(ss.get_meta("visible_h", 0))
			if vh > last_h:
				monotonic = false
			last_h = vh
			_assert_cond(ss.position.distance_to(anchor.round()) < 0.01, "sink sprite anchored at portal")
			_assert_cond(absf(ss.offset.y + float(vh)) < 0.01, "clip bottom sits on portal centerline")
	_assert_cond(monotonic, "sprite sinks monotonically downward")
	_assert_cond(frames_seen.size() == 6, "all 6 reach frames play, got %s" % str(frames_seen.keys()))
	_assert_cond(not is_instance_valid(held_kill) or held_kill.is_queued_for_deletion(), "sunk enemy removed")
	for _s in 120:
		game.fight(dt, false, false)
	var left_sink: Sprite2D = ctrl.get_sink_sprite(held_kill)
	_assert_cond(left_sink == null or not is_instance_valid(left_sink) or left_sink.is_queued_for_deletion(), "sink sprite removed")
	var hand_nodes := 0
	for n in ctrl._sink_root.get_children():
		if not (n is Sprite2D) or (n as Sprite2D).texture != load("res://reactions/Thug-Rift-Reach.png"):
			hand_nodes += 1
	_assert_cond(hand_nodes == 0, "no separate hand overlay nodes")

	# 5. Boss and miniboss resistance: per-cast damage caps.
	_setup(game, 1)
	var mini = _spawn(game, Vector2(420.0, 430.0), 20)
	mini.set_meta("rank", "miniboss")
	mini.set_meta("max_hp", 20)
	var boss = _spawn(game, Vector2(540.0, 450.0), 40)
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 40)
	game.cast_eva_null_rift()
	for _s in 230:
		game.fight(dt, false, false)
	_assert_cond(_life(mini) == 17, "miniboss cap 15%% of 20 = 3 (expected 17, got %d)" % _life(mini))
	_assert_cond(_life(boss) == 38, "boss cap 5%% of 40 = 2 (expected 38, got %d)" % _life(boss))
	_assert_cond(not mini.is_rift_held() and not boss.is_rift_held(), "boss/miniboss released after cast")

	# 6. Multiplayer: independent co-op controller, charges, overlap with Holy Light, no duplicate death.
	_setup(game, 1)
	var p2_anchor := Node2D.new()
	p2_anchor.position = Vector2(260.0, 460.0)
	game.get_node("Actors").add_child(p2_anchor)
	var p2 = game.create_coop_null_rift(1, p2_anchor, null)
	var mp = _spawn(game, Vector2(450.0, 440.0), 20)
	var mp_low = _spawn(game, Vector2(560.0, 440.0), 1)
	var kills0: int = game.wave_kills
	_assert_cond(game.cast_eva_null_rift(), "P1 rift")
	_assert_cond(game.cast_coop_null_rift(1, p2_anchor.position, -1), "P2 rift simultaneously")
	_assert_cond(p2.get_charges() == 2 and game.bonk_charges == 2, "independent charges")
	for _s in 230:
		game.fight(dt, false, false)
	_assert_cond(_life(mp) == 12, "two simultaneous rifts = 8 damage (20 -> 12), got %d" % _life(mp))
	_assert_cond(not mp.is_rift_held(), "overlap: released after both casts")
	_assert_cond(game.wave_kills - kills0 == 1, "low enemy killed once across simultaneous rifts (got %d)" % (game.wave_kills - kills0))
	_assert_cond(not is_instance_valid(mp_low) or mp_low.is_queued_for_deletion(), "consumed enemy removed")
	_assert_cond(game._rift_sinking.is_empty(), "no lingering sink records")

	# Overlap with Holy Light freeze: freeze release must not free the rift hold early and vice versa.
	_setup(game, 1)
	var hl_anchor := Node2D.new()
	hl_anchor.position = Vector2(260.0, 460.0)
	game.get_node("Actors").add_child(hl_anchor)
	game.create_coop_holy_light(2, hl_anchor, null)
	var both = _spawn(game, Vector2(470.0, 440.0), 20)
	game.cast_eva_null_rift()
	for _s in 30:
		game.fight(dt, false, false)
	_assert_cond(game.cast_coop_holy_light(2, hl_anchor.position, 1), "co-op Holy Light during rift")
	for _s in 125: # t ~ 2.6s rift released at 2.52; holy freeze from ~1.5 to ~3.5
		game.fight(dt, false, false)
	_assert_cond(not both.is_rift_held(), "rift hold released on its own schedule")
	_assert_cond(both.is_frozen(), "holy light freeze unaffected by rift release")
	for _s in 120:
		game.fight(dt, false, false)
	_assert_cond(not both.is_frozen() and not both.is_rift_held(), "enemy fully recovers after overlapping statuses")

	# 7. Wave progression: final enemies consumed by portals clear the wave (no softlock).
	game.reset_wave()
	game.select_character(Characters.EVA_ID)
	game.feet = Vector2(360.0, 440.0)
	game.refresh()
	_assert_cond(game.wave_active, "wave 1 active")
	for _w in 400:
		game.fight(dt, false, false)
		if game.enemies.size() == 4 and game.enemies.all(func(e): return e.get_meta("entered", false)):
			break
	for e in game.enemies.duplicate():
		e.set_meta("life", 2)
	var wave_before: int = game.wave_index
	_assert_cond(game.cast_eva_null_rift(), "cast on wave 1")
	for _s in 240:
		game.fight(dt, false, false)
		game.refresh()
	_assert_cond(game.enemies.is_empty(), "all wave enemies consumed")
	_assert_cond(not game.wave_active or game.wave_index > wave_before, "wave progresses after portal deaths")
	for c in game.corpses:
		_assert_cond(false, "no corpse left from rift deaths")
		break
	print("wave after: active=", game.wave_active, " index=", game.wave_index, " kills=", game.wave_kills)

	# 8. Cancel mid-cast releases holds.
	_setup(game, 1)
	var c_foe = _spawn(game, Vector2(450.0, 440.0), 12)
	game.cast_eva_null_rift()
	for _s in 40:
		game.fight(dt, false, false)
	_assert_cond(c_foe.is_rift_held(), "held before cancel")
	game.select_character(Characters.ENTER2CREDITS_ID)
	_assert_cond(not c_foe.is_rift_held(), "switching characters releases rift hold")

	_assert_cond(FileAccess.get_sha256("res://EVa/EVa-Walk.png") == WALK_SHA, "EVa-Walk.png SHA256 changed (end)")
	if failures > 0:
		print("NULL_RIFT_CHECK FAILED (%d failures)" % failures)
		quit(1)
		return
	print("NULL_RIFT_CHECK PASSED")
	quit(0)
