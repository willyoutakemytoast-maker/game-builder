extends SceneTree
# Level 1 breakables: every kind loads its kit art, breaks in the right number
# of hits, plays its 12-frame break once (loopers loop 8-11 while active),
# fades its debris, and gives the right reward or effect in each zone.

var failures := 0
const DT := 1.0 / 60.0
const Prop := preload("res://zone2/prop.gd")
const Gacha := preload("res://support_gacha.gd")


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("breakables_check: " + label)


func _break(demo: Node, kind: String, at: Vector2) -> Node2D:
	var p: Node2D = Prop.new()
	p.setup(kind, at)
	p.broken.connect(demo._on_zone2_prop_broken)
	demo.get_node("Actors").add_child(p)
	demo.zone2_props.append(p)
	var hits := 0
	while p.intact and hits < 5:
		p.take_hit(at.x - 40.0)
		hits += 1
	return p


func _run() -> void:
	var demo: Node = load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.set_process(false)

	# Art and break timing for every kind.
	for kind in Prop.KINDS:
		if Prop.KINDS[kind].has("strip"):
			continue      # Level 3's 4-frame strips: level3_check
		var p: Node2D = Prop.new()
		p.setup(kind, Vector2(500, 420))
		root.add_child(p)
		var spec: Dictionary = Prop.KINDS[kind]
		expect((spec["brk"] as Texture2D).get_size() == Vector2(640, 432), "%s break sheet is 4 x 3 of 160 x 144" % kind)
		var need := int(spec["hp"])
		for i in need - 1:
			p.take_hit(450)
		expect(p.intact == (need > 1) or need == 1, "%s survives until its last hit" % kind)
		p.take_hit(450)
		expect(not p.intact and p.sprite.hframes == 4 and p.sprite.vframes == 3, "%s swaps to its break sheet" % kind)
		var frames := {}
		for i in int(6.0 / DT):
			p.step(DT)
			frames[p.sprite.frame] = true
		expect(frames.size() == 12, "%s shows all 12 break frames (%d)" % [kind, frames.size()])
		expect(p.done(), "%s debris fades away" % kind)
		p.queue_free()
	# loopers keep 8-11 going while active
	var h: Node2D = Prop.new()
	h.setup("hydrant", Vector2(500, 420))
	root.add_child(h)
	h.take_hit(450)
	for i in int(1.2 / DT):
		h.step(DT)
	expect(h.sprite.frame >= 8 and h.sprite.modulate.a > 0.9, "hydrant water still looping at 1.2 s (frame %d)" % h.sprite.frame)
	h.queue_free()

	# Placement per zone.
	var want := {1: ["trash_can", "newspaper_box", "crate"], 2: ["barrel", "crate", "hydrant", "fusebox"], 3: ["ice_bucket", "brazier", "gold_urn", "lucky_crate"]}
	for z in want:
		demo.load_zone(z)
		var kinds := {}
		for pr in demo.zone2_props:
			kinds[str(pr.kind)] = true
			if z == 3:
				expect(pr.position.x < 1654.0, "Zone 3 %s is outside the boss arena" % pr.kind)
		for k in want[z]:
			expect(kinds.has(k), "Zone %d has a %s" % [z, k])

	# Rewards.
	demo.load_zone(1)
	demo.hp = 2
	_break(demo, "trash_can", Vector2(470, 400))
	expect(demo.hp == 4, "trash can heals 2")
	demo.hp = demo.MAX_HP
	demo.clear_support_drops()
	_break(demo, "trash_can", Vector2(470, 400))
	expect(demo.support_drops.is_empty(), "trash can at full HP gives nothing extra")
	_break(demo, "crate", Vector2(470, 400))
	expect(demo.support_drops.size() == 1, "crate at full HP gives a support")
	demo.clear_support_drops()
	_break(demo, "newspaper_box", Vector2(1010, 392))
	expect(demo.support_drops.size() == 1, "newspaper box gives a support")
	var nd: Sprite2D = demo.support_drops[0]
	var spot: Vector2 = nd.get_meta("ground")
	expect(absf(spot.x - 1010.0) < 0.5 and spot.y > 392.0 and spot.y - 392.0 <= 12.0, "the support appears right in front of the broken box (%s)" % str(spot))
	expect(float(nd.get_meta("age")) >= demo.SUPPORT_DROP_FALL and absf(nd.position.y - (spot.y - 24.0)) <= 4.0, "it is already down at the box, not falling in from above")
	for i in 15:
		demo.clear_support_drops()
		_break(demo, "lucky_crate", Vector2(1010, 392))
		expect(demo.support_drops.size() == 1 and int(demo.support_drops[0].get_meta("rarity")) >= Gacha.EPIC, "lucky crate gives Epic or better")
	demo.clear_support_drops()

	# Brazier fire burns enemies standing in it, not the player.
	demo.load_zone(3)
	demo.feet = Vector2(880, 400)
	demo.refresh()
	demo.hp = demo.MAX_HP
	var e: Sprite2D = demo.spawn_thug(Vector2(900, 400), 0, 6, true, "left", "heavy")
	e.set_meta("entered", true)
	var far: Sprite2D = demo.spawn_thug(Vector2(1100, 400), 0, 6, true, "left", "heavy")
	far.set_meta("entered", true)
	_break(demo, "brazier", Vector2(880, 396))
	expect(demo.burn_patches.size() == 1, "brazier leaves fire")
	var saw_burn := false
	for i in int(1.6 / DT):
		e.position = Vector2(900, 400)
		far.position = Vector2(1100, 400)
		demo._step_zone2_props(DT, false)
		demo.step_burns(DT)
		saw_burn = saw_burn or demo.is_burning(e)
	expect(int(e.get_meta("life")) == 4, "fire burns an enemy standing in it for 2 (%d)" % int(e.get_meta("life")))
	expect(saw_burn, "the burning enemy plays the burn reaction")
	expect(int(far.get_meta("life")) == 6, "fire doesn't reach far enemies")
	expect(demo.hp == demo.MAX_HP, "fire doesn't hurt the player")
	for i in int(2.0 / DT):
		demo._step_zone2_props(DT, false)
	expect(demo.burn_patches.is_empty(), "fire goes out after 3 s")

	if failures == 0:
		print("PASS breakables_check")
	else:
		print("FAIL breakables_check: %d" % failures)
	quit(1 if failures > 0 else 0)
