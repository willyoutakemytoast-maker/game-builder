extends SceneTree
# Ember Shade • Tea Service (support 16): pickup/tuner wiring, coin-apex activation, bombs damage
# enemies on their feet, friendly fire on the player, boss/mini-boss caps, depth-scaled art,
# manual stepping only, and cleanup on defeat.

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("embershade_check: " + label)


func _step(demo: Node, seconds: float, dt: float = 1.0 / 60.0) -> void:
	for _i in int(ceil(seconds / dt)):
		demo._process(dt)


func _cast(demo: Node) -> void:
	demo.set_tuner_support(16)
	demo.hp = demo.MAX_HP
	expect(demo.equipped_support == demo.ember_shade and demo.ember_shade.charges == 1, "tuner 16 equips Ember Shade with one charge")
	expect(demo.get_tuner_support_index() == 16, "tuner reports index 16")
	expect(demo.activate_support(), "activate_support starts the toss")
	var guard := 0
	while not demo.ember_shade.is_active() and guard < 240:
		demo._process(1.0 / 60.0)
		guard += 1
	expect(demo.ember_shade.is_active(), "Tea Service starts at the coin apex")


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	demo.set_process(false)
	var ember = demo.ember_shade
	expect(demo.support_drop_pool.has(ember), "Ember Shade is in the support drop pool")
	expect(not ember.skill.is_processing(), "kit _process disabled after add_child (no double stepping)")

	# 1. Bombs hit enemies standing on the blast, the player too, and enemy contact is blocked.
	demo.reset_wave()
	demo.feet = Vector2(300.0, 447.0)
	demo.refresh()
	demo.start_wave()
	_step(demo, 0.5)
	_cast(demo)
	expect(is_equal_approx(float(ember.skill.figure_scale), demo.depth_scale(438.0)), "Ember art uses the street depth scale (%.3f)" % float(ember.skill.figure_scale))
	var view: Rect2 = demo.bonk_rain_screen_rect()
	var a: Node2D = demo.enemies[0]
	var b: Node2D = demo.enemies[1]
	for e in demo.enemies:
		e.set_meta("entered", true)
		e.set_meta("life", 6)
		e.set_meta("max_life", 6)
	a.position = Vector2(view.position.x + 520.0, 447.0)
	b.position = Vector2(view.position.x + 700.0, 420.0)
	demo.feet = Vector2(view.position.x + 360.0, 490.0)
	demo.refresh()
	# Aim the first three bombs: enemy a, enemy b, the player's feet; the rest far away.
	var targets := [a.global_position, b.global_position, demo.actor.global_position]
	for i in ember.skill.points.size():
		var world: Vector2 = targets[i] if i < targets.size() else Vector2(view.position.x + 900.0, 380.0)
		ember.skill.points[i] = ember.skill.to_local(world)
	var hp_before: int = demo.hp
	var t := 0.0
	var min_hp: int = demo.hp
	while ember.is_active() and t < 12.0:
		a.position = ember.skill.to_global(ember.skill.points[0]) if int(a.get_meta("life", 0)) > 0 else a.position
		demo._process(1.0 / 60.0)
		t += 1.0 / 60.0
		min_hp = mini(min_hp, demo.hp)
		expect(demo.is_support_summon_protected() or not ember.is_active(), "enemy contact blocked while the volley runs")
	expect(not ember.is_active(), "volley finishes (t=%.1f)" % t)
	expect(int(a.get_meta("life", 0)) <= 4, "bomb on enemy feet deals 2 (life %d)" % int(a.get_meta("life", 0)))
	expect(ember._hits_landed >= 2, "at least two enemy hits landed (%d)" % ember._hits_landed)
	expect(ember._friendly_hits == 1 and min_hp == hp_before - 1, "bomb on the player's feet costs exactly 1 HP (hits %d, hp %d -> %d)" % [ember._friendly_hits, hp_before, min_hp])
	expect(ember.charges == 0 and not ember.stored, "the cast spent the charge")

	# 2. Mini-boss cap: all six bombs on IRON JAW deal at most 15% of 18 HP = 2.
	demo.load_zone(2)
	demo.wave_index = 5
	demo.start_wave()
	_step(demo, 0.6)
	var boss: Node2D = null
	for e in demo.enemies:
		if str(e.get_meta("rank", "")) == "miniboss":
			boss = e
	expect(boss != null, "IRON JAW present")
	if boss != null:
		var vb: Rect2 = demo.bonk_rain_screen_rect()
		boss.position = Vector2(vb.position.x + 600.0, 447.0)
		boss.set_meta("entered", true)
		demo.feet = Vector2(vb.position.x + 200.0, 500.0)
		demo.refresh()
		var life_before: int = int(boss.get_meta("life"))
		_cast(demo)
		for i in ember.skill.points.size():
			ember.skill.points[i] = ember.skill.to_local(boss.global_position)
		t = 0.0
		while ember.is_active() and t < 12.0:
			boss.position = ember.skill.to_global(ember.skill.points[0])
			demo._process(1.0 / 60.0)
			t += 1.0 / 60.0
		var dealt := life_before - int(boss.get_meta("life"))
		var cap := maxi(1, floori(float(boss.get_meta("max_hp")) * float(demo.BOSS_BONK_CAPS["miniboss"])))
		expect(dealt >= 1 and dealt <= cap, "mini-boss takes at most its 15%% cap (%d) from a full volley (took %d)" % [cap, dealt])
		expect(ember.skill.street.position.x + ember.skill.position.x >= demo.wave_bounds().x - 0.5, "Zone 2 bomb area stays inside the wave bounds")

	# 3. Defeat mid-volley cancels the cast and its protection.
	demo.load_zone(1)
	demo.start_wave()
	_step(demo, 0.5)
	_cast(demo)
	demo.defeat()
	expect(not ember.is_active() and not demo.is_support_summon_protected(), "defeat cancels the Tea Service")

	if failures == 0:
		print("embershade_check PASS")
		quit(0)
	else:
		quit(1)
