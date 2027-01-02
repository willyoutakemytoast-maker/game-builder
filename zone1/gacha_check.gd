extends SceneTree
# Support gacha: tiers cover all 16 supports, drop odds match the table, Epic
# pity at 10, Legendary pity at 40, mini-boss drops are Epic+, crates and KOs use it.

var failures := 0
const Gacha := preload("res://support_gacha.gd")


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("gacha_check: " + label)


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)
	var keys: Array = []
	for who in demo.support_drop_pool:
		var k: String = demo.support_key(who)
		expect(not k.is_empty() and Gacha.TIERS.has(k), "support %s has a rarity" % k)
		keys.append(k)
	expect(keys.size() == 18, "18 supports in the gacha, Tyrak included (%d)" % keys.size())
	expect(demo.support_key(demo.support) == "rosa" and demo.support_rarity(demo.mango) == Gacha.LEGENDARY, "keys and tiers line up")

	# Odds without pity (reset pity every roll).
	var g = Gacha.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var counts := [0, 0, 0, 0]
	var n := 40000
	for i in n:
		g.since_epic = 0
		g.since_legend = 0
		g.roll(rng, keys)
		counts[int(g.history[-1][1])] += 1
	for r in 4:
		var got := float(counts[r]) / float(n)
		expect(absf(got - float(Gacha.RATES[r])) < 0.012, "%s rate %.3f near %.2f" % [Gacha.NAMES[r], got, Gacha.RATES[r]])
	print("base odds: ", counts)

	# Pity over a long run.
	g.reset()
	var worst_epic := 0
	var worst_legend := 0
	var run_e := 0
	var run_l := 0
	var legends := 0
	for i in 20000:
		g.roll(rng, keys)
		var r: int = int(g.history[-1][1])
		run_e = 0 if r >= Gacha.EPIC else run_e + 1
		run_l = 0 if r == Gacha.LEGENDARY else run_l + 1
		legends += 1 if r == Gacha.LEGENDARY else 0
		worst_epic = maxi(worst_epic, run_e)
		worst_legend = maxi(worst_legend, run_l)
	expect(worst_epic <= Gacha.EPIC_PITY - 1, "never 10 drops in a row without Epic+ (worst %d)" % worst_epic)
	expect(worst_legend <= Gacha.LEGEND_PITY - 1, "never 40 drops without a Legendary (worst %d)" % worst_legend)
	print("with pity over 20000: legendary %.3f, longest gaps epic %d legendary %d" % [float(legends) / 20000.0, worst_epic, worst_legend])

	# Minimum rarity.
	g.reset()
	for i in 200:
		g.roll(rng, keys, Gacha.EPIC)
		expect(int(g.history[-1][1]) >= Gacha.EPIC, "min rarity respected")
	# Pool without a tier still works.
	var only_common := ["sylas", "jes"]
	g.reset()
	for i in 50:
		var k: String = g.roll(rng, only_common, Gacha.LEGENDARY)
		expect(k in only_common, "falls back to what's in the pool")

	# In game: mini-boss KO always drops Epic+.
	demo.load_zone(2)
	for i in 20:
		demo.reset_wave()
		demo.clear_support_drops()
		var boss: Sprite2D = demo.spawn_thug(Vector2(600, 447), 1, 18, true, "right", "heavy", "miniboss")
		demo.hit_enemy(boss, 99)
		expect(demo.support_drops.size() == 1, "mini-boss always drops a support")
		if demo.support_drops.size() == 1:
			expect(int(demo.support_drops[0].get_meta("rarity")) >= Gacha.EPIC, "mini-boss drop is Epic+")
	# Rarity stays internal: no glow on the pickup, no banner when it's picked up.
	demo.clear_support_drops()
	var d: Sprite2D = demo.spawn_support_drop(Vector2(600, 447), demo.mango)
	var glows := 0
	for c in d.get_children():
		if c is Polygon2D:
			glows += 1
	expect(glows == 0, "pickups don't show their rarity")
	demo.collect_support_drop(d)
	expect(not ("gacha_toast" in demo), "no rarity banner on pickup")

	if failures == 0:
		print("PASS gacha_check")
	else:
		print("FAIL gacha_check: %d" % failures)
	quit(1 if failures > 0 else 0)
