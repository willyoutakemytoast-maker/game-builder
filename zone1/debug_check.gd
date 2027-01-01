extends SceneTree
# F2 debug panel: every tool lives there and works for every hero; the old
# scattered hotkeys (F1, Tab, F3-F11, F12, 1-7) no longer do anything.

var failures := 0
var game: Node
var hud: Node


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("debug_check: " + label)
		print("FAIL: " + label)


func _key(node: Node, k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	node._input(e)


func _clear() -> void:
	for e in game.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	game.enemies.clear()
	game.corpses.clear()


func _foe(at: Vector2) -> Sprite2D:
	var e: Sprite2D = game.spawn_thug(at, 1, 40, false, "right", "standard")
	e.position = at
	game.apply_depth_scale(e, at.y)
	e.set_meta("entered", true)
	return e


# Damage the current hero's first combo hit does to a thug just in front.
func _first_hit_damage(hero: String) -> int:
	_clear()
	game.select_character(hero)
	game.feet = Vector2(900.0, 447.0)
	game.hero.flip_h = false
	game.refresh()
	var e := _foe(Vector2(900.0 + 50.0, 447.0))
	if hero == "bowman":
		game.bowman_fire(1)
		for i in 40:
			game.step_daggers(1.0 / 60.0)
	else:
		match hero:
			"enter2credits": game.silver_hit(0)
			"mags_noctis": game.mags_hit(1)
			"comet_eclipse": game.comet_hit(1)
			"e_va": game.eva_hit(1)
			"dark_kyubi": game.kyubi_strike(1, game.kyubi_sprite.HEIGHT_PX * 0.5)
	return 40 - int(e.get_meta("life"))


func _run() -> void:
	game = load("res://demo.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	hud = game.get_node("HUD/Display")
	game.load_zone(1)

	# F2 opens and closes the panel; it has every tool.
	_key(hud, KEY_F2)
	expect(hud.tuning, "F2 opens the debug panel")
	for r in ["attack", "special", "enemy", "toughness", "support", "hero", "zone", "give", "clear", "refill", "god"]:
		expect(hud.ROWS.has(r), "panel has the %s row" % r)
	_key(hud, KEY_F2)
	expect(not hud.tuning, "F2 closes it")

	# Attack bonus works for every hero's combo.
	for hero in ["enter2credits", "mags_noctis", "comet_eclipse", "bowman", "e_va", "dark_kyubi"]:
		game.attack_bonus = 0
		var base := _first_hit_damage(hero)
		game.attack_bonus = 2
		var boosted := _first_hit_damage(hero)
		expect(base > 0 and boosted == base + 2, "%s: attack bonus +2 adds 2 per hit (%d -> %d)" % [hero, base, boosted])
	game.attack_bonus = 0

	# Special bonus adds to the hero's special, not to the combo.
	game.select_character("enter2credits")
	_clear()
	game.feet = Vector2(900.0, 447.0)
	game.hero.flip_h = false
	game.refresh()
	var s1 := _foe(Vector2(940.0, 447.0))
	game.bonk_burst(60.0, 2400.0)
	var bonk_base: int = 40 - int(s1.get_meta("life"))
	game.special_bonus = 3
	_clear()
	var s2 := _foe(Vector2(940.0, 447.0))
	game.bonk_burst(60.0, 2400.0)
	expect(40 - int(s2.get_meta("life")) == bonk_base + 3, "special bonus +3 adds to BONK (%d -> %d)" % [bonk_base, 40 - int(s2.get_meta("life"))])
	game.special_bonus = 0
	_clear()
	game._special_strike += 1
	var s3 := _foe(Vector2(940.0, 447.0))
	game.special_bonus = 2
	game.hit_enemy(s3, 1)
	game._special_strike -= 1
	game.special_bonus = 0
	expect(int(s3.get_meta("life")) == 37, "any hero's special hit gets the special bonus")
	expect(game.hero_special_name() == "BONK", "the row names the current hero's special")
	game.select_character("dark_kyubi")
	expect(game.hero_special_name() == "LISANDRO LEGION", "and follows the hero (Kyubi: Lisandro Legion)")

	# Tools.
	hud.tuning = true
	hud.row = hud.ROWS.find("hero")
	_key(hud, KEY_RIGHT)
	expect(game.character_id != "dark_kyubi", "HERO row: Left/Right switches hero (%s)" % game.character_id)
	_key(hud, KEY_ENTER)
	expect(hud.selecting_character, "HERO row: Enter opens the full picker")
	_key(hud, KEY_ESCAPE)
	hud.tuning = true
	hud.row = hud.ROWS.find("give")
	for i in game.support_roster().size():
		hud.give_pick = i
		_key(hud, KEY_ENTER)
		var who = game.support_roster()[i]
		expect(game.equipped_support == who and game.support_charge_count(who) >= 1, "GIVE SUPPORT: %s" % game.support_name(who))
	_key(hud, KEY_ENTER)
	expect(game.support_charge_count(game.support_roster()[-1]) == 2, "GIVE SUPPORT again adds a charge")   # last on the list (Tyrak since 0.53)
	_clear()
	for i in 3:
		_foe(Vector2(700.0 + i * 60.0, 447.0))
	hud.row = hud.ROWS.find("clear")
	_key(hud, KEY_ENTER)
	expect(game.enemies.is_empty(), "CLEAR WAVE defeats every enemy")
	game.hp = 2
	game.bonk_charges = 0
	hud.row = hud.ROWS.find("refill")
	_key(hud, KEY_ENTER)
	expect(game.hp == game.MAX_HP and game.bonk_charges == game.MAX_BONKS, "REFILL tops up HP and specials")
	hud.row = hud.ROWS.find("god")
	_key(hud, KEY_ENTER)
	expect(game.god_mode, "GOD MODE toggles on")
	game.hp = 1
	game.boss_hit_player(5, 0.0, "hammer")
	expect(game.hp == 1, "god mode: hits do no damage")
	_key(hud, KEY_ENTER)
	expect(not game.god_mode, "and off")
	hud.row = hud.ROWS.find("zone")
	hud.zone_pick = 1
	_key(hud, KEY_RIGHT)
	_key(hud, KEY_RIGHT)
	_key(hud, KEY_ENTER)
	expect(game.current_zone == 3, "GO TO ZONE jumps zones (%d)" % game.current_zone)
	hud.tuning = true
	_key(hud, KEY_BACKSPACE)
	expect(game.attack_bonus == 0 and game.special_bonus == 0 and game.enemy_hp_bonus == 0, "Backspace resets the balance")
	hud.tuning = false

	# The old scattered hotkeys do nothing now.
	var zone_before: int = game.current_zone
	var hero_before: String = game.character_id
	game.clear_support_charges(game.equipped_support)
	var sup_before = game.equipped_support
	for k in [KEY_F1, KEY_TAB, KEY_F3, KEY_F8, KEY_F11, KEY_F12, KEY_1, KEY_4, KEY_7]:
		_key(game, k)
		_key(hud, k)
	expect(game.current_zone == zone_before and game.character_id == hero_before and not hud.selecting_character, "F1 / Tab / F12 no longer switch hero or zone")
	expect(game.equipped_support == sup_before, "F3-F11 / 1-7 no longer hand out supports")

	print("DEBUG_CHECK_OK" if failures == 0 else "DEBUG_CHECK_FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
