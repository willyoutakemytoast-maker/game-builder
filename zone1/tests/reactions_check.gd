extends SceneTree
# Comprehensive headless verification for both integrated enemy damage reaction systems:
#   - Air-Mags (progressive leans, grounded attacker, 85px/104px/0.68s launch, bounce, landed/settled, shadow)
#   - Ground-Comet (lean, kneeling knockdown, strict prone-only single stomp, get-up recovery, KO stay-down)
#   - Both facing directions (+1 and -1), interruption, duplicate-strike prevention, independent multi-enemy states
#   - Co-op Mags -> Comet handoff (miss in flight, miss in bounce, hit once after settled, reject 2nd stomp)
#   - Reusability across non-Thug custom enemy types via EnemyReaction + EnemyReactionProfile
#   - Preservation of F2 enemy toughness bonus
#
# Run: godot --headless --fixed-fps 60 -s reactions_check.gd

const Characters := preload("res://characters.gd")
const ReactionScript := preload("res://reactions/enemy_reaction.gd")
const ReactionProfileScript := preload("res://reactions/enemy_reaction_profile.gd")
const DT := 1.0 / 60.0

var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("REACTIONS_CHECK FAIL: " + msg)
		print("FAIL: ", msg)

func _clear_stage() -> void:
	game.reset_wave()
	game.wave_active = false
	for e in game.enemies.duplicate():
		e.queue_free()
	game.enemies.clear()
	for c in game.corpses.duplicate():
		if is_instance_valid(c):
			c.queue_free()
	game.corpses.clear()

func test_air_mags_both_directions() -> void:
	for side in [1, -1]:
		_clear_stage()
		game.select_character(Characters.MAGS_NOCTIS_ID)
		game.mags_sprite.strike_knockback = [0.0, 0.0, 0.0]
		game.mags_flame_burn = false   # this test covers the plain launch physics
		var lane_y: float = game.lane_y(500.0, 1)
		game.feet = Vector2(500.0, lane_y)
		game.hero.flip_h = side < 0
		game.refresh()

		var foe = game.spawn_thug(Vector2(500.0 + 54.0 * side, lane_y), 1, 8, false, "right")
		foe.set_meta("entered", true)
		var start_pos: Vector2 = foe.position
		var landed_count := [0]
		var settled_count := [0]
		foe.reaction.landed.connect(func(): landed_count[0] += 1)
		foe.reaction.settled.connect(func(): settled_count[0] += 1)

		var lean_frames_seen: Array[int] = []
		var launch_frames_seen: Array[int] = []
		var peak_height := 0.0
		var shadow_planted := true
		var lane_constant := true
		var mags_grounded := true
		var bounce_rejected_stomp := false

		# Trigger full 3-hit Mags combo (buffer 3 taps)
		game.yo_taps = 3
		for i in 150:
			game.fight(DT, i < 55)
			if absf(foe.position.y - start_pos.y) > 0.001:
				lane_constant = false
			if absf(game.feet.y - lane_y) > 0.001 or game.mags_sprite.position.y != 0.0:
				mags_grounded = false
			if foe.reaction.is_leaning():
				expect(foe.flip_h == (side < 0), "air-mags lean faces attacker side=%d" % side)
				expect(foe.offset == Vector2(0, -64), "air-mags lean feet planted offset=-64 side=%d" % side)
				if not lean_frames_seen.has(foe.reaction.lean_level):
					lean_frames_seen.append(foe.reaction.lean_level)
			if foe.reaction.is_airborne():
				peak_height = maxf(peak_height, foe.reaction.height)
				if foe.reaction.shadow == null or not foe.reaction.shadow.visible or foe.reaction.shadow.position != Vector2.ZERO:
					shadow_planted = false
				if not launch_frames_seen.has(foe.reaction.launch_frame):
					launch_frames_seen.append(foe.reaction.launch_frame)
				if landed_count[0] == 1 and settled_count[0] == 0:
					if not foe.reaction.can_accept_stomp():
						bounce_rejected_stomp = true
			if settled_count[0] > 0 and foe.reaction.is_prone():
				break

		expect(lean_frames_seen == [0, 1], "air-mags side=%d progressive leans [0,1], got %s" % [side, str(lean_frames_seen)])
		expect(launch_frames_seen == [0, 1, 2, 3, 4, 5], "air-mags side=%d all 6 launch frames, got %s" % [side, str(launch_frames_seen)])
		expect(peak_height > 84.0, "air-mags side=%d launch peak ~85px, got %.2f" % [side, peak_height])
		expect(absf(foe.position.x - (start_pos.x + side * 104.0)) <= 1.0, "air-mags side=%d travel 104px, got %.1f" % [side, foe.position.x - start_pos.x])
		expect(landed_count[0] == 1 and settled_count[0] == 1, "air-mags side=%d landed=1 settled=1 (got %d/%d)" % [side, landed_count[0], settled_count[0]])
		expect(shadow_planted, "air-mags side=%d shadow stayed on pavement" % side)
		expect(lane_constant, "air-mags side=%d lane Y stayed independent of airborne height" % side)
		expect(mags_grounded, "air-mags side=%d Mags stayed grounded" % side)
		expect(bounce_rejected_stomp, "air-mags side=%d rejected stomp during post-landing bounce" % side)
		expect(foe.reaction.is_prone() and foe.reaction.can_accept_stomp(), "air-mags side=%d surviving target enters prone after settled" % side)
		expect(foe.get_meta("life") == 5, "air-mags side=%d 3 hits dealt 3 total damage (8->5), got %d" % [side, foe.get_meta("life")])

		# Advance through prone get-up recovery and confirm AI resumes
		for _r in 80:
			game.fight(DT, false)
		expect(not foe.reaction.is_active(), "air-mags side=%d surviving enemy recovered to NONE" % side)
		expect(foe.offset == Vector2(0, -50), "air-mags side=%d offset restored to -50 after recovery" % side)

func test_air_mags_interruption_and_ko() -> void:
	# Interruption after hit 1: recovers cleanly and resumes AI
	_clear_stage()
	game.select_character(Characters.MAGS_NOCTIS_ID)
	var lane_y: float = game.lane_y(500.0, 1)
	game.feet = Vector2(500.0, lane_y)
	game.hero.flip_h = false
	game.refresh()
	var foe = game.spawn_thug(Vector2(550.0, lane_y), 1, 6, false, "right")
	game.mags_hit(1)
	expect(foe.reaction.is_leaning() and foe.reaction.lean_level == 0, "interruption test: entered lean 0")
	for _i in 35:
		game.fight(DT, false)
	expect(not foe.reaction.is_active() and foe.get_meta("life") == 5, "interruption test: recovered cleanly from lean")

	# Launch KO: completes arc -> landed -> settled -> stays down -> removed
	_clear_stage()
	game.select_character(Characters.MAGS_NOCTIS_ID)
	game.feet = Vector2(500.0, lane_y)
	game.hero.flip_h = false
	game.refresh()
	var ko_foe = game.spawn_thug(Vector2(550.0, lane_y), 1, 1, false, "right")
	var ko_landed := [0]
	var ko_settled := [0]
	ko_foe.reaction.landed.connect(func(): ko_landed[0] += 1)
	ko_foe.reaction.settled.connect(func(): ko_settled[0] += 1)
	game.mags_hit(3)
	expect(not game.enemies.has(ko_foe) and game.corpses.has(ko_foe), "launch KO moves enemy to corpses immediately")
	expect(ko_foe.reaction.is_airborne() and ko_foe.reaction.is_defeated(), "launch KO still launches through the air")
	for _i in 120:
		game.fight(DT, false)
	expect(ko_landed[0] == 1 and ko_settled[0] == 1, "launch KO emitted landed and settled")
	expect(not game.corpses.has(ko_foe), "launch KO corpse removed after settle + fade")

func test_ground_comet_both_directions_and_rules() -> void:
	for side in [1, -1]:
		_clear_stage()
		game.select_character(Characters.COMET_ECLIPSE_ID)
		var lane_y: float = game.lane_y(600.0, 1)
		game.feet = Vector2(600.0, lane_y)
		game.hero.flip_h = side < 0
		game.refresh()
		var sc: float = game.depth_scale(lane_y)

		var a = game.spawn_thug(Vector2(600.0 + 42.0 * sc * side, lane_y - 10.0), 1, 6, false, "right")
		var b = game.spawn_thug(Vector2(600.0 + 82.0 * sc * side, lane_y + 10.0), 1, 6, false, "right")
		var c = game.spawn_thug(Vector2(600.0 + 230.0 * sc * side, lane_y), 1, 6, false, "right")   # beyond fist tip + body
		for e in [a, b, c]:
			e.set_meta("entered", true)

		var snapshots: Array[int] = []
		var last := -1
		var saw_kneel := false
		var saw_prone := false
		game.yo_taps = 3
		for i in 120:
			game.fight(DT, i < 55)
			var h: int = a.get_meta("life")
			expect(h == b.get_meta("life") and c.get_meta("life") == 6, "comet group side=%d two in-range match & control stays 6 (a%d b%d c%d i%d)" % [side, a.get_meta("life"), b.get_meta("life"), c.get_meta("life"), i])
			if h != last:
				snapshots.append(h)
				last = h
			if a.reaction.ground_pose == 2:
				saw_kneel = true
			if a.reaction.is_prone():
				saw_prone = true

		expect(snapshots == [6, 5, 4, 2], "comet group side=%d HP progression [6,5,4,2], got %s" % [side, str(snapshots)])
		expect(saw_kneel and saw_prone, "comet group side=%d passed through kneeling and flat prone poses" % side)
		for _r in 60:
			game.fight(DT, false)
		expect(not a.reaction.is_active() and not b.reaction.is_active(), "comet group side=%d surviving thugs recovered" % side)

	# Detailed stomp rejection, duplicate stomp, get-up rejection, reset on new knockdown, and KO stay-down
	_clear_stage()
	game.select_character(Characters.COMET_ECLIPSE_ID)
	var ly: float = game.lane_y(600.0, 1)
	game.feet = Vector2(600.0, ly)
	game.hero.flip_h = false
	game.refresh()
	var e = game.spawn_thug(Vector2(645.0, ly), 1, 6, false, "right")

	# Standing enemy rejects stomp
	game.comet_hit(3)
	expect(e.get_meta("life") == 6, "stomp rejected on standing enemy")

	# Knockdown (hit 2) -> during fall pose, stomp rejected
	game.comet_hit(2)
	expect(e.get_meta("life") == 5 and e.reaction.state == ReactionScript.State.FALLING, "hit 2 enters FALLING state")
	game.comet_hit(3)
	expect(e.get_meta("life") == 5, "stomp rejected during fall/kneeling pose")

	# Step 0.17s -> now flat PRONE
	for _s in 11:
		game.fight(DT, false)
	expect(e.reaction.is_prone() and e.reaction.ground_pose == 3, "enemy is flat prone after fall")

	# Standing hit 1 rejected on prone target
	game.comet_hit(1)
	expect(e.get_meta("life") == 5, "standing hit 1 rejected on prone enemy")

	# First stomp connects (-2 HP, salmon flash), second stomp during same knockdown rejected
	game.comet_hit(3)
	expect(e.get_meta("life") == 3 and e.reaction.flash_timer > 0.0, "first stomp connects for 2 dmg with flash")
	game.comet_hit(3)
	expect(e.get_meta("life") == 3, "second stomp during same knockdown rejected")

	# Advance into get-up window (down_timer <= 0.26): stomp rejected even if flag were cleared
	for _s in 40:
		game.fight(DT, false)
	expect(e.reaction.is_recovering(), "enemy entered get-up recovery window")
	e.reaction.stomped_this_knockdown = false
	game.comet_hit(3)
	expect(e.get_meta("life") == 3, "stomp rejected during get-up window")

	# Finish recovery -> new knockdown resets stomp flag -> stomp KO keeps target down through removal
	for _s in 25:
		game.fight(DT, false)
	expect(not e.reaction.is_active(), "enemy recovered cleanly before 2nd knockdown")
	game.comet_hit(2)
	expect(e.get_meta("life") == 2 and not e.reaction.stomped_this_knockdown, "new knockdown resets stomp flag")
	for _s in 11:
		game.fight(DT, false)
	game.comet_hit(3)
	expect(not game.enemies.has(e) and game.corpses.has(e), "stomp KO moves enemy to corpses")
	expect(e.reaction.is_defeated() and e.reaction.ground_pose == 3, "defeated target stays flat prone")
	for _s in 50:
		game.fight(DT, false)
	expect(not game.corpses.has(e), "defeated stomped corpse removed after hold + fade")

func test_duplicate_hit_prevention() -> void:
	_clear_stage()
	game.select_character(Characters.MAGS_NOCTIS_ID)
	var ly: float = game.lane_y(500.0, 1)
	game.feet = Vector2(500.0, ly)
	game.hero.flip_h = false
	game.refresh()
	var e = game.spawn_thug(Vector2(545.0, ly), 1, 6, false, "right")
	game.mags_hit(1, "dup_strike_1")
	game.mags_hit(1, "dup_strike_1")
	expect(e.get_meta("life") == 5, "same attack_id only damages enemy once (hp=%d)" % e.get_meta("life"))

	game.select_character(Characters.COMET_ECLIPSE_ID)
	game.comet_hit(1, "dup_comet_1")
	game.comet_hit(1, "dup_comet_1")
	expect(e.get_meta("life") == 4, "same comet attack_id only damages enemy once (hp=%d)" % e.get_meta("life"))

func test_independent_multi_enemy_states() -> void:
	_clear_stage()
	var ly: float = game.lane_y(500.0, 1)
	game.feet = Vector2(500.0, ly)
	game.refresh()
	var e_air = game.spawn_thug(Vector2(540.0, ly - 15.0), 0, 8, false, "right")
	var e_prone = game.spawn_thug(Vector2(580.0, ly), 1, 8, false, "right")
	var e_lean = game.spawn_thug(Vector2(620.0, ly + 15.0), 2, 8, false, "right")
	var e_free = game.spawn_thug(Vector2(760.0, ly), 1, 8, false, "right")

	e_air.apply_launch(1, false, "multi_launch")
	e_prone.apply_knockdown(1, 0.78, 0.0, false, "multi_kd")
	e_lean.apply_lean(1, 1, 0.34, "multi_lean")
	var free_x0: float = e_free.position.x

	for _i in 10:
		game.fight(DT, false)

	expect(e_air.reaction.is_airborne() and e_air.reaction.height > 20.0, "multi-enemy: A is airborne")
	expect(e_prone.reaction.is_prone() and e_prone.reaction.height == 0.0, "multi-enemy: B stays prone independently")
	expect(e_lean.reaction.is_leaning() and e_lean.reaction.height == 0.0, "multi-enemy: C stays leaning independently")
	expect(not e_free.reaction.is_active() and e_free.position.x < free_x0, "multi-enemy: D walks freely while others react")

func test_coop_mags_to_comet_handoff() -> void:
	for side in [1, -1]:
		_clear_stage()
		var ly: float = game.lane_y(600.0, 1)
		game.feet = Vector2(600.0, ly)
		game.refresh()
		var p1_mags_pos := Vector2(600.0, ly)
		var foe = game.spawn_thug(Vector2(600.0 + 50.0 * side, ly), 1, 10, false, "right")
		foe.set_meta("entered", true)

		# P1 Mags hits 1 -> 2 -> 3 (launch)
		game.resolve_coop_strike(Characters.MAGS_NOCTIS_ID, 1, p1_mags_pos, side)
		game.resolve_coop_strike(Characters.MAGS_NOCTIS_ID, 2, p1_mags_pos, side)
		game.resolve_coop_strike(Characters.MAGS_NOCTIS_ID, 3, p1_mags_pos, side)
		expect(foe.get_meta("life") == 7 and foe.reaction.is_airborne(), "coop side=%d Mags launched target (hp=7)" % side)

		# Step to mid-flight (~0.35s): P2 Comet tries stomp right next to landing zone -> MUST MISS
		for _i in 20:
			game.fight(DT, false)
		expect(foe.reaction.height > 40.0, "coop side=%d target is mid-flight" % side)
		var p2_comet_pos := Vector2(foe.position.x - 40.0 * side, ly)
		var mid_hits: Array = game.resolve_coop_strike(Characters.COMET_ECLIPSE_ID, 3, p2_comet_pos, side)
		expect(mid_hits.is_empty() and foe.get_meta("life") == 7, "coop side=%d Comet stomp during flight misses" % side)

		# Step until landed (during bounce, before settled): P2 Comet tries stomp -> MUST MISS
		var tried_bounce := false
		for _i in 50:
			game.fight(DT, false)
			if foe.reaction.launch_landed and not foe.reaction.launch_settled:
				p2_comet_pos = Vector2(foe.position.x - 40.0 * side, ly)
				var bounce_hits: Array = game.resolve_coop_strike(Characters.COMET_ECLIPSE_ID, 3, p2_comet_pos, side)
				expect(bounce_hits.is_empty() and foe.get_meta("life") == 7, "coop side=%d Comet stomp during bounce misses" % side)
				tried_bounce = true
				break
		expect(tried_bounce, "coop side=%d tested stomp rejection during bounce" % side)

		# Step until settled -> now PRONE -> P2 Comet stomps -> CONNECTS ONCE!
		for _i in 20:
			game.fight(DT, false)
			if foe.reaction.is_prone():
				break
		expect(foe.reaction.is_prone(), "coop side=%d target settled into prone" % side)
		p2_comet_pos = Vector2(foe.position.x - 40.0 * side, ly)
		var stomp1: Array = game.resolve_coop_strike(Characters.COMET_ECLIPSE_ID, 3, p2_comet_pos, side)
		expect(stomp1.size() == 1 and foe.get_meta("life") == 5, "coop side=%d Comet stomp after settled connects for 2 dmg (hp=%d)" % [side, foe.get_meta("life")])

		# Second stomp during same knockdown -> REJECTED!
		var stomp2: Array = game.resolve_coop_strike(Characters.COMET_ECLIPSE_ID, 3, p2_comet_pos, side)
		expect(stomp2.is_empty() and foe.get_meta("life") == 5, "coop side=%d second Comet stomp rejected" % side)

func test_reusable_custom_enemy_type() -> void:
	# Build a non-Thug custom enemy Sprite2D using EnemyReactionProfile.create_generic (no Thug reaction sheets)
	_clear_stage()
	var ly: float = game.lane_y(600.0, 1)
	game.feet = Vector2(600.0, ly)
	game.refresh()

	var custom := Sprite2D.new()
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color.CORNFLOWER_BLUE)
	custom.texture = ImageTexture.create_from_image(img)
	custom.offset = Vector2(0, -48)
	custom.position = Vector2(650.0, ly)
	custom.set_meta("life", 8)
	custom.set_meta("max_life", 8)
	custom.set_meta("base_life", 8)
	custom.set_meta("tough", false)
	custom.set_meta("entered", true)
	var rx := ReactionScript.new()
	rx.bind(custom, ReactionProfileScript.create_generic(null, Vector2(0, -48)))
	custom.add_child(rx)
	custom.set_meta("reaction_node", rx)
	game.get_node("Actors").add_child(custom)

	# Verify generic template supports lean -> launch -> land -> bounce -> settle -> prone -> stomp -> KO
	var landed_flag := [false]
	var settled_flag := [false]
	rx.landed.connect(func(): landed_flag[0] = true)
	rx.settled.connect(func(): settled_flag[0] = true)

	expect(rx.start_lean(0, 1, 0.34, "custom_1"), "custom enemy accepts lean 0")
	expect(not rx.start_lean(0, 1, 0.34, "custom_1"), "custom enemy blocks duplicate attack_id")
	expect(rx.start_lean(1, 1, 0.34, "custom_2"), "custom enemy accepts deeper lean 1")
	expect(rx.start_launch(1, false, "custom_3"), "custom enemy accepts launch")
	var peak := 0.0
	for _i in 65:
		rx.step(DT)
		peak = maxf(peak, rx.height)
	expect(peak > 84.0 and landed_flag[0] and settled_flag[0], "custom enemy completed 85px launch + landed + settled")
	expect(rx.is_prone() and rx.can_accept_stomp(), "custom enemy settled into stompable prone state")
	expect(rx.start_stomp(1, true, "custom_4"), "custom enemy accepts KO stomp")
	expect(not rx.start_stomp(1, true, "custom_5"), "custom enemy rejects stomp after KO")
	for _i in 50:
		rx.step(DT)
	expect(rx.is_defeated_finished(), "custom enemy finished defeated hold + fade")
	custom.queue_free()

func test_f2_enemy_toughness_preserved() -> void:
	_clear_stage()
	game.select_character(Characters.COMET_ECLIPSE_ID)
	var ly: float = game.lane_y(600.0, 1)
	game.feet = Vector2(600.0, ly)
	game.hero.flip_h = false
	game.refresh()
	game.set_enemy_hp_bonus(2)
	var foe = game.spawn_thug(Vector2(645.0, ly), 1, 6, false, "right")
	expect(foe.get_meta("life") == 8, "F2 enemy_hp_bonus=+2 raises 6 HP thug to 8 HP")
	game.comet_hit(1)
	game.comet_hit(2)
	for _s in 12:
		game.fight(DT, false)
	game.comet_hit(3)
	expect(foe.get_meta("life") == 4, "toughness +2 thug goes 8 -> 7 -> 6 -> 4 across Comet combo (got %d)" % foe.get_meta("life"))
	game.set_enemy_hp_bonus(0)

func run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)

	test_air_mags_both_directions()
	test_air_mags_interruption_and_ko()
	test_ground_comet_both_directions_and_rules()
	test_duplicate_hit_prevention()
	test_independent_multi_enemy_states()
	test_coop_mags_to_comet_handoff()
	test_reusable_custom_enemy_type()
	test_f2_enemy_toughness_preserved()

	print("REACTIONS_CHECK_OK" if failures == 0 else "REACTIONS_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
