extends SceneTree
# Tyrak's Celestial Time Lock: the ring locks enemies at their feet, locked enemies
# hold still, one 6-damage ice hit each at the release, bosses are not frozen but
# take the capped hit, the player's hits during the lock do damage without knockback,
# and cancel lets everything go with no damage.

var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _run(d, s, secs: float) -> void:
	var n := int(secs * 60.0)
	for i in n:
		d.step_support(1.0 / 60.0, false)
		d.fight(1.0 / 60.0, false)

func verify() -> void:
	var d = load("res://demo.tscn").instantiate()
	root.add_child(d)
	await process_frame
	d.wave_index = d.waves.size()
	for e in d.enemies.duplicate():
		if is_instance_valid(e): e.queue_free()
	d.enemies.clear()
	await process_frame
	var ty = d.tyrak
	expect(ty != null and d.support_key(ty) == "tyrak", "Tyrak is registered")
	expect(d.support_rarity(ty) == load("res://support_gacha.gd").EPIC, "Tyrak is Epic")
	expect(ty.art_complete() and d.support_drop_pool.has(ty), "Tyrak is in the random support drops")
	expect(ty.pickup.texture != null and ty.pickup.texture.get_size() == Vector2(384, 48), "Tyrak pickup is Kane's 8 x 48x48 strip")
	expect(ty.portrait_texture != null and ty.portrait_texture.get_size() == Vector2(32, 32), "Tyrak HUD portrait is Kane's 32x32 icon")
	d.set_tuner_support(18)
	expect(d.equipped_support == ty and d.get_tuner_support_index() == 18, "F2 support 18 equips Tyrak")

	var cam_x: float = d.get_node("Camera").position.x
	d.feet = Vector2(cam_x, 440)
	d.refresh()
	var near = d.spawn_thug(Vector2(cam_x + 120, 450), 1, 60, false, "right")
	var far = d.spawn_thug(Vector2(cam_x + 460, 504), 2, 60, false, "right")   # far right, bottom lane
	var boss = d.spawn_thug(Vector2(cam_x + 200, 400), 0, 400, false, "right", "", "miniboss")
	for e in [near, far, boss]:
		e.set_meta("entered", true)
		e.set_meta("max_hp", int(e.get_meta("life")))
	expect(ty.begin_cast(null, 1), "cast starts")
	_run(d, ty, 0.69)
	expect(not near.has_meta("time_lock"), "nothing locks before the snap")
	_run(d, ty, 0.70)   # to ~1.39: ring at full size
	expect(near.has_meta("time_lock") and far.has_meta("time_lock"), "ring locks near and far-corner enemies")
	expect(not boss.has_meta("time_lock") and ty.reached_bosses.has(boss.get_instance_id()), "mini-boss reached but not frozen")
	var p_near: Vector2 = near.position
	var frame_near: int = near.frame
	var life_near: int = int(near.get_meta("life"))
	var life_far: int = int(far.get_meta("life"))
	var life_boss: int = int(boss.get_meta("life"))
	_run(d, ty, 0.8)
	expect(near.position == p_near and near.frame == frame_near, "locked enemy holds its place and pose")
	# Player hit during the lock: damage yes, knockback no.
	d.hit_enemy(near, 2, true)
	_run(d, ty, 0.3)
	expect(int(near.get_meta("life")) == life_near - 2 and near.position == p_near, "player hit on a locked enemy: damage, no move")
	life_near -= 2
	expect(int(far.get_meta("life")) == life_far, "no damage during the lock")
	_run(d, ty, 3.40 - ty.cast)
	expect(not near.has_meta("time_lock"), "lock released at 3.35")
	expect(int(near.get_meta("life")) == life_near - 6 and int(far.get_meta("life")) == life_far - 6, "one 6-damage ice hit per locked enemy")
	var cap := maxi(1, floori(400 * 0.15))
	expect(life_boss - int(boss.get_meta("life")) == mini(6, cap), "mini-boss takes the capped ice hit")
	_run(d, ty, 0.2)
	expect(int(far.get_meta("life")) == life_far - 6, "only one ice hit")
	_run(d, ty, 1.0)
	expect(not ty.is_active() and ty.locked.is_empty(), "cast ends and cleans up")

	# Cancel mid-lock: everything lets go, no damage.
	var e2 = d.spawn_thug(Vector2(cam_x + 150, 460), 1, 60, false, "right")
	e2.set_meta("entered", true)
	var life2: int = int(e2.get_meta("life"))
	expect(ty.begin_cast(null, -1), "second cast (facing left)")
	_run(d, ty, 1.6)
	expect(e2.has_meta("time_lock"), "second cast locks")
	var crystal_count := 0
	for c in e2.get_children():
		if c is Sprite2D and c.texture == ty.CRYSTAL_TEX: crystal_count += 1
	expect(crystal_count == 1, "one crystal behind the locked enemy")
	ty.cancel()
	await process_frame
	expect(not e2.has_meta("time_lock") and int(e2.get_meta("life")) == life2 and ty.locked.is_empty(), "cancel: unlocked, no damage")
	var left := 0
	for c in e2.get_children():
		if c is Sprite2D and c.texture == ty.CRYSTAL_TEX and not c.is_queued_for_deletion(): left += 1
	expect(left == 0, "cancel removes the crystal")

	# Ring coverage: every corner of the walkable floor from both ends of the summon range.
	for sx in [80.0, 750.0]:
		for corner in [Vector2(0, 373), Vector2(960, 373), Vector2(0, 520), Vector2(960, 520)]:
			var dx: float = corner.x - sx
			var dy: float = corner.y - ty.SUMMON_Y
			var k: float = d.summon_kit_scale(ty.SUMMON_Y)
			var q: float = (dx * dx) / pow(ty.RING_R.x * k, 2) + (dy * dy) / pow(ty.RING_R.y * k, 2)
			expect(q <= 1.0, "ring reaches screen corner %s from summon x %d (q %.2f)" % [corner, sx, q])

	print("tyrak_check: ", "PASS" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
