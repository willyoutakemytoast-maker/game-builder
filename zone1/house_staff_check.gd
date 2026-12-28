extends SceneTree
# Level 2 House Staff: each new ID plays exactly as its Level 1 role.
const EA := preload("res://enemy_archetypes.gd")
var g; var n := 0; var fails := 0

func _initialize():
	g = load("res://demo.tscn").instantiate(); root.add_child(g)

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1; print("FAIL ", msg)

func _process(_d):
	n += 1
	if n < 5:
		return false
	g.debug_goto(2, 1)
	for e in g.enemies.duplicate(): g.hit_enemy(e, 99)
	g.enemies.clear(); g.wave_active = false
	for alias in EA.ART_ALIASES:
		var role: String = EA.ART_ALIASES[alias]
		var a = g.spawn_thug(Vector2(600, 430), 0, 3, false, "right", alias)
		var b = g.spawn_thug(Vector2(700, 430), 0, 3, false, "right", role)
		check(a.archetype_id == role, "%s archetype %s" % [alias, a.archetype_id])
		check(a.art_id == alias, "%s art id %s" % [alias, a.art_id])
		check(b.art_id == "", "%s role spawn has an art id" % role)
		check(a.get_script() == b.get_script(), "%s script differs from %s" % [alias, role])
		for f in ["walk_speed", "punch_frame_time", "attack_period", "attack_reach", "engage_dist", "punch_frames", "impact_frame", "life"]:
			if f in a:
				check(a.get(f) == b.get(f), "%s %s %s vs %s" % [alias, f, a.get(f), b.get(f)])
		if a.has_method("rival_is_active"):
			check(a.rival == role, "%s rival %s" % [alias, a.rival])
		# No art drawn yet for this alias -> the role's own sheets.
		if not ResourceLoader.exists("res://enemies/%s/walk.png" % alias):
			check(a.walk_sheet == b.walk_sheet and a.punch_sheet == b.punch_sheet and a.hurt_sheet == b.hurt_sheet, "%s fallback sheets" % alias)
			check(a.getup_sheet == b.getup_sheet and a.freeze_sheet == b.freeze_sheet, "%s fallback status sheets" % alias)
		check(g._burn_kind(a) == g._burn_kind(b), "%s burn kind" % alias)
		check(EA.art_path(alias, role, "walk").ends_with("/walk.png"), "%s art path" % alias)
		for e in [a, b]:
			g.enemies.erase(e); e.queue_free()
	print("house_staff_check: %d aliases, fails=%d" % [EA.ART_ALIASES.size(), fails])
	quit(1 if fails > 0 else 0)
	return false
