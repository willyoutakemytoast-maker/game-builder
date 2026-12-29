extends SceneTree
# LAST CALL low-health warning (Mark approved 2026-12-28): Kane's neon sign by
# the health bar at 2 HP or less, a short shake as it comes on, worn-out idle
# per hero, slow pulse + quiet heartbeat at 1 HP; reduced-flash holds it steady.

var failures := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("last_call_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	var D = preload("res://demo.gd")
	var g = load("res://demo.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.load_zone(2)

	g.hp = g.MAX_HP
	g.step_last_call(DT)
	expect(not g.is_last_call() and g.last_call_frame() == 0, "no warning at full health")

	g.hp = 2
	g.step_last_call(DT)
	expect(g.is_last_call() and g.last_call_frame() == 1, "at 2 HP the sign starts lighting")
	var shook := false
	for i in 18:
		g.step_last_call(DT)
		if g.last_call_shake() != 0.0:
			shook = true
	expect(shook, "the health bar shakes briefly as LAST CALL comes on")
	for i in 30:
		g.step_last_call(DT)
	expect(g.last_call_frame() == 3 and g.last_call_shake() == 0.0, "then the sign holds lit and the shake stops")
	var lit_only := true
	for i in 180:
		g.step_last_call(DT)
		if g.last_call_frame() != 3:
			lit_only = false
	expect(lit_only, "at 2 HP the sign stays steadily lit (no pulse)")

	# Worn-out idle once the hero stands still.
	for id in g.idle_anim.LOW_IDLE_TEX:
		expect(ResourceLoader.exists(g.idle_anim.LOW_IDLE_TEX[id]), "%s has a worn-out idle sheet" % id)
	g.step = Vector2.ZERO
	for i in 40:
		g.step_idle_anim(DT)
	expect(g.idle_anim.is_playing() and g.idle_anim._mode == "low" and g.idle_anim.idle_sprite.hframes == 6, "standing still at LAST CALL plays the worn-out idle")

	# 1 HP: slow pulse and heartbeat.
	g.hp = 1
	var frames := {}
	for i in 200:
		g.step_last_call(DT)
		frames[g.last_call_frame()] = true
	expect(frames.has(3) and frames.has(4), "at 1 HP the sign pulses between lit and dim")
	expect(g._heartbeat_t > 0.0, "at 1 HP a heartbeat plays")

	# Reduced flash: steady sign, no shake.
	D.reduced_flash = true
	g.hp = g.MAX_HP
	g.step_last_call(DT)
	g.hp = 1
	var steady := true
	for i in 120:
		g.step_last_call(DT)
		if g.last_call_frame() != 3 or g.last_call_shake() != 0.0:
			steady = false
	expect(steady, "reduced-flash mode holds the sign steady with no shake")
	D.reduced_flash = false

	# The title menu's saved FLASH setting does the same.
	var GS = preload("res://game_state.gd")
	GS.ensure_settings()
	var was: bool = GS.reduced_flash
	GS.reduced_flash = true
	var steady2 := true
	for i in 120:
		g.step_last_call(DT)
		if g.last_call_frame() != 3:
			steady2 = false
	expect(steady2, "FLASH: REDUCED from the title menu holds the sign steady")
	var menu = load("res://menu/menu.gd").new()
	expect(menu.menu_items.has("OPTIONS") and menu.options_items.has("FLASH") and menu.item_label("FLASH") == "FLASH: REDUCED", "the title menu's OPTIONS screen shows the FLASH setting")
	GS.reduced_flash = false
	expect(menu.item_label("FLASH") == "FLASH: FULL", "and shows FULL when it's off")
	menu.free()
	GS.reduced_flash = was

	# Worn-out portraits: one per hero, same size as the live portrait crop.
	for c in preload("res://characters.gd").all():
		var lp: String = str(c.get("portrait_low", ""))
		var t: Texture2D = load(lp) if lp != "" and ResourceLoader.exists(lp) else null
		var reg: Rect2 = c["portrait_region"]
		expect(t != null and t.get_width() == int(reg.size.x) and t.get_height() == int(reg.size.y), "%s has a worn-out portrait the size of its crop" % c["id"])

	# Healing clears it, and the normal idle comes back.
	g.hp = 3
	g.step_last_call(DT)
	expect(not g.is_last_call() and g.last_call_frame() == 0 and not g.idle_anim.low_health, "healing above 2 HP clears LAST CALL")
	for i in 10:
		g.step_idle_anim(DT)
	expect(g.idle_anim._mode != "low", "the normal idle returns after healing")

	print("last_call_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
