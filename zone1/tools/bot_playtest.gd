extends SceneTree
# Bot playtest: a simple greedy player clears each zone from its start, the
# way a new player would (line up, punch, special when crowded, support when
# low). Writes one JSON line per zone to the file in BOT_OUT.
#   env BOT_ZONES = "1-1,1-2,..."   BOT_SEED = 1   BOT_HERO = "" (default hero)
# Run: godot --headless --fixed-fps 60 --path . -s tools/bot_playtest.gd
const ZONE_LIMIT := 300.0          # game seconds before a zone counts as stuck

class BotInput extends RefCounted:
	var move := Vector2.ZERO
	var attack_taps := 0
	var special_tapped := false
	var support_tapped := false
	var player_index := 0
	func get_move_vector() -> Vector2: return move
	func is_attack_pressed() -> bool: return false
	func is_special_pressed() -> bool: return false
	func consume_support_pressed() -> bool:
		var s := support_tapped
		support_tapped = false
		return s
	func handle_event(_e) -> void: pass
	func clear_taps() -> void: attack_taps = 0
	func reload_controls() -> void: pass

var g; var bot: BotInput
var zones: Array = []; var zi := -1
var t := 0.0; var started := false
var stat := {}
var last_hp := 0; var last_falls := 0; var last_charges := 0; var kills0 := 0; var tap_cd := 0.0; var sp_cd := 0.0; var su_cd := 0.0
var out_path := ""; var lines: Array = []
var stuck_t := 0.0; var last_x := 0.0

func _initialize():
	seed(int(OS.get_environment("BOT_SEED")) if OS.get_environment("BOT_SEED") != "" else 1)
	out_path = OS.get_environment("BOT_OUT") if OS.get_environment("BOT_OUT") != "" else "/tmp/bot.jsonl"
	var spec := OS.get_environment("BOT_ZONES")
	if spec == "":
		for l in range(1, 9):
			for z in range(1, 4): zones.append([l, z])
	else:
		for s in spec.split(","):
			var p := s.split("-"); zones.append([int(p[0]), int(p[1])])
	g = load("res://demo.tscn").instantiate(); root.add_child(g)

func _next_zone() -> void:
	zi += 1
	if zi >= zones.size():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		for l in lines: f.store_line(l)
		f.close(); quit(); return
	var lz: Array = zones[zi]
	# A fresh start for every zone: no fail screen or Soul Return carried over.
	g.game_over = false; g.game_over_stage = "menu"
	if is_instance_valid(g.soul) and g.soul.has_method("stop"): g.soul.stop()
	g.debug_goto(lz[0], lz[1])
	g.god_mode = false
	g.hurt = 0.0
	g.hp = g.MAX_HP; g.lives = g.START_LIVES; g.bonk_charges = g.MAX_BONKS
	bot = BotInput.new(); g.player_inputs[0] = bot
	t = 0.0; started = true; stuck_t = 0.0
	g.reached = false
	stat = {"level": lz[0], "zone": lz[1], "result": "", "time": 0.0, "damage": 0, "falls": 0, "specials": 0, "kills": 0}
	last_hp = g.hp; last_falls = g.level_falls; last_charges = g.bonk_charges; kills0 = g.level_kos

func _finish(result: String) -> void:
	stat["result"] = result; stat["time"] = snappedf(t, 0.1)
	stat["kills"] = int(g.level_kos) - kills0
	lines.append(JSON.stringify(stat))
	print("BOT ", JSON.stringify(stat))
	_next_zone()

func _process(dt):
	if zi < 0:
		_next_zone(); return false
	if not started: return false
	t += dt; tap_cd -= dt; sp_cd -= dt; su_cd -= dt
	# bookkeeping
	if g.hp < last_hp: stat["damage"] += last_hp - g.hp
	last_hp = g.hp
	if g.level_falls > last_falls: stat["falls"] += g.level_falls - last_falls
	if g.bonk_charges < last_charges: stat["specials"] += last_charges - g.bonk_charges
	last_charges = g.bonk_charges
	last_falls = g.level_falls
	var lz: Array = zones[zi]
	if g.game_over: _finish("fail"); return false
	# Zone done: the exit is reached (headless only flags it), or the level gate
	# is entered / opened at the end of zone 3.
	if g.reached or g.current_level != lz[0] or g.current_zone != lz[1] or str(g.gate_state) in ["entering", "complete"]:
		_finish("clear"); return false
	if t > ZONE_LIMIT: _finish("stuck"); return false
	_drive(dt)
	if OS.get_environment("BOT_TRACE") != "" and int(t * 60) % 600 == 0:
		print("TRACE t=%d x=%d y=%d wave=%d/%d active=%s enemies=%d hp=%d gate=%s" % [t, g.feet.x, g.feet.y, g.wave_index, g.waves.size(), g.wave_active, g.enemies.size(), g.hp, g.gate_state])
	return false

func _drive(dt: float) -> void:
	var feet: Vector2 = g.feet
	var best = null; var best_d := 1e9
	for e in g.enemies:
		if not is_instance_valid(e) or not e.visible: continue
		if e.has_meta("entered") and not e.get_meta("entered"): continue
		var d := absf(e.position.x - feet.x) + 2.0 * absf(e.position.y - feet.y)
		if d < best_d: best = e; best_d = d
	var mv := Vector2.ZERO
	if best == null:
		mv.x = 1.0                                   # walk on to the next wave / the exit
		if absf(feet.y - 450.0) > 10.0: mv.y = signf(450.0 - feet.y)
		# unstick at walls/gates: nudge lanes if not moving
		if absf(feet.x - last_x) < 0.2: stuck_t += dt
		else: stuck_t = 0.0
		if stuck_t > 1.5: mv.y = 1.0 if int(t) % 2 == 0 else -1.0
	else:
		var ep: Vector2 = best.position
		var side := -1.0 if ep.x > feet.x else 1.0
		var want_x := ep.x + side * 78.0
		var dx := want_x - feet.x; var dy := ep.y - feet.y
		if absf(dx) > 10.0: mv.x = signf(dx)
		if absf(dy) > 8.0: mv.y = signf(dy)
		var in_reach := absf(ep.y - feet.y) < 18.0 and absf(ep.x - feet.x) < 118.0
		if in_reach:
			mv.x = 0.0 if absf(dx) < 26.0 else mv.x
			# face it: a tiny step toward it if facing away
			if g.player_facing() != int(signf(ep.x - feet.x)): mv.x = signf(ep.x - feet.x)
			if tap_cd <= 0.0:
				g.yo_taps += 1; tap_cd = 0.16
		# special when crowded or in trouble
		var near := 0
		for e in g.enemies:
			if is_instance_valid(e) and e.position.distance_to(feet) < 260.0: near += 1
		if sp_cd <= 0.0 and g.bonk_charges > 0 and (near >= 3 or (g.hp <= 2 and near >= 1)):
			g.bonk_tapped = true; sp_cd = 1.5
		if su_cd <= 0.0 and g.hp <= 3 and near >= 1:
			g.support_tapped = true; su_cd = 6.0
	last_x = feet.x
	bot.move = mv
