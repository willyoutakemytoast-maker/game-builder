extends SceneTree
# Automated headless verification for Dark Kyubi's LISANDRO LEGION V2 special.

const Characters := preload("res://characters.gd")
const LegionScript := preload("res://Kyubi/legion.gd")
const DT := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", msg)

func _check_lisandro_sheet() -> void:
	var tex: Texture2D = preload("res://Kyubi/Lisandro.png")
	expect(tex != null, "Lisandro.png must load")
	if tex == null:
		return
	var img: Image = tex.get_image()
	expect(img.get_width() == 144 and img.get_height() == 96,
		"Lisandro.png must be 144x96 (3x2 of 48x48), got %dx%d" % [img.get_width(), img.get_height()])
	for r in 2:
		for c in 3:
			var non_empty := 0
			for y in 48:
				for x in 48:
					if img.get_pixel(c * 48 + x, r * 48 + y).a > 0.01:
						non_empty += 1
			expect(non_empty > 100, "Lisandro.png frame %d must have visible pixels (got %d)" % [r * 3 + c, non_empty])

func _check_eva_walk_sha256() -> void:
	var f := FileAccess.open("res://EVa/EVa-Walk.png", FileAccess.READ)
	expect(f != null, "EVa-Walk.png must exist")
	if f == null:
		return
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(f.get_buffer(f.get_length()))
	var digest := ctx.finish().hex_encode()
	expect(digest == "f7a3e80dc76374d2096e35ab352212c58eb46e28d83ea474ba521a7c8564472b",
		"EVa-Walk.png SHA256 must remain intact, got %s" % digest)

func _prep_arena(game, player_pos: Vector2, facing: int = 1) -> void:
	game.reset_wave()
	game.wave_active = true
	game.wave_index = 0
	game.feet = player_pos
	game.hero.flip_h = facing < 0
	game.kyubi_sprite.flip_h = facing < 0
	game.refresh()

func _run() -> void:
	_check_lisandro_sheet()
	_check_eva_walk_sha256()

	var game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var hud = game.get_node("HUD/Display")
	var k = game.kyubi_sprite
	var leg = game.kyubi_legion

	expect(game.select_character(Characters.DARK_KYUBI_ID), "Must select Dark Kyubi")
	expect(game.get_character_info().get("has_bonk", false) == true, "Dark Kyubi must have has_bonk=true")
	expect(hud.slot_text == "3/3", "Kyubi starts with 3/3 special charges")

	# 1. Both facing directions: portal opens & closes, clipped emergence, 9 mascots (3 per enemy),
	#    exact detonation timing (2.87s, +0.20s stagger), each explodes once, knockback & survivor recovery.
	for facing in [1, -1]:
		_prep_arena(game, Vector2(500, 440), facing)
		var e0 = game.spawn_thug(Vector2(500 + facing * 135, 430), 0, 3, false, "right")
		var e1 = game.spawn_thug(Vector2(500 + facing * 285, 455), 1, 6, true, "right")
		var e2 = game.spawn_thug(Vector2(500 + facing * 435, 430), 2, 3, false, "right")

		var blast_times: Array[float] = []
		var blast_groups: Array[int] = []
		var on_blast := func(_c: Vector2, _r: float, _d: int, _f: int, m: Dictionary) -> void:
			blast_times.append(leg.skill.t)
			blast_groups.append(int(m.get("group", -1)))
		leg.blast_triggered.connect(on_blast)

		var cast_ok: bool = game.cast_kyubi_legion(facing)
		expect(cast_ok, "Facing %d: cast_kyubi_legion must succeed" % facing)
		expect(game.bonk_charges == 2 and hud.slot_text == "2/3", "Facing %d: cast must consume 1 charge" % facing)
		expect(leg.skill.troops.size() == 9, "Facing %d: 3 enemies must summon 9 Lisandros, got %d" % [facing, leg.skill.troops.size()])
		expect(not game.cast_kyubi_legion(facing), "Facing %d: cannot re-cast while active" % facing)

		# Verify portal starts in front of Kyubi in facing direction
		for m in leg.skill.troops:
			var dx: float = Vector2(m.start).x - game.feet.x
			expect(dx * float(facing) > 0.0, "Facing %d: portal emergence start must be in front of Kyubi" % facing)

		var saw_portal_open := false
		var saw_portal_closed := false
		var saw_emerge_clip := false
		var saw_running := false
		var saw_jumping := false
		var saw_panic := false
		var saw_puff := false
		var saw_pointing := false
		var saw_launch := false
		var start_hp: int = game.hp

		for step_i in 320:
			game.fight(DT, false)
			if leg.is_active():
				var t_now: float = leg.skill.t
				if t_now >= 0.30 and t_now <= 1.35 and leg.skill.portal_size() > 0.85:
					saw_portal_open = true
				if t_now >= 1.90 and leg.skill.portal_size() <= 0.001:
					saw_portal_closed = true
				if t_now >= 0.50 and t_now <= 3.00 and k.animation == &"combo" and k.frame == 1:
					saw_pointing = true
				for spr in leg.get_mascot_sprites():
					if spr.visible:
						expect(spr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Mascot sprites must use nearest filtering")
						var ph := str(spr.get_meta("phase", ""))
						if ph == "emerge":
							var vh := int(spr.get_meta("visible_h", 0))
							if vh > 0 and vh < 43:
								saw_emerge_clip = true
						elif ph == "run":
							saw_running = true
						elif ph == "jump":
							saw_jumping = true
						elif ph == "latched" and int(spr.get_meta("frame", -1)) == 5:
							saw_puff = true
				if is_instance_valid(e1) and e1.is_legion_grabbed() and e1.texture == e1.PANIC_SHEET and (e1.frame == 1 or e1.frame == 2):
					saw_panic = true
				if t_now < 2.85:
					expect(blast_times.is_empty(), "Facing %d: no early explosions before 2.87s (got at %.3f)" % [facing, t_now])
			if is_instance_valid(e1) and e1.reaction != null and e1.reaction.is_airborne():
				saw_launch = true

		leg.blast_triggered.disconnect(on_blast)

		expect(saw_portal_open and saw_portal_closed, "Facing %d: portal must open then close (open=%s closed=%s)" % [facing, str(saw_portal_open), str(saw_portal_closed)])
		expect(saw_emerge_clip, "Facing %d: mascots must emerge clipped through portal" % facing)
		expect(saw_running and saw_jumping and saw_puff, "Facing %d: mascots must run, jump, and puff up (run=%s jump=%s puff=%s)" % [facing, str(saw_running), str(saw_jumping), str(saw_puff)])
		expect(saw_pointing, "Facing %d: Kyubi must hold pointing pose during cast" % facing)
		expect(saw_panic, "Facing %d: attached enemies must play panic reaction sprites" % facing)
		expect(saw_launch, "Facing %d: blast must trigger EnemyReaction airborne launch" % facing)
		expect(game.hp == start_hp, "Facing %d: no friendly fire or damage from panicked enemies" % facing)
		expect(blast_times.size() == 9, "Facing %d: each of 9 Lisandros must explode once, got %d" % [facing, blast_times.size()])
		if blast_times.size() == 9:
			expect(absf(blast_times[0] - 2.87) <= 0.03, "Facing %d: first blast at ~2.87s, got %.3f" % [facing, blast_times[0]])
			expect(absf(blast_times[3] - 3.07) <= 0.03, "Facing %d: group 1 blast at ~3.07s (+0.20s), got %.3f" % [facing, blast_times[3]])
			expect(absf(blast_times[6] - 3.27) <= 0.03, "Facing %d: group 2 blast at ~3.27s (+0.40s), got %.3f" % [facing, blast_times[6]])
		expect(not leg.is_active(), "Facing %d: cast must finish cleanly" % facing)
		expect(not game.enemies.has(e0) and not game.enemies.has(e2), "Facing %d: 3-HP enemies must be defeated" % facing)
		expect(game.enemies.has(e1) and int(e1.get_meta("life")) == 3, "Facing %d: 6-HP enemy must survive with 3 HP, got %s" % [facing, str(e1.get_meta("life") if is_instance_valid(e1) else -1)])
		# Step survivor through landing & recovery to confirm normal combat resumes
		for _r in 120:
			game.fight(DT, false)
		expect(is_instance_valid(e1) and not e1.is_legion_grabbed() and not e1.reaction.is_active(), "Facing %d: surviving enemy must recover completely" % facing)

	# 2. Allocation counts: 1 enemy -> 3 Lisandros; 4 enemies -> 9 Lisandros (3, 2, 2, 2).
	_prep_arena(game, Vector2(360, 440), 1)
	game.spawn_thug(Vector2(560, 440), 0, 10, false, "right")
	expect(game.cast_kyubi_legion(1), "1-enemy cast must succeed")
	expect(leg.skill.troops.size() == 3, "1 enemy must summon max 3 Lisandros, got %d" % leg.skill.troops.size())
	leg.cancel(true, 3)

	_prep_arena(game, Vector2(300, 440), 1)
	for i in 4:
		game.spawn_thug(Vector2(450 + i * 95, 440), i, 10, false, "right")
	expect(game.cast_kyubi_legion(1), "4-enemy cast must succeed")
	expect(leg.skill.troops.size() == 9, "4 enemies must summon 9 Lisandros total, got %d" % leg.skill.troops.size())
	var counts := [0, 0, 0, 0]
	for m in leg.skill.troops:
		counts[int(m.group)] += 1
	expect(counts == [3, 2, 2, 2], "4-enemy distribution must be [3, 2, 2, 2], got %s" % str(counts))
	leg.cancel(true, 3)

	# 3. Attachment follows enemy movement + attached enemy cannot attack.
	_prep_arena(game, Vector2(400, 440), 1)
	var mover = game.spawn_thug(Vector2(520, 440), 0, 10, false, "right")
	expect(game.cast_kyubi_legion(1), "Mover cast must succeed")
	for _i in 150:
		game.fight(DT, false)
	expect(mover.is_legion_grabbed(), "Mover must be grabbed by t=2.5s")
	var shifted: Vector2 = mover.position + Vector2(35, -12)
	mover.position = shifted
	game.fight(DT, false)
	var latched_followed := true
	for m in leg.skill.troops:
		if bool(m.latched):
			var expected_p: Vector2 = shifted + Vector2(m.offset) * absf(mover.scale.y)
			if Vector2(m.p).distance_to(expected_p) > 2.5:
				latched_followed = false
	expect(latched_followed, "Attached Lisandros must follow enemy body coordinates when enemy moves")
	leg.cancel(true, 3)

	# 4. Overlapping splash damage within 76px radius.
	_prep_arena(game, Vector2(220, 440), 1)
	var s0 = game.spawn_thug(Vector2(440, 440), 0, 20, false, "right")
	var s1 = game.spawn_thug(Vector2(490, 440), 1, 20, false, "right") # 50px away (<= 76px!)
	var s2 = game.spawn_thug(Vector2(790, 440), 2, 20, false, "right") # 300px away (> 76px)
	expect(game.cast_kyubi_legion(1), "Splash test cast must succeed")
	for _i in 280:
		game.fight(DT, false)
	expect(int(s0.get_meta("life")) == 14, "s0 must take 3 direct + 3 splash = 6 dmg (life=14), got %d" % int(s0.get_meta("life")))
	expect(int(s1.get_meta("life")) == 14, "s1 must take 3 direct + 3 splash = 6 dmg (life=14), got %d" % int(s1.get_meta("life")))
	expect(int(s2.get_meta("life")) == 17, "s2 must take 3 direct + 0 splash = 3 dmg (life=17), got %d" % int(s2.get_meta("life")))

	# 5. Enemy dying before detonation: no orphans, no broken refs, no duplicate kill rewards, wave progression works.
	game.reset_wave()
	game.feet = Vector2(360, 440)
	game.wave_active = true
	game.wave_index = 0
	game.refresh()
	var early_dead = game.spawn_thug(Vector2(520, 440), 0, 3, false, "right")
	var survivor = game.spawn_thug(Vector2(680, 440), 1, 3, false, "right")
	var kills_before: int = game.wave_kills
	expect(game.cast_kyubi_legion(1), "Early-death test cast must succeed")
	for _i in 90:
		game.fight(DT, false)
	# Kill early_dead before any Lisandro detonates (e.g. killed by teammate)
	expect(game.hit_enemy(early_dead, 10), "Early kill must defeat enemy")
	expect(game.wave_kills == kills_before + 1, "Early kill must award kill credit once")
	for _i in 240:
		game.fight(DT, false)
	game.refresh()
	expect(game.wave_kills == kills_before + 2, "Total kill credit must be exactly 2 (no duplicate credit), got %d" % (game.wave_kills - kills_before))
	expect(game.enemies.is_empty() and not game.wave_active and game.wave_index == 1, "Wave must progress cleanly after final enemy dies")
	for spr in leg.get_mascot_sprites():
		expect(not spr.visible, "No orphaned visible mascot sprites after cast ends")

	# 6. Boss and miniboss resistance (BOSS_BONK_CAPS: boss=5%, miniboss=15%).
	_prep_arena(game, Vector2(240, 440), 1)
	var boss = game.spawn_thug(Vector2(480, 440), 0, 20, true, "right")
	boss.set_meta("rank", "boss")
	boss.set_meta("max_hp", 20)
	var miniboss = game.spawn_thug(Vector2(720, 440), 1, 14, true, "right")
	miniboss.set_meta("rank", "miniboss")
	miniboss.set_meta("max_hp", 14)
	var boss_launched := false
	expect(game.cast_kyubi_legion(1), "Boss/miniboss cast must succeed")
	for _i in 260:
		game.fight(DT, false)
		if is_instance_valid(boss) and boss.reaction != null and boss.reaction.is_airborne():
			boss_launched = true
	var boss_dmg := 20 - int(boss.get_meta("life"))
	var mini_dmg := 14 - int(miniboss.get_meta("life"))
	expect(boss_dmg == 1, "Boss damage must be capped at 5%% of 20 HP = 1, got %d" % boss_dmg)
	expect(mini_dmg == 2, "Miniboss damage must be capped at 15%% of 14 HP = 2, got %d" % mini_dmg)
	expect(not boss_launched, "Boss must resist airborne launch")

	# 7. Input hold-repeat prevention & 3-charge exhaustion.
	_prep_arena(game, Vector2(360, 440), 1)
	game.spawn_thug(Vector2(560, 440), 0, 40, false, "right")
	expect(game.bonk_charges == 3, "Fresh wave starts with 3 charges")
	# Hold special_press=true across the entire cast + beyond: must consume only 1 charge!
	for _i in 260:
		game.fight(DT, false, true)
	expect(game.bonk_charges == 2, "Holding special button must not auto-repeat cast (charges=%d)" % game.bonk_charges)
	# Release, then press twice more to exhaust all 3 charges
	game.fight(DT, false, false)
	for expected_left in [1, 0]:
		game.fight(DT, false, true)
		expect(game.bonk_charges == expected_left, "Fresh press must consume charge -> %d, got %d" % [expected_left, game.bonk_charges])
		for _i in 260:
			game.fight(DT, false, false)
	game.fight(DT, false, true)
	expect(game.bonk_charges == 0 and not leg.is_active(), "0 charges must prevent activation")

	# 8. Multiplayer: independent special charges, simultaneous casts (Kyubi P1 + Kyubi P2 + Bowman Holy Light),
	#    no friendly fire, no duplicate kill rewards.
	_prep_arena(game, Vector2(260, 440), 1)
	var mp_e0 = game.spawn_thug(Vector2(500, 440), 0, 20, false, "right")
	var mp_e1 = game.spawn_thug(Vector2(680, 440), 1, 20, false, "right")
	var p2_anchor := Node2D.new()
	p2_anchor.position = Vector2(400, 460)
	game.add_child(p2_anchor)
	var p2_leg = game.create_coop_kyubi_legion(2, p2_anchor)
	var p3_anchor := Node2D.new()
	p3_anchor.position = Vector2(360, 420)
	game.add_child(p3_anchor)
	var p3_holy = game.create_coop_holy_light(3, p3_anchor)
	expect(p2_leg.get_charges() == 3 and game.bonk_charges == 3, "Independent multiplayer charges start at 3")
	expect(game.cast_kyubi_legion(1), "P1 Kyubi cast succeeds")
	expect(game.cast_coop_kyubi_legion(2, p2_anchor.position, 1), "P2 simultaneous Kyubi cast succeeds")
	expect(game.cast_coop_holy_light(3, p3_anchor.position, 1), "P3 simultaneous Bowman Holy Light succeeds")
	expect(game.bonk_charges == 2 and p2_leg.get_charges() == 2 and p3_holy.get_charges() == 2, "Each player consumes only their own charge")
	for _i in 280:
		game.fight(DT, false)
	expect(int(mp_e0.get_meta("life")) < 14 and int(mp_e1.get_meta("life")) < 14,
		"Simultaneous multiplayer specials must combine damage cleanly (lives=%d,%d)" % [int(mp_e0.get_meta("life")), int(mp_e1.get_meta("life"))])
	p2_leg.cleanup()
	p2_leg.queue_free()
	p2_anchor.queue_free()
	p3_holy.cleanup()
	p3_holy.queue_free()
	p3_anchor.queue_free()

	if failures > 0:
		printerr("LISANDRO LEGION CHECK FAILED with %d failure(s)" % failures)
		quit(1)
		return
	print("LISANDRO LEGION CHECK PASSED (Lisandro.png 144x96 3x2 nearest, EVa-Walk SHA256 intact, both facings, portal open/close & clipped emergence, 1/3/4-enemy allocations up to 9 max 3/enemy, attachment follows movement & panic lock, early-death cleanup & wave progression, 2.87s/+0.20s staggered bursts & 76px splash, EnemyReaction launch/recovery, boss/miniboss caps, no hold-repeat, multiplayer simultaneous casts)")
	quit(0)
