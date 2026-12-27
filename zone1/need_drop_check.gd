extends SceneTree
# Support drops follow need: when a support drops, it is Jes 40% of the time
# while the hero has 2 HP or less, and Shyver 40% of the time while they have
# no specials left (both at once: 40% each). Otherwise the usual roll, where
# Jes and Shyver are each one of five commons (about 10%). The 10% chance of a
# drop itself is unchanged, mini-boss drops (Epic or better) ignore need, and
# need-picked drops still count towards pity.

const N := 4000

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("need_drop_check: " + label)
		print("FAIL: " + label)


func share(g, key: String, min_rarity: int = 0) -> float:
	var n := 0
	for i in N:
		if g.support_key(g.gacha_pick(min_rarity)) == key:
			n += 1
	return float(n) / N


func _run() -> void:
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.support_rng.seed = 12345
	expect(is_equal_approx(g.SUPPORT_DROP_CHANCE, 0.10), "a defeated enemy still drops a support 10% of the time")

	g.hp = g.MAX_HP
	g.bonk_charges = g.MAX_BONKS
	var jes0 := share(g, "jes")
	var shy0 := share(g, "shyver")
	expect(jes0 < 0.2 and shy0 < 0.2, "healthy and charged: the usual odds (Jes %.0f%%, Shyver %.0f%%)" % [100 * jes0, 100 * shy0])

	g.hp = 2
	var jes1 := share(g, "jes")
	expect(absf(jes1 - (0.40 + 0.60 * jes0)) < 0.04, "at 2 HP Jes is about 40%% of drops, plus her usual share (%.0f%%)" % (100 * jes1))
	g.hp = 3
	expect(share(g, "jes") < 0.2, "at 3 HP the usual odds again")

	g.hp = g.MAX_HP
	g.bonk_charges = 0
	var shy1 := share(g, "shyver")
	expect(absf(shy1 - (0.40 + 0.60 * shy0)) < 0.04, "with no specials Shyver is about 40%% of drops (%.0f%%)" % (100 * shy1))

	g.hp = 1
	var jes2 := share(g, "jes")
	var shy2 := share(g, "shyver")
	expect(jes2 > 0.38 and shy2 > 0.38, "both at once: about 40%% each (Jes %.0f%%, Shyver %.0f%%)" % [100 * jes2, 100 * shy2])

	expect(share(g, "jes", g.SupportGachaScript.EPIC) == 0.0, "a mini-boss's Epic drop ignores need")

	# Need-picked drops still count towards the Epic pity.
	g.gacha.since_epic = 0
	g.hp = 1
	g.bonk_charges = 0
	for i in 5:
		g.gacha_pick()
	expect(g.gacha.since_epic >= 1, "need-picked drops count towards pity (%d)" % g.gacha.since_epic)

	print("need_drop_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
