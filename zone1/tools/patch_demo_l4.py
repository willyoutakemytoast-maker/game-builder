import sys
p = sys.argv[1]
s = open(p).read()


def rep(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)


rep('''const LAST_LEVEL := 3''', '''# ---- Level 4 · When Life Gives You Lemons (Lemon kit, res://Level4) ----
# Three citrus groups per zone from the kit's GROUPS; Zone 1 ends with the
# six-enemy lemon rush. Zone 2 (freight lift) and Zone 3 (gilded doors) keep
# their boss slots open. HP: lemon head 2, punk 3, zester 4, pucker 3,
# rolling 5, squeeze 7, drop 2.
const L4_ZONE1_WAVES := [   # The Sour Grove (falling fruit)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[2, false, "right", 1, "lemon_head"], [3, false, "right", 2, "punk"], [2, false, "right", 0, "lemon_head"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[3, false, "right", 1, "pucker"], [2, false, "left", 2, "lemon_head"], [2, false, "right", 0, "drop"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # the lemon rush by the truck
		"thugs": [[2, false, "right", 1, "lemon_head"], [3, false, "right", 2, "punk"], [2, false, "left", 0, "lemon_head"],
			[2, false, "right", 0, "drop"], [3, false, "bottom", 1, "pucker"], [2, false, "left", 2, "lemon_head"]]},
]
const L4_ZONE2_WAVES := [   # The Juice Works (conveyors, the press)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[4, true, "right", 1, "zester"], [3, false, "right", 2, "punk"], [3, false, "left", 0, "pucker"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[5, true, "right", 0, "rolling"], [4, true, "left", 2, "zester"], [2, false, "right", 1, "lemon_head"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # by the freight lift (mini-boss slot)
		"thugs": [[7, true, "right", 1, "squeeze"], [3, false, "left", 0, "pucker"], [5, true, "right", 2, "rolling"]]},
]
const L4_ZONE3_WAVES := [   # The Citric Palace (acid pipes)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[2, false, "right", 1, "drop"], [4, true, "right", 2, "zester"], [3, false, "left", 0, "punk"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[7, true, "right", 0, "squeeze"], [5, true, "left", 2, "rolling"], [2, false, "right", 1, "drop"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # by the gilded doors (boss slot)
		"thugs": [[4, true, "right", 1, "zester"], [3, false, "left", 0, "pucker"], [7, true, "right", 2, "squeeze"], [2, false, "left", 2, "lemon_head"]]},
]
# Level 4 props (the kit's layout: six per zone from x 440, 330 apart).
const L4_PROPS := [["citrus_crate", "lemon_stand", "sugar"], ["acid_barrel", "sugar", "citrus_crate"], ["dispenser", "statue", "acid_barrel"]]
# Sour (Level 4 acid): 1 damage (the hit's), then 55% walking speed for 2 s.
# A heavy knockback ends it.
const SOUR_TIME := 2.0
const SOUR_SLOW := 0.55
var sour_t := 0.0
const LAST_LEVEL := 4''')

rep('''func zone_waves(level: int, zone: int) -> Array:
	if level >= 3:''', '''func zone_waves(level: int, zone: int) -> Array:
	if level >= 4:
		return [L4_ZONE1_WAVES, L4_ZONE2_WAVES, L4_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	if level >= 3:''')

rep('''	if current_level == 3:
		for k in 6:''', '''	if current_level == 4:
		for k in 6:
			var lane4 := (k + current_zone - 1) % 3
			var kind4: String = L4_PROPS[current_zone - 1][k % 3]
			var p5: Node2D = Zone2PropScript.new()
			p5.setup(kind4, Vector2(440.0 + k * 330.0, L3_LANE_Y[lane4]))
			p5.broken.connect(_on_zone2_prop_broken)
			$Actors.add_child(p5)
			zone2_props.append(p5)
		return
	if current_level == 3:
		for k in 6:''')

rep('''	elif kind == "cooler":
		hp = mini(MAX_HP, hp + 2)''', '''	elif kind == "cooler" or kind == "citrus_crate" or kind == "lemon_stand" or kind == "sugar":
		hp = mini(MAX_HP, hp + 2)
	elif kind == "statue":
		hp = mini(MAX_HP, hp + 3)
	elif kind == "dispenser" or kind == "acid_barrel":
		if is_instance_valid(level2_street):
			level2_street.add_pool(world_pos.x, world_pos.y)''')

rep('''			level2_street.step_coast(delta, wave_active, feet, player_facing())
			_apply_coast_hazards()''', '''			level2_street.step_coast(delta, wave_active, feet, player_facing())
			_apply_coast_hazards()
			level2_street.step_citrus(delta, wave_active, feet, player_facing())
			_apply_citrus_hazards()
			_apply_belts(delta)''')

rep('''# A floor hazard hit (shock tile): a jolt and a short recoil; knockdown for the
# coast's surf and steam.''', '''# Level 4 fruit, press, pipe and acid pools: each burst hits each fighter once.
func _apply_citrus_hazards() -> void:
	var st = level2_street
	if st.citrus.is_empty():
		return
	for hit in st.citrus_hits(feet):
		var key := "hero_c%d" % int(hit[0])
		if _shock_hit_id.has(key):
			continue
		_shock_hit_id[key] = true
		if str(hit[1]) == "press":
			hazard_hit_player(2, feet.x + 60.0, true)
		else:
			hazard_hit_player(1, feet.x + 60.0, false, true)
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e) or e.has_method("is_boss_body"):
			continue
		if not bool(e.get_meta("entered", false)) or bool(e.get("down")):
			continue
		for hit2 in st.citrus_hits(e.position):
			var key2 := "%d_c%d" % [e.get_instance_id(), int(hit2[0])]
			if _shock_hit_id.has(key2):
				continue
			_shock_hit_id[key2] = true
			var b := wave_bounds()
			apply_reaction_strike(e, "knockdown", -1, 2 if str(hit2[1]) == "press" else 1, {
				"attack_id": next_attack_id("citrus"), "wall": b.x,
				"duration": 0.8, "fall_duration": 0.14, "allow_grounded": false, "breaks_armor": true,
			})
			break


# Level 4 Zone 2 conveyors carry the hero and walking enemies along.
func _apply_belts(dt: float) -> void:
	var st = level2_street
	var b := wave_bounds()
	var push: float = st.belt_push(feet)
	if push != 0.0 and not (is_instance_valid(hero_react) and hero_react.carried_or_flying()) and player_launch_time <= 0.0:
		feet.x = clampf(feet.x + push * dt, b.x, b.y)
	for e in enemies:
		if not is_instance_valid(e) or e.has_method("is_boss_body") or str(e.get("rival")) == "drop":
			continue
		if bool(e.get("down")) or (e.has_method("_status_busy") and e._status_busy()):
			continue
		var ep: float = st.belt_push(e.position)
		if ep != 0.0:
			e.position.x = clampf(e.position.x + ep * dt, b.x, b.y)


func start_sour() -> void:
	sour_t = SOUR_TIME


func sour_active() -> bool:
	return sour_t > 0.0


# A floor hazard hit (shock tile): a jolt and a short recoil; knockdown for the
# coast's surf and steam; Sour for Level 4's acid.''')

rep('''func hazard_hit_player(dmg: int, from_x: float, knockdown: bool = false) -> bool:''',
    '''func hazard_hit_player(dmg: int, from_x: float, knockdown: bool = false, sour: bool = false) -> bool:''')
rep('''		hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5
		if latch_active():
			end_ankle_latch(false)
		return true
	if ENEMY_HIT_REACTIONS and is_instance_valid(hero_react):
		hero_react.play_hit("cross", from_x)
	return true''', '''		hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5
		sour_t = 0.0
		if latch_active():
			end_ankle_latch(false)
		return true
	if sour:
		start_sour()
		if is_instance_valid(hero_react):
			hero_react.play_hit("sour", from_x)
		return true
	if ENEMY_HIT_REACTIONS and is_instance_valid(hero_react):
		hero_react.play_hit("cross", from_x)
	return true''')

# contact path: knockdowns end Sour; acid starts it
rep('''				hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5   # can't be hit again while down
				camera_shake_time = maxf(camera_shake_time, 0.14)''', '''				hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5   # can't be hit again while down
				sour_t = 0.0
				camera_shake_time = maxf(camera_shake_time, 0.14)''')
rep('''			if str(e.get("last_contact")) == "snapper" and e.has_method("start_latch"):
				start_ankle_latch(e)''', '''			if str(e.get("last_contact")) == "snapper" and e.has_method("start_latch"):
				start_ankle_latch(e)
			if react == "sour":
				start_sour()''')
rep('''		"slam", "ghost":
			return "backhand"''', '''		"slam", "ghost":
			return "backhand"
		# Level 4 citrus
		"headbutt":
			return "jab"
		"grate":
			return "hammer"
		"roll":
			return "backhand"
		"squeeze":
			return "bull_rush"
		"acid":
			return "sour"''')

rep('''func current_move_speed() -> Vector2:
	if latch_active():
		return _base_move_speed() * LATCH_SLOW
	return _base_move_speed()''', '''func current_move_speed() -> Vector2:
	var sp := _base_move_speed()
	if latch_active():
		sp *= LATCH_SLOW
	if sour_active():
		sp *= SOUR_SLOW
	return sp''')

# Sour clock: counts down; a launch or knockdown ends it
rep('''	if latch_active():
		var lane_edge := absf(move.y) > 0.5 and absf(_latch_prev_y) <= 0.5''', '''	if sour_t > 0.0:
		sour_t = maxf(0.0, sour_t - delta)
		if player_launch_time > 0.0 or (is_instance_valid(hero_react) and str(hero_react.mode) in ["down", "flight", "held"]):
			sour_t = 0.0
	if latch_active():
		var lane_edge := absf(move.y) > 0.5 and absf(_latch_prev_y) <= 0.5''')
rep('''func reset_wave() -> void:
	if latch_active():
		end_ankle_latch(false)''', '''func reset_wave() -> void:
	sour_t = 0.0
	if latch_active():
		end_ankle_latch(false)''')

# exit and texts
rep('''func exit_prompt_text() -> String:
	match current_level:
		3: return "TO THE WHIRLPOOL  >"''', '''func exit_prompt_text() -> String:
	match current_level:
		4: return "THE GILDED DOORS  ^"
		3: return "TO THE WHIRLPOOL  >"''')
rep('''func level_tagline() -> String:
	match current_level:''', '''func level_tagline() -> String:
	match current_level:
		4: return "When life gives you lemons..."''')
open(p, 'w').write(s)
print("patched L4")
