extends "res://thug.gd"
# Rivals (Rivals-Reactions kit): Knife, Blocker, Acrobat, Charger and Bottle.
# A thug in every other way - reactions, burns, freezes, shocks, supports, the
# heroes' reach rule and drops all work unchanged - with its own approach and
# a telegraphed special attack in place of the thug punch:
#   knife    keeps far, warns along the lane (0.78 s), throws a knife down it
#   blocker  walks in close, guards frontal hits (demo.rival_blocks), punches
#   acrobat  keeps mid range, marks your spot (0.62 s), leaps onto it
#   charger  keeps far, warns along the lane (0.85 s), rushes to the wall,
#            then stands winded - the punish window
#   bottle   keeps far, marks your spot (0.75 s), lobs a bottle that leaves a
#            fire patch for 1.6 s
# Level 3 crabs (Crimson Coast kit; numbers from its coast.gd preview):
#   red_snapper   pinches, then latches onto the ankle (host: 37% speed for up
#                 to 1.85 s, three taps shake it off; it drops off hurt)
#   blue_shell    front guard like the Blocker; shield bash with a short lunge
#   sand_creeper  digs toward your spot (can't be hit underground), jumps out
#   coconut       marks your spot and throws a coconut there, or slams up close
#   fiddler       grabs, holds, throws for 2
#   ghost         fades, then dashes fast down the lane
# Level 4 citrus (Lemon kit; numbers from its lemon.gd preview). "Sour" hits
# (acid) cost 1 and slow the hero to 55% for 2 s (host: start_sour):
#   lemon_head  lunges forehead first
#   punk        lobs a lemon at your spot (Sour)
#   zester      slams a box grater for 2, knocks down
#   pucker      spits a stream of juice down the lane (Sour)
#   rolling     rolls down the lane, knocks you back
#   squeeze     grabs, squeezes, throws for 2
#   drop        hovers, marks a landing spot, dives (Sour)
# Level 5 dairy (Butter kit; numbers from its butter.gd preview):
#   stick      slide tackle, knocks down (a fiery KO leaves a butter slick: host)
#   toast      fires toast from a backpack at your spot
#   spreader   sweeps a butter knife for 2
#   whip       sprays cream down the lane: 1 damage and blinded (host)
#   belle      Hell Belle: locks her lane (0.5 s), charges 324 px, knocks down
#              anyone in her path (host belle_trample); ice stops her
#   bruiser    rushes into an overhead blow for 2, knocks down
#   croissant  flies, marks a spot and dives; slicks and floor hazards miss it
# Level 7 Tartarus Media Network (TMN kit; numbers from its tour.gd):
#   snap       camera glint, then a flash at up to 164 px: 1 and stunned (host)
#   feedback   cyan cable loop, then the cable lashes out to 248 px and reels
#              the hero in to her microphone (host)
#   dead_air   TV static, then a 738 px/s dash down the lane for 2
#   big_rig    camera light pulses, then a 526 px/s shoulder ram: 2, knockdown
#   cut        the clapperboard opens, then snaps shut close up for 2
# Level 6 Boneyard cast (Level 6 Combat kit; numbers from its tour.gd):
#   pearl      boxer: parries a slash early in her wind-up and goes straight
#              into a short uppercut for 2
#   pip        imp: comes in from the next lane, then a hopping punch
#   collector  casts a gold hook along the lane (278 px) and reels you in
#   lockjaw    ram bouncer: blocks slashes from the front while he braces,
#              then a guard bash for 2; hit him from behind or with an element
#   brimstone  hellhorse: rears, marks the lane, gallops 707 px/s for 2 + knockdown
# Level 8 Fox U's summons:
#   overbaked  rises from Fox U's summon (untargetable for 0.98 s), then slams
#              up close for 1 or, from over 170 px, spits chocolate (1)
# Attacks are rationed by the host (attack turns): demo.rival_can_start.
# Numbers follow the kit's Street Trials (street.gd) and are tunable here.

const KIND := {
	"knife":   {"standoff": 295.0, "range": 900.0, "warn": 0.78},
	"blocker": {"standoff": 52.0,  "range": 62.0,  "warn": 0.48},
	"acrobat": {"standoff": 173.0, "range": 200.0, "warn": 0.62},
	"charger": {"standoff": 285.0, "range": 900.0, "warn": 0.85},
	"bottle":  {"standoff": 260.0, "range": 900.0, "warn": 0.75},
	"red_snapper":  {"standoff": 48.0,  "range": 62.0,  "warn": 0.42},
	"blue_shell":   {"standoff": 58.0,  "range": 86.0,  "warn": 0.40},
	"sand_creeper": {"standoff": 210.0, "range": 390.0, "warn": 0.96},
	"coconut":      {"standoff": 250.0, "range": 300.0, "warn": 0.49},
	"fiddler":      {"standoff": 62.0,  "range": 86.0,  "warn": 0.35},
	"ghost":        {"standoff": 190.0, "range": 210.0, "warn": 0.38},
	"lemon_head":   {"standoff": 100.0, "range": 110.0, "warn": 0.34},
	"punk":         {"standoff": 300.0, "range": 316.0, "warn": 0.40},
	"zester":       {"standoff": 84.0,  "range": 92.0,  "warn": 0.52},
	"pucker":       {"standoff": 250.0, "range": 260.0, "warn": 0.40},
	"rolling":      {"standoff": 240.0, "range": 248.0, "warn": 0.33},
	"squeeze":      {"standoff": 80.0,  "range": 89.0,  "warn": 0.38},
	"drop":         {"standoff": 95.0,  "range": 102.0, "warn": 0.53},
	"stick":        {"standoff": 100.0, "range": 110.0, "warn": 0.34},
	"toast":        {"standoff": 300.0, "range": 316.0, "warn": 0.40},
	"spreader":     {"standoff": 88.0,  "range": 96.0,  "warn": 0.52},
	"whip":         {"standoff": 250.0, "range": 260.0, "warn": 0.40},
	"belle":        {"standoff": 238.0, "range": 248.0, "warn": 0.50},
	"bruiser":      {"standoff": 145.0, "range": 154.0, "warn": 0.28},
	"croissant":    {"standoff": 95.0,  "range": 102.0, "warn": 0.53},
	"snap":         {"standoff": 110.0, "range": 164.0, "warn": 0.64},
	"feedback":     {"standoff": 166.0, "range": 248.0, "warn": 0.74},
	"dead_air":     {"standoff": 171.0, "range": 256.0, "warn": 0.58},
	"big_rig":      {"standoff": 149.0, "range": 222.0, "warn": 0.88},
	"cut":          {"standoff": 64.0,  "range": 90.0,  "warn": 0.52},
	"pearl":        {"standoff": 60.0,  "range": 90.0,  "warn": 0.54},
	"pip":          {"standoff": 146.0, "range": 218.0, "warn": 0.58},
	"collector":    {"standoff": 186.0, "range": 278.0, "warn": 0.77},
	"lockjaw":      {"standoff": 80.0,  "range": 119.0, "warn": 0.85},
	"brimstone":    {"standoff": 285.0, "range": 426.0, "warn": 0.96},
	"overbaked":    {"standoff": 62.0,  "range": 320.0, "warn": 0.72},
}
const SUMMON_TIME := 0.98
const CHOC_SPEED := 318.0
var summon_t := 0.0          # Overbaked: rising out of Fox U's summon
var ob_ranged := false
const BRIM_GALLOP_SHEET := preload("res://enemies/brimstone/gallop.png")   # 4 x 2, walk foot line
const TMN_IDS_LOCAL := ["snap", "feedback", "dead_air", "big_rig", "cut", "pearl", "pip", "collector", "lockjaw", "brimstone"]
# Active time, dash speed and reach of each TMN strike (tour.gd ACTIVE, the
# active-phase speeds and reaches).
const TMN_STRIKE := {
	"snap": [0.15, 0.0, 164.0], "feedback": [0.34, 0.0, 248.0], "dead_air": [0.43, 738.0, 51.0],
	"big_rig": [0.54, 526.0, 72.0], "cut": [0.17, 106.0, 88.0],
	"pearl": [0.2, 161.0, 64.0], "pip": [0.40, 540.0, 54.0], "collector": [0.43, 0.0, 278.0],
	"lockjaw": [0.24, 171.0, 96.0], "brimstone": [0.88, 707.0, 88.0],
}
const TMN_CONTACT := {"snap": "flash", "feedback": "cable", "dead_air": "static", "big_rig": "ram", "cut": "slate",
	"pearl": "uppercut", "pip": "hop", "collector": "hook", "lockjaw": "bash", "brimstone": "gallop"}
const BUTTER_IDS_LOCAL := ["stick", "toast", "spreader", "whip", "belle", "bruiser", "croissant"]
const BUTTER_ART := {
	"toast": preload("res://Level5/fx/toast.png"),     # 4 x 48x48, pivot (24,24)
	"cream": preload("res://Level5/fx/cream.png"),     # 4 x 80x64, pivot (40,32)
}
const STICK_SLIDE := 399.0
const BELLE_CHARGE := 540.0
const BELLE_TIME := 0.6
const BRUISER_RUSH := 234.0
const CREAM_SPEED := 405.0
var belle_target := Vector2.ZERO
const CITRUS_IDS_LOCAL := ["lemon_head", "punk", "zester", "pucker", "rolling", "squeeze", "drop"]
const CITRUS_ART := {
	"fruit": preload("res://Level4/fx/fruit.png"),     # 4 x 40x40, pivot (20,20)
	"spit": preload("res://Level4/fx/spit.png"),       # 4 x 72x32, pivot (36,16)
	"splash": preload("res://Level4/fx/splash.png"),   # 4 x 160x126, pivot (80,118)
}
const HEADBUTT_SPEED := 286.0
const ROLL_SPEED := 589.0
const ROLL_TIME := 0.55
const SPIT_SPEED := 411.0
const SPIT_TIME := 0.76
const FRUIT_TIME := 0.76
const DROP_SPEED := 235.0
const DROP_HOVER := 65.0
const SQUEEZE_HOLD := 0.47
var fruit_on := false
var fruit_t := 0.0
var fruit_from := Vector2.ZERO
var fruit_at := Vector2.ZERO
var spit_on := false
var spit_t := 0.0
var spit_pos := Vector2.ZERO
var spit_dir := 1
var splash_t := -1.0
var splash_at := Vector2.ZERO
const CRAB_IDS_LOCAL := ["red_snapper", "blue_shell", "sand_creeper", "coconut", "fiddler", "ghost"]
const CRAB_ART := {
	"sand": preload("res://Level3/fx/sand.png"),       # 4 x 128x80, pivot (64,72)
	"latch": preload("res://Level3/fx/latch.png"),     # 4 x 64x48, pivot (32,30)
	"nut": preload("res://Level3/props/nut.png"),      # 4 x 48x48, pivot (24,40)
}
const DIG_SPEED := 435.0
const SHELL_LUNGE := 190.0
const GHOST_DASH := 680.0
const GHOST_DASH_TIME := 0.31
const NUT_TIME := 0.8
const NUT_HIT := Vector2(46.0, 27.0)
const SLAM_RANGE := 82.0
const CRAB_HOT := 0.63           # burn loop shown after a fire hit
var crab := false
var crab_sheets := {}
# Level 6 and 7 casts: their freeze strip is a looping ice shimmer (drawn art), so
# it plays all 4 frames and the body is not tinted blue on top of it.
const FREEZE_LOOP_IDS := TMN_IDS_LOCAL
var crab_hot := 0.0
var crab_hot_green := false
var crab_slam := false
var nut_on := false
var nut_t := 0.0
var nut_from := Vector2.ZERO
var nut_at := Vector2.ZERO
var nut_crack := -1.0
var latch_follow := Vector2.ZERO
var _trail_t := 0.0


# Effects pass: fast movers leave fading afterimages (host fx_afterimage).
func _trail(dt: float, tint: Color = Color(1.0, 0.85, 0.6, 0.55)) -> void:
	_trail_t -= dt
	if _trail_t <= 0.0:
		_trail_t = 0.035
		if host != null and host.has_method("fx_afterimage"):
			host.fx_afterimage(self, tint)
const COOLDOWN := 1.5
const LANE_ALIGN := 10.0
const KNIFE_SPEED := 550.0
const KNIFE_HIT := Vector2(20.0, 20.0)
const BLOCKER_REACH := 75.0
const BLOCKER_ACTIVE := 0.24
const LEAP_TIME := 0.52
const LEAP_PEAK := 64.0
const LEAP_HIT := 54.0
const RUSH_SPEED := 530.0
const RUSH_HIT := Vector2(40.0, 23.0)
const WINDED := 0.8
const LOB_TIME := 0.72
const FIRE_TIME := 1.6
const FIRE_HALF := Vector2(59.0, 21.0)
const STREET_Y := Vector2(385.0, 512.0)
const GROUND_FIRE := preload("res://props/ground_fire.png")
const GROUND_FIRE_FRAME := Vector2(99.0, 59.0)
const GROUND_FIRE_SCALE := 0.8      # same pixel scale as the brazier (prop ART_SCALE)
const GROUND_FIRE_FPS := 12.0

var rival := "knife"
var host: Node = null
var home := 0                    # spacing among waiting rivals
var r_mode := "wait"             # wait, warn, attack, winded
var r_time := 0.0
var r_cd := 0.0
var r_dir := -1
var r_target := Vector2.ZERO
var r_from := Vector2.ZERO
var r_hit := false
var r_lift := 0.0
var r_clock := 0.0
var block_flash := 0.0
# Hazards outlive the throw: they keep going if the thrower is hit, and vanish
# when the thrower is defeated (clear_hazards).
var knife_on := false
var knife_pos := Vector2.ZERO
var knife_dir := 1
var bottle_on := false
var bottle_t := 0.0
var bottle_pos := Vector2.ZERO
var fire_on := false
var fire_t := 0.0
var fire_at := Vector2.ZERO
var _fx: Node2D


func _ready() -> void:
	_fx = Node2D.new()
	_fx.top_level = true
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx.draw.connect(_draw_fx)
	add_child(_fx)


func configure_rival(id: String, slot: int) -> void:
	rival = id
	home = slot
	r_cd = 0.48 * float(slot)
	# Kit enemies (Level 3 crabs, Level 4 citrus) carry their own status strips.
	crab = CRAB_IDS_LOCAL.has(id) or CITRUS_IDS_LOCAL.has(id) or BUTTER_IDS_LOCAL.has(id) or TMN_IDS_LOCAL.has(id) or id == "overbaked"
	if id == "overbaked":
		summon_t = SUMMON_TIME
	freeze_art_drawn = FREEZE_LOOP_IDS.has(id)
	if crab:
		for k in ["burn", "rosa_burn", "freeze", "extra", "attack", "getup"]:
			var path := "res://enemies/%s/%s.png" % [id, k]
			if ResourceLoader.exists(path):
				crab_sheets[k] = load(path)
		# Mark (Dec 29): Kane's ice-on-legs frost sprite in place of the ice block.
		var frost_path := "res://fx/status/frost/%s_frost.png" % id
		if crab_sheets.has("freeze") and ResourceLoader.exists(frost_path):
			crab_sheets["freeze"] = load(frost_path)


func is_crab() -> bool:
	return crab


# Underground (sand creeper digging) or clamped on an ankle (snapper): no hits land.
func untargetable() -> bool:
	return (rival == "sand_creeper" and r_mode == "warn") or r_mode == "latched" or summon_t > 0.0


# Extra damage on top of the host's enemy damage for this contact.
func contact_bonus() -> int:
	return 1 if last_contact in ["fiddler", "slam", "grate", "squeeze", "knife", "churn", "static", "ram", "slate", "uppercut", "bash", "gallop"] else 0


# Flying enemies (croissant, lemon drop) skip slicks and floor hazards.
func is_flying() -> bool:
	return rival == "croissant" or rival == "drop"


# Fire on a crab: the knockdown is the host's; the crab shows its own burn loop.
func crab_burn(green: bool) -> void:
	crab_hot = CRAB_HOT
	crab_hot_green = green


# Snapper: the host accepted the latch. The crab rides the hero's ankle.
func start_latch() -> void:
	r_mode = "latched"
	r_time = 0.0
	self_modulate.a = 0.0


func release_latch() -> void:
	if r_mode == "latched":
		self_modulate.a = 1.0
		_recover()
		r_cd = 1.1


func is_latched() -> bool:
	return r_mode == "latched"


func spec() -> Dictionary:
	return KIND[rival]


# Busy with a turn: warning, attacking, or a hazard of its own still live.
func rival_is_active() -> bool:
	return r_mode == "warn" or r_mode == "attack" or r_mode == "latched" or knife_on or bottle_on or fire_on or nut_on or fruit_on or spit_on


# The Blocker's guard is up while he is on his feet and not mid-swing.
func guard_up() -> bool:
	if rival == "lockjaw":
		return r_mode == "warn" and guard_broken <= 0.0 and not _status_busy()
	if rival == "pearl":
		return r_mode == "warn" and r_time > float(spec()["warn"]) * 0.62 and not _status_busy()
	return (rival == "blocker" or rival == "blue_shell") and guard_broken <= 0.0 and (r_mode == "wait" or r_mode == "warn") and not _status_busy()


# Guard break: three blocked hits in a row (each within GUARD_CHAIN of the last)
# knock the Blocker's guard open. He reels, and stays open for GUARD_BREAK.
const GUARD_HITS := 3
const GUARD_CHAIN := 1.2
const GUARD_BREAK := 1.3
var guard_broken := 0.0
var guard_break_flash := 0.0
var _blocks := 0
var _last_block := -99.0


# Called by demo when this hit was blocked. Returns true if it broke the guard.
func register_block() -> bool:
	if rival == "pearl":
		# The parry: she skips the rest of her wind-up and counters.
		r_time = minf(r_time, 0.1)
		return false
	if r_clock - _last_block < 0.08:
		return false   # same swing reported twice
	if r_clock - _last_block > GUARD_CHAIN:
		_blocks = 0
	_last_block = r_clock
	_blocks += 1
	if _blocks < GUARD_HITS:
		return false
	_blocks = 0
	guard_broken = GUARD_BREAK
	guard_break_flash = 0.3
	r_cd = maxf(r_cd, GUARD_BREAK)
	if r_mode == "warn":
		_recover()
	stagger(0.5, true)
	return true


func facing_dir() -> int:
	return 1 if flip_h else -1


func show_block() -> void:
	block_flash = 0.16


func clear_hazards() -> void:
	knife_on = false
	bottle_on = false
	fire_on = false
	nut_on = false
	fruit_on = false
	spit_on = false
	if is_instance_valid(_fx):
		_fx.queue_redraw()


func _status_busy() -> bool:
	return is_shocked() or is_frozen() or is_rift_held() or is_legion_grabbed() \
		or (reaction != null and reaction.is_active()) or recovery_delay > 0.0 or stunned > 0.0 or down


func _set_pose(idx: int) -> void:
	texture = punch_sheet
	_use_layout(lay_punch)
	frame = clampi(idx, 0, 3)
	_sync_archetype_material()


func advance(dt: float, player: Vector2, goal: Vector2, wall_bounds: Vector2 = Vector2(-1e9, 1e9), clamp_x: bool = false) -> bool:
	r_clock += dt
	r_cd -= dt
	block_flash = maxf(0.0, block_flash - dt)
	guard_broken = maxf(0.0, guard_broken - dt)
	guard_break_flash = maxf(0.0, guard_break_flash - dt)
	if summon_t > 0.0:
		# Rising out of the summon circle: summon pose, a little bob, no fighting.
		summon_t = maxf(0.0, summon_t - dt)
		texture = walk_sheet
		_use_layout(lay_walk)
		frame = 1
		var u := 1.0 - summon_t / SUMMON_TIME
		self_modulate.a = clampf(u / 0.39, 0.0, 1.0)
		r_lift = sin(clampf((u - 0.39) / 0.61, 0.0, 1.0) * PI) * 12.0
		_fx.queue_redraw()
		return false
	var hazard_hit := _step_hazards(dt, player, wall_bounds)
	if _status_busy():
		# Hit, knocked down, frozen, shocked or grabbed: the body attack stops
		# (a knife or fire already out keeps going).
		# (A latched snapper that gets frozen, shocked or grabbed lets go; the
		# host sees is_latched() go false and frees the hero.)
		if r_mode == "warn" or r_mode == "attack" or r_mode == "winded" or r_mode == "latched":
			_recover()
		r_lift = 0.0
		if crab:
			self_modulate.a = 1.0
		var landed_base: bool = super.advance(dt, player, goal, wall_bounds, clamp_x)
		_crab_overlay(dt)
		_fx.queue_redraw()
		return landed_base or hazard_hit
	modulate = Color("ffb347") if guard_break_flash > 0.0 else (Color("70caff") if block_flash > 0.0 else base_tint)
	if not get_meta("entered", true):
		# Walk in to a point inside the walls (an approach spot beside a player
		# at the wall can sit outside them, and a rival only fights once in).
		var inside := goal
		if wall_bounds.x > -1e8:
			inside.x = clampf(goal.x, wall_bounds.x + 16.0, wall_bounds.y - 16.0)
		walk_to(inside, dt)
		_fx.queue_redraw()
		return hazard_hit
	if r_mode == "latched":
		# The host moves the hero; the crab just rides along out of sight.
		r_time += dt
		position = player + latch_follow
		_fx.queue_redraw()
		return hazard_hit
	var hit := false
	match r_mode:
		"wait": _wait(dt, player, wall_bounds)
		"warn": _warn(dt, player)
		"attack": hit = _attack(dt, player, wall_bounds)
		"winded":
			_set_pose(0)
			r_time -= dt
			if r_time <= 0.0:
				_recover()
	offset = lay_punch[2] - Vector2(0, r_lift / maxf(0.1, absf(scale.y))) if texture == punch_sheet else offset
	_crab_overlay(dt)
	_fx.queue_redraw()
	return hit or hazard_hit


# Crab status art: the burn loop after fire (orange or Rosa's green), and the
# freeze strip while frozen. Drawn over whatever pose the body code picked.
func _crab_overlay(dt: float) -> void:
	if not crab:
		return
	crab_hot = maxf(0.0, crab_hot - dt)
	# Drawn get-up (4 frames) over the reaction's own recovery window, so the
	# timing is unchanged: push up, kneel, rise, stand.
	if crab_sheets.has("getup") and reaction != null and reaction.is_recovering() and not is_frozen():
		var window: float = maxf(0.01, reaction.profile.getup_kneel_threshold)
		var u := clampf(1.0 - reaction.down_timer / window, 0.0, 0.999)
		texture = crab_sheets["getup"]
		hframes = 4
		vframes = 1
		frame = int(u * 4.0)
		offset = lay_walk[2]
		rotation = 0.0
		return
	var key := ""
	if is_frozen():
		key = "freeze"
	elif crab_hot > 0.0:
		key = "rosa_burn" if crab_hot_green else "burn"
	if key == "" or not crab_sheets.has(key):
		if (rival == "drop" or rival == "croissant") and r_mode != "attack" and not _status_busy():
			offset.y = lay_walk[2].y - (DROP_HOVER + sin(r_clock * 5.0) * 6.0) / maxf(0.1, absf(scale.y))
		return
	texture = crab_sheets[key]
	hframes = 4
	vframes = 1
	if key == "freeze":
		frame = int(r_clock * 6.0) % 4 if freeze_art_drawn else 3
	else:
		frame = int(r_clock * 8.0) % 4
	offset = lay_walk[2]


func _wait(dt: float, player: Vector2, bounds: Vector2) -> void:
	var gap := player - position
	var side := 1 if gap.x >= 0.0 else -1
	var can_go: bool = r_cd <= 0.0 and host != null and host.has_method("rival_can_start") and host.rival_can_start(self)
	# The Blocker keeps facing his way, so you can cross behind his guard.
	if (rival != "blocker" and rival != "blue_shell") or absf(gap.x) > 150.0 or (can_go and r_cd < -2.0):
		flip_h = side > 0
	var target := player - Vector2(side * float(spec()["standoff"]), 0.0)
	if not can_go:
		target = player + Vector2(-side * (160.0 + 38.0 * home), 60.0 * sin(r_clock * 2.0 + home * 2.0))
	if rival == "pip" and can_go and absf(gap.x) > float(spec()["range"]) + 38.0:
		target.y = player.y + (51.0 if home % 2 == 0 else -51.0)
		if target.y > STREET_Y.y or target.y < STREET_Y.x:
			target.y = player.y - (target.y - player.y)
	target = Vector2(clampf(target.x, bounds.x, bounds.y), clampf(target.y, STREET_Y.x, STREET_Y.y))
	var facing_ok := (rival != "blocker" and rival != "blue_shell") or (side > 0) == flip_h
	# The creeper digs from a distance and needn't line up first.
	var lined := absf(gap.y) < LANE_ALIGN or rival == "sand_creeper"
	if can_go and lined and absf(gap.x) < float(spec()["range"]) and facing_ok:
		r_mode = "warn"
		r_time = float(spec()["warn"])
		r_target = player
		r_dir = side
		flip_h = side > 0
		r_from = position
		r_hit = false
		ob_ranged = rival == "overbaked" and absf(gap.x) > 170.0
		if host.has_method("rival_started"):
			host.rival_started(self)
		_set_pose(1)
	elif target.distance_to(position) > 3.0:
		var keep := walk_speed
		walk_speed = 104.0 if can_go else 52.0
		walk_to(target, dt)
		walk_speed = keep
	else:
		_set_pose(0)


func _warn(dt: float, player: Vector2) -> void:
	_set_pose(1)
	match rival:
		"sand_creeper":
			# Burrowing: out of sight, a sand trail heading for the marked spot.
			self_modulate.a = 0.0
			position = position.move_toward(r_target, DIG_SPEED * dt)
		"ghost":
			self_modulate.a = 0.38
		"drop", "croissant":
			# Flies over the marked spot, still up high.
			position = position.move_toward(r_target, DROP_SPEED * dt)
			r_lift = DROP_HOVER
		"overbaked":
			# Fist up for the slam, or cheeks full of chocolate.
			if crab_sheets.has("attack"):
				texture = crab_sheets["attack"]
				hframes = 4
				vframes = 1
				frame = 1 if ob_ranged else 0
		"belle":
			# Horns down, lane locked: she'll charge straight along it.
			if crab_sheets.has("attack"):
				texture = crab_sheets["attack"]
				hframes = 4
				vframes = 1
				frame = 0
			r_lift = float(int(r_clock * 10.0) % 2) * 2.0
	r_time -= dt
	if r_time <= 0.0:
		r_mode = "attack"
		r_time = 0.0
		match rival:
			"knife":
				knife_on = true
				knife_dir = r_dir
				knife_pos = position + Vector2(61.0 * r_dir, 0.0)
			"bottle":
				bottle_on = true
				bottle_t = 0.0
				bottle_pos = position
			"sand_creeper", "ghost":
				self_modulate.a = 1.0
			"punk", "toast":
				fruit_on = true
				fruit_t = 0.0
				fruit_from = position + Vector2(41.0 * r_dir, 0.0)
				fruit_at = r_target
			"overbaked":
				if ob_ranged:
					spit_on = true
					spit_t = 0.0
					spit_dir = r_dir
					spit_pos = position + Vector2(41.0 * r_dir, 0.0)
			"whip":
				spit_on = true
				spit_t = 0.0
				spit_dir = r_dir
				spit_pos = position + Vector2(41.0 * r_dir, 0.0)
			"belle":
				r_lift = 0.0
				set_meta("charge_id", int(get_meta("charge_id", 0)) + 1)
			"pucker":
				spit_on = true
				spit_t = 0.0
				spit_dir = r_dir
				spit_pos = position + Vector2(41.0 * r_dir, 0.0)
			"coconut":
				var gap0 := player - position
				crab_slam = absf(gap0.y) < 22.0 and absf(gap0.x) < SLAM_RANGE
				if not crab_slam:
					nut_on = true
					nut_t = 0.0
					nut_crack = -1.0
					nut_from = position + Vector2(46.0 * r_dir, 0.0)
					nut_at = r_target


func _attack(dt: float, player: Vector2, bounds: Vector2) -> bool:
	r_time += dt
	var gap := player - position
	var hit := false
	match rival:
		"knife", "bottle":
			_set_pose(2 if r_time < 0.3 else 3)
			if r_time >= 0.36:
				_recover()
		"blocker":
			_set_pose(2)
			var fwd := gap.x * r_dir
			if not r_hit and absf(gap.y) < 22.0 and fwd >= 0.0 and fwd < BLOCKER_REACH:
				r_hit = true
				hit = true
				last_contact = "blocker"
			if r_time > BLOCKER_ACTIVE:
				_recover()
		"acrobat":
			_set_pose(2)
			var f := minf(1.0, r_time / LEAP_TIME)
			position = r_from.lerp(r_target, f)
			r_lift = sin(PI * f) * LEAP_PEAK
			if not r_hit and f > 0.56 and position.distance_to(player) < LEAP_HIT:
				r_hit = true
				hit = true
				last_contact = "acrobat"
			if f >= 1.0:
				r_lift = 0.0
				_recover()
		"red_snapper":
			_set_pose(2 if r_time < 0.16 else 3)
			var fwd := gap.x * r_dir
			if not r_hit and r_time < 0.22 and absf(gap.y) < 22.0 and fwd > -12.0 and fwd < 62.0:
				r_hit = true
				hit = true
				last_contact = "snapper"
				latch_follow = Vector2(-r_dir * 23.0, 0.0)
			if r_time > 0.31:
				_recover()
		"blue_shell":
			_set_pose(2)
			if r_time < 0.17:
				_trail(dt, Color(0.7, 0.85, 1.0, 0.5))
				position.x = clampf(position.x + r_dir * SHELL_LUNGE * dt, bounds.x, bounds.y)
			var fwd2 := (player - position).x * r_dir
			if not r_hit and absf(gap.y) < 22.0 and fwd2 >= -10.0 and fwd2 < 85.0:
				r_hit = true
				hit = true
				last_contact = "shell"
			if r_time > 0.36:
				_recover()
		"sand_creeper":
			_set_pose(2)
			r_lift = sin(PI * minf(1.0, r_time / 0.36)) * 50.0
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 74.0:
				r_hit = true
				hit = true
				last_contact = "creeper"
			if r_time > 0.5:
				r_lift = 0.0
				_recover()
		"coconut":
			_set_pose(2 if r_time < 0.16 else 3)
			if crab_slam and not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < SLAM_RANGE and gap.x * r_dir > -15.0:
				r_hit = true
				hit = true
				last_contact = "slam"
			if r_time > 0.3:
				_recover()
		"fiddler":
			if r_hit and r_time < 0.45 and crab_sheets.has("extra"):
				texture = crab_sheets["extra"]
				hframes = 4
				vframes = 1
				frame = 0 if r_time < 0.21 else 1
			else:
				_set_pose(2)
			var fwd3 := gap.x * r_dir
			if not r_hit and r_time < 0.2 and absf(gap.y) < 22.0 and fwd3 > -12.0 and fwd3 < 86.0:
				r_hit = true
				hit = true
				last_contact = "fiddler"
			if r_time > 0.5:
				_recover()
		"ghost":
			_set_pose(2)
			if r_time < GHOST_DASH_TIME:
				_trail(dt, Color(0.75, 0.9, 1.0, 0.5))
				position.x = clampf(position.x + r_dir * GHOST_DASH * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and absf(gap.y) < 24.0 and absf(gap.x) < 54.0:
				r_hit = true
				hit = true
				last_contact = "ghost"
			if r_time > GHOST_DASH_TIME + 0.2:
				_recover()
		"lemon_head":
			_set_pose(2)
			if r_time < 0.24:
				_trail(dt, Color(1.0, 0.95, 0.5, 0.5))
				position.x = clampf(position.x + r_dir * HEADBUTT_SPEED * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 58.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "headbutt"
			if r_time > 0.48:
				_recover()
		"punk", "pucker":
			_set_pose(2 if r_time < 0.2 else 3)
			if r_time >= 0.42:
				_recover()
		"zester":
			_set_pose(2 if r_time < 0.16 else 3)
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 105.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "grate"
			if r_time > 0.3:
				_recover()
		"rolling":
			_set_pose(1 + int(r_time * 17.0) % 2 if r_time < ROLL_TIME else 3)
			if r_time < ROLL_TIME:
				_trail(dt, Color(1.0, 0.95, 0.5, 0.5))
				position.x = clampf(position.x + r_dir * ROLL_SPEED * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 59.0:
				r_hit = true
				hit = true
				last_contact = "roll"
			if r_time > ROLL_TIME + 0.16:
				_recover()
		"squeeze":
			if r_hit and r_time < SQUEEZE_HOLD and crab_sheets.has("extra"):
				texture = crab_sheets["extra"]
				hframes = 4
				vframes = 1
				frame = 0 if r_time < 0.34 else 1
			else:
				_set_pose(2)
			var fwd4 := gap.x * r_dir
			if not r_hit and r_time < 0.2 and absf(gap.y) < 26.0 and fwd4 > -36.0 and fwd4 < 90.0:
				r_hit = true
				hit = true
				last_contact = "squeeze"
			if r_time > SQUEEZE_HOLD + 0.1:
				_recover()
		"drop":
			_set_pose(2 if r_time < 0.14 else 3)
			r_lift = DROP_HOVER * maxf(0.0, 1.0 - r_time / 0.14)
			if not r_hit and r_time >= 0.1 and absf(gap.y) < 26.0 and absf(gap.x) < 60.0:
				r_hit = true
				hit = true
				last_contact = "acid"
			if r_time > 0.3:
				r_lift = 0.0
				_recover()
		"snap", "feedback", "dead_air", "big_rig", "cut", "pearl", "pip", "collector", "lockjaw", "brimstone":
			var st: Array = TMN_STRIKE[rival]
			var active: float = st[0]
			_set_pose(2 if r_time < active else 3)
			if r_time < active:
				if float(st[1]) > 0.0:
					if rival != "cut":
						_trail(dt, Color(0.55, 0.95, 1.0, 0.45) if rival == "dead_air" else Color(1.0, 0.8, 0.45, 0.5))
					position.x = clampf(position.x + r_dir * float(st[1]) * dt, bounds.x, bounds.y)
				gap = player - position
				var reach: float = st[2]
				if rival == "feedback":
					reach *= minf(1.0, r_time / 0.13)
				elif rival == "collector":
					reach *= clampf(r_time / 0.17, 0.23, 1.0)
				var fwd := gap.x * r_dir
				if not r_hit and absf(gap.y) < 24.0 and fwd >= -16.0 and fwd <= reach:
					r_hit = true
					hit = true
					last_contact = TMN_CONTACT[rival]
			if rival == "pip":
				r_lift = roundf(42.0 * sin(PI * minf(1.0, r_time / active))) if r_time < active else 0.0
			if rival == "brimstone" and r_time < active:
				texture = BRIM_GALLOP_SHEET
				hframes = 4
				vframes = 2
				frame = int(r_time * 12.5) % 8
			if r_time > active + 0.56:
				r_lift = 0.0
				_recover()
		"overbaked":
			if crab_sheets.has("attack"):
				texture = crab_sheets["attack"]
				hframes = 4
				vframes = 1
				frame = 3 if ob_ranged else 2
			if not ob_ranged and not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 102.0 and gap.x * r_dir >= -12.0:
				r_hit = true
				hit = true
				last_contact = "choc_slam"
			if r_time >= 0.39:
				_recover()
		"stick":
			_set_pose(2 if r_time < 0.24 else 3)
			if r_time < 0.24:
				_trail(dt, Color(1.0, 0.95, 0.6, 0.5))
				position.x = clampf(position.x + r_dir * STICK_SLIDE * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 58.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "tackle"
			if r_time > 0.48:
				_recover()
		"toast", "whip":
			_set_pose(2 if r_time < 0.2 else 3)
			if r_time >= 0.42:
				_recover()
		"spreader":
			_set_pose(2 if r_time < 0.16 else 3)
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 105.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "knife"
			if r_time > 0.3:
				_recover()
		"belle":
			if crab_sheets.has("attack"):
				texture = crab_sheets["attack"]
				hframes = 4
				vframes = 1
				frame = (1 + int(r_time * 10.0) % 2) if r_time < BELLE_TIME else 3
			if r_time < BELLE_TIME:
				_trail(dt, Color(1.0, 0.6, 0.45, 0.5))
				var nx := clampf(position.x + r_dir * BELLE_CHARGE * dt, bounds.x, bounds.y)
				var blocked := nx == position.x
				if host != null and host.has_method("ice_blocks") and host.ice_blocks(position, nx):
					blocked = true
				if blocked:
					r_time = BELLE_TIME
				else:
					position.x = nx
					if host != null and host.has_method("belle_trample"):
						host.belle_trample(self)
			gap = player - position
			if not r_hit and r_time < BELLE_TIME and absf(gap.y) < 26.0 and absf(gap.x) < 78.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "charge"
			if r_time > BELLE_TIME + 0.8:
				_recover()
		"bruiser":
			_set_pose(2 if r_time < 0.25 else 3)
			if r_time < 0.25:
				position.x = clampf(position.x + r_dir * BRUISER_RUSH * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and r_time >= 0.2 and absf(gap.y) < 26.0 and absf(gap.x) < 109.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "churn"
			if r_time > 0.54:
				_recover()
		"croissant":
			_set_pose(2 if r_time < 0.14 else 3)
			r_lift = DROP_HOVER * maxf(0.0, 1.0 - r_time / 0.14)
			if not r_hit and r_time >= 0.1 and absf(gap.y) < 26.0 and absf(gap.x) < 60.0:
				r_hit = true
				hit = true
				last_contact = "dive"
			if r_time > 0.3:
				r_lift = 0.0
				_recover()
		"charger":
			_set_pose(2)
			_trail(dt)
			position.x += r_dir * RUSH_SPEED * dt
			gap = player - position
			if not r_hit and absf(gap.y) < RUSH_HIT.y and absf(gap.x) < RUSH_HIT.x:
				r_hit = true
				hit = true
				last_contact = "charger"
			if position.x <= bounds.x or position.x >= bounds.y:
				position.x = clampf(position.x, bounds.x, bounds.y)
				r_mode = "winded"          # stands winded: punish window
				r_time = WINDED
	return hit


func _recover() -> void:
	if crab:
		self_modulate.a = 1.0
		crab_slam = false
	r_mode = "wait"
	r_cd = COOLDOWN
	r_time = 0.0
	r_lift = 0.0
	r_hit = false


func _step_hazards(dt: float, player: Vector2, bounds: Vector2) -> bool:
	var hit := false
	if knife_on:
		knife_pos.x += knife_dir * KNIFE_SPEED * dt
		if absf(knife_pos.x - player.x) < KNIFE_HIT.x + dt * 275.0 and absf(knife_pos.y - player.y) < KNIFE_HIT.y:
			hit = true
			last_contact = "knife"
			knife_on = false
		elif knife_pos.x < bounds.x - 480.0 or knife_pos.x > bounds.y + 480.0:
			knife_on = false
	if bottle_on:
		bottle_t += dt
		var f := minf(1.0, bottle_t / LOB_TIME)
		if f >= 1.0:
			bottle_on = false
			fire_on = true
			fire_t = FIRE_TIME
			fire_at = r_target
	if fruit_on:
		fruit_t += dt
		var fp := fruit_from.lerp(fruit_at, minf(1.0, fruit_t / FRUIT_TIME))
		if fruit_t > 0.51 and absf(fp.x - player.x) < 31.0 and absf(fp.y - player.y) < 26.0:
			hit = true
			last_contact = "toast_hit" if rival == "toast" else "acid"
			fruit_on = false
			_splash(fp)
		elif fruit_t >= FRUIT_TIME:
			fruit_on = false
			_splash(fp)
	if spit_on:
		spit_t += dt
		spit_pos.x += spit_dir * (CREAM_SPEED if rival == "whip" else (CHOC_SPEED if rival == "overbaked" else SPIT_SPEED)) * dt
		if absf(spit_pos.x - player.x) < 31.0 and absf(spit_pos.y - player.y) < 26.0:
			hit = true
			last_contact = "cream" if rival == "whip" else ("choc" if rival == "overbaked" else "acid")
			spit_on = false
			_splash(spit_pos)
		elif spit_t >= SPIT_TIME:
			spit_on = false
			_splash(spit_pos)
	if splash_t >= 0.0:
		splash_t += dt
		if splash_t > 0.42:
			splash_t = -1.0
	if nut_on:
		nut_t += dt
		if nut_t >= NUT_TIME and nut_crack < 0.0:
			nut_crack = 0.0
			if absf(player.x - nut_at.x) < NUT_HIT.x and absf(player.y - nut_at.y) < NUT_HIT.y:
				hit = true
				last_contact = "nut"
		if nut_crack >= 0.0:
			nut_crack += dt
			if nut_crack > 0.4:
				nut_on = false
	if fire_on:
		fire_t -= dt
		if absf(player.x - fire_at.x) < FIRE_HALF.x and absf(player.y - fire_at.y) < FIRE_HALF.y:
			hit = true             # the host's hurt grace spaces the damage out
			last_contact = "fire"
		if fire_t <= 0.0:
			fire_on = false
	return hit


# Kane's warning art (enemies/fx): telegraph line (4 x 128x16, tiles),
# target ring (6 x 128x128, radius 58) and the warning mark over the head
# (4 x 48x48). All at 10 fps; same tells, same timing.
const WARN_RING := preload("res://enemies/fx/attack_warning_ring.png")
const WARN_LINE := preload("res://enemies/fx/telegraph_line.png")
const WARN_MARK := preload("res://enemies/fx/warning_slash.png")


func _warn_frame(n: int) -> int:
	return int(Time.get_ticks_msec() / 100) % n


func _warn_ring(at: Vector2, sc: float) -> void:
	var k := sc
	_fx.draw_texture_rect_region(WARN_RING, Rect2(at - Vector2(64.0 * k, 64.0 * k * 0.32), Vector2(128.0 * k, 128.0 * k * 0.32)), Rect2(_warn_frame(6) * 128, 0, 128, 128))


func _warn_line(from: Vector2, to_x: float, sc: float) -> void:
	var dir := signf(to_x - from.x)
	var length := absf(to_x - from.x)
	var h := 16.0 * sc
	var f := _warn_frame(4)
	var done := 0.0
	while done < length - 0.5:
		var seg := minf(128.0, length - done)
		var x0 := from.x + dir * done
		var rx := x0 if dir > 0.0 else x0 - seg
		_fx.draw_texture_rect_region(WARN_LINE, Rect2(Vector2(rx, from.y - h * 0.5), Vector2(seg, h)), Rect2(f * 128, 0, seg, 16))
		done += seg


# Telegraphs and hazards, drawn in world space.
func _draw_fx() -> void:
	var sc := absf(scale.y) if scale.y != 0.0 else 1.0
	if crab:
		_draw_crab_fx(sc)
	if r_mode == "warn" and rival != "sand_creeper":
		if rival == "knife" or rival == "charger":
			var end_x := position.x + float(r_dir) * 1400.0
			_warn_line(position, end_x, sc)
		elif rival == "acrobat" or rival == "bottle" or rival == "coconut":
			_warn_ring(r_target, sc)
		var mark_at := position - Vector2(0.0, 128.0 * sc)
		_fx.draw_texture_rect_region(WARN_MARK, Rect2(mark_at - Vector2(24, 24), Vector2(48, 48)), Rect2(_warn_frame(4) * 48, 0, 48, 48))
	if bottle_on:
		var f := minf(1.0, bottle_t / LOB_TIME)
		_warn_ring(r_target, sc)
		var b := r_from.lerp(r_target, f) - Vector2(0.0, (72.0 * (1.0 - f) + 110.0 * sin(PI * f)) * sc)
		_fx.draw_line(b, b + Vector2(13.0, -16.0) * sc, Color("160e22"), 7.0 * sc)
		_fx.draw_line(b, b + Vector2(13.0, -16.0) * sc, Color("59cb8c"), 4.0 * sc)
	if knife_on:
		var q := knife_pos - Vector2(0.0, 66.0 * sc)
		_fx.draw_line(q, q + Vector2(knife_dir * 20.0 * sc, 0.0), Color.WHITE, 3.0)
		_fx.draw_line(q, q - Vector2(knife_dir * 8.0 * sc, 0.0), Color("a66f45"), 4.0)
	if fire_on:
		# The brazier's own flames (props/ground_fire.png, cut from its fire
		# loop): two copies at the brazier's pixel scale, one mirrored and a
		# frame out of step, covering the patch. They rise in as the bottle
		# smashes and die down over the last 0.3 s.
		var age := FIRE_TIME - fire_t
		var grow := clampf(age / 0.15, 0.35, 1.0) * clampf(fire_t / 0.3, 0.0, 1.0)
		var px := GROUND_FIRE_SCALE * sc
		var fw := GROUND_FIRE_FRAME.x * px
		var fh := GROUND_FIRE_FRAME.y * px * grow
		var f := int(r_clock * GROUND_FIRE_FPS) % 4
		for side in [-1, 1]:
			var ff: int = (f + (2 if side > 0 else 0)) % 4
			var src := Rect2(Vector2(ff * GROUND_FIRE_FRAME.x, 0.0), GROUND_FIRE_FRAME)
			var cx: float = fire_at.x + float(side) * fw * 0.24
			var dst := Rect2(Vector2(cx - fw * 0.5, fire_at.y + 3.0 * sc - fh), Vector2(fw, fh))
			if side > 0:
				_fx.draw_set_transform(Vector2(2.0 * cx, 0.0), 0.0, Vector2(-1.0, 1.0))   # mirror about cx
			_fx.draw_texture_rect_region(GROUND_FIRE, dst, src, Color(1, 1, 1, clampf(fire_t / 0.3, 0.0, 1.0)))
			_fx.draw_set_transform(Vector2.ZERO)


func _splash(at: Vector2) -> void:
	splash_t = 0.0
	splash_at = at


func _draw_citrus_fx(sc: float) -> void:
	if rival == "belle" and r_mode == "warn":
		for i in 42:
			var a0 := float(i) * TAU / 42.0
			var c0 := Color("ffef4a") if int(r_clock * 8.0) % 2 else Color("f15a11")
			_fx.draw_rect(Rect2(r_target + Vector2(cos(a0) * 41.0, 13.0 * sin(a0)) * sc, Vector2(5, 3) * sc), c0)
	if (rival == "drop" or rival == "croissant") and r_mode == "warn":
		for i in 42:
			var a := float(i) * TAU / 42.0
			var col := Color("ffef4a") if int(r_clock * 8.0) % 2 else Color("f15a11")
			_fx.draw_rect(Rect2(r_target + Vector2(cos(a) * 36.0, 13.0 * sin(a)) * sc, Vector2(5, 3) * sc), col)
	if fruit_on:
		var u := minf(1.0, fruit_t / FRUIT_TIME)
		var p := fruit_from.lerp(fruit_at, u)
		var y := p.y - (84.0 + 89.0 * sin(u * PI) - fruit_t * 85.0) * sc
		var f := int(fruit_t * 10.0) % 4
		if rival == "toast":
			_fx.draw_texture_rect_region(BUTTER_ART["toast"], Rect2(Vector2(p.x, y) - Vector2(24, 24) * sc, Vector2(48, 48) * sc), Rect2(f * 48, 0, 48, 48))
		else:
			_fx.draw_texture_rect_region(CITRUS_ART["fruit"], Rect2(Vector2(p.x, y) - Vector2(20, 20) * sc, Vector2(40, 40) * sc), Rect2(f * 40, 0, 40, 40))
	if spit_on:
		var f2 := int(spit_t * 14.0) % 4
		_fx.draw_set_transform(spit_pos - Vector2(0.0, 43.0 * sc), 0.0, Vector2(-1.0 if spit_dir < 0 else 1.0, 1.0) * sc)
		if rival == "whip":
			_fx.draw_texture_rect_region(BUTTER_ART["cream"], Rect2(Vector2(-40, -32), Vector2(80, 64)), Rect2(f2 * 80, 0, 80, 64))
		elif rival == "overbaked":
			# A glob of chocolate with drips trailing behind.
			_fx.draw_circle(Vector2.ZERO, 9.0, Color("2a120b"))
			_fx.draw_circle(Vector2(-1, -1), 7.0, Color("6b3418"))
			_fx.draw_circle(Vector2(-3, -3), 2.0, Color("c98a4a"))
			for k in 3:
				_fx.draw_rect(Rect2(Vector2(-14.0 - k * 7.0, -2.0 + (k + f2) % 3), Vector2(4, 3)), Color("4a2210"))
		else:
			_fx.draw_texture_rect_region(CITRUS_ART["spit"], Rect2(Vector2(-36, -16), Vector2(72, 32)), Rect2(f2 * 72, 0, 72, 32))
		_fx.draw_set_transform(Vector2.ZERO)
	if splash_t >= 0.0:
		var f3 := mini(3, int(splash_t * 10.0))
		_fx.draw_texture_rect_region(CITRUS_ART["splash"], Rect2(splash_at - Vector2(80, 118) * sc, Vector2(160, 126) * sc), Rect2(f3 * 160, 0, 160, 126))


# The TMN tells (wind-up) and strikes, drawn over the enemy.
func _draw_tmn_fx(sc: float) -> void:
	var d := float(r_dir)
	var blink := int(r_clock * 14.0) % 2 == 0
	if r_mode == "warn":
		var u := clampf(1.0 - r_time / float(spec()["warn"]), 0.0, 1.0)
		match rival:
			"snap":
				# The camera lens glints, brighter as the flash nears.
				var c := position + Vector2(d * 24.0, -84.0) * sc
				var r := (3.0 + 7.0 * u) * sc
				var col := Color(1, 1, 1, 0.5 + 0.5 * u)
				_fx.draw_rect(Rect2(c - Vector2(r, 1.0 * sc), Vector2(2.0 * r, 2.0 * sc)), col)
				_fx.draw_rect(Rect2(c - Vector2(1.0 * sc, r), Vector2(2.0 * sc, 2.0 * r)), col)
			"feedback":
				# A loop of cyan cable swings by her microphone.
				var c2 := position + Vector2(d * 30.0, -70.0) * sc
				_fx.draw_arc(c2, (10.0 + 4.0 * sin(r_clock * 18.0)) * sc, r_clock * 9.0, r_clock * 9.0 + TAU * 0.8, 14, Color("46f3ff"), 2.0 * sc)
			"dead_air":
				# TV static fizzes around him.
				for k in 14:
					var a := float(k) * 2.4 + r_clock * 31.0
					var p := position + Vector2(cos(a) * 34.0, -62.0 + sin(a * 1.7) * 44.0) * sc
					_fx.draw_rect(Rect2(p, Vector2(4, 2) * sc), Color(0.85, 0.95, 1.0, 0.75) if (k + int(r_clock * 20.0)) % 3 else Color(0.2, 0.25, 0.3, 0.8))
			"big_rig":
				# His shoulder camera's light pulses.
				var c3 := position + Vector2(-d * 10.0, -122.0) * sc
				var pr := (4.0 + 3.0 * sin(r_clock * 22.0)) * sc
				_fx.draw_circle(c3, pr + 4.0 * sc, Color(1.0, 0.2, 0.15, 0.35))
				_fx.draw_circle(c3, pr, Color("ff3b2f") if blink else Color("ffd34a"))
			"collector":
				# The gold hook goes up.
				var hk := position + Vector2(d * 22.0, -104.0 - 8.0 * u) * sc
				_fx.draw_arc(hk, 7.0 * sc, PI * 0.1, PI * 1.3, 10, Color("ffcf4a"), 3.0 * sc)
			"brimstone", "pip":
				# Chevrons down the lane he's about to charge (Pip: a short dash).
				var length := 960.0 if rival == "brimstone" else 220.0
				var step := int(r_clock * 9.0) % 2
				for k in int(length / 58.0):
					var cx := position.x + d * (60.0 + k * 58.0) * sc
					var lit := (k + step) % 2 == 0
					var col := Color(1.0, 0.5 + 0.3 * float(lit), 0.1, 0.4 + 0.45 * float(lit))
					for j in 4:
						_fx.draw_rect(Rect2(cx + d * j * 3.0, position.y - 9.0 + j * 2.0, 4, 2), col)
						_fx.draw_rect(Rect2(cx + d * j * 3.0, position.y + 7.0 - j * 2.0, 4, 2), col)
			"lockjaw":
				# Braced: a guard glint on his fists.
				if blink:
					_fx.draw_rect(Rect2(position + Vector2(d * 40.0, -86.0) * sc, Vector2(6, 6) * sc), Color("fff3c0"))
			"cut":
				# The clapperboard opens wide.
				var c4 := position + Vector2(d * 34.0, -78.0) * sc
				var ang := -0.9 * u * d
				_fx.draw_line(c4, c4 + Vector2(d * 22.0, 0).rotated(ang) * sc, Color.WHITE, 3.0 * sc)
				_fx.draw_line(c4, c4 + Vector2(d * 22.0, 0).rotated(ang) * sc, Color("1b1b1b"), 1.0 * sc)
	elif r_mode == "attack":
		var st: Array = TMN_STRIKE[rival]
		if r_time >= float(st[0]):
			return
		match rival:
			"snap":
				# The flash: a white burst ahead of the camera.
				var f := 1.0 - r_time / float(st[0])
				var c := position + Vector2(d * 60.0, -78.0) * sc
				_fx.draw_circle(c, 46.0 * f * sc, Color(1, 1, 1, 0.75 * f))
				_fx.draw_circle(c, 22.0 * sc, Color(1, 1, 0.9, f))
			"feedback":
				# The cable lashes out along the lane.
				var reach := float(st[2]) * minf(1.0, r_time / 0.13)
				var a0 := position + Vector2(d * 26.0, -66.0) * sc
				var prev := a0
				for k in range(1, 13):
					var t := float(k) / 12.0
					var p := a0 + Vector2(d * reach * t, 8.0 * sin(t * 9.0 + r_clock * 30.0) * (1.0 - t) + 20.0 * t) * sc
					_fx.draw_line(prev, p, Color("123843"), 5.0 * sc)
					_fx.draw_line(prev, p, Color("46f3ff"), 2.0 * sc)
					prev = p
			"collector":
				# The hook flies down the lane on its chain, ahead of his hand.
				var reach2 := float(st[2]) * clampf(r_time / 0.17, 0.23, 1.0)
				var h0 := position + Vector2(d * 24.0, -74.0) * sc
				var h1 := position + Vector2(d * reach2, -46.0) * sc
				var n := int(reach2 / 9.0)
				for k in n:
					var p := h0.lerp(h1, float(k) / maxf(1.0, float(n)))
					_fx.draw_rect(Rect2(p - Vector2(1.5, 1.5) * sc, Vector2(3, 3) * sc), Color("c8952c") if k % 2 else Color("ffd860"))
				_fx.draw_arc(h1, 8.0 * sc, -PI * 0.5 if d > 0 else PI * 0.5, PI * 0.9 if d > 0 else PI * 1.9, 10, Color("ffcf4a"), 3.0 * sc)
			"cut":
				var c4 := position + Vector2(d * 34.0, -78.0) * sc
				_fx.draw_line(c4, c4 + Vector2(d * 22.0, 0) * sc, Color.WHITE, 3.0 * sc)
				for k in 4:
					_fx.draw_rect(Rect2(c4 + Vector2(d * (26.0 + k * 6.0), -10.0 + k * 6.0) * sc, Vector2(3, 3) * sc), Color("fff1a6"))


func _draw_crab_fx(sc: float) -> void:
	if rival == "overbaked" and r_mode == "warn":
		_fx.draw_string(ThemeDB.fallback_font, position - Vector2(4.0, 96.0 * sc), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("ff435d"))
	if TMN_IDS_LOCAL.has(rival):
		_draw_tmn_fx(sc)
	if CITRUS_IDS_LOCAL.has(rival) or BUTTER_IDS_LOCAL.has(rival):
		_draw_citrus_fx(sc)
		return
	if rival == "sand_creeper" and r_mode == "warn":
		var t: float = float(spec()["warn"]) - r_time
		var f := mini(3, int(t * 4.15))
		_fx.draw_texture_rect_region(CRAB_ART["sand"], Rect2(position - Vector2(64, 72) * sc, Vector2(128, 80) * sc), Rect2(f * 128, 0, 128, 80))
	if r_mode == "latched":
		var f2 := 2 + int(r_clock * 8.0) % 2
		var at := position - latch_follow * 0.3 + Vector2(0.0, -9.0)
		_fx.draw_set_transform(at, 0.0, Vector2(-1.0 if latch_follow.x > 0.0 else 1.0, 1.0) * sc)
		_fx.draw_texture_rect_region(CRAB_ART["latch"], Rect2(Vector2(-32, -30), Vector2(64, 48)), Rect2(f2 * 64, 0, 64, 48))
		_fx.draw_set_transform(Vector2.ZERO)
	if nut_on:
		var u := minf(1.0, nut_t / NUT_TIME)
		var p := nut_from.lerp(nut_at, u)
		var lift := (1.0 - u) * 53.0 + 79.0 * sin(u * PI)
		var f3 := 0 if nut_crack < 0.0 else clampi(1 + int(nut_crack * 8.0), 1, 3)
		if nut_crack < 0.0:
			_fx.draw_set_transform(nut_at, 0.0, Vector2(1.0, 0.32))
			_fx.draw_arc(Vector2.ZERO, 50.0 * sc, 0.0, TAU, 32, Color("ffb63b"), 3.0)
			_fx.draw_set_transform(Vector2.ZERO)
		_fx.draw_texture_rect_region(CRAB_ART["nut"], Rect2(p - Vector2(24.0, 40.0 + lift) * sc, Vector2(48, 48) * sc), Rect2(f3 * 48, 0, 48, 48))
