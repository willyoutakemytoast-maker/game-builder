extends SceneTree
# Headless regression checks for the code-review fixes:
# Zone 2 street bounds, single kill credit, hydrant jet direction, prop hits need facing,
# fusebox shock facing, Sylas boss immunity + last-enemy release, Rosa cancel on respawn.

var failures := 0

func _initialize() -> void:
	# Scripted waves here assume edge entrances; doors have stage_dressing_check.
	preload("res://fx/stage_dressing.gd").doors_on = false
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("review_fixes_check: " + label)


func _step(demo: Node, seconds: float, dt: float = 1.0 / 60.0) -> void:
	for _i in int(ceil(seconds / dt)):
		demo._process(dt)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame

	# 1. Zone 2 bounds use the 2560 px street, not Zone 1's 2186 edge.
	demo.load_zone(2)
	expect(is_equal_approx(demo.wave_bounds().y, 2506.0), "Zone 2 idle wave_bounds right edge is 2506")
	demo.wave_index = 5
	demo.start_wave()
	var drop: Sprite2D = demo.spawn_support_drop(Vector2(2400.0, 440.0), demo.support)
	expect(is_equal_approx(float(drop.get_meta("ground").x), 2400.0), "IRON JAW wave drop stays at x 2400 (got %.1f)" % float(drop.get_meta("ground").x))
	demo.load_zone(1)
	expect(is_equal_approx(demo.wave_bounds().y, 2186.0), "Zone 1 idle wave_bounds right edge stays 2186")

	# 2. hit_enemy never credits the same kill twice.
	demo.reset_wave()
	demo.start_wave()
	var e: Node2D = demo.enemies[0]
	var kills_before: int = demo.wave_kills
	expect(demo.hit_enemy(e, 99), "first lethal hit defeats the enemy")
	expect(not demo.hit_enemy(e, 99), "second hit on a defeated enemy is ignored")
	expect(demo.wave_kills == kills_before + 1 and demo.corpses.count(e) == 1, "one kill credit and one corpse entry")

	# 3. Zone 2 props: hits need facing; hydrant jet pushes only the way it sprays; fusebox shock faces the box.
	demo.load_zone(2)
	var crate: Node2D = demo.zone2_props[1]
	demo.feet = crate.position + Vector2(40.0, 0.0)  # crate is behind a right-facing player
	demo.hero.flip_h = false
	demo._prop_hit_cd = 0.0
	demo._step_zone2_props(0.016, true)
	expect(crate.intact and crate.hp == 2, "swing facing away does not hit a prop behind the player")
	demo.hero.flip_h = true
	demo._prop_hit_cd = 0.0
	demo._step_zone2_props(0.016, true)
	expect(crate.hp == 1, "swing facing the prop hits it")

	demo.start_wave()
	var hydrant: Node2D = demo.zone2_props[2]
	var ahead: Node2D = demo.enemies[0]
	var behind: Node2D = demo.enemies[1]
	ahead.position = hydrant.position + Vector2(90.0, 0.0)
	behind.position = hydrant.position + Vector2(-90.0, 0.0)
	ahead.set_meta("entered", true)
	behind.set_meta("entered", true)
	var behind_life: int = behind.get_meta("life")
	hydrant.take_hit(hydrant.position.x - 40.0)  # jet sprays right
	expect(int(behind.get_meta("life")) == behind_life, "hydrant jet ignores enemies on the dry side")

	var fusebox: Node2D = demo.zone2_props[3]
	var shocked: Node2D = demo.enemies[2]
	shocked.position = fusebox.position + Vector2(-60.0, 0.0)
	fusebox.take_hit(fusebox.position.x + 40.0)
	expect(shocked.is_shocked() and shocked.shock_fx.flip_h, "enemy left of the fuse box is shocked facing right, toward it")

	# 4. Sylas: mini-bosses are never charmed; a lone charmed enemy is released.
	demo.load_zone(2)
	demo.wave_index = 5
	demo.start_wave()
	_step(demo, 0.8)
	var view: Rect2 = demo.bonk_rain_screen_rect()
	for i in demo.enemies.size():
		demo.enemies[i].position = Vector2(view.position.x + 300.0 + i * 70.0, 440.0)
	var eligible: Array = demo.sylas._collect_eligible_enemies()
	var has_boss := false
	for foe in eligible:
		if str(foe.get_meta("rank", "normal")) == "miniboss":
			has_boss = true
	expect(eligible.size() >= 2 and not has_boss, "IRON JAW is not eligible for Sylas's charm (eligible=%d)" % eligible.size())

	demo.load_zone(1)
	demo.start_wave()
	var a: Node2D = demo.enemies[0]
	var b: Node2D = demo.enemies[1]
	demo.sylas.charm.marked = [a, b]
	demo.sylas.charm.remaining = 4.0
	demo.sylas._clock = 2.0
	demo.sylas._charm_triggered = true
	demo.hit_enemy(b, 99)
	demo.sylas._step_skill(0.016)
	expect(not demo.sylas.is_enemy_charmed(a), "last charmed enemy is released when its partner dies")

	# 5. Rosa's summon stops on respawn so summon protection cannot outlive a death.
	demo.reset_wave()
	demo.support.begin_cast()
	expect(demo.support.cast >= 0.0, "Rosa cast running")
	demo.defeat()
	expect(demo.support.cast < 0.0 and not demo.support.rose.visible, "defeat cancels Rosa's summon")

	if failures == 0:
		print("review_fixes_check PASS")
		quit(0)
	else:
		quit(1)
