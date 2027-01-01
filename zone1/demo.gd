extends Node2D

# Scale ground travel only. Walk cycles use distance; combat uses real time.
const Characters := preload("res://characters.gd")
const PlayerInput := preload("res://player_input.gd")
const WALK_PACE := 0.85
const PLAYER_SPEED := Vector2(260, 145) * WALK_PACE
var follow_step := 2240.0
var feet := Vector2(152,397)
var hero := Sprite2D.new()
const BonkRainFx := preload("res://BonkRain/bonk_rain_fx.gd")
const BonkVolleyScript := preload("res://fx/bonk_volley.gd")
# Every BONK Rain drops 8 rocks: 4 homing on the nearest enemies (sharing when
# there are fewer) and 4 on random spots of the street. A lone rock matches
# Credits' BONK; stacked hits top out at Bowman's and E-Va's 4 per cast.
const BONK_RAIN_DAMAGE := 2
const BONK_RAIN_MAX_PER_ENEMY := 4
const BONK_RAIN_LOCKED := 4
const BONK_RAIN_RANDOM := 4
const BOSS_BONK_CAPS := {"miniboss": 0.15, "boss": 0.05}
var mags_sprite := preload("res://Mags/mags.gd").new()
var mags_bonk_rain = BonkRainFx.new()
# Enter2Credits BONK V2 barrage (test only until Kane's cast sheet; fx/bonk_volley.gd).
var bonk_volley: Node2D = null
var coop_bonk_rains: Dictionary = {}
var _bonk_rain_cast_counter := 0
var _bonk_rain_cast_id := ""
var _bonk_rain_cast_damage: Dictionary = {}
var comet_sprite := preload("res://Comet/comet.gd").new()
const CometBeastFx := preload("res://Comet/beast_fx.gd")
var comet_beast = CometBeastFx.new()
var coop_comet_beasts: Dictionary = {}
var _comet_beast_cast_counter := 0
var _comet_beast_boss_damage: Dictionary = {}
var _comet_beast_shockwave_hits: Dictionary = {}
const HolyLightFx := preload("res://Bowman/holy_light_fx.gd")
const HOLY_LIGHT_TICK_DAMAGE := 1
const HOLY_LIGHT_FREEZE_DURATION := 2.0
const HOLY_LIGHT_MINIBOSS_FREEZE := 1.0
const HOLY_LIGHT_BOSS_FREEZE := 0.5
var bowman_sprite := preload("res://Bowman/bowman.gd").new()
var bowman_holy_light = HolyLightFx.new()
var coop_holy_lights: Dictionary = {}
var _holy_light_cast_counter := 0
var _holy_light_cast_id := ""
var _holy_light_cast_damage: Dictionary = {}
var eva_sprite := preload("res://EVa/eva.gd").new()
const NullRiftFx := preload("res://EVa/null_rift_fx.gd")
const NULL_RIFT_TICK_DAMAGE := 1
var eva_null_rift = NullRiftFx.new()
var coop_null_rifts: Dictionary = {}
var _null_rift_cast_counter := 0
# Enemies consumed by any Null Rift: instance id -> {enemy, ctrl, credited}.
var _rift_sinking: Dictionary = {}
var kyubi_sprite := preload("res://Kyubi/kyubi.gd").new()
const KyubiLegionFx := preload("res://Kyubi/legion_fx.gd")
var kyubi_legion = KyubiLegionFx.new()
var coop_kyubi_legions: Dictionary = {}
var _kyubi_legion_cast_counter := 0
var kyubi_struck := {}
var daggers: Array[Dictionary] = []
const IdleAnimFx := preload("res://idle_anim_fx.gd")
const HeroDash := preload("res://hero_dash.gd")
var dash = HeroDash.new()
var idle_anim = IdleAnimFx.new()
var actor := Node2D.new()
var character_id: String = Characters.ENTER2CREDITS_ID
var player_inputs: Array = [PlayerInput.create_default(0, false)]
var toss := preload("res://coin/toss.gd").new()
var support := preload("res://rosa/support.gd").new()
var lilreaper := preload("res://lilreaper/support.gd").new()
var raelin := preload("res://raelin/support.gd").new()
var rayn := preload("res://rayn/support.gd").new()
var exa := preload("res://exa/support.gd").new()
var shyver := preload("res://shyver/support.gd").new()
var cora := preload("res://cora/support.gd").new()
var saber := preload("res://saber/support.gd").new()
var jc := preload("res://jc/support.gd").new()
var jes := preload("res://jes/support.gd").new()
var nachtnova := preload("res://nachtnova/support.gd").new()
var mango := preload("res://mango/support.gd").new()
var bones := preload("res://bones/support.gd").new()
var tulcavaryar := preload("res://tulcavaryar/support.gd").new()
var sylas := preload("res://sylas/support.gd").new()
var ember_shade := preload("res://embershade/support.gd").new()
var nodoka := preload("res://nodoka/support.gd").new()
var tyrak := preload("res://tyrak/support.gd").new()
var equipped_support: Node = null
var _pending_support_action: Callable = Callable()
var _pending_support_consume := false
var player_shadow: Polygon2D = null
var player_launch_time := 0.0
const PLAYER_LAUNCH_DURATION := 0.56
const PLAYER_LAUNCH_SPEED := 215.0
const PLAYER_LAUNCH_PEAK := 92.0
var player_launch_dir := 1.0

const Zone2StreetScript := preload("res://zone2/street.gd")
const Zone2PropScript := preload("res://zone2/prop.gd")
const StageDressingScript := preload("res://fx/stage_dressing.gd")
var current_zone := 1
var zone2_street: Node2D = null
var zone2_props: Array = []
var dressing: Node2D = null          # foreground cutouts and doors (fx/stage_dressing.gd)
var zone1_waves: Array = []
var _prop_hit_cd := 0.0

const Zone3StreetScript := preload("res://zone3/street.gd")
# Effects pass (fx/juice.gd): hit-stop, sparks, dust, droplets, embers,
# afterimages, glow. Switches live in that script.
const JuiceScript := preload("res://fx/juice.gd")
const SfxScript := preload("res://fx/sfx.gd")
const HitFlashScript := preload("res://fx/hit_flash.gd")
var fx: Node2D = null
var sfx: Node = null              # hit sounds (fx/sfx.gd)
var _hero_mode_seen := ""
const MenogaScript := preload("res://Menoga/menoga_boss.gd")
const BreakerScript := preload("res://Breaker/breaker_boss.gd")
var breaker: Sprite2D = null
var zone3_street: Node2D = null
# Level 1 — Zone 3 (Road to the Gate of Tartarus): 5 waves, then the boss,
# MENOGA, Gate Guardian. Beat her, the gate opens, walk inside: Level 1 complete.
# Rivals in Zone 3: 1 the Charger alone (dodge, punish), 2 Charger + Knife (lane
# discipline), 3 Acrobat + Bottle behind heavies, 4 breather, 5 the gatekeepers
# (one of each rival), then Menoga.
const ZONE3_WAVES := [
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 0, "standard"], [2, false, "left", 2, "speed"], [5, true, "right", 1, "charger"], [2, false, "bottom", 1, "speed"]]},
	{"trigger": 880.0, "camera": 320.0, "min_x": 374.0, "max_x": 1220.0,
		"thugs": [[5, true, "right", 1, "charger"], [3, false, "left", 0, "knife"], [3, false, "bottom", 2, "standard"], [2, false, "left", 2, "speed"]]},
	{"trigger": 1200.0, "camera": 640.0, "min_x": 694.0, "max_x": 1540.0,
		"thugs": [[6, true, "right", 0, "heavy"], [3, false, "left", 2, "acrobat"], [6, true, "bottom", 1, "heavy"], [3, false, "right", 1, "bottle"]]},
	{"trigger": 1520.0, "camera": 960.0, "min_x": 1014.0, "max_x": 1860.0,
		"thugs": [[3, false, "right", 0, "standard"], [3, false, "left", 2, "standard"], [2, false, "bottom", 1, "speed"], [2, false, "right", 2, "speed"]]},
	{"trigger": 1840.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2180.0,
		"thugs": [[3, false, "right", 0, "knife"], [5, true, "left", 1, "blocker"], [3, false, "bottom", 2, "acrobat"], [5, true, "right", 1, "charger"], [3, false, "left", 2, "bottle"]]},
	{"trigger": 1900.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,
		"thugs": [], "boss": "menoga"},
]
var menoga: Sprite2D = null
const HeroReactorScript := preload("res://hero_reactions/hero_reactor.gd")
var hero_react: AnimatedSprite2D = null
# Soul Return: plays on the hit that costs a life (Revive, or Last on the final life).
const SoulReturnScript := preload("res://soul_return/soul_return.gd")
var soul: Sprite2D = null
var _toss_dmg := 0
var boss_holding := false          # Menoga has the player in an Orc Toss
var boss_hold_lift := 0.0
var menoga_intro_seen := false
var boss_fleeing: Array = []       # adds running away after she falls
# Gate: "closed" -> "opening" -> "open" -> "entering" -> "complete"
var gate_state := "closed"
var gate_t := 0.0
var level_time := 0.0
var level_kos := 0
var level_falls := 0
var level_props := 0            # props broken this level (Close the House Tab receipt)
# Lives: lose them all and the fail screen offers CONTINUE (back to Zone 1 of
# this level with full lives) or QUIT (back to the title).
# ---- Balance switches -------------------------------------------------------
# Recent feel changes can be turned off here one at a time. BALANCE_NOTES.md
# lists every change since the first playtest build and how to undo it.
const COMBO_HOLD_CHAINS := false   # true: holding attack plays the whole combo (old feel)
const ENEMY_HIT_REACTIONS := true  # false: normal enemy hits only tint and push (old feel)
const KICKS_KNOCK_DOWN := false    # true: thug kicks knock the hero down (was on briefly)
const SOUL_RETURN := true          # false: no Soul Return, the hero is back on the spot at once
const START_LIVES := 3
var lives := START_LIVES
# Continues: each one restarts the level at Zone 1 with full lives. When they
# run out, the fail screen only offers the title: the run is over.
const START_CONTINUES := 2
# Where CONTINUE puts you back (fail screen):
#   "spot"  right where you fell: the fight, its enemies and any boss damage
#           stay; a clearing burst knocks nearby enemies back (arcade style)
#   "zone"  the start of the zone you fell in (bosses start fresh)
#   "level" Zone 1 of the level (the old rule)
const CONTINUE_FROM := "spot"
var continue_from: String = CONTINUE_FROM   # tests and the F2 panel may change it
const CONTINUE_BURST_RADIUS := 300.0        # -1: unlimited continues (old feel)
const BONUS_ROUND := true         # false: straight to the results after the boss (old feel)
var continues_left := START_CONTINUES


func has_continue() -> bool:
	return START_CONTINUES < 0 or continues_left > 0
var game_over := false
var game_over_t := 0.0
var game_over_choice := 0     # 0 continue, 1 quit
var game_over_stage := "menu" # "menu": continue / quit; "pick": choose the fighter
var continue_pick := 0
var _game_over_prev_x := 0.0
var _game_over_prev_y := 0.0
const GATE_OPEN_TIME := 1.3
const GATE_ENTER_HALF_W := 150.0

# Level 1 — Zone 2 (Run-Down Broken City): 5 waves + Wave 6 Level 1 Mini-Boss (AXEL GRAVES, "Breaker").
# Rivals in Zone 2: 1 the Bottle alone (the ground can hurt), 2 the Acrobat alone
# (leave the ring), 3 Bottle + Acrobat (keep a lane free), 4 Blocker + Bottle,
# 5 mixed breather, 6 Axel Graves.
const ZONE2_WAVES := [
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 0, "standard"], [2, false, "right", 2, "speed"], [3, false, "left", 1, "bottle"], [3, false, "bottom", 1, "standard"]]},
	{"trigger": 880.0, "camera": 320.0, "min_x": 374.0, "max_x": 1220.0,
		"thugs": [[2, false, "right", 0, "speed"], [3, false, "left", 2, "acrobat"], [3, false, "right", 1, "standard"], [2, false, "bottom", 0, "speed"]]},
	{"trigger": 1200.0, "camera": 640.0, "min_x": 694.0, "max_x": 1540.0,
		"thugs": [[3, false, "right", 0, "bottle"], [3, false, "left", 2, "acrobat"], [3, false, "bottom", 1, "standard"]]},
	{"trigger": 1520.0, "camera": 960.0, "min_x": 1014.0, "max_x": 1860.0,
		"thugs": [[5, true, "right", 1, "blocker"], [3, false, "left", 0, "bottle"], [2, false, "bottom", 2, "speed"], [3, false, "right", 2, "standard"]]},
	{"trigger": 1840.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2180.0,
		"thugs": [[6, true, "right", 1, "heavy"], [3, false, "left", 0, "standard"], [2, false, "bottom", 2, "speed"], [3, false, "right", 2, "knife"]]},
	{"trigger": 2160.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,
		"thugs": [[2, false, "left", 0, "speed"], [2, false, "bottom", 2, "speed"]], "boss": "breaker"},
]

# ---- Level 2 (Club Tartarus inside; art: level2/, Level-2-Backdrops kit) ----
# Level 2's enemies are Kane's "House Staff" (l2_* ids, enemy_archetypes
# ART_ALIASES): each plays exactly as its Level 1 role: Last Call = bottle,
# House Edge = knife, Breakbeat = speed, Rope Line = heavy, Showstopper =
# acrobat, Pressure = charger, Gilded Guard = blocker, House Regular =
# standard. Mini-boss and boss are not picked yet, and Axel Graves stands in as
# the Zone 2 mini-boss. Zone 3's final arena is left empty; the level ends at
# the freight lift. Swap the archetype names (and "boss") when the real cast
# arrives. All three zones are 2560 wide: camera 0 -> 1600 in 320 px steps.
const L2_ZONE1_WAVES := [   # Dance floor (shock floor live during waves)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 0, "l2_house_regular"], [3, false, "left", 2, "l2_house_regular"], [2, false, "bottom", 1, "l2_breakbeat"], [3, false, "right", 1, "l2_house_regular"]]},
	{"trigger": 880.0, "camera": 320.0, "min_x": 374.0, "max_x": 1220.0,
		"thugs": [[3, false, "right", 0, "l2_house_edge"], [2, false, "left", 2, "l2_breakbeat"], [3, false, "bottom", 1, "l2_house_regular"], [2, false, "right", 2, "l2_breakbeat"]]},
	{"trigger": 1200.0, "camera": 640.0, "min_x": 694.0, "max_x": 1540.0,
		"thugs": [[5, true, "left", 1, "l2_gilded_guard"], [3, false, "right", 0, "l2_showstopper"], [3, false, "bottom", 2, "l2_house_regular"], [2, false, "left", 0, "l2_breakbeat"]]},
	{"trigger": 1520.0, "camera": 960.0, "min_x": 1014.0, "max_x": 1860.0,
		"thugs": [[6, true, "right", 1, "l2_rope_line"], [3, false, "left", 2, "l2_last_call"], [3, false, "bottom", 0, "l2_house_regular"], [2, false, "right", 2, "l2_breakbeat"]]},
	{"trigger": 1840.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2180.0,
		"thugs": [[3, false, "left", 0, "l2_house_edge"], [5, true, "right", 1, "l2_pressure"], [3, false, "bottom", 2, "l2_house_regular"], [2, false, "left", 2, "l2_breakbeat"]]},
	{"trigger": 2160.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # the crowd in front of the DJ booth
		"thugs": [[6, true, "right", 0, "l2_rope_line"], [3, false, "left", 1, "l2_house_edge"], [3, false, "right", 2, "l2_showstopper"], [3, false, "bottom", 1, "l2_house_regular"], [2, false, "left", 2, "l2_breakbeat"]]},
]
const L2_ZONE2_WAVES := [   # VIP lounge and bar
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[5, true, "right", 1, "l2_gilded_guard"], [3, false, "left", 0, "l2_house_regular"], [2, false, "bottom", 2, "l2_breakbeat"], [3, false, "right", 2, "l2_house_regular"]]},
	{"trigger": 880.0, "camera": 320.0, "min_x": 374.0, "max_x": 1220.0,
		"thugs": [[3, false, "right", 0, "l2_last_call"], [3, false, "left", 2, "l2_last_call"], [6, true, "bottom", 1, "l2_rope_line"], [2, false, "right", 1, "l2_breakbeat"]]},
	{"trigger": 1200.0, "camera": 640.0, "min_x": 694.0, "max_x": 1540.0,
		"thugs": [[5, true, "left", 1, "l2_pressure"], [3, false, "right", 0, "l2_house_edge"], [3, false, "bottom", 2, "l2_showstopper"], [3, false, "left", 2, "l2_house_regular"]]},
	{"trigger": 1520.0, "camera": 960.0, "min_x": 1014.0, "max_x": 1860.0,
		"thugs": [[3, false, "right", 0, "l2_house_regular"], [3, false, "left", 2, "l2_house_regular"], [2, false, "bottom", 1, "l2_breakbeat"], [2, false, "right", 2, "l2_breakbeat"]]},
	{"trigger": 1840.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2180.0,
		"thugs": [[5, true, "right", 1, "l2_gilded_guard"], [6, true, "left", 0, "l2_rope_line"], [3, false, "bottom", 2, "l2_last_call"], [3, false, "right", 2, "l2_house_edge"]]},
	{"trigger": 2160.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # mini-boss (placeholder: Axel Graves)
		"thugs": [[3, false, "left", 0, "l2_house_edge"], [2, false, "bottom", 2, "l2_breakbeat"]], "boss": "breaker"},
]
const L2_ZONE3_WAVES := [   # Service stairs and boiler room
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[5, true, "right", 1, "l2_pressure"], [3, false, "left", 0, "l2_house_edge"], [3, false, "bottom", 2, "l2_house_regular"], [2, false, "right", 2, "l2_breakbeat"]]},
	{"trigger": 880.0, "camera": 320.0, "min_x": 374.0, "max_x": 1220.0,
		"thugs": [[6, true, "right", 0, "l2_rope_line"], [3, false, "left", 2, "l2_showstopper"], [3, false, "bottom", 1, "l2_last_call"], [3, false, "right", 1, "l2_house_regular"]]},
	{"trigger": 1200.0, "camera": 640.0, "min_x": 694.0, "max_x": 1540.0,
		"thugs": [[5, true, "left", 1, "l2_gilded_guard"], [5, true, "right", 1, "l2_pressure"], [3, false, "bottom", 0, "l2_house_edge"], [2, false, "left", 2, "l2_breakbeat"]]},
	{"trigger": 1520.0, "camera": 960.0, "min_x": 1014.0, "max_x": 1860.0,
		"thugs": [[3, false, "right", 0, "l2_house_regular"], [3, false, "left", 2, "l2_house_regular"], [2, false, "bottom", 1, "l2_breakbeat"], [3, false, "right", 2, "l2_last_call"]]},
	{"trigger": 1840.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2180.0,
		"thugs": [[6, true, "right", 1, "l2_rope_line"], [3, false, "left", 0, "l2_house_edge"], [3, false, "bottom", 2, "l2_showstopper"], [5, true, "left", 1, "l2_gilded_guard"], [3, false, "right", 2, "l2_last_call"]]},
	# The final arena (camera 1600) is open for Level 2's boss, still to come.
]
# ---- Level 3 · The Crimson Coast (Crimson Coast kit, res://Level3) ----
# Three crab groups per zone, from the kit's GROUPS, each camera-locked.
# Zone 1 ends with the six-crab swarm. Zone 2 (cave) and Zone 3 (whirlpool)
# keep their boss slots open: add {"boss": ...} waves after the last group.
# Crab HP follows the kit: snapper 2, shell 4, creeper 3, coconut 6,
# fiddler 5, ghost 2.
const L3_ZONE1_WAVES := [   # Devil's Boardwalk
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[2, false, "right", 1, "red_snapper"], [3, false, "right", 2, "sand_creeper"], [2, false, "right", 0, "red_snapper"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[4, true, "right", 1, "blue_shell"], [3, false, "left", 2, "sand_creeper"], [2, false, "right", 0, "red_snapper"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # the crab swarm
		"thugs": [[3, false, "right", 1, "sand_creeper"], [2, false, "right", 2, "red_snapper"], [2, false, "left", 0, "red_snapper"],
			[4, true, "right", 0, "blue_shell"], [2, false, "bottom", 1, "red_snapper"], [2, false, "left", 2, "red_snapper"]]},
]
const L3_ZONE2_WAVES := [   # Shipwreck Beach (the surf rolls in)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[5, true, "right", 1, "fiddler"], [2, false, "right", 2, "red_snapper"], [4, true, "left", 0, "blue_shell"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[6, true, "right", 0, "coconut"], [2, false, "left", 2, "red_snapper"], [5, true, "right", 1, "fiddler"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # by the cave (mini-boss slot)
		"thugs": [[4, true, "right", 1, "blue_shell"], [6, true, "right", 0, "coconut"], [5, true, "left", 2, "fiddler"]]},
]
const L3_ZONE3_WAVES := [   # The Boiling Lagoon (steam vents)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[2, false, "right", 1, "ghost"], [3, false, "right", 2, "sand_creeper"], [2, false, "left", 0, "red_snapper"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[2, false, "right", 0, "ghost"], [5, true, "left", 1, "fiddler"], [6, true, "right", 2, "coconut"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # by the whirlpool (boss slot)
		"thugs": [[3, false, "right", 1, "sand_creeper"], [4, true, "left", 0, "blue_shell"], [2, false, "right", 2, "ghost"], [6, true, "left", 2, "coconut"]]},
]
# Level 3 props, as the kit lays them out: six per zone from x 440, 330 apart,
# turning lanes; coolers heal 2 HP.
const L3_PROP_KINDS := ["beach_chair", "cooler", "beach_barrel"]
const L3_LANE_Y := [399.0, 450.0, 503.0]
# ---- Level 4 · When Life Gives You Lemons (Lemon kit, res://Level4) ----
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
# ---- Level 5 · Butter Believe It! (Butter kit, res://Level5) ----
# Three dairy groups per zone from the kit's GROUPS; Hell Belle joins in
# Zones 2 and 3. Zones 2 (factory) and 3 (griddle) keep their boss slots open
# (the final view at x 1600). HP: stick 2, toast 3, spreader 4, whip 3,
# belle 5, bruiser 7, croissant 2.
const L5_ZONE1_WAVES := [   # The Butter Barn (slicks)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[2, false, "right", 1, "stick"], [3, false, "right", 2, "toast"], [2, false, "right", 0, "stick"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[3, false, "right", 1, "whip"], [2, false, "left", 2, "stick"], [2, false, "right", 0, "croissant"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # the barn brawl
		"thugs": [[2, false, "right", 1, "stick"], [3, false, "right", 2, "toast"], [2, false, "left", 0, "stick"],
			[2, false, "right", 0, "croissant"], [3, false, "bottom", 1, "whip"], [2, false, "left", 2, "stick"]]},
]
const L5_ZONE2_WAVES := [   # The Churn Factory (mixer blades, cream pours)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[4, true, "right", 1, "spreader"], [3, false, "right", 2, "toast"], [3, false, "left", 0, "whip"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[5, true, "right", 0, "belle"], [4, true, "left", 2, "spreader"], [2, false, "right", 1, "stick"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # mini-boss slot
		"thugs": [[7, true, "right", 1, "bruiser"], [3, false, "left", 0, "whip"], [5, true, "right", 2, "belle"]]},
]
const L5_ZONE3_WAVES := [   # The Golden Griddle (hot spots)
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[2, false, "right", 1, "croissant"], [4, true, "right", 2, "spreader"], [3, false, "left", 0, "toast"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[7, true, "right", 0, "bruiser"], [5, true, "left", 2, "belle"], [2, false, "right", 1, "croissant"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # boss slot
		"thugs": [[4, true, "right", 1, "spreader"], [3, false, "left", 0, "whip"], [7, true, "right", 2, "bruiser"], [2, false, "left", 2, "stick"]]},
]
# Levels 2, 6 and 7: four breakables per zone (x 440-1580, clear of the zone-end
# arenas). Two heal 2, one drops a support; zone 3 has the heal-3 prop.
const L267_PROPS := {
	2: [["speaker_stack", "champagne_bucket", "vip_stanchion", "speaker_stack"],
		["champagne_bucket", "vip_stanchion", "speaker_stack", "champagne_bucket"],
		["boiler_valve_drum", "speaker_stack", "vip_stanchion", "champagne_bucket"]],
	6: [["bone_pile", "brimstone_urn", "soul_lantern", "bone_pile"],
		["brimstone_urn", "bone_pile", "soul_lantern", "brimstone_urn"],
		["obsidian_shard", "bone_pile", "soul_lantern", "brimstone_urn"]],
	7: [["server_crate", "flight_case", "camera_dolly", "server_crate"],
		["flight_case", "server_crate", "camera_dolly", "flight_case"],
		["water_cooler", "flight_case", "camera_dolly", "server_crate"]],
}
const PROP_HEAL_2 := ["speaker_stack", "champagne_bucket", "bone_pile", "brimstone_urn", "flight_case", "server_crate"]
const PROP_HEAL_3 := ["boiler_valve_drum", "obsidian_shard", "water_cooler"]
const PROP_SUPPORT := ["vip_stanchion", "soul_lantern", "camera_dolly"]
const L5_PROPS := [["milk", "butter_crate", "churn"], ["cream_drum", "churn", "milk"], ["toast_stack", "golden_cow", "cream_drum"]]
# Slicks: a skid carries the hero 0.64 s (steer to slow it); attacking during
# it, or running onto butter mid-swing, is a 1 s slip (no damage).
const SKID_TIME := 0.64
const SKID_SPEED := 218.0
const SLIP_TIME := 1.0
var skid_t := 0.0
var slip_t := 0.0
var skid_drift := 0.0
var _butter_seen := {}
var _l5_prev_feet := Vector2.ZERO
# ---- Level 6 · The Open Inferno (Serpent kit scenery, res://Level6) ----
# The Boneyard cast (Level 6 Combat kit): groups of three, two and three per
# zone in the kit's cast order and lanes. HP: pearl 4, pip 3, collector 4,
# lockjaw 6, brimstone 5. Boss slots open. The exit is the rift at x 2080,
# the club seal in the portal.
const L6_ZONE1_WAVES := [   # The Boneyard
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 2, "pip"], [4, false, "right", 1, "pearl"], [4, false, "left", 0, "collector"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[4, false, "right", 2, "pearl"], [6, true, "right", 1, "lockjaw"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,
		"thugs": [[4, false, "left", 1, "collector"], [3, false, "right", 0, "pip"], [5, true, "right", 2, "brimstone"]]},
]
const L6_ZONE2_WAVES := [   # The Boiling Sea
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[5, true, "right", 1, "brimstone"], [3, false, "left", 0, "pip"], [4, false, "right", 2, "pearl"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,   # mini-boss slot
		"thugs": [[4, false, "right", 1, "collector"], [6, true, "left", 0, "lockjaw"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,
		"thugs": [[3, false, "left", 1, "pip"], [5, true, "right", 0, "brimstone"], [4, false, "right", 2, "collector"]]},
]
const L6_ZONE3_WAVES := [   # The Final Rift
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[6, true, "right", 1, "lockjaw"], [4, false, "left", 0, "pearl"], [3, false, "right", 2, "pip"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[5, true, "right", 1, "brimstone"], [4, false, "left", 0, "collector"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # boss slot
		"thugs": [[4, false, "right", 1, "collector"], [4, false, "left", 2, "pearl"], [6, true, "right", 0, "lockjaw"]]},
]
# Brimstone (Boneyard cast): in the Boneyard (Level 6 Zone 1), every 6.5 s of
# fighting, the hero's lane lights up for 1.2 s, then the hellhorse gallops
# through it at 760 px/s: 1 damage and a knockdown for the hero, and every
# grounded enemy in his way is knocked down for 1 too.
const BRIM_GALLOP := preload("res://Level6/cast/gallop.png")   # 4 x 2 cells of 224 x 160
# Brimstone now fights as a Boneyard enemy (Level 6 Combat kit), so the lane
# hazard is off; set true to bring back the random gallops.
const BRIM_HAZARD := false
const BRIM_EVERY := 6.5
const BRIM_WARN := 1.2
const BRIM_SPEED := 760.0
const BRIM_REACH := 82.0
var brim_wait := 4.0
var brim_sprite: Sprite2D = null
var _brim_hit := {}
# ---- Level 7 · Tartarus Media Network (TMN kit, res://Level7) ----
# Groups of three, two and three per room as in the kit's tour (its cast
# order and lanes); boss slots open. HP: snap 3, feedback 4, dead_air 4,
# big_rig 6, cut 4. Exit: walk off the Press Stage (x 2190).
const L7_ZONE1_WAVES := [   # Server Vault
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[4, false, "right", 0, "dead_air"], [3, false, "right", 2, "snap"], [6, true, "right", 1, "big_rig"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[3, false, "right", 1, "snap"], [4, false, "left", 2, "dead_air"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,
		"thugs": [[6, true, "right", 0, "big_rig"], [4, false, "right", 1, "dead_air"], [3, false, "left", 2, "snap"]]},
]
const L7_ZONE2_WAVES := [   # Master Control
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[4, false, "right", 1, "feedback"], [4, false, "right", 2, "dead_air"], [3, false, "left", 0, "snap"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,   # mini-boss slot
		"thugs": [[6, true, "right", 1, "big_rig"], [4, false, "right", 0, "feedback"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,
		"thugs": [[3, false, "right", 2, "snap"], [4, false, "left", 0, "dead_air"], [4, false, "right", 1, "feedback"]]},
]
const L7_ZONE3_WAVES := [   # Press Stage
	{"trigger": 340.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 2, "snap"], [4, false, "right", 1, "cut"], [6, true, "left", 0, "big_rig"]]},
	{"trigger": 1140.0, "camera": 800.0, "min_x": 854.0, "max_x": 1700.0,
		"thugs": [[4, false, "right", 2, "feedback"], [4, false, "left", 1, "dead_air"]]},
	{"trigger": 1940.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0,   # boss slot
		"thugs": [[3, false, "right", 2, "snap"], [4, false, "right", 1, "cut"], [6, true, "left", 0, "big_rig"]]},
]
# Snap's flash stuns (no moving or attacking) for 0.57 s; Feedback's cable
# reels the hero in to 52 px in front of her at 725 px/s for 0.34 s.
const FLASH_STUN := 0.57
const CABLE_TIME := 0.34
const CABLE_SPEED := 725.0
var stun_t := 0.0
var cable_t := 0.0
var cable_to := 0.0
# ---- Level 8 · The Last Batch (Level 8 kit, res://Level8) ----
# Grand Banquet (4 groups), Baking Bad (4, mini-boss slot open), The Final
# Batch (6), then Fox U. The groups are the kit's mix of 34 returning enemies
# from Levels 1-7, each with its own HP; lanes as in the kit.
const L8_GROUPS := [
	["thug speed scarlet", "heavy bouncer blue", "sand snap violet dead_air", "cut coconut thug ghost"],
	["lemon_head punk zester stick", "squeeze pucker toast pip", "rolling spreader whip pearl", "belle bruiser croissant drop"],
	["speed pearl scarlet", "heavy collector punk", "belle snap ghost", "lockjaw big_rig drop", "brimstone feedback coconut", "bouncer speed cut thug"],
]
const L8_NAMES := {"thug": "standard", "bouncer": "blocker", "scarlet": "red_snapper", "blue": "blue_shell",
	"sand": "sand_creeper", "violet": "fiddler"}
const FoxUScript := preload("res://Level8/fox_u.gd")
var fox: Node2D = null
const LAST_LEVEL := 8
const LEVEL_EXIT_X := 2080.0          # Level 1 club doors / Level 2 freight lift
const COAST_EXIT_X := 2190.0          # Level 3: on toward the whirlpool
const Level2StreetScript := preload("res://level2/street.gd")
var level2_street: Node2D = null
var _keep_lives_once := false
var _shock_hit_id := {}               # fighter -> last floor discharge that shocked it
const SHOCK_DAMAGE := 1


func zone_waves(level: int, zone: int) -> Array:
	if level >= 8:
		return _l8_waves(clampi(zone, 1, 3))
	if level >= 7:
		return [L7_ZONE1_WAVES, L7_ZONE2_WAVES, L7_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	if level >= 6:
		return [L6_ZONE1_WAVES, L6_ZONE2_WAVES, L6_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	if level >= 5:
		return [L5_ZONE1_WAVES, L5_ZONE2_WAVES, L5_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	if level >= 4:
		return [L4_ZONE1_WAVES, L4_ZONE2_WAVES, L4_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	if level >= 3:
		return [L3_ZONE1_WAVES, L3_ZONE2_WAVES, L3_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	if level >= 2:
		return [L2_ZONE1_WAVES, L2_ZONE2_WAVES, L2_ZONE3_WAVES][clampi(zone, 1, 3) - 1].duplicate(true)
	match zone:
		3: return ZONE3_WAVES.duplicate(true)
		2: return ZONE2_WAVES.duplicate(true)
	return zone1_waves.duplicate(true)


func _l8_waves(zone: int) -> Array:
	var groups: Array = L8_GROUPS[zone - 1]
	var out := []
	for w in groups.size():
		var cam := 1600.0 * w / float(groups.size() - 1)
		var thugs := []
		var keys: PackedStringArray = str(groups[w]).split(" ")
		for i in keys.size():
			var id: String = L8_NAMES.get(keys[i], keys[i])
			var spec: Dictionary = EnemyArchetypesRef.get_spec(id)
			thugs.append([int(spec["base_hp"]), bool(spec["is_tough"]), "right" if i % 2 == 0 else "left", (i + w + 1) % 3, id])
		out.append({"trigger": 340.0 + cam, "camera": cam, "min_x": cam + 54.0, "max_x": minf(cam + 906.0, 2506.0), "thugs": thugs})
	return out


# ---- Fox U (Level 8 boss) -------------------------------------------------
const FOX_WAVE := {"trigger": 0.0, "camera": 1600.0, "min_x": 1654.0, "max_x": 2506.0, "thugs": [], "fox": true}


func fox_fight() -> bool:
	return is_instance_valid(fox) and fox.active()


func start_fox() -> void:
	waves.append(FOX_WAVE.duplicate(true))
	wave_index = waves.size() - 1
	wave_active = true
	fox.begin()


func _on_fox_finished() -> void:
	# He's asleep: the boss wave can clear and the way off the stage opens.
	wave_active = false
	wave_index = waves.size()


func spawn_overbaked(at: Vector2) -> Node:
	var spec: Dictionary = EnemyArchetypesRef.get_spec("overbaked")
	var e = spawn_thug(at, 1, int(spec["base_hp"]), false, "right", "overbaked")
	if e != null:
		e.position = at
		e.set_meta("entered", true)
	return e


const TOSS_RELEASE := 0.25


func hero_toss_hand(face: float) -> Vector2:
	if is_instance_valid(hero_react) and hero_react.has_method("toss_hand"):
		return hero_react.toss_hand(face)
	return Vector2(38.0 * face, -76.0)


func play_muffin_toss() -> void:
	if is_instance_valid(hero_react) and hero_react.has_toss():
		hero_react.play_hit("toss", feet.x - 40.0 * (1.0 if feet.x < 2280.0 else -1.0))


# From the results screen: on to the next level, keeping lives, continues,
# the hero and the equipped support with its charges. Support drops left on
# the ground stay behind (Mark, Dec 30); between zones they still carry.
func start_level(level: int) -> void:
	current_level = clampi(level, 1, LAST_LEVEL)
	_keep_lives_once = true
	load_zone(1, true, false)


func debug_goto(level: int, zone: int) -> void:
	current_level = clampi(level, 1, LAST_LEVEL)
	_keep_lives_once = true
	load_zone(clampi(zone, 1, 3), true)


# Six camera-locked waves along zone 1, four thugs each, no reinforcements.
# camera is the locked left edge and moves 256 px per wave from 0 to 1280.
# Each thug is [life, tough, entry, lane, archetype]: entry is "left", "right" or "bottom".
# archetypes: "standard" (balanced), "speed" (fast flanker, 2 HP), "heavy" (tank bruiser, 6 HP).
# lanes: 0 is back by the shops, 1 is the middle, 2 is the front by the curb.
# Level 1 - Zone 1 (Downtown). Waves 1-2: regulars teach movement and flanking.
# 3: the Knife alone (change lanes, close in). 4: the Blocker alone (get behind
# him or grab). 5: Blocker + Knife combo. 6: heavy-led finale with a Knife.
var waves := [
	{"trigger": 360.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 0, "standard"], [3, false, "left", 2, "standard"], [3, false, "bottom", 1, "standard"], [3, false, "right", 1, "standard"]]},
	{"trigger": 940.0, "camera": 256.0, "min_x": 310.0, "max_x": 1156.0,
		"thugs": [[3, false, "right", 2, "standard"], [2, false, "bottom", 0, "speed"], [3, false, "left", 1, "standard"], [2, false, "right", 0, "speed"]]},
	{"trigger": 1196.0, "camera": 512.0, "min_x": 566.0, "max_x": 1412.0,
		"thugs": [[3, false, "left", 0, "standard"], [3, false, "right", 1, "knife"], [3, false, "bottom", 2, "standard"], [2, false, "bottom", 0, "speed"]]},
	{"trigger": 1452.0, "camera": 768.0, "min_x": 822.0, "max_x": 1668.0,
		"thugs": [[3, false, "right", 0, "standard"], [5, true, "left", 1, "blocker"], [2, false, "bottom", 2, "speed"], [3, false, "left", 2, "standard"]]},
	{"trigger": 1708.0, "camera": 1024.0, "min_x": 1078.0, "max_x": 1924.0,
		"thugs": [[5, true, "right", 1, "blocker"], [3, false, "left", 0, "knife"], [3, false, "bottom", 2, "standard"], [2, false, "bottom", 0, "speed"]]},
	{"trigger": 1964.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2186.0,
		"thugs": [[6, true, "left", 0, "heavy"], [3, false, "right", 2, "knife"], [6, true, "bottom", 1, "heavy"], [3, false, "bottom", 2, "standard"]]},
]
var wave_kills := 0
var wave_index := 0
var wave_active := false
var player_engaged := false
var camera_shake_time := 0.0
var camera_shake_amp := 0.0

func _ready() -> void:
	call_deferred("_apply_menu_choice")
	zone1_waves = waves.duplicate(true)
	zone2_street = Zone2StreetScript.new()
	zone2_street.z_index = -10
	zone2_street.visible = false
	add_child(zone2_street)
	zone3_street = Zone3StreetScript.new()
	zone3_street.z_index = -10
	zone3_street.visible = false
	add_child(zone3_street)
	dressing = StageDressingScript.new()
	dressing.z_index = -5                 # over the zone backdrop, under the fighters
	add_child(dressing)
	level2_street = Level2StreetScript.new()
	level2_street.z_index = -10
	level2_street.visible = false
	add_child(level2_street)
	fox = FoxUScript.new()
	fox.game = self
	$Actors.add_child(fox)
	fox.attach_floor(level2_street)
	fox.finished.connect(_on_fox_finished)
	brim_sprite = Sprite2D.new()
	brim_sprite.texture = BRIM_GALLOP
	brim_sprite.hframes = 4
	brim_sprite.vframes = 2
	brim_sprite.offset = Vector2(0, -70)      # foot pivot (112, 150) of the 224 x 160 cell
	brim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	brim_sprite.visible = false
	$Actors.add_child(brim_sprite)
	fx = JuiceScript.new()
	fx.z_index = 2
	add_child(fx)
	sfx = SfxScript.new()
	add_child(sfx)
	silver.contact.connect(silver_hit)
	add_child(support)
	add_child(lilreaper)
	add_child(raelin)
	add_child(rayn)
	add_child(exa)
	add_child(shyver)
	add_child(cora)
	add_child(saber)
	add_child(jc)
	add_child(jes)
	add_child(nachtnova)
	add_child(mango)
	add_child(bones)
	add_child(tulcavaryar)
	add_child(sylas)
	add_child(ember_shade)
	add_child(nodoka)
	add_child(tyrak)
	actor.add_to_group(&"players")
	$Actors.add_child(actor)
	var shadow := Polygon2D.new()
	for i in 24:
		shadow.polygon = shadow.polygon + PackedVector2Array([Vector2.from_angle(TAU*i/24)*Vector2(38,6)])
	shadow.color = Color(0.025,0.02,0.08,0.58)
	actor.add_child(shadow)
	player_shadow = shadow
	hero_react = HeroReactorScript.new()
	actor.add_child(hero_react)
	hero_react.setup(self)
	soul = SoulReturnScript.new()
	actor.add_child(soul)
	soul.setup(self)
	for combo in [silver, mags_sprite, comet_sprite, bowman_sprite, eva_sprite]:
		if combo != null and "hold_chains" in combo:
			combo.hold_chains = COMBO_HOLD_CHAINS
	# One centered cell contains the fighter, cord and disc, all mirrored together.
	var vscales: Dictionary = IdleAnimFx.CHARACTER_VISUAL_SCALES
	var hero_scaler := Node2D.new()
	var credits_sc: float = float(vscales[Characters.ENTER2CREDITS_ID])
	hero_scaler.scale = Vector2(credits_sc, credits_sc)
	actor.add_child(hero_scaler)
	hero.texture = THROW_SHEET
	hero.hframes = 3
	hero.vframes = 4
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.position.y = -52
	hero_scaler.add_child(hero)
	mags_sprite.visible = false
	var mags_sc: float = float(vscales[Characters.MAGS_NOCTIS_ID])
	mags_sprite.scale = Vector2(mags_sc, mags_sc)
	actor.add_child(mags_sprite)
	mags_sprite.sword_hit.connect(mags_hit)
	mags_sprite.summon_apex.connect(_on_mags_summon_apex)
	add_child(mags_bonk_rain)
	bonk_volley = BonkVolleyScript.new()
	add_child(bonk_volley)
	bonk_volley.fireball_hit.connect(_on_bonk_volley_hit)
	mags_bonk_rain.setup(actor, mags_sprite, self, depth_scale)
	mags_bonk_rain.rock_impact.connect(_on_mags_bonk_rain_impact)
	comet_sprite.visible = false
	actor.add_child(comet_sprite)
	comet_sprite.brawler_hit.connect(comet_hit)
	comet_sprite.summon_apex.connect(_on_comet_summon_apex)
	add_child(comet_beast)
	comet_beast.setup(actor, comet_sprite, self, depth_scale)
	comet_beast.beast_hit.connect(_on_comet_beast_hit)
	comet_beast.shockwave_launched.connect(_on_comet_beast_shockwave_launched)
	comet_beast.shockwave_hit.connect(_on_comet_beast_shockwave_hit)
	bowman_sprite.visible = false
	var bowman_sc: float = float(vscales[Characters.BOWMAN_ID])
	bowman_sprite.scale = Vector2(bowman_sc, bowman_sc)
	actor.add_child(bowman_sprite)
	bowman_sprite.dagger_fire.connect(bowman_fire)
	bowman_sprite.summon_apex.connect(_on_bowman_summon_apex)
	add_child(bowman_holy_light)
	bowman_holy_light.setup(actor, bowman_sprite, self, depth_scale)
	bowman_holy_light.target_frozen.connect(_on_bowman_holy_light_frozen)
	bowman_holy_light.target_burn.connect(_on_bowman_holy_light_burn)
	bowman_holy_light.target_released.connect(_on_bowman_holy_light_released)
	eva_sprite.visible = false
	var eva_sc: float = float(vscales[Characters.EVA_ID])
	eva_sprite.scale = Vector2(eva_sc, eva_sc)
	actor.add_child(eva_sprite)
	eva_sprite.whip_hit.connect(eva_hit)
	eva_sprite.summon_apex.connect(_on_eva_summon_apex)
	add_child(eva_null_rift)
	eva_null_rift.setup(actor, eva_sprite, self, depth_scale)
	_connect_null_rift(eva_null_rift, func() -> String: return "p1_null_rift")
	kyubi_sprite.visible = false
	var kyubi_sc: float = float(vscales[Characters.DARK_KYUBI_ID])
	kyubi_sprite.scale = Vector2(kyubi_sc, kyubi_sc)
	actor.add_child(kyubi_sprite)
	kyubi_sprite.sweep_started.connect(func(_stage): kyubi_struck.clear())
	kyubi_sprite.sweep_active.connect(kyubi_strike)
	kyubi_sprite.summon_apex.connect(_on_kyubi_summon_apex)
	add_child(kyubi_legion)
	kyubi_legion.setup(actor, kyubi_sprite, self, depth_scale)
	_connect_kyubi_legion(kyubi_legion, func() -> String: return "p1_legion")
	hero_scaler.add_child(toss)
	toss.apex.connect(_on_support_coin_apex)
	add_child(idle_anim)
	idle_anim.setup(actor, hero, mags_sprite, comet_sprite, bowman_sprite, eva_sprite, kyubi_sprite)
	equip_support(support)
	support_drop_pool = [support, lilreaper, raelin, rayn, exa, shyver, cora, saber, jc, jes, nachtnova, mango, bones, tulcavaryar, sylas, ember_shade, nodoka]
	# Tyrak drops only once Kane's pickup and HUD icon are in (the rest of his kit is).
	if preload("res://tyrak/support.gd").art_complete():
		support_drop_pool.append(tyrak)
	_put_summons_on_street()
	support_rng.randomize()
	bonk_rain_rng.randomize()
	refresh()

func is_mags() -> bool:
	return character_id == Characters.MAGS_NOCTIS_ID

func is_comet() -> bool:
	return character_id == Characters.COMET_ECLIPSE_ID

func is_bowman() -> bool:
	return character_id == Characters.BOWMAN_ID

func is_eva() -> bool:
	return character_id == Characters.EVA_ID

func is_kyubi() -> bool:
	return character_id == Characters.DARK_KYUBI_ID

func current_move_speed() -> Vector2:
	var sp := _base_move_speed()
	if latch_active():
		sp *= LATCH_SLOW
	if sour_active():
		sp *= SOUR_SLOW
	return sp


func _base_move_speed() -> Vector2:
	if is_comet() and is_comet_beast_active():
		return PLAYER_SPEED * CometBeastFx.SPEED_MULT
	if is_eva():
		return eva_sprite.move_speed
	if is_kyubi():
		return kyubi_sprite.move_speed
	return PLAYER_SPEED

func get_character_info() -> Dictionary:
	return Characters.get_by_id(character_id)

func get_registered_characters() -> Array:
	return Characters.all()

func configure_multiplayer_inputs(player_count: int = 2) -> Array:
	var count := maxi(1, player_count)
	var mp := count > 1
	player_inputs.clear()
	for slot in count:
		player_inputs.append(PlayerInput.create_default(slot, mp))
	return player_inputs

func select_character(next_id: String) -> bool:
	if not Characters.is_registered(next_id):
		return false
	# End a Soul Return first: it hides the hero and puts the old visibility back
	# when it stops, which would hide the new fighter and show the old one.
	if soul_returning():
		if not game_over:
			finish_soul_return()
		soul.stop()
	if is_instance_valid(hero_react):
		dash.cancel()
		hero_react.cancel()
	cancel_support_toss()
	if is_instance_valid(support) and support.has_method("cancel"):
		support.cancel()
	if is_instance_valid(lilreaper):
		lilreaper.cancel()
	if is_instance_valid(raelin):
		raelin.cancel()
	if is_instance_valid(rayn):
		rayn.cancel()
	if is_instance_valid(exa):
		exa.cancel()
	if is_instance_valid(shyver):
		shyver.cancel()
	if is_instance_valid(cora):
		cora.cancel()
	if is_instance_valid(saber):
		saber.cancel()
	if is_instance_valid(jc):
		jc.cancel()
	if is_instance_valid(jes):
		jes.cancel()
	if is_instance_valid(nachtnova):
		nachtnova.cancel()
	if is_instance_valid(mango):
		mango.cancel()
	if is_instance_valid(bones):
		bones.cancel()
	if is_instance_valid(tulcavaryar):
		tulcavaryar.cancel()
	if is_instance_valid(sylas):
		sylas.cancel()
	if is_instance_valid(ember_shade):
		ember_shade.cancel()
	if is_instance_valid(nodoka):
		nodoka.cancel()
	if is_instance_valid(tyrak):
		tyrak.cancel()
	silver.cancel()
	clear_daggers()
	mags_bonk_rain.cancel(false)
	comet_beast.cancel(false)
	bowman_holy_light.cancel(false)
	eva_null_rift.cancel(false)
	kyubi_legion.cancel(false)
	if idle_anim != null:
		idle_anim.cancel()
	mags_sprite.reset_state()
	comet_sprite.reset_state()
	bowman_sprite.reset_state()
	eva_sprite.reset_state()
	kyubi_sprite.reset_state()
	kyubi_struck.clear()
	special_wind = 0.0
	special_hit_done = false
	yo_taps = 0
	bonk_tapped = false
	bonk_rain_pending = false
	holy_light_pending = false
	null_rift_pending = false
	kyubi_legion_pending = false
	walk_travel = 0.0
	character_id = next_id
	hero.visible = not is_mags() and not is_comet() and not is_bowman() and not is_eva() and not is_kyubi()
	mags_sprite.visible = is_mags()
	comet_sprite.visible = is_comet()
	bowman_sprite.visible = is_bowman()
	eva_sprite.visible = is_eva()
	kyubi_sprite.visible = is_kyubi()
	mags_sprite.flip_h = hero.flip_h
	comet_sprite.flip_h = hero.flip_h
	if not is_bowman_holy_light_active():
		bowman_sprite.flip_h = hero.flip_h
	if not is_eva_null_rift_active():
		eva_sprite.flip_h = hero.flip_h
	if not is_kyubi_legion_active():
		kyubi_sprite.flip_h = hero.flip_h
	kyubi_sprite.sync_beasts()
	hero.modulate = Color.WHITE
	mags_sprite.modulate = Color.WHITE
	comet_sprite.modulate = Color.WHITE
	bowman_sprite.modulate = Color.WHITE
	eva_sprite.modulate = Color.WHITE
	kyubi_sprite.modulate = Color.WHITE
	if not is_mags() and not is_comet() and not is_bowman() and not is_eva() and not is_kyubi():
		guard_pose()
	return true

func cycle_character() -> String:
	var next_idx := (Characters.index_of(character_id) + 1) % Characters.count()
	var next_id: String = Characters.get_by_index(next_idx)["id"]
	select_character(next_id)
	return character_id

func _exit_tree() -> void:
	clear_daggers()
	cancel_support_toss()
	if is_instance_valid(support) and support.has_method("cancel"):
		support.cancel()
	if is_instance_valid(lilreaper):
		lilreaper.cancel()
	if is_instance_valid(raelin):
		raelin.cancel()
	if is_instance_valid(rayn):
		rayn.cancel()
	if is_instance_valid(exa):
		exa.cancel()
	if is_instance_valid(shyver):
		shyver.cancel()
	if is_instance_valid(cora):
		cora.cancel()
	if is_instance_valid(saber):
		saber.cancel()
	if is_instance_valid(jc):
		jc.cancel()
	if is_instance_valid(jes):
		jes.cancel()
	if is_instance_valid(nachtnova):
		nachtnova.cancel()
	if is_instance_valid(mango):
		mango.cancel()
	if is_instance_valid(bones):
		bones.cancel()
	if is_instance_valid(tulcavaryar):
		tulcavaryar.cancel()
	if is_instance_valid(sylas):
		sylas.cancel()
	if is_instance_valid(ember_shade):
		ember_shade.cancel()
	if is_instance_valid(nodoka):
		nodoka.cancel()
	if is_instance_valid(tyrak):
		tyrak.cancel()

func is_reaper_combat_locked() -> bool:
	return is_instance_valid(lilreaper) and lilreaper.is_combat_locked()

func is_reaper_cinematic_protected() -> bool:
	return is_instance_valid(lilreaper) and lilreaper.is_cinematic_protected()

func is_support_summon_protected() -> bool:
	if is_support_tossing():
		return true
	if is_reaper_cinematic_protected():
		return true
	if is_instance_valid(raelin) and raelin.is_active():
		return true
	if is_instance_valid(rayn) and rayn.is_active():
		return true
	if is_instance_valid(exa) and exa.is_active():
		return true
	if is_instance_valid(shyver) and shyver.is_active():
		return true
	if is_instance_valid(cora) and cora.is_active():
		return true
	if is_instance_valid(saber) and saber.is_active():
		return true
	if is_instance_valid(jc) and jc.is_active():
		return true
	if is_instance_valid(jes) and jes.is_active():
		return true
	if is_instance_valid(nachtnova) and nachtnova.is_active():
		return true
	if is_instance_valid(mango) and mango.is_active():
		return true
	if is_instance_valid(bones) and bones.is_active():
		return true
	if is_instance_valid(tulcavaryar) and tulcavaryar.is_active():
		return true
	if is_instance_valid(sylas) and sylas.is_active():
		return true
	if is_instance_valid(ember_shade) and ember_shade.is_active():
		return true
	if is_instance_valid(nodoka) and nodoka.is_active():
		return true
	if is_instance_valid(tyrak) and tyrak.is_active():
		return true
	if is_instance_valid(support) and float(support.cast) >= 0.0:
		return true
	return false

func is_reaper_blackout_active() -> bool:
	return is_instance_valid(lilreaper) and lilreaper.is_blackout_active()

func cast_coop_lilreaper(origin: Vector2, facing: int, play_sound: Variant = null) -> bool:
	if not is_instance_valid(lilreaper):
		return false
	return lilreaper.trigger_for_player(origin, facing, play_sound)

func equip_support(next_support: Node) -> void:
	cancel_support_toss()
	equipped_support = next_support

func is_support_tossing() -> bool:
	return toss.elapsed >= 0.0 or (is_mags() and mags_sprite.is_summoning()) or (is_comet() and comet_sprite.is_summoning()) or (is_bowman() and bowman_sprite.is_summoning()) or (is_eva() and eva_sprite.is_summoning()) or (is_kyubi() and kyubi_sprite.is_summoning())

func step_support_toss(dt: float) -> void:
	if is_mags():
		mags_sprite.step_summon(dt)
	elif is_comet():
		comet_sprite.step_summon(dt)
	elif is_bowman():
		bowman_sprite.step_summon(dt)
	elif is_eva():
		eva_sprite.step_summon(dt)
	elif is_kyubi():
		kyubi_sprite.step_summon(dt)
	else:
		toss.step(dt)

func cancel_support_toss() -> void:
	_pending_support_action = Callable()
	_pending_support_consume = false
	toss.cancel()
	mags_sprite.cancel_summon()
	comet_sprite.cancel_summon()
	bowman_sprite.cancel_summon()
	eva_sprite.cancel_summon()
	kyubi_sprite.cancel_summon()

func activate_support(trigger_callback: Callable = Callable()) -> bool:
	if is_support_tossing() or special_wind > 0.0 or is_mags_bonk_rain_active() or is_comet_beast_active() or is_bowman_holy_light_active() or is_eva_null_rift_active() or is_kyubi_legion_active():
		return false
	if is_instance_valid(lilreaper) and lilreaper.is_active():
		return false
	if is_instance_valid(raelin) and raelin.is_active():
		return false
	if is_instance_valid(rayn) and rayn.is_active():
		return false
	if is_instance_valid(exa) and exa.is_active():
		return false
	if is_instance_valid(shyver) and shyver.is_active():
		return false
	if is_instance_valid(cora) and cora.is_active():
		return false
	if is_instance_valid(saber) and saber.is_active():
		return false
	if is_instance_valid(jc) and jc.is_active():
		return false
	if is_instance_valid(jes) and jes.is_active():
		return false
	if is_instance_valid(nachtnova) and nachtnova.is_active():
		return false
	if is_instance_valid(mango) and mango.is_active():
		return false
	if is_instance_valid(bones) and bones.is_active():
		return false
	if is_instance_valid(tulcavaryar) and tulcavaryar.is_active():
		return false
	if is_instance_valid(sylas) and sylas.is_active():
		return false
	if is_instance_valid(ember_shade) and ember_shade.is_active():
		return false
	if is_instance_valid(nodoka) and nodoka.is_active():
		return false
	if is_instance_valid(tyrak) and tyrak.is_active():
		return false
	var callback := trigger_callback
	var consume_from_equipped := false
	if not callback.is_valid():
		if equipped_support == null:
			return false
		if equipped_support.has_method("can_activate") and not equipped_support.can_activate():
			return false
		if not equipped_support.has_method("begin_cast"):
			return false
		consume_from_equipped = true
		callback = Callable(equipped_support, "begin_cast")
	_pending_support_action = callback
	silver.cancel()
	mags_sprite.cancel_combo()
	comet_sprite.cancel_combo()
	bowman_sprite.cancel_combo()
	eva_sprite.cancel_combo()
	kyubi_sprite.cancel_combo()
	kyubi_struck.clear()
	yo_taps = 0
	bonk_tapped = false
	if is_mags():
		_pending_support_consume = consume_from_equipped
		mags_sprite.flip_h = hero.flip_h
		mags_sprite.start_summon()
	elif is_comet():
		_pending_support_consume = consume_from_equipped
		comet_sprite.flip_h = hero.flip_h
		comet_sprite.start_summon()
	elif is_bowman():
		_pending_support_consume = consume_from_equipped
		bowman_sprite.flip_h = hero.flip_h
		bowman_sprite.start_summon()
	elif is_eva():
		_pending_support_consume = consume_from_equipped
		eva_sprite.flip_h = hero.flip_h
		eva_sprite.start_summon()
	elif is_kyubi():
		_pending_support_consume = consume_from_equipped
		kyubi_sprite.flip_h = hero.flip_h
		kyubi_sprite.start_summon()
	else:
		_pending_support_consume = false
		if consume_from_equipped and equipped_support.has_method("consume_charge"):
			equipped_support.consume_charge()
		toss.start(hero)
	return true

func _on_support_coin_apex() -> void:
	var action := _pending_support_action
	_pending_support_action = Callable()
	_pending_support_consume = false
	if action.is_valid():
		action.call()

func _on_mags_summon_apex() -> void:
	if _pending_support_consume:
		_pending_support_consume = false
		if equipped_support != null and is_instance_valid(equipped_support) and equipped_support.has_method("consume_charge"):
			equipped_support.consume_charge()
	var action := _pending_support_action
	_pending_support_action = Callable()
	if action.is_valid():
		action.call()

func _on_comet_summon_apex() -> void:
	_on_mags_summon_apex()

func _on_bowman_summon_apex() -> void:
	_on_mags_summon_apex()

func _on_eva_summon_apex() -> void:
	_on_mags_summon_apex()

func _on_kyubi_summon_apex() -> void:
	_on_mags_summon_apex()

# Support pickups drop from defeated enemies. Every entry is a support character
# node; add future supports here and they drop through the same logic.
const SUPPORT_DROP_CHANCE := 0.10
const SUPPORT_DROP_FALL := 0.65
const STREET_MIN_X := 54.0
const STREET_MAX_X := 2186.0
const STREET_TOP_DEFAULT := 373.0
# Back limit of the walkable street, per zone (zone json "lane_top", Mark's
# 0.48 playtest: players walked into the background). Everything that clamps
# to the street reads this; the depth scale still uses the fixed 373.
var STREET_TOP_Y := STREET_TOP_DEFAULT
const STREET_BOTTOM_Y := 520.0
const ZONE2_STREET_MAX_X := 2506.0

# Right edge of the walkable street for the current zone (Zone 2 is 2560 px wide).
func street_max_x() -> float:
	return ZONE2_STREET_MAX_X if (current_zone >= 2 or current_level >= 2) else STREET_MAX_X

var support_drop_pool: Array = []
var support_drops: Array[Sprite2D] = []
var support_rng := RandomNumberGenerator.new()
const SupportGachaScript := preload("res://support_gacha.gd")
var gacha = SupportGachaScript.new()

func support_drop_bounds() -> Rect2:
	# While a wave locks the camera the player cannot leave the wave's walls.
	var min_x := STREET_MIN_X
	var max_x := street_max_x()
	if wave_active and wave_index < waves.size():
		min_x = maxf(min_x, waves[wave_index].min_x)
		max_x = minf(max_x, waves[wave_index].max_x)
	return Rect2(min_x, STREET_TOP_Y, max_x - min_x, STREET_BOTTOM_Y - STREET_TOP_Y)

# A support from a broken object appears right where the object stood, just in
# front of it (so it draws over the debris), already on the ground: no fall-in.
const PROP_DROP_FRONT := 8.0


func spawn_prop_support_drop(prop_pos: Vector2, who) -> Sprite2D:
	var d := spawn_support_drop(Vector2(prop_pos.x, prop_pos.y + PROP_DROP_FRONT), who)
	d.set_meta("age", SUPPORT_DROP_FALL)
	d.set_meta("from_prop", true)
	place_support_drop(d)
	return d


func clamp_support_drop(at: Vector2) -> Vector2:
	var bounds := support_drop_bounds()
	return Vector2(clampf(at.x, bounds.position.x, bounds.end.x), clampf(at.y, bounds.position.y, bounds.end.y))

# Roll the 10% chance for one defeated enemy. Returns the drop or null.
# Enemy KO: a SUPPORT_DROP_CHANCE roll, then the gacha picks who. min_rarity > 0
# (mini-boss) always drops, at that rarity or better.
func roll_support_drop(at: Vector2, min_rarity: int = 0) -> Sprite2D:
	if support_drop_pool.is_empty():
		return null
	if min_rarity <= 0 and support_rng.randf() >= SUPPORT_DROP_CHANCE:
		return null
	return spawn_support_drop(at, gacha_pick(min_rarity))


func support_key(who) -> String:
	if who == null or not is_instance_valid(who):
		return ""
	for k in ["support:rosa", "lilreaper", "raelin", "rayn", "exa", "shyver", "cora", "saber", "jc", "jes", "nachtnova", "mango", "bones", "tulcavaryar", "sylas", "ember_shade", "nodoka", "tyrak"]:
		var var_name: String = k.get_slice(":", 0)
		if get(var_name) == who:
			return k.get_slice(":", 1) if ":" in k else k
	return ""


func support_rarity(who) -> int:
	return SupportGachaScript.rarity_of(support_key(who))


# Roll the gacha over the current drop pool and return that support node.
# Drops that follow need: when a support drops (still the 10% roll, or a
# prop), it is Jes 40% of the time while the hero is low on health (2 HP or
# less) and Shyver 40% of the time while they're out of specials. Both at once:
# 40% Jes, 40% Shyver, the rest as usual. Mini-boss drops (Epic+) are unchanged.
const NEED_DROP_CHANCE := 0.40
const LOW_HP_FOR_JES := 2


func needed_support() -> Array:
	var wants := []
	if hp > 0 and hp <= LOW_HP_FOR_JES:
		wants.append("jes")
	if bonk_charges <= 0:
		wants.append("shyver")
	return wants


func gacha_pick(min_rarity: int = 0):
	var keys: Array = []
	var by_key := {}
	for who in support_drop_pool:
		var k := support_key(who)
		if k.is_empty():
			continue
		keys.append(k)
		by_key[k] = who
	if min_rarity <= 0:
		var wants := needed_support().filter(func(k): return by_key.has(k))
		if not wants.is_empty():
			var u := support_rng.randf()
			for i in wants.size():
				if u < NEED_DROP_CHANCE * (i + 1):
					gacha.record(wants[i])
					return by_key[wants[i]]
	var key: String = gacha.roll(support_rng, keys, min_rarity)
	return by_key.get(key, support_drop_pool[0])

func spawn_support_drop(at: Vector2, who) -> Sprite2D:
	var spot := clamp_support_drop(at)
	var drop := Sprite2D.new()
	if who != null and "pickup" in who and who.pickup is Sprite2D and who.pickup.texture != null:
		drop.texture = who.pickup.texture
		drop.hframes = who.pickup.hframes
	else:
		drop.texture = preload("res://rosa/pickup.png")
		drop.hframes = 8
	drop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drop.set_meta("support", who)
	drop.set_meta("rarity", support_rarity(who))   # internal only, never shown to players
	drop.set_meta("ground", spot)
	drop.set_meta("age", 0.0)
	drop.position = spot
	$Actors.add_child(drop)
	support_drops.append(drop)
	place_support_drop(drop)
	return drop

func place_support_drop(drop: Sprite2D) -> void:
	var spot: Vector2 = drop.get_meta("ground")
	var age: float = drop.get_meta("age")
	# Same fall-in as Rosa's original pickup, then a gentle bob.
	var lift := 24.0 + roundf(136.0 * pow(maxf(0.0, 1.0 - age / SUPPORT_DROP_FALL), 2.0))
	if age > SUPPORT_DROP_FALL:
		lift += roundf(3.0 * sin((age - SUPPORT_DROP_FALL) * 5.0))
	drop.frame = int(age * 10.0) % drop.hframes
	drop.position = spot - Vector2(0, lift)
	apply_depth_scale(drop, spot.y)

func step_support_drops(dt: float) -> void:
	for drop in support_drops.duplicate():
		if not is_instance_valid(drop):
			support_drops.erase(drop)
			continue
		drop.set_meta("age", float(drop.get_meta("age")) + dt)
		place_support_drop(drop)
		var spot: Vector2 = drop.get_meta("ground")
		# Never collect mid coin toss, so a pickup can't cancel or swap during the toss.
		if not is_support_tossing() and drop.get_meta("age") >= SUPPORT_DROP_FALL and absf(feet.x - spot.x) < 36.0 and absf(feet.y - spot.y) < 34.0:
			collect_support_drop(drop)

# One support slot: picking up a different support replaces the equipped one,
# clearing the old support's unused charges and giving the new one 1 charge.
# The same support you already hold with charges left does not stack (Mark,
# Dec 30): the duplicate stays on the ground. With 0 charges it refills to 1.
func collect_support_drop(drop: Sprite2D) -> void:
	var who = drop.get_meta("support")
	if who != null and is_instance_valid(who) and who == equipped_support and support_charge_count(who) > 0:
		return
	support_drops.erase(drop)
	drop.queue_free()
	if who == null or not is_instance_valid(who):
		return

	var previous = equipped_support
	if previous != null and is_instance_valid(previous) and previous != who:
		clear_support_charges(previous)
		set_support_charges(who, 1)
		equip_support(who)
		refresh_support_hud()
		return
	grant_support_charge(who)
	if equipped_support == null:
		equip_support(who)
	refresh_support_hud()

func support_charge_count(who) -> int:
	if who == null or not is_instance_valid(who):
		return 0
	if who.has_method("get_charges"):
		return int(who.get_charges())
	if "charges" in who:
		return int(who.charges)
	return 0


func grant_support_charge(who) -> void:
	if who.has_method("grant_charge"):
		who.grant_charge()
	elif "charges" in who:
		who.charges = int(who.charges) + 1
		if "stored" in who:
			who.stored = true

func set_support_charges(who, count: int) -> void:
	if who.has_method("set_charges"):
		who.set_charges(count)
		return
	if "charges" in who:
		who.charges = count
	if "stored" in who:
		who.stored = count > 0

func clear_support_charges(who) -> void:
	if who == null or not is_instance_valid(who):
		return
	if who.has_method("clear_charges"):
		who.clear_charges()
		return
	set_support_charges(who, 0)

# Rosa owns the shared Support portrait/button, so mirror the equipped support there.
func refresh_support_hud() -> void:
	if not is_instance_valid(support):
		return
	support.portrait.position = Vector2(548, 22)
	support.hint.position = Vector2(528, 3)
	support.hint.custom_minimum_size = Vector2(190, 38)
	support.hint.size = Vector2(190, 38)
	support.hint.flat = true
	support.hint.self_modulate.a = 0.0      # text drawn by the HUD; stays clickable
	var who = equipped_support
	if who == support or who == null:
		support.portrait.texture = support.portrait_texture
		support.portrait.visible = support.charges > 0
		support.hint.modulate = Color("acff68")
		return
	var charged := support_has_charge(who)
	support.portrait.visible = charged
	if who != null and is_instance_valid(who) and "portrait" in who and who.portrait is Sprite2D and who.portrait.texture != null:
		support.portrait.texture = who.portrait.texture
	support.hint.modulate = support_color(who)
	var label_name := support_name(who)
	support.hint.text = ("%s   •   " % label_name) + load("res://controls.gd").hint("support", true) if charged else "SUPPORT   •   EMPTY"
	var ready: bool = who != null and is_instance_valid(who) and who.has_method("can_activate") and who.can_activate()
	support.hint.disabled = not ready or is_support_tossing()

# The HUD support slot (where the zone readout used to be) shows the held
# support: its icon, name and charges. Rosa is "support" (the built-in one).
func support_color(who) -> Color:
	if who == tyrak:
		return Color("b89cff")
	return Color("c4d8ff") if who == lilreaper else (Color("ff8a7a") if who == raelin else (Color("8fd8ff") if who == rayn else (Color("ff9ac2") if who == exa else (Color("8ce8ff") if who == shyver else (Color("e476ff") if who == cora else (Color("ffa84e") if who == saber else (Color("ff665e") if who == jc else (Color("66f0e0") if who == jes else (Color("c284ff") if who == nachtnova else (Color("f4c45c") if who == mango else (Color("7eff8e") if who == bones else (Color("b0e46e") if who == tulcavaryar else (Color("88ffcf") if who == sylas else (Color("ff9a4a") if who == ember_shade else (Color("e0aaff") if who == nodoka else Color("acff68"))))))))))))))))


func support_name(who) -> String:
	if who == support:
		return "ROSA"
	if who == tyrak:
		return "TYRAK"
	return "LILREAPERJR" if who == lilreaper else ("RAELIN" if who == raelin else ("RAYN" if who == rayn else ("EXA" if who == exa else ("SHYVER" if who == shyver else ("CORA" if who == cora else ("SABER" if who == saber else ("J.C." if who == jc else ("JES" if who == jes else ("NACHTNOVA" if who == nachtnova else ("MANGO" if who == mango else ("BONES" if who == bones else ("TULCAVARYAR" if who == tulcavaryar else ("SYLAS" if who == sylas else ("EMBER SHADE" if who == ember_shade else ("NODOKA & SAYOKO" if who == nodoka else "SUPPORT")))))))))))))))


func hud_support() -> Variant:
	var who = equipped_support
	if who == null or not is_instance_valid(who):
		who = support
	if who == null or not is_instance_valid(who) or support_charge_count(who) <= 0:
		return null
	return who


func support_has_charge(who) -> bool:
	if who == null or not is_instance_valid(who):
		return false
	if "charges" in who:
		return who.charges > 0
	if "stored" in who:
		return who.stored
	return who.has_method("can_activate") and who.can_activate()

func clear_support_drops() -> void:
	for drop in support_drops:
		if is_instance_valid(drop):
			drop.queue_free()
	support_drops.clear()

# F2 Balance menu helper: 0 = NONE, 1..18 = ROSA..TYRAK
func get_tuner_support_index() -> int:
	if equipped_support == tyrak and support_has_charge(tyrak):
		return 18
	if equipped_support == nodoka and support_has_charge(nodoka):
		return 17
	if equipped_support == ember_shade and support_has_charge(ember_shade):
		return 16
	if equipped_support == sylas and support_has_charge(sylas):
		return 15
	if equipped_support == tulcavaryar and support_has_charge(tulcavaryar):
		return 14
	if equipped_support == bones and support_has_charge(bones):
		return 13
	if equipped_support == mango and support_has_charge(mango):
		return 12
	if equipped_support == nachtnova and support_has_charge(nachtnova):
		return 11
	if equipped_support == jes and support_has_charge(jes):
		return 10
	if equipped_support == jc and support_has_charge(jc):
		return 9
	if equipped_support == saber and support_has_charge(saber):
		return 8
	if equipped_support == cora and support_has_charge(cora):
		return 7
	if equipped_support == shyver and support_has_charge(shyver):
		return 6
	if equipped_support == exa and support_has_charge(exa):
		return 5
	if equipped_support == rayn and support_has_charge(rayn):
		return 4
	if equipped_support == raelin and support_has_charge(raelin):
		return 3
	if equipped_support == lilreaper and support_has_charge(lilreaper):
		return 2
	if equipped_support == support and support_has_charge(support):
		return 1
	return 0

func set_tuner_support(index: int) -> void:
	var roster: Array = [support, lilreaper, raelin, rayn, exa, shyver, cora, saber, jc, jes, nachtnova, mango, bones, tulcavaryar, sylas, ember_shade, nodoka, tyrak]
	var idx := wrapi(index, 0, roster.size() + 1)
	if idx == 0:
		for s in roster:
			clear_support_charges(s)
		refresh_support_hud()
		return
	var chosen = roster[idx - 1]
	for s in roster:
		if s != chosen:
			clear_support_charges(s)
	set_support_charges(chosen, maxi(1, int(chosen.charges)))
	equip_support(chosen)
	refresh_support_hud()

# ---- Rosa-style summons for every support -----------------------------------
# Every support opens a sigil circle beside the player, the way Rosa does, and
# rises out of a flare of flames, smoke or lightning in their own colour.
const SummonGateScript := preload("res://summon/summon_gate.gd")
# style, natural fire colours?, peak of the arrival flare, start of the leaving flare
const SUMMON_LOOK := {
	"cora": ["lightning", false, 0.4, 4.85],
	"saber": ["fire", true, 0.3, 6.45],
	"jc": ["fire", true, 0.5, 5.25],
	"nachtnova": ["lightning", false, 0.5, 5.0],
	"mango": ["fire", true, 0.5, 6.05],
	"bones": ["fire", false, 0.5, 5.95],
	"tulcavaryar": ["smoke", false, 0.45, 3.5],
	"sylas": ["smoke", false, 0.4, 2.5],
	"ember_shade": ["fire", true, 0.5, -1.0],
	"nodoka": ["fire", false, 0.5, 3.5],
	"tyrak": ["smoke", false, 0.5, 3.85],
	"raelin": ["fire", true, 0.45, 3.95],
	"rayn": ["lightning", false, 0.45, -1.0],
	"exa": ["water", false, 0.4, -1.0],
	"lilreaper": ["smoke", false, 0.4, -1.0],
}
var summon_gates := {}


# Where Rosa's circle opens: behind the player, on the player's lane, kept on screen.
func summon_point() -> Vector2:
	var cam_x := 480.0
	if has_node("Camera"):
		cam_x = float($Camera.position.x)
	var x := clampf(feet.x - 175.0, cam_x - 400.0, cam_x + 270.0)
	var bounds := wave_bounds()
	x = clampf(x, bounds.x + 60.0, bounds.y - 60.0)
	var y := clampf(feet.y - 9.0, STREET_TOP_Y + 4.0, STREET_BOTTOM_Y - 16.0)
	return Vector2(x, y)


# Support kits are drawn at mid-street size: scale them with depth like everyone else.
func summon_kit_scale(y: float) -> float:
	return depth_scale(y) / depth_scale(447.0)


# Opens the summon gate for a support's kit node. opts can override:
# anchor (circle centre in the kit's local space), scale_mult, width, circle
# (a circle texture for kits that have none), style, natural, tint, peak,
# close_at and slot (a second gate for the same support, e.g. Sayoko).
func open_summon_gate(who, kit: Node2D, opts: Dictionary = {}) -> void:
	var key := support_key(who)
	if key == "" or not is_instance_valid(kit) or kit.get_parent() == null:
		return
	var look: Array = SUMMON_LOOK.get(key, ["fire", false, 0.45, -1.0])
	var slot := key + ":" + str(opts.get("slot", 0))
	var pair: Array = summon_gates.get(slot, [])
	if pair.is_empty() or not is_instance_valid(pair[0]) or pair[0].get_parent() != kit.get_parent():
		for g in pair:
			if is_instance_valid(g):
				g.queue_free()
		pair = []
		for front in [false, true]:
			var g: Node2D = SummonGateScript.new()
			g.front = front
			kit.get_parent().add_child(g)
			pair.append(g)
		summon_gates[slot] = pair
	for g in pair:
		g.style = opts.get("style", look[0])
		g.natural = opts.get("natural", look[1])
		g.peak = opts.get("peak", look[2])
		g.close_at = opts.get("close_at", look[3])
		g.tint = opts.get("tint", support_color(who))
		g.anchor = opts.get("anchor", Vector2.ZERO)
		g.scale_mult = opts.get("scale_mult", 1.0)
		g.width = opts.get("width", 96.0)
		g.circle_tex = opts.get("circle", null)
		g.start(kit, Callable(who, "is_active") if who.has_method("is_active") else Callable())


# A fixed point in the street for gates whose kit lives in screen space.
var _summon_anchor: Node2D = null
func summon_anchor_node() -> Node2D:
	if not is_instance_valid(_summon_anchor):
		_summon_anchor = Node2D.new()
		_summon_anchor.z_index = 6
		add_child(_summon_anchor)
	return _summon_anchor


func step_summon_gates(dt: float) -> void:
	for key in summon_gates:
		for g in summon_gates[key]:
			if is_instance_valid(g) and g.is_running():
				g.step(dt)


func stop_summon_gates() -> void:
	for key in summon_gates:
		for g in summon_gates[key]:
			if is_instance_valid(g):
				g.stop()


func step_support(dt: float, pressed: bool) -> void:
	step_summon_gates(dt)
	if equipped_support != null and equipped_support.has_method("advance"):
		equipped_support.advance(dt, pressed)
	else:
		if pressed:
			activate_support()
		step_support_toss(dt)
	# A support replaced mid-summon keeps playing its cast and burns off screen-side.
	for who in support_roster():
		if who != equipped_support and is_instance_valid(who) and who.has_method("advance_background"):
			who.advance_background(dt)

# A complete tap can arrive between display updates. Ignore key repeat.
var yo_taps := 0
var bonk_tapped := false
var restart_tapped := false
var support_tapped := false

func _input(event: InputEvent) -> void:
	if $HUD/Display.tuning or $HUD/Display.selecting_character:
		return
	# Trigger movement goes through even when it isn't a press: the input
	# reader needs to see a trigger let go so the next pull counts again.
	if event is InputEventJoypadMotion:
		for p in player_inputs:
			p.handle_event(event)
		_collect_p1_taps()
		return
	if not event.is_pressed() or event.is_echo():
		return
	# Debug tools (hero, zone, supports, ...) all live in the F2 panel now.
	if event is InputEventKey and event.keycode == KEY_R:
		restart_tapped = true
	var p1 = player_inputs[0]
	p1.handle_event(event)
	_collect_p1_taps()


func step_respawn_guard(delta: float) -> void:
	if respawn_guard <= 0.0 and not _respawn_blinking:
		return
	respawn_guard = maxf(0.0, respawn_guard - delta)
	# Classic respawn blink: the hero flickers while the shield is up, then
	# goes back to fully visible (only touched while blinking, so other
	# effects that fade the hero are left alone).
	var a := 1.0
	if respawn_guard > 0.0:
		a = 0.25 if fmod(respawn_guard, 0.16) < 0.08 else 1.0
	_respawn_blinking = respawn_guard > 0.0
	for s in [hero, mags_sprite, comet_sprite, bowman_sprite, eva_sprite, kyubi_sprite]:
		if is_instance_valid(s):
			s.modulate.a = a


func _collect_p1_taps() -> void:
	var p1 = player_inputs[0]
	yo_taps += p1.attack_taps
	p1.attack_taps = 0
	if p1.special_tapped:
		bonk_tapped = true
		p1.special_tapped = false
	if p1.support_tapped:
		support_tapped = true
		p1.support_tapped = false

func _process(delta: float) -> void:
	if is_instance_valid(fx):
		fx.step(delta)
	if is_instance_valid(dressing):
		var hsc := depth_scale(feet.y)
		dressing.step(delta, Rect2(feet - Vector2(32.0, 118.0) * hsc, Vector2(64.0, 118.0) * hsc))
	var menu_paused: bool = $HUD/Display.tuning or $HUD/Display.selecting_character
	if is_instance_valid(lilreaper) and lilreaper.requiem != null and is_instance_valid(lilreaper.requiem.audio):
		lilreaper.requiem.audio.stream_paused = menu_paused
	if menu_paused:
		yo_taps = 0
		bonk_tapped = false
		restart_tapped = false
		support_tapped = false
		return
	if game_over:
		step_game_over(delta, player_inputs[0])
		return
	if restart_tapped and gate_state == "bonus":
		restart_tapped = false
	if restart_tapped:
		reset_wave()
		feet = Vector2(152,397)
		hero.flip_h = false
		mags_sprite.flip_h = false
		comet_sprite.flip_h = false
		bowman_sprite.flip_h = false
		eva_sprite.flip_h = false
		kyubi_sprite.flip_h = false
		kyubi_sprite.sync_beasts()
		refresh()
		return
	if is_reaper_combat_locked():
		if idle_anim != null:
			idle_anim.cancel()
		yo_taps = 0
		bonk_tapped = false
		support_tapped = false
		step = Vector2.ZERO
		step_support(delta, false)
		return
	follow_step = 380 * delta
	var p1 = player_inputs[0]
	var move: Vector2 = p1.get_move_vector()
	var yo: bool = p1.is_attack_pressed()
	var bonk: bool = p1.is_special_pressed()
	var support_pressed: bool = support_tapped or p1.consume_support_pressed()
	if is_instance_valid(hero_react) and is_instance_valid(fx):
		var hm := str(hero_react.mode) if hero_react.active() else ""
		if hm == "down" and _hero_mode_seen != "down":
			fx.dust(feet, true)
		_hero_mode_seen = hm
	if sour_t > 0.0:
		sour_t = maxf(0.0, sour_t - delta)
		if player_launch_time > 0.0 or (is_instance_valid(hero_react) and str(hero_react.mode) in ["down", "flight", "held"]):
			sour_t = 0.0
	if fox_fight() and fox.carrying and (support_tapped or support_pressed):
		fox.queue_throw()
		support_tapped = false
		support_pressed = false
		p1.support_tapped = false
	if stun_t > 0.0 or cable_t > 0.0:
		stun_t = maxf(0.0, stun_t - delta)
		if cable_t > 0.0:
			cable_t = maxf(0.0, cable_t - delta)
			var cb := wave_bounds()
			feet.x = clampf(move_toward(feet.x, cable_to, CABLE_SPEED * delta), cb.x, cb.y)
		move = Vector2.ZERO
		yo = false
		bonk = false
		support_pressed = false
		yo_taps = 0
		bonk_tapped = false
	_l5_prev_feet = feet
	if slip_t > 0.0:
		yo = false
		bonk = false
		support_pressed = false
		yo_taps = 0
		bonk_tapped = false
		_step_slip(delta)
	elif skid_t > 0.0:
		var slip_now := yo or yo_taps > 0
		yo = false
		bonk = false
		support_pressed = false
		yo_taps = 0
		bonk_tapped = false
		_step_skid(delta, move, slip_now)
	if latch_active():
		var lane_edge := absf(move.y) > 0.5 and absf(_latch_prev_y) <= 0.5
		_latch_prev_y = move.y
		var shakes := yo_taps + (1 if bonk_tapped else 0) + (1 if lane_edge else 0)
		yo = false
		bonk = false
		support_pressed = false
		yo_taps = 0
		bonk_tapped = false
		step_ankle_latch(delta, shakes)
	if gate_state != "complete" and gate_state != "bonus":
		level_time += delta
	if soul_returning():
		soul.step(delta)
		hurt = maxf(hurt, 0.5)      # untouchable while the soul plays
		move = Vector2.ZERO
		yo = false
		bonk = false
		support_pressed = false
		yo_taps = 0
		bonk_tapped = false
		if soul.revive_done() or soul.last_done():
			_end_soul_return()
			if game_over:
				return
	if is_instance_valid(hero_react) and hero_react.active():
		hero_react.step(delta)
		if hero_react.locks_input():
			move = Vector2.ZERO
			yo = false
			bonk = false
			support_pressed = false
			yo_taps = 0
			bonk_tapped = false
	if bonus_active():
		# The street waits while the bonus round is on screen.
		step_zone3_story(delta, yo)
		yo_taps = 0
		bonk_tapped = false
		support_tapped = false
		return
	if (current_zone == 3 and current_level == 1) or (current_level >= 2 and gate_state != "closed"):
		if step_zone3_story(delta, yo):
			move = Vector2.ZERO
			yo = false
			bonk = false
			support_pressed = false
			yo_taps = 0
			bonk_tapped = false
	# Dash, dash attack and combo cancel (hero_dash.gd): double-tap a direction.
	var dash_step := _step_dash_input(delta, move, yo_taps > 0)
	if dash.active() or dash_step != Vector2.ZERO:
		move = Vector2.ZERO
		yo = false
		bonk = false
		yo_taps = 0
		bonk_tapped = false
	if move.length() > 0.001 or yo or bonk or support_pressed or yo_taps > 0 or bonk_tapped or dash_step != Vector2.ZERO:
		player_engaged = true
	support_tapped = false
	var tossing := is_support_tossing()
	var swinging := player_attacking()
	var launching := player_launch_time > 0.0
	var starting_bonk := (bonk_tapped or (bonk and not bonk_held)) and bonk_ready
	if dash_step != Vector2.ZERO:
		step = dash_step
		feet += step
	elif launching or tossing or swinging or yo_taps > 0 or yo or starting_bonk:
		step = Vector2.ZERO
	else:
		if move.x != 0:
			hero.flip_h = move.x < 0
			if not is_mags_bonk_rain_active():
				mags_sprite.flip_h = hero.flip_h
			comet_sprite.flip_h = hero.flip_h
			comet_beast.set_facing(hero.flip_h)
			if not is_bowman_holy_light_active():
				bowman_sprite.flip_h = hero.flip_h
			if not is_eva_null_rift_active():
				eva_sprite.flip_h = hero.flip_h
			if not is_kyubi_legion_active():
				kyubi_sprite.flip_h = hero.flip_h
		step = move.limit_length() * current_move_speed() * delta
		feet += step
	refresh()
	step_support(delta, support_pressed)
	step_summon_depth()
	step_support_drops(delta)
	if true:
		if current_zone == 2 and current_level == 1 and is_instance_valid(zone2_street):
			zone2_street.step_fx(delta)
		if current_level >= 2 and is_instance_valid(level2_street):
			level2_street.step_shock(delta, wave_active)
			_apply_floor_shock()
			level2_street.step_coast(delta, wave_active, feet, player_facing())
			_apply_coast_hazards()
			level2_street.step_citrus(delta, wave_active, feet, player_facing())
			_apply_citrus_hazards()
			_apply_belts(delta)
			level2_street.step_butter(delta, wave_active, feet, player_facing())
			_apply_butter(delta)
			_step_brimstone(delta)
			if is_instance_valid(fox) and current_level == 8:
				fox.step(delta)
		var prop_swing := (yo_taps > 0 or player_attacking()) and not tossing and not launching and hurt <= 0.64
		_step_zone2_props(delta, prop_swing)
	fight(delta, yo, bonk)

# The zone's back limit: "lane_top" in stage/levelN/zoneM.json, else 373.
func zone_lane_top(level: int, zone: int) -> float:
	var path: String = "res://stage/level%d/zone%d.json" % [level, zone]
	if not FileAccess.file_exists(path):
		return STREET_TOP_DEFAULT
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		return STREET_TOP_DEFAULT
	return clampf(float(d.get("lane_top", STREET_TOP_DEFAULT)), STREET_TOP_DEFAULT, STREET_BOTTOM_Y - 60.0)


# carry_support: moving on to the next zone of the level. The support the player
# holds keeps its charges, and support drops still on the ground (a mini-boss
# drop the player walked past) are waiting at the start of the next zone, so the
# player still chooses whether to swap. A fresh level start (carry false) resets.
func load_zone(zone_num: int, carry_support: bool = false, carry_drops: bool = true) -> void:
	var carried = null
	var carried_charges := 0
	var carried_drops: Array = []
	if carry_support:
		if equipped_support != null and is_instance_valid(equipped_support):
			carried = equipped_support
			carried_charges = support_charge_count(carried)
		for drop in support_drops:
			if carry_drops and is_instance_valid(drop) and drop.get_meta("support") != null:
				carried_drops.append(drop.get_meta("support"))
	current_zone = clampi(zone_num, 1, 3)
	STREET_TOP_Y = zone_lane_top(current_level, current_zone)
	if is_instance_valid(bonus_layer):
		bonus_layer.queue_free()
	bonus = null
	bonus_layer = null
	if current_zone == 1:
		bonus_result = ""
	waves = zone_waves(current_level, current_zone)
	if current_zone == 1:
		level_time = 0.0
		level_kos = 0
		level_falls = 0
		level_props = 0
		if not _keep_lives_once:
			lives = START_LIVES
	_keep_lives_once = false
	var l1 := current_level == 1
	if has_node("Street"):
		$Street.visible = l1 and current_zone == 1
	if is_instance_valid(zone2_street):
		zone2_street.visible = l1 and current_zone == 2
	if is_instance_valid(zone3_street):
		zone3_street.visible = l1 and current_zone == 3
	if is_instance_valid(level2_street):
		level2_street.visible = not l1
		if not l1:
			level2_street.set_level_zone(current_level, current_zone)
	_shock_hit_id.clear()
	reset_wave()
	feet = Vector2(152, 430) if (current_zone >= 2 or not l1) else Vector2(152, 397)
	if carried != null and carried_charges > 0:
		set_support_charges(carried, carried_charges)
		equip_support(carried)
		refresh_support_hud()
	for i in carried_drops.size():
		var d := spawn_support_drop(Vector2(feet.x + 130.0 + 60.0 * i, feet.y), carried_drops[i])
		d.set_meta("age", SUPPORT_DROP_FALL)      # already landed, no fall-in
	hero.flip_h = false
	mags_sprite.flip_h = false
	comet_sprite.flip_h = false
	bowman_sprite.flip_h = false
	eva_sprite.flip_h = false
	kyubi_sprite.flip_h = false
	kyubi_sprite.sync_beasts()
	refresh()

func _clear_zone2_props() -> void:
	for p in zone2_props:
		if is_instance_valid(p):
			p.queue_free()
	zone2_props.clear()

func _spawn_zone2_props() -> void:
	_clear_zone2_props()
	if is_instance_valid(dressing):
		dressing.build(current_level, current_zone, $Actors)
	if L267_PROPS.has(current_level):
		for k in 4:
			var kind7: String = L267_PROPS[current_level][current_zone - 1][k]
			var p7: Node2D = Zone2PropScript.new()
			p7.setup(kind7, Vector2(440.0 + k * 380.0, L3_LANE_Y[(k + current_zone) % 3]))
			p7.broken.connect(_on_zone2_prop_broken)
			$Actors.add_child(p7)
			zone2_props.append(p7)
		return
	if current_level == 8:
		# Two muffin crates per zone, kept clear of the Fox U arena (x 1600+).
		for k in 2:
			var p8: Node2D = Zone2PropScript.new()
			p8.setup("muffin_crate", Vector2([560.0, 1240.0][k] + 80.0 * (current_zone - 1), L3_LANE_Y[(k + current_zone) % 3]))
			p8.broken.connect(_on_zone2_prop_broken)
			$Actors.add_child(p8)
			zone2_props.append(p8)
		return
	if current_level == 5:
		for k in 6:
			var lane5 := (k + current_zone - 1) % 3
			var kind5: String = L5_PROPS[current_zone - 1][k % 3]
			var p6: Node2D = Zone2PropScript.new()
			p6.setup(kind5, Vector2(440.0 + k * 330.0, L3_LANE_Y[lane5]))
			p6.broken.connect(_on_zone2_prop_broken)
			$Actors.add_child(p6)
			zone2_props.append(p6)
		return
	if current_level == 4:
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
		for k in 6:
			var lane3 := (k + current_zone - 1) % 3
			var kind3: String = L3_PROP_KINDS[(k + current_zone - 1) % 3]
			var p4: Node2D = Zone2PropScript.new()
			p4.setup(kind3, Vector2(440.0 + k * 330.0, L3_LANE_Y[lane3]))
			p4.broken.connect(_on_zone2_prop_broken)
			$Actors.add_child(p4)
			zone2_props.append(p4)
		return
	if current_level >= 2:
		return      # Level 2 tables and bottles come later as their own actors
	var zone_specs := {
		# Zone 1 city street: trash cans heal, the newspaper box gives a support.
		1: [["trash_can", Vector2(470.0, 400.0)], ["newspaper_box", Vector2(1010.0, 392.0)],
			["crate", Vector2(1330.0, 408.0)], ["trash_can", Vector2(1720.0, 404.0)]],
		# Zone 3 Club Tartarus: ice buckets heal, the urn gives a support, the brazier
		# sets a fire that burns enemies, and the lucky crate before the arena gives Epic+.
		3: [["ice_bucket", Vector2(560.0, 404.0)], ["brazier", Vector2(880.0, 396.0)],
			["gold_urn", Vector2(1160.0, 398.0)], ["ice_bucket", Vector2(1360.0, 412.0)],
			["lucky_crate", Vector2(1600.0, 400.0)]],
	}
	if zone_specs.has(current_zone):
		for spec3 in zone_specs[current_zone]:
			var p3: Node2D = Zone2PropScript.new()
			p3.setup(str(spec3[0]), Vector2(spec3[1]))
			p3.broken.connect(_on_zone2_prop_broken)
			$Actors.add_child(p3)
			zone2_props.append(p3)
		return
	if current_zone != 2:
		return
	var specs := [
		["barrel", Vector2(270.0, 396.0)],
		["crate", Vector2(450.0, 404.0)],
		["hydrant", Vector2(770.0, 398.0)],
		["fusebox", Vector2(1140.0, 400.0)],
		["crate", Vector2(1480.0, 412.0)],
		["barrel", Vector2(1740.0, 398.0)],
		["crate", Vector2(1860.0, 406.0)],
		["fusebox", Vector2(2020.0, 402.0)],
	]
	for spec in specs:
		var p: Node2D = Zone2PropScript.new()
		p.setup(str(spec[0]), Vector2(spec[1]))
		p.broken.connect(_on_zone2_prop_broken)
		$Actors.add_child(p)
		zone2_props.append(p)

# Brazier fire on the road: every 0.5 s it burns enemies standing in it.
var burn_patches: Array = []
const BURN_TICK := 0.5
const BURN_HALF := Vector2(62.0, 24.0)


func _step_burn_patches(dt: float) -> void:
	for b in burn_patches.duplicate():
		b["t"] = float(b["t"]) - dt
		b["tick"] = float(b["tick"]) - dt
		if float(b["tick"]) <= 0.0:
			b["tick"] = BURN_TICK
			var at: Vector2 = b["pos"]
			for e in enemies.duplicate():
				if not is_instance_valid(e) or not enemies.has(e):
					continue
				var gap: Vector2 = e.position - at
				if absf(gap.x) <= BURN_HALF.x and absf(gap.y) <= BURN_HALF.y:
					if is_burning(e):
						continue
					fire_strike(e, 2, 1 if gap.x >= 0.0 else -1, false)
		if float(b["t"]) <= 0.0:
			burn_patches.erase(b)


func _step_zone2_props(dt: float, attacking: bool) -> void:
	_step_burn_patches(dt)
	_prop_hit_cd = maxf(0.0, _prop_hit_cd - dt)
	for p in zone2_props:
		if not is_instance_valid(p):
			continue
		p.step(dt)
		if p.has_method("jet_active") and p.jet_active():
			_hydrant_jet_push(p, dt)
		if attacking and _prop_hit_cd <= 0.0 and p.intact and hero_reaches_prop(p):
			_prop_hit_cd = 0.22
			p.take_hit(feet.x)
		if p.intact and SCENERY_KINDS.has(str(p.kind)):
			_scenery_crash(p)


# --- Breakable scenery (Mark approved 2026-12-28; Final Fight / Simpsons) ---
# One marked prop type per level shatters when an enemy is knocked into it:
# flung through the air (launch / knockback) or smashed into the background.
# The prop breaks with its own break art and keeps its usual reward; the
# enemy takes no extra damage.
const SCENERY_KINDS := ["champagne_bucket", "citrus_crate", "muffin_crate"]   # Level 2, 4, 8
const SCENERY_LANE := 30.0


func _scenery_hitter(p: Node2D) -> Node2D:
	var reach: float = (p.intact_half_width() if p.has_method("intact_half_width") else 30.0) + 18.0
	for s in smashes:
		var e: Node2D = s["e"]
		if not is_instance_valid(e):
			continue
		var u := clampf(float(s["t"]) / SMASH_TIME, 0.0, 1.0)
		var ground: Vector2 = (s["from"] as Vector2).lerp(s["to"], 1.0 - pow(1.0 - u, 2.0))
		if absf(ground.x - p.position.x) < reach and absf(ground.y - p.position.y) < SCENERY_LANE:
			return e
	for e in enemies:
		if not is_instance_valid(e) or not ("reaction" in e) or e.reaction == null:
			continue
		if not e.reaction.is_airborne():
			continue
		if absf(e.position.x - p.position.x) < reach and absf(e.position.y - p.position.y) < SCENERY_LANE:
			return e
	return null


func _scenery_crash(p: Node2D) -> void:
	var e := _scenery_hitter(p)
	if e == null:
		return
	p.hp = 1
	p.take_hit(e.position.x)
	play_sfx("break", 3.0)
	camera_shake_time = maxf(camera_shake_time, 0.12)
	camera_shake_amp = maxf(camera_shake_amp, 4.0)
	if is_instance_valid(fx):
		fx.hit_flash(p.position - Vector2(0, 30), "hit_heavy")

# Prop surprises (Mark's idea): breaking a plain prop sometimes explodes
# (2 damage and a launch to enemies close by) or pops a cork/bolt into the
# nearest enemy's eye (1 damage, stunned 1.2 s). Only with Kane's art in
# props/ (surprise_boom, surprise_pop, eye_hit); otherwise never.
const SURPRISE_BOOM_CHANCE := 0.15
const SURPRISE_POP_CHANCE := 0.15
const SURPRISE_KINDS_SKIP := ["hydrant", "fusebox", "brazier", "dispenser", "acid_barrel", "butter_crate", "cream_drum"]
const BOOM_RADIUS := 120.0
const POP_RANGE := 420.0
static var surprises_on := true
static var surprises_force := false        # tests: run without the art
var surprise_roll: Callable = func() -> float: return randf()   # tests replace this

func surprises_ready() -> bool:
	if surprises_force:
		return true
	return surprises_on and ResourceLoader.exists("res://props/surprise_boom.png") \
		and ResourceLoader.exists("res://props/surprise_pop.png") and ResourceLoader.exists("res://props/eye_hit.png")

func _prop_surprise(kind: String, at: Vector2) -> String:
	if not surprises_ready() or SURPRISE_KINDS_SKIP.has(kind):
		return ""
	var r: float = surprise_roll.call()
	if r < SURPRISE_BOOM_CHANCE:
		fx.play_once("res://props/surprise_boom.png", at - Vector2(0, 40), 8, 18.0)
		play_sfx("break", 4.0)
		boss_shake(0.18, 6.0)
		var bounds := wave_bounds()
		for e in enemies.duplicate():
			if is_instance_valid(e) and enemies.has(e) and e.position.distance_to(at) <= BOOM_RADIUS:
				var dir := 1 if e.position.x >= at.x else -1
				apply_reaction_strike(e, "launch", dir, 2, {"attack_id": next_attack_id("prop_boom"),
					"wall": bounds.x if dir < 0 else bounds.y, "breaks_armor": true})
		return "boom"
	if r < SURPRISE_BOOM_CHANCE + SURPRISE_POP_CHANCE:
		var best: Node2D = null
		var best_d := POP_RANGE
		for e in enemies:
			if is_instance_valid(e) and e.visible and e.position.distance_to(at) < best_d:
				best = e; best_d = e.position.distance_to(at)
		if best == null:
			return ""
		var target: Node2D = best
		var head := Vector2(0, -92.0)
		var pop := Sprite2D.new()
		pop.texture = load("res://props/surprise_pop.png") if ResourceLoader.exists("res://props/surprise_pop.png") else null
		pop.hframes = 4
		pop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pop.z_index = 5
		pop.position = at - Vector2(0, 40)
		fx.add_child(pop)
		var tw := pop.create_tween()
		var flight := 0.28
		tw.tween_method(func(u: float):
			if is_instance_valid(target):
				var to: Vector2 = target.position + head * absf(target.scale.y)
				pop.position = (at - Vector2(0, 40)).lerp(to, u) - Vector2(0, 60.0 * 4.0 * u * (1.0 - u))
			pop.frame = int(u * 12.0) % 4, 0.0, 1.0, flight)
		tw.tween_callback(func():
			pop.queue_free()
			if is_instance_valid(target) and enemies.has(target):
				fx.play_once("res://props/eye_hit.png", head, 6, 10.0, target)
				play_sfx("hit_heavy")
				hit_enemy(target, 1, false)
				if is_instance_valid(target) and target.has_method("stagger"):
					target.stagger(1.2, true))
		return "pop"
	return ""


# The hydrant's water keeps running for its loop time: any enemy standing in
# the stream (same lane band, within the jet's reach) is pushed along it and,
# the first time it's caught, knocked off balance (1 damage). Visual stream in
# zone2/prop.gd.
const JET_PUSH_SPEED := 150.0
func _hydrant_jet_push(p: Node2D, dt: float) -> void:
	var dir: int = p.jet_dir()
	var bounds := wave_bounds()
	var cast_id := "hydrant_%d" % p.get_instance_id()
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		var dx: float = (e.position.x - p.position.x) * float(dir)
		if absf(e.position.y - p.position.y) > p.JET_LANE or dx < -20.0 or dx > p.JET_REACH:
			continue
		if not e.has_meta(cast_id):
			e.set_meta(cast_id, true)
			apply_reaction_strike(e, "lean", dir, 1, {
				"attack_id": next_attack_id("hydrant_jet"), "wall": bounds.x if dir < 0 else bounds.y,
				"knockback": 60.0, "lean_level": 1, "breaks_armor": true})
		elif e.get_meta("entered", false):
			e.position.x = clampf(e.position.x + float(dir) * JET_PUSH_SPEED * dt, bounds.x, bounds.y)

# Breakables use the same reach rule as enemies, with each hero's own weapon:
# yo-yo, sword, fists, whip, or Kyubi's fox orbit. Bowman's daggers break
# props in flight (step_daggers), so his bow doesn't swing at them.
const PROP_LANE := 36.0


func hero_reaches_prop(p: Node2D) -> bool:
	var half: float = p.intact_half_width() if p.has_method("intact_half_width") else 28.0
	if is_kyubi():
		var r: float = kyubi_sprite.HEIGHT_PX * 0.5 * float(maxi(1, kyubi_sprite.stage))
		return kyubi_reaches(feet, r, p, half)
	if is_bowman():
		return false
	var tip := hero_tip(1) * depth_scale(feet.y)       # the first strike's (shortest) tip
	return hero_reaches(feet, player_facing(), tip, PROP_LANE, p, half)


func _prop_fx(world_pos: Vector2) -> void:
	if is_instance_valid(fx):
		fx.dust(world_pos, true)
		fx.sparks(world_pos - Vector2(0, 30), Color("e8c08a"))
	play_sfx("break")


func _on_zone2_prop_broken(prop: Node2D, kind: String, world_pos: Vector2) -> void:
	level_props += 1
	_prop_fx(world_pos)
	_prop_surprise(kind, world_pos)
	if PROP_HEAL_2.has(kind):
		hp = mini(MAX_HP, hp + 2)
	elif PROP_HEAL_3.has(kind):
		hp = mini(MAX_HP, hp + 3)
	elif PROP_SUPPORT.has(kind):
		if not support_drop_pool.is_empty():
			spawn_prop_support_drop(world_pos, gacha_pick())
	elif kind == "newspaper_box" or kind == "gold_urn" or kind == "muffin_crate":
		if not support_drop_pool.is_empty():
			spawn_prop_support_drop(world_pos, gacha_pick())
	elif kind == "lucky_crate":
		camera_shake_time = maxf(camera_shake_time, 0.12)
		camera_shake_amp = maxf(camera_shake_amp, 3.0)
		if not support_drop_pool.is_empty():
			spawn_prop_support_drop(world_pos, gacha_pick(SupportGachaScript.EPIC))
	elif kind == "cooler" or kind == "citrus_crate" or kind == "lemon_stand" or kind == "sugar":
		hp = mini(MAX_HP, hp + 2)
	elif kind == "statue" or kind == "golden_cow":
		hp = mini(MAX_HP, hp + 3)
	elif kind == "milk" or kind == "toast_stack":
		hp = mini(MAX_HP, hp + 2)
	elif kind == "butter_crate":
		hp = mini(MAX_HP, hp + 2)
		if is_instance_valid(level2_street):
			level2_street.add_slick(world_pos.x, world_pos.y)
	elif kind == "churn":
		if is_instance_valid(level2_street):
			level2_street.add_slick(world_pos.x, world_pos.y)
	elif kind == "cream_drum":
		if is_instance_valid(level2_street):
			level2_street.add_butter_hazard("pour", world_pos.x, world_pos.y, 0.65)
	elif kind == "dispenser" or kind == "acid_barrel":
		if is_instance_valid(level2_street):
			level2_street.add_pool(world_pos.x, world_pos.y)
	elif kind == "trash_can" or kind == "ice_bucket":
		hp = mini(MAX_HP, hp + 2)
	elif kind == "brazier":
		boss_shake(0.12, 4.0)
		burn_patches.append({"pos": world_pos, "t": float(prop.KINDS["brazier"]["loop"]), "tick": 0.0})
	elif kind == "crate" or kind == "barrel":
		if hp < MAX_HP:
			hp = mini(MAX_HP, hp + 2)
		elif not support_drop_pool.is_empty():
			spawn_prop_support_drop(world_pos, gacha_pick())
	elif kind == "hydrant":
		camera_shake_time = maxf(camera_shake_time, 0.16)
		camera_shake_amp = maxf(camera_shake_amp, 5.0)
		# The jet itself runs in _hydrant_jet_push while the water flows.
	elif kind == "fusebox":
		camera_shake_time = maxf(camera_shake_time, 0.22)
		camera_shake_amp = maxf(camera_shake_amp, 7.5)
		for e in enemies.duplicate():
			if not is_instance_valid(e) or not enemies.has(e):
				continue
			if e.position.distance_to(world_pos) <= 165.0:
				if e.has_method("apply_shock"):
					# Face the fuse box the arc came from.
					e.apply_shock(e.position.x < world_pos.x)
				hit_enemy(e, 2, false)

func refresh() -> void:
	if wave_active and enemies.is_empty() and not fox_fight():
		wave_active = false
		wave_index += 1
	if not wave_active and wave_index < waves.size() and feet.x >= waves[wave_index].trigger:
		start_wave()
	if wave_active:
		var wave: Dictionary = waves[wave_index]
		feet.x = clampf(feet.x, wave.min_x, wave.max_x)
	var max_street_x: float = street_max_x()
	var max_cam_left: float = 1600.0 if (current_zone >= 2 or current_level >= 2) else 1280.0
	feet.x = clampf(feet.x, 54.0, max_street_x)
	feet.y = clampf(feet.y, STREET_TOP_Y, STREET_BOTTOM_Y)
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	var left := clampf(actor.position.x - 410.0, 0.0, max_cam_left)
	if wave_active:
		left = waves[wave_index].camera
	if feet.x == 152 and wave_index == 0 and not wave_active:
		left = 0.0
	else:
		left = move_toward($Camera.position.x - 480.0, left, ceilf(follow_step))
	$Camera.position.x = left + 480.0
	if current_level >= 2 and is_instance_valid(level2_street):
		level2_street.set_view(left)
	elif current_zone == 2 and is_instance_valid(zone2_street):
		zone2_street.set_view(left)
	elif current_zone == 3 and is_instance_valid(zone3_street):
		zone3_street.set_view(left)
	else:
		$Street.set_view(left)
	if is_instance_valid(dressing):
		dressing.set_view(left)
	# Level 2 Zone 3: the last wave is done, the freight lift is the way out.
	if current_level == 8 and current_zone == 3 and wave_index >= waves.size() and not wave_active and gate_state == "closed" \
			and is_instance_valid(fox) and not fox.asleep() and not fox.active() and feet.x >= 1900.0:
		start_fox()      # the last 960 px of The Final Batch: Fox U
	if current_level >= 2 and current_zone == 3 and wave_index >= waves.size() and not wave_active and gate_state == "closed" \
			and (current_level != 8 or (is_instance_valid(fox) and fox.asleep())):
		gate_state = "open"
		gate_t = 0.0
	var zone1_exit := 2180.0 if current_level == 1 else 2440.0
	if current_zone == 1 and wave_index >= waves.size() and feet.x >= zone1_exit and not reached:
		reached = true
		zone_two_requested.emit()
		if DisplayServer.get_name() != "headless":
			call_deferred("load_zone", 2, true)
	if current_zone == 2 and wave_index >= waves.size() and feet.x >= 2440.0 and not reached:
		reached = true
		zone_three_requested.emit()
		if DisplayServer.get_name() != "headless":
			call_deferred("load_zone", 3, true)

signal zone_two_requested
signal zone_three_requested
signal level_completed
const Thug := preload("res://thug.gd")
var enemies: Array[Thug] = []
var corpses: Array[Thug] = []
var reached := false
const MAX_HP := 6
# Playtest adjustments last through R, but never change the saved defaults.
const DEFAULT_DAMAGE := {"yoyo": 1, "bonk": 2, "enemy": 1}
var damage := DEFAULT_DAMAGE.duplicate()
# F2 tuning: extra HP added to every thug on top of its authored life.
# Regular thugs (3) and tough thugs (6) both get it, so tough stays tougher.
const MAX_ENEMY_BONUS := 9
var enemy_hp_bonus := 0
var hp := MAX_HP
var silver := preload("res://silver_combo.gd").new()
var hurt := 0.0
# The same stock lasts across all waves until the player loses a life.
const MAX_BONKS := 3
var bonk_charges := MAX_BONKS
var bonk_held := false
# Mags pressed K while no enemy was on screen yet and is still holding it.
var bonk_rain_pending := false
# Bowman pressed K while no enemy was on screen yet and is still holding it.
var holy_light_pending := false
# E-Va pressed K while no enemy was on screen yet and is still holding it.
var null_rift_pending := false
# Dark Kyubi pressed K while no enemy was on screen yet and is still holding it.
var kyubi_legion_pending := false
var bonk_ready: bool:
	get:
		if bonk_charges <= 0:
			return false
		if is_mags():
			# Ready whenever charged, enemies or not.
			return not is_mags_bonk_rain_active() and not is_support_tossing()
		if is_bowman():
			# Ready whenever charged, enemies or not.
			return not is_bowman_holy_light_active() and not is_support_tossing()
		if is_eva():
			# Ready whenever charged, enemies or not.
			return not is_eva_null_rift_active() and not is_support_tossing()
		if is_kyubi():
			# Ready whenever charged, enemies or not.
			return not is_kyubi_legion_active() and not is_support_tossing()
		if is_comet():
			return not is_comet_beast_active() and not is_support_tossing()
		return special_wind <= 0.0
var special_wind := 0.0
var special_hit_done := false
const SPECIAL_WIND := 0.72
const SPECIAL_HIT_T := 0.48

# The original guard is also used for the HUD portrait.
const THROW_SHEET := preload("street/panda_throw.png")
const WALK_SHEET := preload("street/panda_walk.png")
const BONK_SHEET := preload("street/panda_bonk.png")
# One walk frame per 22 px traveled (Mark, Jan 1: keep 22, draw the character to fit).
const WALK_STRIDE := 22.0
var step := Vector2.ZERO
var walk_travel := 0.0

func use_sheet(sheet: Texture2D, columns: int, rows: int) -> void:
	if hero.texture == sheet:
		return
	hero.texture = sheet
	hero.hframes = columns
	hero.vframes = rows
	hero.frame = 0
	hero.position = Vector2(-170 if hero.flip_h else 170, -93) if sheet == BONK_SHEET else Vector2(0, -52)
	if sheet != BONK_SHEET:
		for beam in bonk_fan:
			beam.hide()

# BONK fans out: a side beam above and below the main blast points into the next
# lane each way, so the art covers the lanes the burst already hits. The beam is
# the letterless blast from cell 4 of the BONK sheet, hinged at the mouth.
const BONK_FAN_REGION := Rect2(640, 278, 195, 118)
const BONK_FAN_MOUTH := Vector2(-128, 16)       # in the hero's centered 512 x 208 cell
const BONK_FAN_ANGLE := 16.0                    # degrees
const BONK_FAN_SCALE := {3: 0.6, 4: 1.0, 5: 1.4, 6: 1.5, 7: 1.5, 8: 1.4, 9: 0.9}   # by blast pose
var bonk_fan: Array[Sprite2D] = []

func update_bonk_fan() -> void:
	if bonk_fan.is_empty():
		for i in 2:
			var beam := Sprite2D.new()
			beam.texture = BONK_SHEET
			beam.region_enabled = true
			beam.region_rect = BONK_FAN_REGION
			beam.centered = false
			beam.offset = Vector2(0, -58)
			beam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			beam.show_behind_parent = true
			hero.add_child(beam)
			bonk_fan.append(beam)
	var size: float = BONK_FAN_SCALE.get(hero.frame, 0.0)
	var side := -1.0 if hero.flip_h else 1.0
	for i in 2:
		var beam := bonk_fan[i]
		beam.visible = size > 0.0
		beam.position = BONK_FAN_MOUTH * Vector2(side, 1.0)
		beam.rotation = deg_to_rad(BONK_FAN_ANGLE) * side * (-1.0 if i == 0 else 1.0)
		beam.scale = Vector2(maxf(size, 0.01) * side, maxf(size, 0.01))

func guard_pose() -> void:
	use_sheet(THROW_SHEET, 3, 4)
	hero.frame = 0

func update_bonk_pose() -> void:
	if bonk_volley_on():
		for beam in bonk_fan:
			beam.hide()
		if bonk_volley.native_cast:
			# Kane's native cast sheet: cells picked by his per-frame start times.
			use_sheet(BONK_SHEET, 3, 4)
			hero.position = Vector2(-170 if hero.flip_h else 170, -93)
			var cf: int = bonk_volley.cast_frame()
			hero.frame = cf if cf >= 0 else 11
			return
		# Test: Kane's native cast sheet isn't in yet. With his archived arm
		# proxies loaded (test scripts only) the hero thrusts the casting hand;
		# otherwise he holds the guard pose (never the old mouth blast).
		var px: Array = bonk_volley.proxies
		if px.size() == 2 and bonk_volley.current_hand >= 0:
			hero.texture = px[bonk_volley.current_hand]
			hero.hframes = 1
			hero.vframes = 1
			hero.frame = 0
			var feet_off: Vector2 = bonk_volley.PROXY_FEET - Vector2(80, 64)
			hero.position = Vector2(-feet_off.x if not hero.flip_h else feet_off.x, -feet_off.y)
			return
		guard_pose()
		return
	use_sheet(BONK_SHEET, 3, 4)
	# Body feet in each 512 x 208 BONK cell sit at (86, 197) (170 px left of cell center);
	# mirror about feet so BONK stays planted without snapping back on exit.
	hero.position = Vector2(-170 if hero.flip_h else 170, -93)
	var t := 1.0 - special_wind / SPECIAL_WIND
	hero.frame = clampi(floori(t * 12.0), 0, 11)
	update_bonk_fan()


func update_pose() -> void:
	if special_wind > 0.0:
		update_bonk_pose()
		return
	if silver.frame >= 0:
		use_sheet(silver.SHEET, 4, 6)
		# Pivot (80, 180) in a centered 320 x 192 cell, mirrored about feet.
		hero.position = Vector2(-80 if hero.flip_h else 80, -84)
		hero.frame = silver.frame
		return
	if step.length() <= 0.001:
		walk_travel = 0.0
		guard_pose()
		return
	use_sheet(WALK_SHEET, 4, 2)
	walk_travel += step.length()
	hero.frame = int(walk_travel / WALK_STRIDE) % 8

func reset_wave() -> void:
	sour_t = 0.0
	if is_instance_valid(fox) and not fox.asleep():
		fox.reset()
	stun_t = 0.0
	cable_t = 0.0
	_end_brimstone()
	brim_wait = 4.0
	skid_t = 0.0
	slip_t = 0.0
	_butter_seen.clear()
	if latch_active():
		end_ankle_latch(false)
	stop_summon_gates()
	if is_instance_valid(support):
		support.reset()
	if is_instance_valid(lilreaper):
		lilreaper.reset()
	if is_instance_valid(raelin):
		raelin.reset()
	if is_instance_valid(rayn):
		rayn.reset()
	if is_instance_valid(exa):
		exa.reset()
	if is_instance_valid(shyver):
		shyver.reset()
	if is_instance_valid(cora):
		cora.reset()
	if is_instance_valid(saber):
		saber.reset()
	if is_instance_valid(jc):
		jc.reset()
	if is_instance_valid(jes):
		jes.reset()
	if is_instance_valid(nachtnova):
		nachtnova.reset()
	if is_instance_valid(mango):
		mango.reset()
	if is_instance_valid(bones):
		bones.reset()
	if is_instance_valid(tulcavaryar):
		tulcavaryar.reset()
	if is_instance_valid(sylas):
		sylas.reset()
	if is_instance_valid(ember_shade):
		ember_shade.reset()
	if is_instance_valid(nodoka):
		nodoka.reset()
	if is_instance_valid(tyrak):
		tyrak.reset()
	if equipped_support != null and not support_drop_pool.has(equipped_support) and is_instance_valid(equipped_support) and equipped_support.has_method("reset"):
		equipped_support.reset()
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for e in corpses:
		if is_instance_valid(e):
			e.queue_free()
	corpses.clear()
	clear_smashes()
	clear_status_fx()
	clear_daggers()
	clear_support_drops()
	_spawn_zone2_props()
	burn_patches.clear()
	clear_burns()
	menoga = null
	breaker = null
	if is_instance_valid(hero_react):
		dash.cancel()
		hero_react.cancel()
	boss_holding = false
	boss_hold_lift = 0.0
	for f in boss_fleeing:
		if is_instance_valid(f):
			f.queue_free()
	boss_fleeing.clear()
	gate_state = "closed"
	gate_t = 0.0
	actor.modulate.a = 1.0
	if is_instance_valid(zone3_street):
		zone3_street.set_open(0.0)
	wave_index = 0
	wave_active = false
	wave_kills = 0
	player_engaged = false
	camera_shake_time = 0.0
	camera_shake_amp = 0.0
	$Camera.offset = Vector2.ZERO
	reached = false
	bonk_held = false
	bonk_rain_pending = false
	holy_light_pending = false
	null_rift_pending = false
	kyubi_legion_pending = false
	walk_travel = 0.0
	for slot in coop_bonk_rains:
		var ctrl = coop_bonk_rains[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_comet_beasts:
		var ctrl = coop_comet_beasts[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_holy_lights:
		var ctrl = coop_holy_lights[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_null_rifts:
		var ctrl = coop_null_rifts[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_kyubi_legions:
		var ctrl = coop_kyubi_legions[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	start_life(0.0)

func defeat(from_x: float = NAN) -> void:
	sour_t = 0.0
	stun_t = 0.0
	cable_t = 0.0
	_end_brimstone()
	skid_t = 0.0
	slip_t = 0.0
	if latch_active():
		end_ankle_latch(false)
	# Preserve the fight and held input: require a fresh press after respawn.
	if is_instance_valid(soul) and soul.playing():
		return
	level_falls += 1
	lives -= 1
	var last_life := lives <= 0
	if last_life:
		lives = 0
	if is_nan(from_x):
		from_x = feet.x + float(player_facing()) * 60.0
	# Clear holds, supports and combos, then play the Soul Return. The hero
	# can't be hit while it plays; control comes back when the revive is on
	# guard, or the fail screen opens once the last soul has left.
	start_life(1.25)
	hurt = 99.0
	if last_life:
		hp = 0
	if not (SOUL_RETURN and is_instance_valid(soul) and soul.start(last_life, from_x)):
		_end_soul_return()


# The Soul Return is over: back in the fight, or the fail screen.
func _end_soul_return() -> void:
	var was_last: bool = is_instance_valid(soul) and soul.last
	if lives <= 0 or was_last:
		enter_game_over()
		return
	if is_instance_valid(soul):
		soul.stop()
	start_life(1.25)
	hurt = 0.0                     # the blinking respawn shield protects, not the hit tint
	respawn_guard = RESPAWN_GUARD


# Skip straight to the end of a playing Soul Return (used by checks).
func finish_soul_return() -> void:
	if is_instance_valid(soul) and soul.playing():
		_end_soul_return()


func soul_returning() -> bool:
	return is_instance_valid(soul) and soul.playing()


func enter_game_over() -> void:
	game_over = true
	game_over_stage = "menu"
	game_over_t = 0.0
	game_over_choice = 0 if has_continue() else 1
	_game_over_prev_y = 0.0
	_cancel_player_actions()
	stop_summon_gates()
	yo_taps = 0
	bonk_tapped = false
	support_tapped = false


# CONTINUE: back to Zone 1 of this level with full lives; QUIT: the title.
func resolve_game_over(choice: int) -> void:
	if choice == 0 and not has_continue():
		choice = 1                        # no continues left: the run is over
	game_over = false
	game_over_stage = "menu"
	if choice == 0 and START_CONTINUES >= 0:
		continues_left -= 1
	if choice == 1:
		get_tree().change_scene_to_file("res://menu/menu.tscn")
		return
	match continue_from:
		"spot":
			_continue_on_the_spot()
		"zone":
			load_zone(current_zone, true)
			lives = START_LIVES
			start_life(1.25)
		_:
			load_zone(1)
			start_life(1.25)
	respawn_guard = RESPAWN_GUARD


# CONTINUE on the spot: full lives, health and specials, the fight as it was
# (its enemies, any boss damage), and a burst that knocks nearby enemies back
# and clears thrown things, so you don't land in a crowd.
func _continue_on_the_spot() -> void:
	lives = START_LIVES
	start_life(0.6)
	hurt = 0.0
	if is_instance_valid(actor):
		actor.modulate.a = 1.0
	continue_burst()
	refresh()


func continue_burst() -> void:
	var b := wave_bounds()
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		if e.has_method("clear_hazards"):
			e.clear_hazards()
		if e.has_method("release_latch"):
			e.release_latch()
		var d: Vector2 = e.position - feet
		if d.length() > CONTINUE_BURST_RADIUS:
			continue
		var away := 1 if d.x >= 0.0 else -1
		if e.has_method("is_boss_body"):
			# Bosses keep their health; they're just shoved back a step.
			e.position.x = clampf(e.position.x + away * 140.0, b.x, b.y)
			continue
		apply_reaction_strike(e, "knockdown", away, 0, {
			"attack_id": next_attack_id("continue"), "wall": b.y if away > 0 else b.x,
			"duration": 1.0, "fall_duration": 0.14, "allow_grounded": true, "breaks_armor": true,
		})
	if is_instance_valid(level2_street):
		level2_street.coast.clear()
		level2_street.citrus.clear()
		level2_street.shock_t = -1.0
		level2_street.shock_tiles.clear()
	if is_instance_valid(fx):
		fx.shockwave(feet)
		fx.dust(feet, true)
		fx.sparks(feet - Vector2(0, 50), Color("ffcb78"), true)
	camera_shake_time = maxf(camera_shake_time, 0.2)
	camera_shake_amp = maxf(camera_shake_amp, 6.0)


func continue_rule_text() -> String:
	match continue_from:
		"spot": return "Get back up right here with %d lives?" % START_LIVES
		"zone": return "Restart this zone with %d lives?" % START_LIVES
	return "Continue from Zone 1 with %d lives?" % START_LIVES


func step_game_over(delta: float, p1) -> void:
	game_over_t += delta
	var mv: Vector2 = p1.get_move_vector()
	var confirm := yo_taps > 0
	yo_taps = 0
	bonk_tapped = false
	support_tapped = false
	restart_tapped = false
	if game_over_stage == "pick":
		# Continue: pick the fighter for the next run (left / right, attack confirms).
		if absf(mv.x) > 0.5 and absf(_game_over_prev_x) <= 0.5:
			continue_pick = wrapi(continue_pick + (1 if mv.x > 0.0 else -1), 0, Characters.count())
		_game_over_prev_x = mv.x
		if confirm and game_over_t > 0.35:
			continue_with(str(Characters.get_by_index(continue_pick)["id"]))
		return
	if absf(mv.y) > 0.5 and absf(_game_over_prev_y) <= 0.5 and has_continue():
		game_over_choice = 1 - game_over_choice
	_game_over_prev_y = mv.y
	if confirm and game_over_t > 0.8:
		if game_over_choice == 0 and has_continue():
			open_continue_pick()
		else:
			resolve_game_over(1)


# CONTINUE opens a small fighter picker; the current hero is picked first.
func open_continue_pick() -> void:
	game_over_stage = "pick"
	game_over_t = 0.0
	continue_pick = maxi(0, Characters.index_of(character_id))
	_game_over_prev_x = 0.0


# Spend a continue and restart the level at Zone 1 as this fighter.
func continue_with(id: String) -> void:
	if not has_continue():
		resolve_game_over(1)
		return
	if id != character_id:
		select_character(id)
	resolve_game_over(0)

func start_life(recovery: float) -> void:
	hp = MAX_HP
	hit_flinch = 0.0
	if is_instance_valid(soul) and soul.playing():
		soul.stop()
	if is_instance_valid(hero_react):
		dash.cancel()
		hero_react.cancel()
	if boss_holding:
		boss_release_player()
		if is_instance_valid(menoga):
			menoga.holding_player = false
	bonk_charges = MAX_BONKS
	hurt = recovery
	player_launch_time = 0.0
	if is_instance_valid(player_shadow):
		player_shadow.position = Vector2.ZERO
	camera_shake_time = 0.0
	camera_shake_amp = 0.0
	$Camera.offset = Vector2.ZERO
	cancel_support_toss()
	if is_instance_valid(support) and support.has_method("cancel"):
		support.cancel()
	if is_instance_valid(lilreaper):
		lilreaper.cancel()
	if is_instance_valid(raelin):
		raelin.cancel()
	if is_instance_valid(rayn):
		rayn.cancel()
	if is_instance_valid(exa):
		exa.cancel()
	if is_instance_valid(shyver):
		shyver.cancel()
	if is_instance_valid(cora):
		cora.cancel()
	if is_instance_valid(saber):
		saber.cancel()
	if is_instance_valid(jc):
		jc.cancel()
	if is_instance_valid(jes):
		jes.cancel()
	if is_instance_valid(nachtnova):
		nachtnova.cancel()
	if is_instance_valid(mango):
		mango.cancel()
	if is_instance_valid(bones):
		bones.cancel()
	if is_instance_valid(tulcavaryar):
		tulcavaryar.cancel()
	if is_instance_valid(sylas):
		sylas.cancel()
	if is_instance_valid(ember_shade):
		ember_shade.cancel()
	if is_instance_valid(nodoka):
		nodoka.cancel()
	if is_instance_valid(tyrak):
		tyrak.cancel()
	silver.cancel()
	yo_taps = 0
	bonk_tapped = false
	restart_tapped = false
	support_tapped = false
	special_wind = 0.0
	special_hit_done = false
	hero.modulate = Color.WHITE
	mags_bonk_rain.cancel(true, MAX_BONKS)
	_bonk_rain_cast_damage.clear()
	comet_beast.cancel(true, MAX_BONKS)
	_comet_beast_boss_damage.clear()
	bowman_holy_light.cancel(true, MAX_BONKS)
	_holy_light_cast_damage.clear()
	eva_null_rift.cancel(true, MAX_BONKS)
	kyubi_legion.cancel(true, MAX_BONKS)
	if idle_anim != null:
		idle_anim.cancel()
	mags_sprite.modulate = Color.WHITE
	mags_sprite.reset_state()
	comet_sprite.modulate = Color.WHITE
	comet_sprite.reset_state()
	bowman_sprite.modulate = Color.WHITE
	bowman_sprite.reset_state()
	eva_sprite.modulate = Color.WHITE
	eva_sprite.reset_state()
	kyubi_sprite.modulate = Color.WHITE
	kyubi_sprite.reset_state()
	kyubi_struck.clear()
	clear_daggers()
	if not is_mags() and not is_comet() and not is_bowman() and not is_eva() and not is_kyubi():
		guard_pose()

func lane_y(_x: float, lane: int) -> float:
	# Same three lanes across the zone, including the left stretch.
	return lerpf(384.0, 510.0, float(lane) / 2.0)

func depth_scale(y: float) -> float:
	# Smaller than the old 1.0 sprite. Front of the street (bottom) is larger.
	var t := clampf(inverse_lerp(373.0, 520.0, y), 0.0, 1.0)
	return lerpf(0.68, 0.86, t)

func apply_depth_scale(node: Node2D, y: float) -> void:
	var s := depth_scale(y)
	var vsc: Vector2 = node.visual_scale if "visual_scale" in node else Vector2.ONE
	node.scale = Vector2(s, s) * vsc

func offscreen_x(from_left: bool, slot: int) -> float:
	var left: float = waves[wave_index].camera
	if from_left:
		return left - 80.0 - slot * 54.0
	return left + 960.0 + 80.0 + slot * 54.0

# Bottom entries start below the 540 px viewport and walk up onto the street.
const BOTTOM_ENTRY_Y := 600.0

func offscreen_bottom(slot: int, lane: int) -> Vector2:
	var left: float = waves[wave_index].camera
	# Spread across the locked view, clear of the very edges.
	var x := left + 200.0 + slot * 230.0 + lane * 40.0
	x = clampf(x, left + 140.0, left + 820.0)
	return Vector2(x, BOTTOM_ENTRY_Y + slot * 15.0)

func add_thug(x: float, lane: int, life: int, tough: bool) -> void:
	var entry := "right"
	if wave_active and x < waves[wave_index].camera:
		entry = "left"
	spawn_thug(Vector2(x, lane_y(x, lane)), lane, life, tough, entry)

func _hook_fx(e: Node) -> void:
	if "reaction" in e and e.reaction != null and not e.reaction.landed.is_connected(fx_landed.bind(e)):
		e.reaction.landed.connect(fx_landed.bind(e))
		e.reaction.wall_hit.connect(fx_wall_hit.bind(e))
	if e.has_signal("status_started") and not e.status_started.is_connected(fx_status.bind(e)):
		e.status_started.connect(fx_status.bind(e))


func spawn_thug(at: Vector2, lane: int, life: int, tough: bool, entry: String, archetype: String = "", rank: String = "normal") -> Thug:
	var art := archetype if not archetype.is_empty() else "standard"
	var arch := EnemyArchetypesRef.role_of(art)   # Level 2 House Staff play as their role
	var is_rival := EnemyArchetypesRef.is_rival(arch)
	var e: Thug = RivalScript.new() if is_rival else Thug.new()
	if is_rival:
		var slot := 0
		for other in enemies:
			if is_instance_valid(other) and other.has_method("rival_is_active"):
				slot += 1
		e.configure_rival(arch, slot)
		e.host = self
		if arch == "acrobat":
			e.set_meta("head_shift", -8)      # afterburn: her head flame sits off-centre
	if arch != "standard" or art != arch:
		e.configure_archetype(art, WALK_PACE)
	else:
		e.walk_speed *= WALK_PACE
	e.position = at
	e.flip_h = at.x < feet.x
	# Offset the initial step so a group doesn't march in lockstep.
	e.travel = lane * 3 * Thug.STRIDE
	var total_life := maxi(1, life + enemy_hp_bonus)
	e.set_meta("base_life", life)
	e.set_meta("life", total_life)
	e.set_meta("max_life", total_life)
	e.set_meta("max_hp", total_life)
	e.set_meta("rank", rank)
	e.set_meta("tough", tough)
	e.set_meta("archetype", e.archetype_id)
	e.set_meta("lane", lane)
	e.set_meta("entry", entry)
	# Entered once the thug is on the street inside the wave walls; from then on
	# it stays inside the active wave bounds.
	var street_max: float = street_max_x()
	var inside_x := at.x >= STREET_MIN_X and at.x <= street_max
	if wave_active:
		inside_x = at.x >= waves[wave_index].min_x and at.x <= waves[wave_index].max_x
	e.set_meta("entered", inside_x and at.y >= STREET_TOP_Y and at.y <= STREET_BOTTOM_Y)
	e.set_meta("flank_side", 0)
	if rank == "miniboss":
		e.set_meta("boss_name", "IRON JAW")
		e.visual_scale = Vector2(1.24, 1.24)
		e.walk_speed *= 1.12
		e.base_tint = Color(1.0, 0.72, 0.56)
	else:
		e.base_tint = Color(1.0, 0.55, 0.42) if (tough and e.archetype_id == "standard") else Color.WHITE
	e.modulate = e.base_tint
	e.add_to_group(&"enemies")
	$Actors.add_child(e)
	enemies.append(e)
	apply_depth_scale(e, e.position.y)
	_hook_fx(e)
	return e

# --- F2 debug panel: balance for every hero, and tools ----------------------
# Attack / special bonuses add to every hit of the current hero's combo and
# special, whoever the hero is (combos and specials flag _hero_strike /
# _special_strike while they resolve; hit_enemy adds the bonus once).
var attack_bonus := 0
var special_bonus := 0
var god_mode := false
var _special_strike := 0
const MAX_DEBUG_BONUS := 6
const SPECIAL_NAMES := {
	"enter2credits": "BONK", "mags_noctis": "BONK RAIN", "comet_eclipse": "ECLIPSE BEAST",
	"bowman": "HOLY LIGHT", "e_va": "NULL RIFT", "dark_kyubi": "LISANDRO LEGION",
}


func debug_scaled_damage(amount: int) -> int:
	if amount <= 0:
		return amount
	if _special_strike > 0:
		return amount + special_bonus
	if _hero_strike > 0:
		return amount + attack_bonus
	return amount


func hero_special_name() -> String:
	return str(SPECIAL_NAMES.get(character_id, "SPECIAL"))


func support_roster() -> Array:
	return [support, lilreaper, raelin, rayn, exa, shyver, cora, saber, jc, jes, nachtnova, mango, bones, tulcavaryar, sylas, ember_shade, nodoka, tyrak]


# Give the player one more charge of a support (equipping it if needed).
func debug_give_support(index: int) -> void:
	var roster := support_roster()
	var who = roster[wrapi(index, 0, roster.size())]
	if is_support_tossing() or not is_instance_valid(who):
		return
	if equipped_support != who:
		clear_support_charges(equipped_support)
		set_support_charges(who, 1)
		equip_support(who)
	else:
		grant_support_charge(who)
	refresh_support_hud()


func debug_clear_wave() -> void:
	for e in enemies.duplicate():
		if is_instance_valid(e) and enemies.has(e):
			e.set_meta("life", 1)
			hit_enemy(e, 1)


func debug_refill() -> void:
	lives = START_LIVES
	hp = MAX_HP
	hurt = 0.0
	bonk_charges = MAX_BONKS
	refresh()


func debug_zone(zone_num: int) -> void:
	_keep_lives_once = true
	load_zone(clampi(zone_num, 1, 3), true)


func debug_reset_balance() -> void:
	damage = DEFAULT_DAMAGE.duplicate()
	set_enemy_hp_bonus(0)
	attack_bonus = 0
	special_bonus = 0


# The hero picked on the character select screen (menu/menu.gd).
const GameStateRef := preload("res://game_state.gd")


func _apply_menu_choice() -> void:
	if GameStateRef.chosen_hero != "" and GameStateRef.chosen_hero != character_id:
		select_character(GameStateRef.chosen_hero)
	if GameStateRef.attract:
		add_child(preload("res://attract/attract_bot.gd").new())


# --- Rivals: attack turns -----------------------------------------------------
# Only so many rival attacks run at once (1 in Zone 1, 2 later), and starts
# are at least RIVAL_GATE apart. Warnings, throws and fire patches count.
const RivalScript := preload("res://enemies/rival.gd")
const EnemyArchetypesRef := preload("res://enemy_archetypes.gd")
const RIVAL_GATE := 0.65
var rival_gate := 0.0


func rival_turn_limit() -> int:
	if current_level >= 2:
		return 2
	return 1 if current_zone == 1 else 2


# Fair turns: the next attack goes to the rival who has waited longest (lowest
# cooldown among those ready), so one rival can't hog the turns.
func rival_priority() -> Node:
	var best: Node = null
	for e in enemies:
		if not is_instance_valid(e) or not e.has_method("rival_is_active"):
			continue
		if e.r_mode != "wait" or e.r_cd > 0.0 or not e.get_meta("entered", false) or e._status_busy():
			continue
		if best == null or e.r_cd < best.r_cd:
			best = e
	return best


func rival_can_start(who: Node) -> bool:
	if rival_gate > 0.0:
		return false
	if who != rival_priority():
		return false
	var busy := 0
	for e in enemies:
		if is_instance_valid(e) and e != who and e.has_method("rival_is_active") and e.rival_is_active():
			busy += 1
	return busy < rival_turn_limit()


func rival_started(_who: Node) -> void:
	rival_gate = RIVAL_GATE


# The Blocker's guard stops hero attacks from the front (blue flash, no
# damage). Grabs/throws, specials, supports and fire get through, and so does
# anything from behind or while he is swinging, knocked about or down.
var _hero_strike := 0


func rival_blocks(e: Node) -> bool:
	if _hero_strike <= 0 or not is_instance_valid(e) or not e.has_method("guard_up") or not e.guard_up():
		return false
	var hero_side := 1 if feet.x >= e.position.x else -1
	if hero_side != e.facing_dir():
		return false
	e.show_block()
	play_sfx("hit_block")
	if is_instance_valid(fx):
		fx.hit_flash(e.position - Vector2(0, 46.0 * absf(e.scale.y)), "hit_block", feet.x > e.position.x)
	if e.has_method("register_block") and e.register_block():
		# Third blocked hit in a row: the guard shatters.
		camera_shake_time = maxf(camera_shake_time, 0.12)
		camera_shake_amp = maxf(camera_shake_amp, 4.0)
		if smash_ready():
			make_dizzy(e)
	return true


# --- Dizzy + background smash (Mark, 2026-12-28) ----------------------------
# A guard break leaves the enemy dizzy (stars over his head, no attacking).
# The hero's next combo hit smashes him into the background: he flies back,
# shrinks and crashes against the back wall. Regular enemies are knocked out
# for good; heavies (tough / mini-boss) take SMASH_HEAVY_DMG and drop back in;
# bosses can't be smashed. Specials, supports and fire don't smash. Off until
# Kane's dizzy stars and crash art are in the project.
const DIZZY_TIME := 2.4
const SMASH_TIME := 0.55
const SMASH_HEAVY_DMG := 4
const SMASH_RISE := 70.0          # how far above the street's back edge he hits the wall
const DIZZY_STARS_PATH := "res://fx/dizzy_stars.png"   # 6 x 64x32
const SMASH_CRASH_PATH := "res://fx/smash_crash.png"   # 6 x 128x128
static var smash_force := false
static var smash_off := false     # checks that test the plain guard break
var smash_clock := 0.0
var smashes: Array = []   # {e, t, from, to, facing, heavy, scale}
var crashes: Array = []   # {pos, t, scale}
var _smash_layer: Node2D = null
var _dizzy_tex: Texture2D = null
var _crash_tex: Texture2D = null


# Kane's smash move per hero: 5 frames, right-facing, contact on frame 3.
# Cells and foot lines match each hero's live sheets.
const SMASH_POSES := {
	"mags_noctis": "res://fx/smash/mags_smash.png",
	"comet_eclipse": "res://fx/smash/comet_smash.png",
	"e_va": "res://fx/smash/eva_smash.png",
	"dark_kyubi": "res://fx/smash/kyubi_smash.png",
	"bowman": "res://fx/smash/bowman_smash.png",
	"enter2credits": "res://fx/smash/panda_smash.png",
}
# Kane's floor attack per hero (Mark: a move of its own for a downed enemy):
# same 5-frame layout, contact on frame 3. Plays when a hero's hit lands on an
# enemy lying on the floor (the combo's stomp hit), whatever else is going on.
const FLOOR_POSES := {
	"mags_noctis": "res://fx/smash/mags_floor_attack.png",
	"comet_eclipse": "res://fx/smash/comet_floor_attack.png",
	"e_va": "res://fx/smash/eva_floor_attack.png",
	"dark_kyubi": "res://fx/smash/kyubi_floor_attack.png",
	"bowman": "res://fx/smash/bowman_floor_attack.png",
	"enter2credits": "res://fx/smash/panda_floor_attack.png",
}
const SMASH_POSE_FPS := 12.0
const SMASH_POSE_FROM := 2            # the pose starts at contact (frame 3)
var smash_pose: Sprite2D = null
var smash_pose_t := -1.0
var _smash_pose_hidden: CanvasItem = null


func _hero_visual() -> Array:
	# [sprite, scale, position, offset] of the hero's own art node, in actor space.
	if is_mags():
		return [mags_sprite, mags_sprite.scale, Vector2.ZERO, Vector2(0, -84)]
	if is_comet():
		return [comet_sprite, comet_sprite.scale, Vector2.ZERO, Vector2(0, -84)]
	if is_bowman():
		return [bowman_sprite, bowman_sprite.scale, Vector2.ZERO, Vector2(0, -84)]
	if is_eva():
		return [eva_sprite, eva_sprite.scale, Vector2.ZERO, Vector2(0, -84)]
	if is_kyubi():
		return [kyubi_sprite, kyubi_sprite.scale, Vector2.ZERO, Vector2(0, -84)]
	var sc: Vector2 = hero.get_parent().scale if hero.get_parent() is Node2D else Vector2.ONE
	return [hero, sc, Vector2(0, hero.position.y) * sc, Vector2.ZERO]


func play_smash_pose(facing: int, poses: Dictionary = SMASH_POSES) -> void:
	var path: String = poses.get(character_id, "")
	if path == "" or not ResourceLoader.exists(path):
		return
	if not is_instance_valid(smash_pose):
		smash_pose = Sprite2D.new()
		smash_pose.name = "SmashPose"
		smash_pose.centered = true
		smash_pose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		actor.add_child(smash_pose)
	var v := _hero_visual()
	smash_pose.texture = load(path)
	smash_pose.hframes = 5
	smash_pose.vframes = 1
	smash_pose.frame = SMASH_POSE_FROM
	smash_pose.scale = v[1]
	smash_pose.position = v[2]
	smash_pose.offset = v[3]
	smash_pose.flip_h = facing < 0
	smash_pose.visible = true
	_end_smash_pose_hide()
	_smash_pose_hidden = v[0]
	_smash_pose_hidden.self_modulate.a = 0.0
	smash_pose_t = 0.0


func _step_smash_pose(dt: float) -> void:
	if smash_pose_t < 0.0 or not is_instance_valid(smash_pose):
		return
	smash_pose_t += dt
	var f := SMASH_POSE_FROM + int(smash_pose_t * SMASH_POSE_FPS)
	if f > 4:
		smash_pose.visible = false
		smash_pose_t = -1.0
		_end_smash_pose_hide()
		return
	smash_pose.frame = f


func _end_smash_pose_hide() -> void:
	if is_instance_valid(_smash_pose_hidden):
		_smash_pose_hidden.self_modulate.a = 1.0
	_smash_pose_hidden = null


func smash_ready() -> bool:
	if smash_off:
		return false
	return smash_force or (ResourceLoader.exists(DIZZY_STARS_PATH) and ResourceLoader.exists(SMASH_CRASH_PATH))


func make_dizzy(e: Node) -> void:
	if not is_instance_valid(e) or e.has_method("is_boss_body"):
		return
	if e.has_method("stagger"):
		e.stagger(DIZZY_TIME, true)
	e.set_meta("dizzy_until", smash_clock + DIZZY_TIME)


func is_dizzy(e: Node) -> bool:
	if not smash_ready() or not is_instance_valid(e) or e.has_method("is_boss_body"):
		return false
	if float(e.get_meta("dizzy_until", -1.0)) <= smash_clock:
		return false
	# Knocked about by something else since: the daze is over.
	return "stunned" in e and float(e.stunned) > 0.0


func _smash_heavy(e: Node) -> bool:
	return bool(e.get_meta("tough", false)) or str(e.get_meta("rank", "normal")) == "miniboss"


func start_smash(e: Sprite2D, facing: int) -> bool:
	var heavy := _smash_heavy(e)
	e.remove_meta("dizzy_until")
	var from := e.position
	var killed := hit_enemy(e, SMASH_HEAVY_DMG if heavy else maxi(1, int(e.get_meta("life", 1))), false)
	if killed:
		if not corpses.has(e):
			return true          # a rift took him: nothing left to fly
		corpses.erase(e)
		heavy = false
	e.set_meta("smashing", true)
	if e.has_method("clear_hazards"):
		e.clear_hazards()
	var to := Vector2(clampf(from.x + facing * 60.0, _smash_view_left() + 40.0, _smash_view_left() + 920.0), STREET_TOP_Y - SMASH_RISE)
	smashes.append({"e": e, "t": 0.0, "from": from, "to": to, "facing": facing, "heavy": heavy, "scale": e.scale})
	play_smash_pose(facing)
	e.z_index = -1
	camera_shake_time = maxf(camera_shake_time, 0.1)
	camera_shake_amp = maxf(camera_shake_amp, 3.0)
	play_sfx("hit_finisher")
	return true


func _smash_view_left() -> float:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	return (cam.get_screen_center_position().x - 480.0) if cam != null else 0.0


func step_smashes(dt: float) -> void:
	smash_clock += dt
	_ensure_smash_layer()
	_step_smash_pose(dt)
	for c in crashes.duplicate():
		c["t"] = float(c["t"]) + dt
		if float(c["t"]) >= 0.5:
			crashes.erase(c)
	for s in smashes.duplicate():
		var e: Sprite2D = s["e"]
		if not is_instance_valid(e):
			smashes.erase(s)
			continue
		s["t"] = float(s["t"]) + dt
		var u := clampf(float(s["t"]) / SMASH_TIME, 0.0, 1.0)
		var k := 1.0 - pow(1.0 - u, 2.0)
		var from: Vector2 = s["from"]
		var to: Vector2 = s["to"]
		e.position = from.lerp(to, k) + Vector2(0, -sin(u * PI) * 60.0)
		e.scale = (s["scale"] as Vector2) * lerpf(1.0, 0.45, k)
		e.rotation = float(s["facing"]) * k * TAU
		if u < 1.0:
			continue
		smashes.erase(s)
		crashes.append({"pos": to - Vector2(0, 40.0 * absf(e.scale.y)), "t": 0.0, "scale": 0.8})
		play_sfx("thud")
		camera_shake_time = maxf(camera_shake_time, 0.14)
		camera_shake_amp = maxf(camera_shake_amp, 5.0)
		if bool(s["heavy"]) and enemies.has(e):
			# He drops back into the fight from the back lane.
			e.remove_meta("smashing")
			e.rotation = 0.0
			e.z_index = 0
			e.position = Vector2(to.x, STREET_TOP_Y + 4.0)
			apply_depth_scale(e, e.position.y)
			if e.has_method("apply_knockdown"):
				e.apply_knockdown(-int(s["facing"]), 0.78, 0.16, false, null)
		else:
			e.queue_free()
	if is_instance_valid(_smash_layer):
		_smash_layer.queue_redraw()


func clear_smashes() -> void:
	for s in smashes:
		if is_instance_valid(s["e"]) and not enemies.has(s["e"]):
			s["e"].queue_free()
	smashes.clear()
	crashes.clear()
	smash_pose_t = -1.0
	if is_instance_valid(smash_pose):
		smash_pose.visible = false
	_end_smash_pose_hide()


func _ensure_smash_layer() -> void:
	if is_instance_valid(_smash_layer) or not smash_ready():
		return
	_smash_layer = Node2D.new()
	_smash_layer.name = "SmashLayer"
	_smash_layer.z_index = 40
	add_child(_smash_layer)
	_smash_layer.draw.connect(_draw_smash_layer)
	if ResourceLoader.exists(DIZZY_STARS_PATH):
		_dizzy_tex = load(DIZZY_STARS_PATH)
	if ResourceLoader.exists(SMASH_CRASH_PATH):
		_crash_tex = load(SMASH_CRASH_PATH)


func _draw_smash_layer() -> void:
	if _dizzy_tex != null:
		var f := int(smash_clock * 10.0) % 6
		for e in enemies:
			if is_instance_valid(e) and e.visible and is_dizzy(e):
				var sc: float = absf(e.scale.y)
				var head: Vector2 = e.position - Vector2(32.0 * sc, 132.0 * sc)
				_smash_layer.draw_texture_rect_region(_dizzy_tex, Rect2(head, Vector2(64, 32) * sc), Rect2(f * 64, 0, 64, 32))
	if _crash_tex != null:
		for c in crashes:
			var f2 := mini(5, int(float(c["t"]) * 12.0))
			var sz: float = 128.0 * float(c["scale"])
			_smash_layer.draw_texture_rect_region(_crash_tex, Rect2((c["pos"] as Vector2) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Rect2(f2 * 128, 0, 128, 128))


# --- Classic arcade status FX (Kane's shared strips, Mark approved 2026-12-28) ---
# Loud, readable overlays on top of the existing status art. They only draw:
# burn, freeze and shock timing and damage are unchanged. Shock arcs go only on
# enemies whose own shock sheet doesn't already have arcs baked in.
const STATUS_FX := {
	"flame": ["res://fx/status/flame_tongues.png", 96, 96, 12.0],
	"ember": ["res://fx/status/ember_burst.png", 64, 64, 15.0],
	"ice": ["res://fx/status/ice_glints.png", 96, 96, 8.0],
	"shard": ["res://fx/status/shard_release.png", 128, 96, 15.0],
	"arcs": ["res://fx/status/shock_arcs.png", 128, 128, 12.0],
}
static var status_fx_off := false
var status_clock := 0.0
var status_bursts: Array = []        # one-shot strips: {kind, pos, t, scale}
var _status_seen: Dictionary = {}    # enemy id -> {frozen, burn_landed}
var _status_layer: Node2D = null
var _status_tex: Dictionary = {}


func status_fx_ready() -> bool:
	return not status_fx_off and ResourceLoader.exists(STATUS_FX["flame"][0])


func _status_body(e: Node2D) -> Vector2:
	return e.position - Vector2(0.0, 66.0 * absf(e.scale.y))


func status_burst(kind: String, pos: Vector2, sc: float = 1.0) -> void:
	status_bursts.append({"kind": kind, "pos": pos, "t": 0.0, "scale": sc})


func _status_burning(e: Node) -> Dictionary:
	for r in burns:
		if r["enemy"] == e:
			return r
	return {}


func step_status_fx(dt: float) -> void:
	if not status_fx_ready():
		return
	status_clock += dt
	for b in status_bursts.duplicate():
		b["t"] = float(b["t"]) + dt
		if float(b["t"]) * float(STATUS_FX[b["kind"]][3]) >= 6.0:
			status_bursts.erase(b)
	var live := {}
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var id := e.get_instance_id()
		live[id] = true
		var seen: Dictionary = _status_seen.get(id, {"frozen": false, "burn_landed": false, "burning": false})
		var sc: float = absf(e.scale.y)
		var frozen: bool = e.has_method("is_frozen") and e.is_frozen()
		if seen["frozen"] and not frozen:
			status_burst("shard", _status_body(e), sc)      # thaw: the ice shatters off
		seen["frozen"] = frozen
		_sync_frost_coat(e, frozen)
		var r := _status_burning(e)
		if not r.is_empty():
			if not seen["burning"]:
				status_burst("ember", _status_body(e), sc)  # catches fire
			var age := float(r["node"].age) if is_instance_valid(r["node"]) else 0.0
			if age >= BURN_AIR_TIME and not seen["burn_landed"]:
				status_burst("ember", e.position - Vector2(0, 20.0 * sc), sc)  # lands burning
				seen["burn_landed"] = true
		else:
			seen["burn_landed"] = false
		seen["burning"] = not r.is_empty()
		_status_seen[id] = seen
	for id in _status_seen.keys():
		if not live.has(id):
			_status_seen.erase(id)
	_ensure_status_layer()
	if is_instance_valid(_status_layer):
		_status_layer.queue_redraw()


# Frosted tint (Mark, 2026-12-28): a frozen enemy without its own ice art gets
# a frosted coat over its own frame, which follows its pose until it thaws.
const FROST_COAT_SHADER := preload("res://fx/status/frost_coat.gdshader")


func _sync_frost_coat(e: Sprite2D, frozen: bool) -> void:
	var coat: Sprite2D = e.get_node_or_null("FrostCoat")
	var want: bool = frozen and e.get("freeze_art_drawn") != true and e.visible
	if not want:
		if coat != null:
			coat.queue_free()
		return
	if coat == null:
		var mat := ShaderMaterial.new()      # one each: it knows its own frame
		mat.shader = FROST_COAT_SHADER
		coat = Sprite2D.new()
		coat.name = "FrostCoat"
		coat.material = mat
		coat.show_behind_parent = false
		e.add_child(coat)
	coat.texture = e.texture
	coat.centered = e.centered
	coat.offset = e.offset
	coat.flip_h = e.flip_h
	coat.flip_v = e.flip_v
	coat.hframes = e.hframes
	coat.vframes = e.vframes
	coat.frame = e.frame
	coat.region_enabled = e.region_enabled
	coat.region_rect = e.region_rect
	coat.modulate = Color(1, 1, 1, 1)
	var v0 := 0.0
	var v1 := 1.0
	if e.texture != null:
		if e.region_enabled:
			var th := float(e.texture.get_height())
			v0 = e.region_rect.position.y / th
			v1 = (e.region_rect.position.y + e.region_rect.size.y) / th
		else:
			var row := int(e.frame / maxi(1, e.hframes))
			v0 = float(row) / float(maxi(1, e.vframes))
			v1 = float(row + 1) / float(maxi(1, e.vframes))
	(coat.material as ShaderMaterial).set_shader_parameter("frame_v0", v0)
	(coat.material as ShaderMaterial).set_shader_parameter("frame_v1", v1)


func has_frost_coat(e: Node) -> bool:
	return is_instance_valid(e) and e.get_node_or_null("FrostCoat") != null and not e.get_node("FrostCoat").is_queued_for_deletion()


func clear_status_fx() -> void:
	status_bursts.clear()
	_status_seen.clear()


func _ensure_status_layer() -> void:
	if is_instance_valid(_status_layer):
		return
	_status_layer = Node2D.new()
	_status_layer.name = "StatusFxLayer"
	_status_layer.z_index = 39
	add_child(_status_layer)
	_status_layer.draw.connect(_draw_status_layer)
	for k in STATUS_FX:
		_status_tex[k] = load(STATUS_FX[k][0])


func status_overlays(e: Node) -> Array:
	var out := []
	if not is_instance_valid(e) or not e.visible:
		return out
	var r := _status_burning(e)
	if not r.is_empty() and is_instance_valid(r["node"]) and float(r["node"].age) < BURN_TIME:
		out.append("flame")
	if e.has_method("is_frozen") and e.is_frozen():
		out.append("ice")
	if e.has_method("is_shocked") and e.is_shocked() and e.get("shock_sheet") == null:
		out.append("arcs")
	return out


func _draw_status_strip(kind: String, center: Vector2, frame: int, sc: float, alpha: float) -> void:
	var d: Array = STATUS_FX[kind]
	var w := float(d[1])
	var h := float(d[2])
	_status_layer.draw_texture_rect_region(_status_tex[kind], Rect2(center - Vector2(w, h) * 0.5 * sc, Vector2(w, h) * sc), Rect2(frame * w, 0, w, h), Color(1, 1, 1, alpha))


func _draw_status_layer() -> void:
	var a := 0.6 if flash_reduced() else 1.0
	for e in enemies:
		for kind in status_overlays(e):
			var sc: float = absf(e.scale.y)
			var f := int(status_clock * float(STATUS_FX[kind][3])) % 6
			var at := _status_body(e)
			if kind == "flame" and float(_status_burning(e)["node"].age) >= BURN_AIR_TIME:
				at = e.position - Vector2(0, 24.0 * sc)     # on the body lying on the floor
			_draw_status_strip(kind, at, f, sc, a)
	for b in status_bursts:
		var f2 := mini(5, int(float(b["t"]) * float(STATUS_FX[b["kind"]][3])))
		_draw_status_strip(b["kind"], b["pos"], f2, float(b["scale"]), a)


func start_wave() -> void:
	wave_active = true
	wave_kills = 0
	var wave: Dictionary = waves[wave_index]
	if str(wave.get("boss", "")) == "menoga":
		spawn_menoga()
	elif str(wave.get("boss", "")) == "breaker":
		spawn_breaker()
	var slots := {"left": 0, "right": 0, "bottom": 0}
	# Door entrance this wave? Sometimes, for one random edge enemy.
	var door_pick := -1
	if StageDressingScript.doors_on and randf() < StageDressingScript.door_chance:
		# Mark: set-piece entrances suit the heavies, so a tough or heavyweight
		# enemy gets the door when the wave has one; otherwise any edge enemy.
		var edge: Array = []
		var heavy: Array = []
		for k in wave.thugs.size():
			if str(wave.thugs[k][2]) != "bottom":
				edge.append(k)
				var role := EnemyArchetypesRef.role_of(str(wave.thugs[k][4]) if wave.thugs[k].size() >= 5 else "standard")
				if bool(wave.thugs[k][1]) or role in ["heavy", "blocker", "charger"]:
					heavy.append(k)
		if not heavy.is_empty():
			door_pick = int(heavy.pick_random())
		elif not edge.is_empty():
			door_pick = int(edge.pick_random())
	var door_used := false
	var spec_i := -1
	for spec in wave.thugs:
		spec_i += 1
		var entry: String = spec[2]
		var lane: int = spec[3]
		var arch: String = str(spec[4]) if spec.size() >= 5 else "standard"
		var rank: String = str(spec[5]) if spec.size() >= 6 else "normal"
		var slot: int = slots[entry]
		slots[entry] = slot + 1
		if entry == "bottom":
			spawn_thug(offscreen_bottom(slot, lane), lane, spec[0], spec[1], entry, arch, rank)
		elif spec_i == door_pick and not door_used and _door_entry(spec, entry, arch, rank):
			door_used = true
		elif _caught_at_work_roll(arch):
			_caught_at_work_spawn(spec, entry, arch, rank)
		else:
			var x := offscreen_x(entry == "left", slot)
			spawn_thug(Vector2(x, lane_y(x, lane)), lane, spec[0], spec[1], entry, arch, rank)


# --- Caught at work (Kane's idea 001, Mark approved 2026-12-28) -------------
# Now and then a Level 2 House Regular is already on screen at the back,
# polishing a glass (Kane's 4-frame loop). When a hero comes close, hits him,
# or after a few seconds, he looks up, sets the glass down and fists up
# (Kane's notice strip), then fights as normal. Same enemy, HP, attacks and
# wave; never on a door-entrance enemy; at most once per zone.
const CAUGHT_CHANCE := 0.35
const CAUGHT_NOTICE_RANGE := 240.0
const CAUGHT_MAX_POLISH := 3.2
const CAUGHT_POLISH_FPS := 6.0
const CAUGHT_NOTICE_FPS := 8.0
const CAUGHT_POLISH := "res://enemies/l2_house_regular/polish_glass.png"   # 4 x 112x104, feet y102
const CAUGHT_NOTICE := "res://enemies/l2_house_regular/notice.png"         # 4 x 112x104, ends on walk frame 1
var caught_zone_used := -1
var caught_roll: Callable = func() -> float: return randf()   # tests replace this


func _caught_at_work_roll(arch: String) -> bool:
	if current_level != 2 or arch != "l2_house_regular" or caught_zone_used == current_level * 10 + current_zone:
		return false
	if not StageDressingScript.doors_on:   # surprise entrances off (wave-scripted checks)
		return false
	if not (ResourceLoader.exists(CAUGHT_POLISH) and ResourceLoader.exists(CAUGHT_NOTICE)):
		return false
	return float(caught_roll.call()) < CAUGHT_CHANCE


func _caught_at_work_spawn(spec: Array, entry: String, arch: String, rank: String) -> void:
	caught_zone_used = current_level * 10 + current_zone
	var cam: float = waves[wave_index].camera
	# Back lane, on screen, away from the hero so he gets a moment.
	var x := cam + (720.0 if feet.x < cam + 480.0 else 240.0)
	var e := spawn_thug(Vector2(x, lane_y(x, 0)), 0, spec[0], spec[1], entry, arch, rank)
	if not is_instance_valid(e):
		return
	e.set_meta("entered", true)
	e.set_meta("caught", {"phase": "polish", "t": 0.0, "life": int(e.get_meta("life", 0))})
	e.flip_h = feet.x < e.position.x
	e.texture = load(CAUGHT_POLISH)
	e.hframes = 4
	e.vframes = 1
	e.frame = 0


func is_caught_at_work(e: Node) -> bool:
	return is_instance_valid(e) and e.has_meta("caught")


func _end_caught(e: Node) -> void:
	if not is_caught_at_work(e):
		return
	var c: Dictionary = e.get_meta("caught")
	if c["phase"] == "polish":
		c["phase"] = "notice"
		c["t"] = 0.0
		e.texture = load(CAUGHT_NOTICE)
		e.hframes = 4
		e.vframes = 1
		e.frame = 0


func _caught_done(e: Node) -> void:
	e.remove_meta("caught")
	if e.has_method("guard"):
		e.guard()


# True while he is still in his caught-at-work act (the enemy loop skips his AI).
func step_caught(e: Node, dt: float) -> bool:
	if not is_caught_at_work(e):
		return false
	var c: Dictionary = e.get_meta("caught")
	c["t"] = float(c["t"]) + dt
	if c["phase"] == "polish":
		var hit := int(e.get_meta("life", 0)) < int(c["life"])
		if hit or float(c["t"]) >= CAUGHT_MAX_POLISH or absf(feet.x - e.position.x) < CAUGHT_NOTICE_RANGE:
			e.flip_h = feet.x < e.position.x
			_end_caught(e)
			return true
		e.frame = int(float(c["t"]) * CAUGHT_POLISH_FPS) % 4
		return true
	var f := int(float(c["t"]) * CAUGHT_NOTICE_FPS)
	if f >= 4:
		_caught_done(e)
		return false
	e.frame = f
	return true

# Arcade-style entrance: one enemy per wave steps out of a doorway that is on
# screen (fx/stage_dressing.gd), instead of walking in from the edge. Same
# spawn moment, HP and AI. False when the zone has no free door in view.
func _door_entry(spec: Array, entry: String, arch: String, rank: String) -> bool:
	if not is_instance_valid(dressing) or not StageDressingScript.doors_on:
		return false
	var cam: float = waves[wave_index].camera
	var wave_id := current_zone * 100 + wave_index
	var d: Dictionary = dressing.free_door(cam + 100.0, cam + 860.0, wave_id)
	if d.is_empty():
		return false
	dressing.open_door(d, wave_id)
	# Never spawn behind the zone's back limit (L6Z2: 400, below the lava band).
	var at: Vector2 = d["exit"]
	at.y = maxf(at.y, STREET_TOP_Y + 4.0)
	var e := spawn_thug(at, int(spec[3]), spec[0], spec[1], entry, arch, rank)
	if is_instance_valid(e):
		e.flip_h = str(d["face"]) == "right"
		e.set_meta("door", str(d["id"]))
		dressing.hide_until_open(d, e)
	return true


func note_kill(_tough: bool) -> void:
	wave_kills += 1
	level_kos += 1

func wave_bounds() -> Vector2:
	if wave_active and wave_index < waves.size():
		return Vector2(waves[wave_index].min_x, waves[wave_index].max_x)
	return Vector2(STREET_MIN_X, street_max_x())

# Keep entered thugs inside the active wave walls and the street band.
# Thugs still walking in from the sides or the bottom are left alone.
func contain_thug(e: Thug) -> void:
	if not e.get_meta("entered"):
		var bounds := wave_bounds()
		var on_street := e.position.y <= STREET_BOTTOM_Y and e.position.y >= STREET_TOP_Y
		if e.get_meta("entry") == "bottom":
			if e.position.y <= STREET_BOTTOM_Y:
				e.set_meta("entered", true)
		elif e.position.x >= bounds.x and e.position.x <= bounds.y and on_street:
			e.set_meta("entered", true)
	if e.get_meta("entered"):
		var bounds := wave_bounds()
		e.position.x = clampf(e.position.x, bounds.x, bounds.y)
		e.position.y = clampf(e.position.y, STREET_TOP_Y, STREET_BOTTOM_Y)

# Change the toughness bonus. Living thugs gain or lose the same HP on both
# current and max life, so damage already taken is kept. Lowering never kills:
# current life stays at least 1.
func set_enemy_hp_bonus(value: int) -> void:
	var next := clampi(value, 0, MAX_ENEMY_BONUS)
	if next == enemy_hp_bonus:
		return
	enemy_hp_bonus = next
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var base: int = e.get_meta("base_life", e.get_meta("max_life"))
		var old_max: int = e.get_meta("max_life")
		var new_max := maxi(1, base + enemy_hp_bonus)
		var life: int = e.get_meta("life") + (new_max - old_max)
		e.set_meta("max_life", new_max)
		e.set_meta("max_hp", new_max)
		e.set_meta("life", clampi(life, 1, new_max))

var _next_attack_id := 0

func next_attack_id(tag: String = "atk") -> String:
	_next_attack_id += 1
	return "%s:%d" % [tag, _next_attack_id]

# Return true if the target was defeated, including overkill from tuned hits.
func hit_enemy(e: Sprite2D, amount: int, auto_knockdown: bool = true) -> bool:
	# Already defeated (corpse, rift-swallowed or freed): never credit a second kill or drop.
	if not is_instance_valid(e):
		return false
	if e.has_method("untargetable") and e.untargetable():
		return false
	amount = debug_scaled_damage(amount)
	if enemies.has(e) and rival_blocks(e):
		return false
	# any() rather than has(): enemies is Array[Thug] and callers may pass other Sprite2D enemies.
	if int(e.get_meta("life", 0)) <= 0 and not enemies.any(func(x): return x == e):
		return false
	var life: int = e.get_meta("life") - amount
	if life > 0:
		e.set_meta("life", life)
		fx_enemy_hit(e, false)
		return false
	e.set_meta("life", 0)
	fx_enemy_hit(e, true)
	if e.is_in_group(&"enemies"):
		e.remove_from_group(&"enemies")
	if e.has_method("clear_hazards"):
		e.clear_hazards()
	if e.has_method("clear_all_freezes"):
		e.clear_all_freezes()
	if e.has_method("clear_all_legion_grabs"):
		e.clear_all_legion_grabs()
	var drop_at := e.position
	enemies.erase(e)
	if e.has_method("is_boss_body"):
		if e.has_method("clear_all_rift_holds"):
			e.clear_all_rift_holds()
		e.begin_knockdown()
		corpses.append(e)
		note_kill(true)
		if e == menoga:
			on_boss_defeated(e)
		return true
	if null_rift_try_swallow(e):
		note_kill(e.get_meta("tough", false))
		roll_support_drop(drop_at, SupportGachaScript.EPIC if str(e.get_meta("rank", "normal")) == "miniboss" else 0)
		return true
	if is_burning(e) and "reaction" in e and e.reaction != null:
		# Killed while burning: keep the burn's own fall and landing (the
		# enemy's knockdown would cut it off); it then lies face up and fades.
		e.down = true
		e.reaction.defeated = true
	elif auto_knockdown and e.has_method("begin_knockdown"):
		e.begin_knockdown()
	elif "down" in e:
		e.down = true
	corpses.append(e)
	note_kill(e.get_meta("tough", false))
	roll_support_drop(drop_at, SupportGachaScript.EPIC if str(e.get_meta("rank", "normal")) == "miniboss" else 0)
	return true

# Effects for a landed hit on an enemy. Sparks every time (one burst per enemy
# per 0.08 s); hit-stop for kills, boss hits and the hero's own attacks, never
# for damage that ticks on its own.
func fx_enemy_hit(e: Node2D, killed: bool) -> void:
	if not is_instance_valid(fx) or not is_instance_valid(e):
		return
	var now := Time.get_ticks_msec()
	if not killed and now - int(e.get_meta("fx_spark_ms", -1000)) < 80:
		return
	e.set_meta("fx_spark_ms", now)
	var sc: float = absf(e.scale.y) if e.scale.y != 0.0 else 1.0
	fx.sparks(e.position - Vector2(0, 46.0 * sc), JuiceScript.SPARK, killed)
	fx.hit_flash(e.position - Vector2(0, 46.0 * sc), "hit_finisher" if killed else ("hit_heavy" if e.has_method("is_boss_body") else "hit_light"), feet.x > e.position.x)
	flash_enemy(e)
	if killed:
		play_sfx("hit_finisher")
	elif e.has_method("is_boss_body"):
		play_sfx("hit_heavy")
	elif player_attacking():
		play_sfx("hit_light")
	else:
		play_sfx("hit_light", -5.0)   # damage that ticks on its own: quieter
	if e.has_method("is_boss_body"):
		fx.hit_stop(0.09 if killed else 0.06)
	elif killed:
		fx.hit_stop(0.07)
	elif player_attacking():
		fx.hit_stop(0.04)


# The hero gets hit: a short stop and a burst; heavier for knockdowns.
func fx_hero_hit(heavy: bool) -> void:
	if not is_instance_valid(fx):
		return
	var sc: float = absf(actor.scale.y) if actor != null and actor.scale.y != 0.0 else 1.0
	fx.sparks(feet - Vector2(0, 50.0 * sc), Color("ff8a7a"), heavy)
	fx.hit_stop(0.08 if heavy else 0.05)
	play_sfx("hero_hurt", 2.0 if heavy else 0.0)


func play_sfx(clip: String, volume_add: float = 0.0) -> void:
	if is_instance_valid(sfx):
		sfx.play(clip, 0.06, volume_add)


# White hit flash on the struck enemy (fx/hit_flash.gd), made on first use.
func flash_enemy(e: Node) -> void:
	var s := e as Sprite2D
	if s == null:
		return
	var f: Node = s.get_node_or_null("HitFlash")
	if f == null:
		f = HitFlashScript.new()
		f.name = "HitFlash"
		s.add_child(f)
	f.flash()


func fx_afterimage(s: Sprite2D, tint: Color = Color(1.0, 0.85, 0.6, 0.55)) -> void:
	if is_instance_valid(fx):
		fx.afterimage(s, tint)


# Knocked into the screen edge (TMNT-style wall impact): dust, sparks and a
# thud against the wall. Visual only: no extra damage.
func fx_wall_hit(side: int, e: Node2D) -> void:
	if not is_instance_valid(fx) or not is_instance_valid(e):
		return
	var sc: float = absf(e.scale.y) if e.scale.y != 0.0 else 1.0
	var at: Vector2 = e.position + Vector2(18.0 * side * sc, -40.0 * sc)
	fx.dust(at, true)
	fx.sparks(at, Color("e8d6b0"))
	play_sfx("thud", 3.0)
	camera_shake_time = maxf(camera_shake_time, 0.1)
	camera_shake_amp = maxf(camera_shake_amp, 3.5)


# A status just took hold: Kane's element hit flash on the enemy.
func fx_status(kind: String, e: Node2D) -> void:
	if is_instance_valid(fx) and is_instance_valid(e):
		var sc: float = absf(e.scale.y) if e.scale.y != 0.0 else 1.0
		fx.hit_flash(e.position - Vector2(0, 46.0 * sc), "hit_" + kind)


func fx_landed(e: Node2D) -> void:
	if is_instance_valid(fx) and is_instance_valid(e):
		fx.dust(e.position, bool(e.get_meta("tough", false)))
		play_sfx("thud")


# Reusable enemy-agnostic reaction strike resolver. Works for Thug and any future
# enemy Sprite2D that owns an EnemyReaction child named/bound as `reaction`.
func apply_reaction_strike(e: Sprite2D, mode: String, facing: int, dmg: int, opts: Dictionary = {}) -> bool:
	if is_instance_valid(e) and e.has_method("untargetable") and e.untargetable():
		return false
	if not is_instance_valid(e) or not enemies.has(e):
		return false
	if is_caught_at_work(e):
		_caught_done(e)
	if _hero_strike > 0 and _special_strike <= 0 and is_dizzy(e):
		return start_smash(e, facing)
	if rival_blocks(e):
		return false
	# A burning enemy plays the burn through (flung back, landing, face-up
	# get-up). Other hits only do damage: a new knockdown or launch here would
	# end before the burn and free the enemy while it still looks on fire.
	if is_burning(e):
		return hit_enemy(e, dmg, false) if dmg > 0 else false
	var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
	var attack_id: Variant = opts.get("attack_id", null)
	if rx != null:
		if not rx.can_accept_attack(attack_id):
			return false
		if mode == "stomp":
			if not rx.can_accept_stomp():
				return false
		elif not opts.get("allow_grounded", false) and not rx.can_accept_standing_hit():
			return false
	elif mode == "stomp":
		return false

	var ko := hit_enemy(e, dmg, false)
	var wall: float = opts.get("wall", STREET_MIN_X if facing < 0 else street_max_x())
	var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
	var knockback: float = float(opts.get("knockback", 0.0)) * kb_mult

	match mode:
		"lean":
			if ko:
				if rx != null:
					rx.mark_attack_applied(attack_id)
					rx.start_defeated(false, facing)
				elif e.has_method("begin_knockdown"):
					e.begin_knockdown(false)
			else:
				var breaks_armor: bool = bool(opts.get("breaks_armor", false))
				var armored: bool = (not breaks_armor) and e.has_method("has_super_armor") and e.has_super_armor()
				if armored:
					if e.has_method("flash_armor"):
						e.flash_armor()
					if rx != null:
						rx.mark_attack_applied(attack_id)
				else:
					if knockback > 0.0:
						var space := maxf(0.0, (wall - e.position.x) * facing)
						e.position.x += facing * minf(knockback, space)
					var level: int = opts.get("lean_level", 0)
					var duration: float = opts.get("duration", 0.34)
					if e.has_method("apply_lean"):
						e.apply_lean(level, facing, duration, attack_id, breaks_armor)
					elif rx != null:
						rx.start_lean(level, facing, duration, attack_id)
		"launch":
			if e.has_method("apply_launch"):
				e.apply_launch(facing, ko, attack_id)
			elif rx != null:
				rx.start_launch(facing, ko, attack_id)
		"knockdown":
			var down_dur: float = opts.get("duration", 0.78)
			var fall_dur: float = opts.get("fall_duration", 0.16)
			if e.has_method("apply_knockdown"):
				e.apply_knockdown(facing, down_dur, fall_dur, ko, attack_id)
			elif rx != null:
				rx.start_knockdown(facing, down_dur, fall_dur, ko, attack_id)
		"stomp":
			if e.has_method("apply_stomp"):
				e.apply_stomp(facing, ko, attack_id)
			elif rx != null:
				rx.start_stomp(facing, ko, attack_id)
			if _hero_strike > 0 and _special_strike <= 0:
				play_smash_pose(facing, FLOOR_POSES)
	return true

# --- Hero reach: one rule for every playable character -------------------------
# A hit lands when the weapon's visible tip reaches the FRONT of the enemy's
# body, not its centre: reach = tip + the enemy's half body width. An enemy
# pressed up against the hero (centre a little behind the hero's) still counts.
# Lane: never tighter than the thugs' own punch lane, so a thug that can hit
# you can be hit back. Tips are measured from each hero's attack art (art px
# from the sprite centre, scaled with depth like the sprites).
const ENEMY_BODY_HALF := 36.0       # thug guard pose half width, art px
const HERO_LANE_MIN := 22.0         # world px (thug punch lane is 18)
const HERO_TIPS := {                # per strike 1..3, art px
	"mags_noctis": [94.0, 93.0, 102.0],
	"comet_eclipse": [125.0, 127.0, 149.0],
	"e_va": [144.0, 144.0, 144.0],       # Digital Whip art, hit frames 3 / 6 / 13
}
const KYUBI_FOX_HALF := 30.0        # fox sprite half width, art px
const KYUBI_ORBIT_DEPTH := 0.38     # the foxes' orbit is this flat (kyubi.gd)


func enemy_body_half(e: Node2D) -> float:
	return float(e.get_meta("body_half", ENEMY_BODY_HALF)) * absf(e.scale.x)


func hero_tip(strike_number: int) -> float:
	var tips: Array = HERO_TIPS.get(character_id, [])
	if tips.is_empty():
		return YOYO_REACH
	return float(tips[clampi(strike_number - 1, 0, tips.size() - 1)])


func hero_reaches(origin: Vector2, facing: int, tip_world: float, lane_world: float, target: Node2D, half: float) -> bool:
	var diff: Vector2 = target.position - origin
	var forward := diff.x * float(facing)
	return forward >= -half and forward <= tip_world + half and absf(diff.y) <= maxf(lane_world, HERO_LANE_MIN)


func targets_in_forward_box(origin: Vector2, facing: int, reach: float, lane_tol: float) -> Array[Sprite2D]:
	var sc := depth_scale(origin.y)
	var out: Array[Sprite2D] = []
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		if hero_reaches(origin, facing, reach * sc, lane_tol * sc, e, enemy_body_half(e)):
			if not out.has(e):
				out.append(e)
	return out


# Kyubi's foxes orbit him in a flat ellipse (radius R across, R x 0.38 deep),
# so his hit area is that ellipse grown by a fox and an enemy body across and
# by the hero lane in depth, all round him (front and back).
func kyubi_reaches(origin: Vector2, radius_local: float, target: Node2D, half: float) -> bool:
	var sc := depth_scale(origin.y)
	var diff: Vector2 = target.position - origin
	var across := radius_local * sc + KYUBI_FOX_HALF * sc + half
	var deep := maxf(radius_local * sc * KYUBI_ORBIT_DEPTH, 0.0) + HERO_LANE_MIN
	var u := diff.x / across
	var v := diff.y / deep
	return u * u + v * v <= 1.0

# Co-op / multiplayer strike resolver so independent player characters can combine
# attacks (e.g., Player 1 Mags launch -> settle -> Player 2 Comet stomp).
func resolve_coop_strike(attacker_id: String, strike_number: int, origin: Vector2, facing: int, attack_id: Variant = null) -> Array[Sprite2D]:
	_hero_strike += 1
	var out := _resolve_coop_strike_impl(attacker_id, strike_number, origin, facing, attack_id)
	_hero_strike -= 1
	return out


func _resolve_coop_strike_impl(attacker_id: String, strike_number: int, origin: Vector2, facing: int, attack_id: Variant = null) -> Array[Sprite2D]:
	var dir := -1 if facing < 0 else 1
	var wall: float = STREET_MIN_X if dir < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if dir < 0 else waves[wave_index].max_x
	var aid: Variant = attack_id if attack_id != null else next_attack_id("%s_%d" % [attacker_id, strike_number])
	var struck: Array[Sprite2D] = []
	if attacker_id == Characters.MAGS_NOCTIS_ID:
		var strike_dmg: int = mags_sprite.get_strike_damage(strike_number, damage.yoyo)
		var knockback: float = mags_sprite.get_strike_knockback(strike_number)
		var stagger_time: float = maxf(mags_sprite.get_strike_stagger(strike_number), 0.34)
		var targets := targets_in_forward_box(origin, dir, HERO_TIPS["mags_noctis"][clampi(strike_number - 1, 0, 2)], mags_sprite.lane_tolerance)
		var mode := "launch" if strike_number == 3 else "lean"
		for e in targets:
			if strike_number == 3 and _mags_flame_burns(e):
				fire_strike(e, strike_dmg, dir, false, aid)
				struck.append(e)
				continue
			if apply_reaction_strike(e, mode, dir, strike_dmg, {
				"attack_id": aid,
				"wall": wall,
				"knockback": knockback if strike_number < 3 else 0.0,
				"lean_level": clampi(strike_number - 1, 0, 1),
				"duration": stagger_time,
			}):
				struck.append(e)
	elif attacker_id == Characters.COMET_ECLIPSE_ID:
		var strike_dmg: int = comet_sprite.get_strike_damage(strike_number, damage.yoyo)
		var knockback: float = comet_sprite.get_strike_knockback(strike_number)
		var targets := targets_in_forward_box(origin, dir, HERO_TIPS["comet_eclipse"][clampi(strike_number - 1, 0, 2)], comet_sprite.lane_tolerance)
		var mode := "stomp" if strike_number == 3 else ("knockdown" if strike_number == 2 else "lean")
		for e in targets:
			if apply_reaction_strike(e, mode, dir, strike_dmg, {
				"attack_id": aid,
				"wall": wall,
				"knockback": knockback if strike_number == 1 else 0.0,
				"lean_level": 0,
				"duration": 0.78 if strike_number == 2 else 0.34,
				"fall_duration": 0.16,
			}):
				struck.append(e)
	return struck

func is_comet_beast_active() -> bool:
	return comet_beast != null and comet_beast.is_active()

func cast_comet_beast(facing_override: int = 0) -> bool:
	if not is_comet() or bonk_charges <= 0 or is_comet_beast_active() or is_support_tossing():
		return false
	comet_sprite.cancel_combo()
	comet_beast.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not comet_beast.cast(facing):
		return false
	bonk_charges = comet_beast.get_charges()
	_comet_beast_cast_counter += 1
	_comet_beast_boss_damage.clear()
	_comet_beast_shockwave_hits.clear()
	return true

func _on_comet_beast_hit(strike_number: int, reach: float, lane_tol: float, base_dmg: int, knockback: float, facing: int) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	var dir := -1 if facing < 0 else 1
	var wall: float = STREET_MIN_X if dir < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if dir < 0 else waves[wave_index].max_x
	var aid := next_attack_id("comet_beast_%d_%d" % [_comet_beast_cast_counter, strike_number])
	var targets := targets_in_forward_box(feet, dir, reach, lane_tol)
	for e in targets:
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := maxi(1, base_dmg)
		if BOSS_BONK_CAPS.has(rank):
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
			var used := int(_comet_beast_boss_damage.get(e.get_instance_id(), 0))
			dmg = mini(dmg, maxi(0, cap - used))
			if dmg <= 0:
				continue
			_comet_beast_boss_damage[e.get_instance_id()] = used + dmg
		var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
		if rx != null and rx.is_airborne():
			var ko := hit_enemy(e, dmg, false)
			rx.mark_attack_applied(aid)
			rx.flash_timer = maxf(rx.flash_timer, 0.18)
			if ko:
				if "down" in e:
					e.down = true
				rx.defeated = true
			continue
		var mode := "lean"
		if strike_number == 3:
			var can_launch := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.launchable)
			mode = "launch" if can_launch else "lean"
		elif strike_number >= 4:
			var can_kd := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.knockdownable)
			mode = "knockdown" if can_kd else "lean"
		if apply_reaction_strike(e, mode, dir, dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": knockback if mode == "lean" else 0.0,
			"lean_level": 1,
			"duration": 0.42 if mode == "lean" else (0.35 if rank == "miniboss" else 0.80),
			"fall_duration": 0.14,
			"allow_grounded": strike_number >= 4,
			"breaks_armor": true,
		}):
			if is_instance_valid(e) and rx != null:
				rx.flash_timer = maxf(rx.flash_timer, 0.18)

func _on_comet_beast_shockwave_launched(wave_id: int, _origin: Vector2, _facing: int) -> void:
	_comet_beast_shockwave_hits[wave_id] = {}

func _on_comet_beast_shockwave_hit(origin: Vector2, front_dist: float, lane_tol: float, base_dmg: int, knockback: float, facing: int, wave_id: int) -> void:
	if not _comet_beast_shockwave_hits.has(wave_id):
		_comet_beast_shockwave_hits[wave_id] = {}
	var hit_map: Dictionary = _comet_beast_shockwave_hits[wave_id]
	var dir := -1 if facing < 0 else 1
	var wall: float = STREET_MIN_X if dir < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if dir < 0 else waves[wave_index].max_x
	var aid := next_attack_id("comet_beast_sw_%d_%d" % [_comet_beast_cast_counter, wave_id])
	var targets := targets_in_forward_box(origin, dir, front_dist, lane_tol)
	for e in targets:
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		var eid := e.get_instance_id()
		if hit_map.has(eid):
			continue
		hit_map[eid] = true
		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := maxi(1, base_dmg)
		if BOSS_BONK_CAPS.has(rank):
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
			var used := int(_comet_beast_boss_damage.get(eid, 0))
			dmg = mini(dmg, maxi(0, cap - used))
			if dmg <= 0:
				continue
			_comet_beast_boss_damage[eid] = used + dmg
		var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
		if rx != null and rx.is_airborne():
			var ko := hit_enemy(e, dmg, false)
			rx.mark_attack_applied(aid)
			rx.flash_timer = maxf(rx.flash_timer, 0.20)
			if ko:
				if "down" in e:
					e.down = true
				rx.defeated = true
			continue
		var can_kd := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.knockdownable)
		var mode := "knockdown" if can_kd else "lean"
		if apply_reaction_strike(e, mode, dir, dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": knockback if mode == "lean" else 0.0,
			"lean_level": 1,
			"duration": 0.45 if mode == "lean" else (0.35 if rank == "miniboss" else 0.85),
			"fall_duration": 0.14,
			"allow_grounded": true,
			"breaks_armor": true,
		}):
			if is_instance_valid(e) and rx != null:
				rx.flash_timer = maxf(rx.flash_timer, 0.20)

func is_mags_bonk_rain_active() -> bool:
	return mags_bonk_rain != null and mags_bonk_rain.is_active()

# Living enemies currently on screen (inside the camera view). The rain drops
# exactly one smaller BONK asteroid per on-screen enemy.
func bonk_rain_screen_rect() -> Rect2:
	var cam: Vector2 = $Camera.position
	return Rect2(cam - Vector2(480.0, 270.0), Vector2(960.0, 540.0))

# An enemy counts as on screen when any part of its sprite is visible in the
# camera view. Thugs walk in from the sides with their feet just past the edge
# (e.g. x 1040 or x -80 in Wave 1) while their bodies are already visible, and
# bottom entries rise into view from below, so testing the feet alone missed them.
func bonk_rain_enemy_on_screen(e: Sprite2D, view: Rect2) -> bool:
	if view.has_point(e.position):
		return true
	if e.texture == null:
		return false
	var local := e.get_rect()
	var body := Rect2(e.position + local.position * e.scale, local.size * e.scale)
	return view.intersects(body)

func get_bonk_rain_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	var view := bonk_rain_screen_rect()
	var living: Array[Sprite2D] = []
	for e in enemies:
		if is_instance_valid(e) and bonk_rain_enemy_on_screen(e, view):
			living.append(e)
	living.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool:
		return a.position.distance_squared_to(origin) < b.position.distance_squared_to(origin)
	)
	return living

func get_bonk_rain_targets(origin: Vector2 = feet) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for e in get_bonk_rain_target_enemies(origin):
		out.append(e.position)
	return out

# BONK Rain with nothing on screen: the locked rocks crash down in front of the hero.
func bonk_rain_empty_marks() -> Array[Vector2]:
	var f := float(player_facing())
	var out: Array[Vector2] = []
	for i in BONK_RAIN_LOCKED:
		out.append(Vector2(feet.x + f * (90.0 + 70.0 * i), feet.y))
	return out

var bonk_rain_rng := RandomNumberGenerator.new()   # checks set the seed

# Random spots on the visible street, one per vertical strip so they spread out.
func bonk_rain_random_marks() -> Array[Vector2]:
	var view := bonk_rain_screen_rect()
	var left := maxf(view.position.x + 40.0, STREET_MIN_X)
	var strip := (minf(view.end.x - 40.0, street_max_x()) - left) / float(BONK_RAIN_RANDOM)
	var out: Array[Vector2] = []
	for i in BONK_RAIN_RANDOM:
		var at := Vector2(left + strip * (i + bonk_rain_rng.randf()), bonk_rain_rng.randf_range(STREET_TOP_Y, STREET_BOTTOM_Y))
		out.insert(bonk_rain_rng.randi_range(0, out.size()), at)
	return out

# All 8 rocks of one cast, locked and random taking turns. foes[i] is the enemy
# rock i homes on, or null when it falls on a fixed spot.
func bonk_rain_plan(origin: Vector2) -> Dictionary:
	var targets := get_bonk_rain_target_enemies(origin)
	var empty := bonk_rain_empty_marks()
	var spots := bonk_rain_random_marks()
	var marks: Array[Vector2] = []
	var foes: Array = []
	for i in maxi(BONK_RAIN_LOCKED, BONK_RAIN_RANDOM):
		if i < BONK_RAIN_LOCKED:
			var e: Sprite2D = null if targets.is_empty() else targets[i % targets.size()]
			marks.append(empty[i] if e == null else e.position)
			foes.append(e)
		if i < BONK_RAIN_RANDOM:
			marks.append(spots[i])
			foes.append(null)
	return {"marks": marks, "foes": foes}


func cast_mags_bonk_rain(targets_override: Array[Vector2] = [], facing_override: int = 0) -> bool:
	if not is_mags() or bonk_charges <= 0 or is_mags_bonk_rain_active() or is_support_tossing():
		return false
	var plan := bonk_rain_plan(feet)
	mags_sprite.cancel_combo()
	mags_bonk_rain.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not mags_bonk_rain.cast(plan["marks"], facing):
		return false
	bonk_charges = mags_bonk_rain.get_charges()
	_bonk_rain_cast_counter += 1
	_bonk_rain_cast_id = "p1_bonk_rain_%d" % _bonk_rain_cast_counter
	_bonk_rain_cast_damage[_bonk_rain_cast_id] = {}
	mags_bonk_rain.assign_enemies(plan["foes"])
	return true

func create_coop_bonk_rain(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_bonk_rains.has(slot) and is_instance_valid(coop_bonk_rains[slot]):
		coop_bonk_rains[slot].cleanup()
		coop_bonk_rains[slot].queue_free()
	var ctrl = BonkRainFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_id", "")
	ctrl.rock_impact.connect(func(point: Vector2, radius: float, rock_index: int, facing: int) -> void:
		_resolve_bonk_rain_impact(point, radius, rock_index, facing, str(ctrl.get_meta("cast_id", "coop_%d" % slot)))
	)
	coop_bonk_rains[slot] = ctrl
	return ctrl

func cast_coop_bonk_rain(slot: int, origin: Vector2, facing: int, targets_override: Array[Vector2] = []) -> bool:
	if not coop_bonk_rains.has(slot) or not is_instance_valid(coop_bonk_rains[slot]):
		return false
	var ctrl = coop_bonk_rains[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var plan := bonk_rain_plan(origin)
	if not ctrl.cast(plan["marks"], facing):
		return false
	_bonk_rain_cast_counter += 1
	var cid := "coop_%d_bonk_rain_%d" % [slot, _bonk_rain_cast_counter]
	ctrl.set_meta("cast_id", cid)
	_bonk_rain_cast_damage[cid] = {}
	ctrl.assign_enemies(plan["foes"])
	return true

func _on_mags_bonk_rain_impact(point: Vector2, radius: float, rock_index: int, facing: int) -> void:
	_resolve_bonk_rain_impact(point, radius, rock_index, facing, _bonk_rain_cast_id)

func _resolve_bonk_rain_impact(point: Vector2, radius: float, rock_index: int, facing: int, cast_id: String) -> Array[Sprite2D]:
	var struck: Array[Sprite2D] = []
	var aid := next_attack_id("%s_rock_%d" % [cast_id, rock_index])
	var wall: float = STREET_MIN_X if facing < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	if not _bonk_rain_cast_damage.has(cast_id):
		_bonk_rain_cast_damage[cast_id] = {}
	var cast_dmg: Dictionary = _bonk_rain_cast_damage[cast_id]
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		if e.position.distance_to(point) > radius:
			continue
		var rank: String = str(e.get_meta("rank", "normal"))
		var cap := BONK_RAIN_MAX_PER_ENEMY
		if BOSS_BONK_CAPS.has(rank):
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			cap = mini(cap, maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank]))))
		var eid: int = e.get_instance_id()
		var used := int(cast_dmg.get(eid, 0))
		var dmg := mini(BONK_RAIN_DAMAGE, cap - used)
		if dmg <= 0:
			continue
		var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
		var can_kd := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.knockdownable)
		var mode := "knockdown" if can_kd else "lean"
		var kd_dur := 0.35 if rank == "miniboss" else 0.78
		var fall_dur := 0.12 if rank == "miniboss" else 0.16
		if apply_reaction_strike(e, mode, facing, dmg, {
			"attack_id": aid,
			"wall": wall,
			"duration": kd_dur if mode == "knockdown" else 0.24,
			"fall_duration": fall_dur,
			"lean_level": 1,
			"allow_grounded": true,
			"breaks_armor": true,
		}):
			cast_dmg[eid] = used + dmg
			struck.append(e)
	return struck


# ---------------------------------------------------------------- E-Va NULL RIFT V2
func is_eva_null_rift_active() -> bool:
	return eva_null_rift != null and eva_null_rift.is_active()

# Same visible-on-screen targeting as BONK Rain / HOLY LIGHT.
func get_null_rift_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	return get_bonk_rain_target_enemies(origin)

func _connect_null_rift(ctrl, cast_key: Callable) -> void:
	ctrl.target_held.connect(func(target: Node) -> void:
		_resolve_null_rift_held(target, ctrl, cast_key.call())
	)
	ctrl.target_pulse.connect(func(target: Node, dmg: int, tick_index: int, facing: int) -> void:
		_resolve_null_rift_pulse(target, dmg, tick_index, facing, ctrl, cast_key.call())
	)
	ctrl.target_freed.connect(func(target: Node) -> void:
		_resolve_null_rift_freed(target, ctrl)
	)
	ctrl.removed_sink.connect(func(target: Node) -> void:
		_finish_null_rift_sink(target)
	)
	ctrl.cast_finished.connect(func() -> void:
		_finish_null_rift_cast(ctrl)
	)

func cast_eva_null_rift(facing_override: int = 0) -> bool:
	if not is_eva() or bonk_charges <= 0 or is_eva_null_rift_active() or is_support_tossing():
		return false
	var targets: Array = get_null_rift_target_enemies(feet)
	# No targets on screen is fine: the special still plays (we don't hold hands).
	pass
	eva_sprite.cancel_combo()
	eva_null_rift.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not eva_null_rift.cast(targets, facing):
		return false
	bonk_charges = eva_null_rift.get_charges()
	_null_rift_cast_counter += 1
	eva_null_rift.set_meta("cast_no", _null_rift_cast_counter)
	return true

func create_coop_null_rift(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_null_rifts.has(slot) and is_instance_valid(coop_null_rifts[slot]):
		coop_null_rifts[slot].cleanup()
		coop_null_rifts[slot].queue_free()
	var ctrl = NullRiftFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_no", 0)
	_connect_null_rift(ctrl, func() -> String: return "coop_%d_null_rift" % slot)
	coop_null_rifts[slot] = ctrl
	return ctrl

func cast_coop_null_rift(slot: int, origin: Vector2, facing: int) -> bool:
	if not coop_null_rifts.has(slot) or not is_instance_valid(coop_null_rifts[slot]):
		return false
	var ctrl = coop_null_rifts[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array = get_null_rift_target_enemies(origin)
	# No targets on screen is fine: the special still plays (we don't hold hands).
	pass
	if not ctrl.cast(targets, facing):
		return false
	_null_rift_cast_counter += 1
	ctrl.set_meta("cast_no", _null_rift_cast_counter)
	return true

func _null_rift_source(ctrl) -> String:
	return "null_rift_%d" % int(ctrl.get_meta("cast_no", 0))

func _resolve_null_rift_held(target: Node, ctrl, _key: String) -> void:
	if not is_instance_valid(target) or not enemies.has(target):
		return
	if target.has_method("apply_rift_hold"):
		target.apply_rift_hold(_null_rift_source(ctrl))

func _rift_is_held_by_any(e: Node) -> bool:
	return e.has_method("is_rift_held") and e.is_rift_held()

func _resolve_null_rift_pulse(target: Node, amount: int, tick_index: int, facing: int, ctrl, key: String) -> bool:
	if not is_instance_valid(target) or not enemies.has(target):
		return false
	var e := target as Sprite2D
	if e == null:
		return false
	var rank: String = str(e.get_meta("rank", "normal"))
	var dmg := maxi(1, amount)
	if BOSS_BONK_CAPS.has(rank):
		# Boss / miniboss resistance: per-cast damage cap, same as BONK Rain / HOLY LIGHT.
		var cast_dmg: Dictionary = ctrl.get_meta("cast_damage", {})
		var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
		var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
		var used := int(cast_dmg.get(e.get_instance_id(), 0))
		dmg = mini(dmg, maxi(0, cap - used))
		if dmg <= 0:
			return false
		cast_dmg[e.get_instance_id()] = used + dmg
		ctrl.set_meta("cast_damage", cast_dmg)
	var aid := next_attack_id("%s_%d_tick_%d" % [key, int(ctrl.get_meta("cast_no", 0)), tick_index])
	var lean_lvl := (tick_index - 1) % 2
	# EnemyReaction template: lean + hit flash while held (KO hands off to the sink).
	var applied := apply_reaction_strike(e, "lean", facing, dmg, {
		"attack_id": aid,
		"duration": 0.24,
		"lean_level": lean_lvl,
		"allow_grounded": true,
	})
	# Hit flash on every rift damage tick while the enemy is still held (a KO
	# hands off to the portal sink instead).
	if enemies.has(e) and is_instance_valid(e) and e.reaction != null:
		e.reaction.flash_timer = maxf(e.reaction.flash_timer, 0.16)
	return applied

func _resolve_null_rift_freed(target: Node, ctrl) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("release_rift_hold"):
		target.release_rift_hold(_null_rift_source(ctrl))

# hit_enemy hook: a held enemy that reaches 0 HP falls into its portal instead of
# playing the standard death. Returns true when the enemy was consumed.
func null_rift_try_swallow(e: Sprite2D) -> bool:
	var eid := e.get_instance_id()
	if _rift_sinking.has(eid):
		return true
	if not _rift_is_held_by_any(e):
		return false
	var owner_ctrl = null
	for ctrl in _all_null_rifts():
		if ctrl.is_active() and not ctrl.skill.slot_for(e).is_empty() and ctrl.skill.slot_for(e).held:
			owner_ctrl = ctrl
			break
	if owner_ctrl == null:
		return false
	if e.has_method("clear_all_rift_holds"):
		e.clear_all_rift_holds()
	if e.has_method("clear_all_freezes"):
		e.clear_all_freezes()
	if e.has_method("clear_all_legion_grabs"):
		e.clear_all_legion_grabs()
	if "down" in e:
		e.down = true
	if "punch_time" in e:
		e.punch_time = -1.0
	if "reaction" in e and e.reaction != null:
		e.reaction.reset(false)
	e.set_meta("rift_consumed", true)
	owner_ctrl.begin_fall(e)
	_rift_sinking[eid] = {"enemy": e, "ctrl": owner_ctrl}
	return true

func _all_null_rifts() -> Array:
	var out: Array = [eva_null_rift]
	for slot in coop_null_rifts:
		out.append(coop_null_rifts[slot])
	return out

# Sink finished: remove the consumed enemy once (kill credit was given at swallow).
func _finish_null_rift_sink(target: Node) -> void:
	if not is_instance_valid(target):
		return
	var eid := target.get_instance_id()
	if not _rift_sinking.has(eid):
		return
	_rift_sinking.erase(eid)
	corpses.erase(target)
	enemies.erase(target)
	target.queue_free()

# Cast ended or was cancelled: release holds from this cast and clean up any
# sinking enemies whose sink did not finish (never leave a consumed enemy behind).
func _finish_null_rift_cast(ctrl) -> void:
	for eid in _rift_sinking.keys():
		var rec: Dictionary = _rift_sinking[eid]
		if rec.ctrl == ctrl:
			_finish_null_rift_sink(rec.enemy)
	ctrl.set_meta("cast_damage", {})

func pin_null_rift_holds() -> void:
	for ctrl in _all_null_rifts():
		if is_instance_valid(ctrl) and ctrl.is_active():
			ctrl.pin_held()


# ---------------------------------------------------------------- Dark Kyubi LISANDRO LEGION V2
func is_kyubi_legion_active() -> bool:
	return kyubi_legion != null and kyubi_legion.is_active()

# Same visible-on-screen targeting as BONK Rain / HOLY LIGHT / NULL RIFT.
func get_kyubi_legion_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	return get_bonk_rain_target_enemies(origin)

func _connect_kyubi_legion(ctrl, cast_key: Callable) -> void:
	ctrl.target_latched.connect(func(target: Node) -> void:
		_resolve_legion_latched(target, ctrl)
	)
	ctrl.target_unlatched.connect(func(target: Node) -> void:
		_resolve_legion_unlatched(target, ctrl)
	)
	ctrl.blast_triggered.connect(func(center: Vector2, radius: float, dmg: int, facing: int, mascot: Dictionary) -> void:
		_resolve_legion_blast(center, radius, dmg, facing, mascot, ctrl, cast_key.call())
	)
	ctrl.cast_finished.connect(func() -> void:
		_finish_legion_cast(ctrl)
	)

func cast_kyubi_legion(facing_override: int = 0) -> bool:
	if not is_kyubi() or bonk_charges <= 0 or is_kyubi_legion_active() or is_support_tossing():
		return false
	var targets: Array = get_kyubi_legion_target_enemies(feet)
	# No targets on screen is fine: the special still plays (we don't hold hands).
	pass
	kyubi_sprite.cancel_combo()
	kyubi_legion.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not kyubi_legion.cast(targets, facing):
		return false
	bonk_charges = kyubi_legion.get_charges()
	_kyubi_legion_cast_counter += 1
	kyubi_legion.set_meta("cast_no", _kyubi_legion_cast_counter)
	kyubi_legion.set_meta("cast_damage", {})
	return true

func create_coop_kyubi_legion(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_kyubi_legions.has(slot) and is_instance_valid(coop_kyubi_legions[slot]):
		coop_kyubi_legions[slot].cleanup()
		coop_kyubi_legions[slot].queue_free()
	var ctrl = KyubiLegionFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_no", 0)
	ctrl.set_meta("cast_damage", {})
	_connect_kyubi_legion(ctrl, func() -> String: return "coop_%d_legion" % slot)
	coop_kyubi_legions[slot] = ctrl
	return ctrl

func cast_coop_kyubi_legion(slot: int, origin: Vector2, facing: int) -> bool:
	if not coop_kyubi_legions.has(slot) or not is_instance_valid(coop_kyubi_legions[slot]):
		return false
	var ctrl = coop_kyubi_legions[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array = get_kyubi_legion_target_enemies(origin)
	# No targets on screen is fine: the special still plays (we don't hold hands).
	pass
	if not ctrl.cast(targets, facing):
		return false
	_kyubi_legion_cast_counter += 1
	ctrl.set_meta("cast_no", _kyubi_legion_cast_counter)
	ctrl.set_meta("cast_damage", {})
	return true

func _legion_source(ctrl) -> String:
	return "legion_%d" % int(ctrl.get_meta("cast_no", 0))

func _resolve_legion_latched(target: Node, ctrl) -> void:
	if not is_instance_valid(target) or not enemies.has(target):
		return
	if target.has_method("apply_legion_grab"):
		target.apply_legion_grab(_legion_source(ctrl))

func _resolve_legion_unlatched(target: Node, ctrl) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("release_legion_grab"):
		target.release_legion_grab(_legion_source(ctrl))

func _resolve_legion_blast(center: Vector2, radius: float, amount: int, facing: int, mascot: Dictionary, ctrl, key: String) -> Array[Sprite2D]:
	var struck: Array[Sprite2D] = []
	var cast_no := int(ctrl.get_meta("cast_no", 0))
	var cast_origin: Vector2 = ctrl.skill.cast_origin if ctrl != null and ctrl.skill != null else feet
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		if "down" in e and bool(e.down):
			continue
		if e.position.distance_to(center) > radius:
			continue
		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := maxi(1, amount)
		if BOSS_BONK_CAPS.has(rank):
			var cast_dmg: Dictionary = ctrl.get_meta("cast_damage", {})
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
			var used := int(cast_dmg.get(e.get_instance_id(), 0))
			dmg = mini(dmg, maxi(0, cap - used))
			if dmg <= 0:
				continue
			cast_dmg[e.get_instance_id()] = used + dmg
			ctrl.set_meta("cast_damage", cast_dmg)
		var push_dir := (1 if e.position.x >= cast_origin.x else -1) if absf(e.position.x - cast_origin.x) >= 1.0 else facing
		var aid := next_attack_id("%s_%d_g%d_j%d" % [key, cast_no, int(mascot.get("group", 0)), int(mascot.get("j", 0))])
		var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
		var can_launch := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.launchable)
		var is_frozen_now: bool = e.has_method("is_frozen") and e.is_frozen()
		var is_rift_now: bool = e.has_method("is_rift_held") and e.is_rift_held()
		if is_frozen_now or is_rift_now or not can_launch:
			if apply_reaction_strike(e, "lean", push_dir, dmg, {
				"attack_id": aid,
				"duration": 0.24,
				"lean_level": 1,
				"allow_grounded": true,
			}):
				if enemies.has(e) and is_instance_valid(e) and rx != null:
					rx.flash_timer = maxf(rx.flash_timer, 0.16)
				struck.append(e)
		elif rx != null and (rx.is_airborne() or rx.is_grounded()):
			# Already launched/grounded by an earlier simultaneous or staggered blast:
			# still apply overlapping splash damage & flash without restarting the arc.
			var ko := hit_enemy(e, dmg, false)
			rx.flash_timer = maxf(rx.flash_timer, 0.16)
			if ko:
				e.down = true
				if rx.is_airborne():
					rx.defeated = true
				else:
					rx.start_defeated(true, push_dir)
			struck.append(e)
		else:
			if e.has_method("release_legion_grab"):
				e.release_legion_grab(_legion_source(ctrl))
			if apply_reaction_strike(e, "launch", push_dir, dmg, {
				"attack_id": aid,
				"allow_grounded": true,
			}):
				if is_instance_valid(e) and rx != null:
					rx.flash_timer = maxf(rx.flash_timer, 0.16)
				struck.append(e)
	return struck

func _finish_legion_cast(ctrl) -> void:
	var src := _legion_source(ctrl)
	for e in enemies:
		if is_instance_valid(e) and e.has_method("release_legion_grab"):
			e.release_legion_grab(src)
	ctrl.set_meta("cast_damage", {})

func is_bowman_holy_light_active() -> bool:
	return bowman_holy_light != null and bowman_holy_light.is_active()

func get_holy_light_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	return get_bonk_rain_target_enemies(origin)

func cast_bowman_holy_light(targets_override: Array = [], facing_override: int = 0) -> bool:
	if not is_bowman() or bonk_charges <= 0 or is_bowman_holy_light_active() or is_support_tossing():
		return false
	var targets: Array = targets_override if not targets_override.is_empty() else get_holy_light_target_enemies(feet)
	# No targets on screen is fine: the special still plays (we don't hold hands).
	pass
	bowman_sprite.cancel_combo()
	bowman_holy_light.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not bowman_holy_light.cast(targets, facing):
		return false
	bonk_charges = bowman_holy_light.get_charges()
	if current_level == 5 and is_instance_valid(level2_street):
		level2_street.freeze_view()      # Level 5: slicks on screen turn to ice
	_holy_light_cast_counter += 1
	_holy_light_cast_id = "p1_holy_light_%d" % _holy_light_cast_counter
	_holy_light_cast_damage[_holy_light_cast_id] = {}
	return true

func create_coop_holy_light(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_holy_lights.has(slot) and is_instance_valid(coop_holy_lights[slot]):
		coop_holy_lights[slot].cleanup()
		coop_holy_lights[slot].queue_free()
	var ctrl = HolyLightFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_id", "")
	ctrl.target_frozen.connect(func(target: Node, _facing: int) -> void:
		_resolve_holy_light_frozen(target, str(ctrl.get_meta("cast_id", "coop_hl_%d" % slot)))
	)
	ctrl.target_burn.connect(func(target: Node, dmg: int, tick_index: int, facing: int) -> void:
		_resolve_holy_light_burn(target, dmg, tick_index, facing, str(ctrl.get_meta("cast_id", "coop_hl_%d" % slot)))
	)
	ctrl.target_released.connect(func(target: Node) -> void:
		_resolve_holy_light_released(target, str(ctrl.get_meta("cast_id", "coop_hl_%d" % slot)))
	)
	coop_holy_lights[slot] = ctrl
	return ctrl

func cast_coop_holy_light(slot: int, origin: Vector2, facing: int, targets_override: Array = []) -> bool:
	if not coop_holy_lights.has(slot) or not is_instance_valid(coop_holy_lights[slot]):
		return false
	var ctrl = coop_holy_lights[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array = targets_override if not targets_override.is_empty() else get_holy_light_target_enemies(origin)
	# No targets on screen is fine: the special still plays (we don't hold hands).
	pass
	if not ctrl.cast(targets, facing):
		return false
	_holy_light_cast_counter += 1
	var cid := "coop_%d_holy_light_%d" % [slot, _holy_light_cast_counter]
	ctrl.set_meta("cast_id", cid)
	_holy_light_cast_damage[cid] = {}
	return true

func _on_bowman_holy_light_frozen(target: Node, _facing: int) -> void:
	_resolve_holy_light_frozen(target, _holy_light_cast_id)

func _on_bowman_holy_light_burn(target: Node, dmg: int, tick_index: int, facing: int) -> void:
	_resolve_holy_light_burn(target, dmg, tick_index, facing, _holy_light_cast_id)

func _on_bowman_holy_light_released(target: Node) -> void:
	_resolve_holy_light_released(target, _holy_light_cast_id)

func _resolve_holy_light_frozen(target: Node, cast_id: String) -> void:
	if not is_instance_valid(target) or not enemies.has(target):
		return
	if not target.has_method("apply_freeze"):
		return
	var rank: String = str(target.get_meta("rank", "normal"))
	var dur := HOLY_LIGHT_FREEZE_DURATION
	if rank == "boss":
		dur = HOLY_LIGHT_BOSS_FREEZE
	elif rank == "miniboss":
		dur = HOLY_LIGHT_MINIBOSS_FREEZE
	target.apply_freeze(cast_id, dur)

func _resolve_holy_light_burn(target: Node, amount: int, tick_index: int, facing: int, cast_id: String) -> bool:
	if not is_instance_valid(target) or not enemies.has(target):
		return false
	var e := target as Sprite2D
	if e == null:
		return false
	if not _holy_light_cast_damage.has(cast_id):
		_holy_light_cast_damage[cast_id] = {}
	var cast_dmg: Dictionary = _holy_light_cast_damage[cast_id]
	var rank: String = str(e.get_meta("rank", "normal"))
	var dmg := maxi(1, amount)
	if BOSS_BONK_CAPS.has(rank):
		var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
		var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
		var used := int(cast_dmg.get(e.get_instance_id(), 0))
		dmg = mini(dmg, maxi(0, cap - used))
		if dmg <= 0:
			return false
		cast_dmg[e.get_instance_id()] = used + dmg
	var aid := next_attack_id("%s_burn_%d" % [cast_id, tick_index])
	var lean_lvl := (tick_index - 1) % 2
	var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
	if rx != null and rx.can_accept_standing_hit():
		return apply_reaction_strike(e, "lean", facing, dmg, {
			"attack_id": aid,
			"duration": 0.24,
			"lean_level": lean_lvl,
			"allow_grounded": true,
		})
	var ko := hit_enemy(e, dmg, false)
	if ko:
		if rx != null:
			rx.mark_attack_applied(aid)
			if rx.is_airborne():
				rx.defeated = true
			else:
				rx.start_defeated(rx.is_grounded(), facing)
		elif e.has_method("begin_knockdown"):
			e.begin_knockdown(false)
	elif e.has_method("apply_frozen_damage_reaction"):
		e.apply_frozen_damage_reaction(facing, lean_lvl, 0.24, aid)
	return true

func _resolve_holy_light_released(target: Node, cast_id: String) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("release_freeze"):
		target.release_freeze(cast_id)

const BONK_FORWARD_REACH := 340.0
const BONK_BACK_REACH := 115.0
const BONK_LANE_SPAN := 140.0
const BONK_PUSH := 78.0

func bonk_volley_on() -> bool:
	return BonkVolleyScript.test_on and BonkVolleyScript.available() and is_instance_valid(bonk_volley)


# A barrage fireball reached an enemy. On par with the other heroes' specials
# (Mark, Dec 29): every fireball deals BONK's damage, capped per enemy per
# cast like BONK Rain (4, and the boss caps). The first one also pushes and
# staggers, as the old burst did.
var _bonk_volley_cast_damage := {}

func _on_bonk_volley_hit(e: Node2D, first: bool) -> void:
	if not is_instance_valid(e) or not enemies.has(e):
		return
	var rank: String = str(e.get_meta("rank", "normal"))
	var cap := BONK_RAIN_MAX_PER_ENEMY
	if BOSS_BONK_CAPS.has(rank):
		var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
		cap = mini(cap, maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank]))))
	var eid: int = e.get_instance_id()
	var used := int(_bonk_volley_cast_damage.get(eid, 0))
	var dmg := mini(int(damage.bonk), cap - used)
	if dmg <= 0:
		return
	_bonk_volley_cast_damage[eid] = used + dmg
	_special_strike += 1
	if not first:
		hit_enemy(e, dmg)
		_special_strike -= 1
		return
	var side := 1 if e.position.x >= feet.x else -1
	if not hit_enemy(e, dmg):
		var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
		var push_min := STREET_MIN_X
		var push_max := street_max_x()
		if wave_active:
			push_min = waves[wave_index].min_x
			push_max = waves[wave_index].max_x
		e.position.x = clampf(e.position.x + side * (BONK_PUSH * kb_mult), push_min, push_max)
		e.stagger(0.42, true)
	_special_strike -= 1


func bonk_burst(push_min: float, push_max: float) -> void:
	_special_strike += 1
	_bonk_burst_impl(push_min, push_max)
	_special_strike -= 1


func _bonk_burst_impl(push_min: float, push_max: float) -> void:
	var facing := player_facing()
	camera_shake_time = maxf(camera_shake_time, 0.18)
	camera_shake_amp = maxf(camera_shake_amp, 7.5)
	for e in enemies.duplicate():
		var gap: Vector2 = e.position - feet
		var forward := gap.x * float(facing)
		if forward > BONK_FORWARD_REACH or forward < -BONK_BACK_REACH or absf(gap.y) > BONK_LANE_SPAN:
			continue
		var side := facing if forward >= 0.0 else -facing
		if hit_enemy(e, damage.bonk):
			continue
		var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
		e.position.x = clampf(e.position.x + side * (BONK_PUSH * kb_mult), push_min, push_max)
		e.stagger(0.42, true)


# Mid range: two character spaces. Enter2Credits' guard pose is 75 px wide
# in the source art, so each contact reaches 2 x 75 = 150 px from the feet
# pivot, scaled with depth like the sprites. The Silver art is shortened to
# the same 150 px, so the disc, slash trail and slam burst end at the hit range.
const CHARACTER_WIDTH := 75.0
const YOYO_SPACES := 2.0
const YOYO_REACH := CHARACTER_WIDTH * YOYO_SPACES
const REACH := [YOYO_REACH, YOYO_REACH, YOYO_REACH]
# The sweep covers a broader strip than the straight shot.
const DEPTH := [30.0, 46.0, 34.0]
const PUSH := [14.0, 18.0, 52.0]
const STAGGER := [0.23, 0.27, 0.38]

func silver_hit(stage: int) -> void:
	_hero_strike += 1
	_silver_hit_impl(stage)
	_hero_strike -= 1


func _silver_hit_impl(stage: int) -> void:
	var facing := -1 if hero.flip_h else 1
	var reach: float = REACH[stage] * depth_scale(feet.y)
	var wall: float = STREET_MIN_X if facing < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	for e in enemies.duplicate():
		if "reaction" in e and e.reaction != null and not e.reaction.can_accept_standing_hit():
			continue
		if not hero_reaches(feet, facing, reach, DEPTH[stage], e, enemy_body_half(e)):
			continue
		if hit_enemy(e, damage.yoyo):
			continue
		var breaks_armor := stage >= 2
		if not breaks_armor and e.has_method("has_super_armor") and e.has_super_armor():
			e.flash_armor()
			continue
		# A still-entering thug outside the wall must not teleport inward.
		var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
		var space := maxf(0.0, (wall - e.position.x) * facing)
		e.position.x += facing * minf(PUSH[stage] * kb_mult, space)
		e.stagger(STAGGER[stage], breaks_armor)

func mags_hit(strike_number: int, attack_id: Variant = null) -> void:
	_hero_strike += 1
	_mags_hit_impl(strike_number, attack_id)
	_hero_strike -= 1


func _mags_hit_impl(strike_number: int, attack_id: Variant = null) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	mags_sprite.flip_h = hero.flip_h
	var facing := -1 if mags_sprite.flip_h else 1
	var wall: float = STREET_MIN_X if facing < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	var strike_dmg: int = mags_sprite.get_strike_damage(strike_number, damage.yoyo)
	var knockback: float = mags_sprite.get_strike_knockback(strike_number)
	var stagger_time: float = maxf(mags_sprite.get_strike_stagger(strike_number), 0.34)
	var aid: Variant = attack_id if attack_id != null else next_attack_id("mags_%d" % strike_number)
	var targets := targets_in_forward_box(feet, facing, hero_tip(strike_number), mags_sprite.lane_tolerance)
	var mode := "launch" if strike_number == 3 else "lean"
	for e in targets:
		if strike_number == 3 and _mags_flame_burns(e):
			fire_strike(e, strike_dmg, facing, false, aid)
			continue
		apply_reaction_strike(e, mode, facing, strike_dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": knockback if strike_number < 3 else 0.0,
			"lean_level": clampi(strike_number - 1, 0, 1),
			"duration": stagger_time,
		})

func comet_hit(strike_number: int, attack_id: Variant = null) -> void:
	_hero_strike += 1
	_comet_hit_impl(strike_number, attack_id)
	_hero_strike -= 1


func _comet_hit_impl(strike_number: int, attack_id: Variant = null) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	comet_sprite.flip_h = hero.flip_h
	var facing := -1 if comet_sprite.flip_h else 1
	var wall: float = STREET_MIN_X if facing < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	var strike_dmg: int = comet_sprite.get_strike_damage(strike_number, damage.yoyo)
	var knockback: float = comet_sprite.get_strike_knockback(strike_number)
	var aid: Variant = attack_id if attack_id != null else next_attack_id("comet_%d" % strike_number)
	var targets := targets_in_forward_box(feet, facing, hero_tip(strike_number), comet_sprite.lane_tolerance)
	var mode := "stomp" if strike_number == 3 else ("knockdown" if strike_number == 2 else "lean")
	for e in targets:
		apply_reaction_strike(e, mode, facing, strike_dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": knockback if strike_number == 1 else 0.0,
			"lean_level": 0,
			"duration": 0.78 if strike_number == 2 else 0.34,
			"fall_duration": 0.16,
		})

func eva_hit(strike_number: int) -> void:
	_hero_strike += 1
	_eva_hit_impl(strike_number)
	_hero_strike -= 1


func _eva_hit_impl(strike_number: int) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	eva_sprite.flip_h = hero.flip_h
	var facing := -1 if eva_sprite.flip_h else 1
	var wall: float = STREET_MIN_X if facing < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	var strike_dmg: int = eva_sprite.get_strike_damage(strike_number, damage.yoyo)
	var knockback: float = eva_sprite.get_strike_knockback(strike_number)
	var stagger_time: float = eva_sprite.get_strike_stagger(strike_number)
	var targets := targets_in_forward_box(feet, facing, hero_tip(strike_number), eva_sprite.lane_tolerance)
	var hit_this_strike: Array = []
	for e in targets:
		if hit_this_strike.has(e) or not is_instance_valid(e):
			continue
		hit_this_strike.append(e)
		if hit_enemy(e, strike_dmg):
			continue
		var breaks_armor := strike_number >= 3
		if not breaks_armor and e.has_method("has_super_armor") and e.has_super_armor():
			e.flash_armor()
			continue
		var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
		var space := maxf(0.0, (wall - e.position.x) * facing)
		e.position.x += facing * minf(knockback * kb_mult, space)
		e.stagger(stagger_time, breaks_armor)

func kyubi_strike(stage_number: int, reach: float) -> void:
	_hero_strike += 1
	_kyubi_strike_impl(stage_number, reach)
	_hero_strike -= 1


func _kyubi_strike_impl(stage_number: int, reach: float) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	kyubi_sprite.flip_h = hero.flip_h
	var strike_dmg: int = kyubi_sprite.get_strike_damage(stage_number, damage.yoyo)
	var knockback: float = kyubi_sprite.get_strike_knockback(stage_number)
	var stagger_time: float = kyubi_sprite.get_strike_stagger(stage_number)
	for e in enemies.duplicate():
		if not is_instance_valid(e) or kyubi_struck.has(e.get_instance_id()):
			continue
		var diff: Vector2 = e.position - feet
		if not kyubi_reaches(feet, reach, e, enemy_body_half(e)):
			continue
		kyubi_struck[e.get_instance_id()] = true
		if hit_enemy(e, strike_dmg):
			continue
		var breaks_armor := stage_number >= 3
		if not breaks_armor and e.has_method("has_super_armor") and e.has_super_armor():
			e.flash_armor()
			continue
		var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.0001 else Vector2(-1.0 if kyubi_sprite.flip_h else 1.0, 0.0)
		var pushed: Vector2 = e.position + push_dir * (knockback * kb_mult)
		if e.get_meta("entered"):
			var bounds := wave_bounds()
			pushed.x = clampf(pushed.x, bounds.x, bounds.y)
			pushed.y = clampf(pushed.y, STREET_TOP_Y, STREET_BOTTOM_Y)
		else:
			pushed.y = clampf(pushed.y, STREET_TOP_Y, STREET_BOTTOM_Y)
		e.position = pushed
		e.stagger(stagger_time, breaks_armor)

func clear_daggers() -> void:
	for d in daggers:
		var node: Node = d.get("node")
		if is_instance_valid(node):
			node.queue_free()
	daggers.clear()

func bowman_fire(strike_number: int) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	_apply_player_launch_visual()
	bowman_sprite.flip_h = hero.flip_h
	var facing := -1 if bowman_sprite.flip_h else 1
	var depth_s := depth_scale(feet.y)
	var volley := bowman_sprite.build_volley(strike_number, feet, facing, depth_s)
	for spec in volley:
		var spr := Sprite2D.new()
		spr.texture = bowman_sprite.DAGGER_TEXTURE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.flip_h = facing < 0
		spr.offset = Vector2(0.0, float(spec["visual_y"]))
		var vel: Vector2 = spec["vel"]
		spr.rotation = atan2(vel.y * 0.45, absf(vel.x)) * facing
		var pos: Vector2 = spec["pos"]
		spr.position = pos.round()
		apply_depth_scale(spr, pos.y)
		$Actors.add_child(spr)
		daggers.append({
			"node": spr,
			"pos": pos,
			"vel": vel,
			"facing": facing,
			"traveled": 0.0,
			"max_range": float(spec["max_range"]),
			"damage": int(spec["damage"]),
			"knockback": float(spec["knockback"]),
			"stagger": float(spec["stagger"]),
			"hit_radius": float(spec["hit_radius"]),
			"lane_tolerance": float(spec["lane_tolerance"]),
			"wing": String(spec["wing"]),
		})

func step_daggers(dt: float) -> void:
	_hero_strike += 1
	_step_daggers_impl(dt)
	_hero_strike -= 1


func _step_daggers_impl(dt: float) -> void:
	if daggers.is_empty():
		return
	var bounds := wave_bounds()
	var min_x := bounds.x - 48.0
	var max_x := bounds.y + 48.0
	var wall_left: float = waves[wave_index].min_x if wave_active else STREET_MIN_X
	var wall_right: float = waves[wave_index].max_x if wave_active else street_max_x()
	var remaining: Array[Dictionary] = []
	for d in daggers:
		var node: Sprite2D = d["node"]
		var prev_pos: Vector2 = d["pos"]
		var vel: Vector2 = d["vel"]
		var facing: int = d["facing"]
		var next_pos := prev_pos + vel * dt
		var traveled: float = float(d["traveled"]) + absf(vel.x) * dt
		var hit_radius: float = float(d["hit_radius"])
		var lane_tol: float = float(d["lane_tolerance"])
		var seg_min_x := minf(prev_pos.x, next_pos.x) - hit_radius
		var seg_max_x := maxf(prev_pos.x, next_pos.x) + hit_radius
		var dx := next_pos.x - prev_pos.x

		# Non-piercing: find the closest enemy along this dagger's forward segment and stop on impact.
		var hit_target: Node2D = null
		var best_dist := INF
		for e in enemies:
			if not is_instance_valid(e):
				continue
			if e.position.x < seg_min_x or e.position.x > seg_max_x:
				continue
			var forward_from_prev := (e.position.x - prev_pos.x) * facing
			if forward_from_prev < -hit_radius:
				continue
			var t := clampf((e.position.x - prev_pos.x) / dx, 0.0, 1.0) if absf(dx) > 0.0001 else 0.0
			var sample_y := lerpf(prev_pos.y, next_pos.y, t)
			if absf(e.position.y - sample_y) > lane_tol:
				continue
			var dist := forward_from_prev
			if dist < best_dist:
				best_dist = dist
				hit_target = e

		if hit_target != null:
			var dmg: int = int(d["damage"])
			var kb: float = float(d["knockback"])
			var stag: float = float(d["stagger"])
			var wall := wall_left if facing < 0 else wall_right
			if not hit_enemy(hit_target, dmg):
				if hit_target.has_method("has_super_armor") and hit_target.has_super_armor():
					hit_target.flash_armor()
				else:
					var kb_mult: float = float(hit_target.knockback_mult) if "knockback_mult" in hit_target else 1.0
					var space := maxf(0.0, (wall - hit_target.position.x) * facing)
					hit_target.position.x += facing * minf(kb * kb_mult, space)
					hit_target.stagger(stag)
			if is_instance_valid(node):
				node.queue_free()
			continue

		# Daggers break props they fly into (Bowman's way to smash breakables).
		var prop_hit: Node2D = null
		for p in zone2_props:
			if not is_instance_valid(p) or not p.intact:
				continue
			var ph: float = p.intact_half_width() if p.has_method("intact_half_width") else 28.0
			if p.position.x < seg_min_x - ph or p.position.x > seg_max_x + ph:
				continue
			if absf(p.position.y - next_pos.y) > PROP_LANE:
				continue
			prop_hit = p
			break
		if prop_hit != null:
			prop_hit.take_hit(prev_pos.x)
			if is_instance_valid(node):
				node.queue_free()
			continue

		if traveled >= float(d["max_range"]) or next_pos.x < min_x or next_pos.x > max_x or next_pos.y < STREET_TOP_Y - 24.0 or next_pos.y > STREET_BOTTOM_Y + 24.0:
			if is_instance_valid(node):
				node.queue_free()
			continue

		d["pos"] = next_pos
		d["traveled"] = traveled
		if is_instance_valid(node):
			node.position = next_pos.round()
			apply_depth_scale(node, next_pos.y)
		remaining.append(d)
	daggers = remaining

func set_player_special_charges(count: int) -> void:
	var clamped := clampi(count, 0, MAX_BONKS)
	bonk_charges = clamped
	if mags_bonk_rain != null:
		mags_bonk_rain.set_charges(clamped)
	if comet_beast != null:
		comet_beast.set_charges(clamped)
	if bowman_holy_light != null:
		bowman_holy_light.set_charges(clamped)
	if eva_null_rift != null:
		eva_null_rift.set_charges(clamped)
	if kyubi_legion != null:
		kyubi_legion.set_charges(clamped)

func refill_player_special_meter() -> void:
	set_player_special_charges(MAX_BONKS)

# Level 2 dance floor: a discharge shocks everyone standing on a lit tile, once.
func _apply_floor_shock() -> void:
	var st = level2_street
	if not st.discharging():
		return
	var id: int = st.shock_id
	if st.shocks_at(feet) and int(_shock_hit_id.get(&"hero", -1)) != id:
		_shock_hit_id[&"hero"] = id
		hazard_hit_player(SHOCK_DAMAGE, feet.x)
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e) or e.has_method("is_boss_body"):
			continue
		if not bool(e.get_meta("entered", false)):
			continue
		if st.shocks_at(e.position) and int(_shock_hit_id.get(e.get_instance_id(), -1)) != id:
			_shock_hit_id[e.get_instance_id()] = id
			hit_enemy(e, SHOCK_DAMAGE, false)
			if is_instance_valid(e) and enemies.has(e) and e.has_method("apply_shock"):
				e.apply_shock(e.position.x < feet.x, true)


# Level 3 surf and steam: one hit per hazard per fighter, knocking them down.
func _apply_coast_hazards() -> void:
	var st = level2_street
	if st.coast.is_empty():
		return
	for id in st.coast_hits(feet):
		var key := "hero_%d" % int(id)
		if not _shock_hit_id.has(key):
			_shock_hit_id[key] = true
			if hazard_hit_player(1, feet.x + 60.0, true) and is_instance_valid(fx):
				fx.droplets(feet, Color("7fe8ff"))
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e) or e.has_method("is_boss_body"):
			continue
		if not bool(e.get_meta("entered", false)) or bool(e.get("down")):
			continue
		for id in st.coast_hits(e.position):
			var key2 := "%d_%d" % [e.get_instance_id(), int(id)]
			if _shock_hit_id.has(key2):
				continue
			_shock_hit_id[key2] = true
			if is_instance_valid(fx):
				fx.droplets(e.position, Color("7fe8ff"))
			var b := wave_bounds()
			apply_reaction_strike(e, "knockdown", -1, 1, {
				"attack_id": next_attack_id("coast"), "wall": b.x,
				"duration": 0.8, "fall_duration": 0.14, "allow_grounded": false, "breaks_armor": true,
			})
			break


# Level 4 fruit, press, pipe and acid pools: each burst hits each fighter once.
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
			if is_instance_valid(fx):
				if str(hit2[1]) == "press":
					fx.dust(e.position, true)
				else:
					fx.droplets(e.position, Color("d7e94a"))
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


# ---- Level 5 butter -----------------------------------------------------
func skid_active() -> bool:
	return skid_t > 0.0


func slip_active() -> bool:
	return slip_t > 0.0


func start_skid() -> void:
	skid_t = SKID_TIME
	skid_drift = player_facing() * SKID_SPEED
	if is_instance_valid(hero_react):
		hero_react.play_hit("skid", feet.x - player_facing() * 40.0)


func start_slip() -> void:
	if slip_t > 0.0 or soul_returning():
		return
	slip_t = SLIP_TIME
	skid_t = 0.0
	break_player_combo()
	hurt = maxf(hurt, 1.16)          # no hits land while you're down on the butter
	if is_instance_valid(hero_react):
		hero_react.play_hit("slip", feet.x - player_facing() * 40.0)


func _step_skid(dt: float, move: Vector2, slip_now: bool) -> void:
	skid_t = maxf(0.0, skid_t - dt)
	if slip_now:
		start_slip()
		return
	var b := wave_bounds()
	var nx := clampf(feet.x + skid_drift * dt, b.x, b.y)
	if not (is_instance_valid(level2_street) and level2_street.ice_blocks(feet, nx)):
		feet.x = nx
	skid_drift = move_toward(skid_drift, move.x * 192.0, 206.0 * dt)
	feet.y = clampf(feet.y + move.y * current_move_speed().y * 0.78 * dt, STREET_TOP_Y, STREET_BOTTOM_Y)
	if skid_t <= 0.0 and is_instance_valid(hero_react):
		dash.cancel()
		hero_react.cancel()


func _step_slip(dt: float) -> void:
	var before := slip_t
	slip_t = maxf(0.0, slip_t - dt)
	var b := wave_bounds()
	if slip_t > 0.52:
		var nx := clampf(feet.x + skid_drift * dt, b.x, b.y)
		if not (is_instance_valid(level2_street) and level2_street.ice_blocks(feet, nx)):
			feet.x = nx
	skid_drift = move_toward(skid_drift, 0.0, 290.0 * dt)
	if before > 0.57 and slip_t <= 0.57 and is_instance_valid(level2_street):
		level2_street.add_butter_hazard("splash", feet.x, feet.y, 0.0)
		if is_instance_valid(fx):
			fx.droplets(feet, Color("ffd85c"))


func _apply_butter(dt: float) -> void:
	var st = level2_street
	if st.level != 5:
		return
	# Ice is a wall for the hero.
	if st.ice_blocks(_l5_prev_feet, feet.x):
		feet.x = _l5_prev_feet.x
	# The hero onto a slick: skid, or slip if swinging.
	if slip_t <= 0.0 and skid_t <= 0.0 and player_launch_time <= 0.0 and not soul_returning():
		var pid: int = st.pool_at(feet, true)
		if pid >= 0 and not _butter_seen.has("hero_%d" % pid) and not (is_instance_valid(hero_react) and hero_react.carried_or_flying()):
			_butter_seen["hero_%d" % pid] = true
			if player_attacking():
				skid_drift = player_facing() * SKID_SPEED
				start_slip()
			else:
				start_skid()
	# Blades, pours and hot spots.
	for hit in st.butter_hits(feet):
		var key := "hero_b%d" % int(hit[0])
		if _shock_hit_id.has(key):
			continue
		_shock_hit_id[key] = true
		match str(hit[1]):
			"blade":
				hazard_hit_player(1, feet.x + 60.0, true)
			"heat":
				hazard_hit_player(1, feet.x + 60.0)
			"pour":
				if hazard_hit_player(1, feet.x + 60.0):
					st.blind(feet)
	var b := wave_bounds()
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e) or e.has_method("is_boss_body"):
			continue
		var flying: bool = e.has_method("is_flying") and e.is_flying()
		var prev: Vector2 = e.get_meta("l5_prev", e.position)
		if not flying and st.ice_blocks(prev, e.position.x):
			e.position.x = prev.x
		e.set_meta("l5_prev", e.position)
		if flying or not bool(e.get_meta("entered", false)) or bool(e.get("down")):
			continue
		if e.has_method("_status_busy") and e._status_busy():
			continue
		var pid2: int = st.pool_at(e.position, false)
		if pid2 >= 0 and not _butter_seen.has("%d_%d" % [e.get_instance_id(), pid2]):
			_butter_seen["%d_%d" % [e.get_instance_id(), pid2]] = true
			st.add_butter_hazard("splash", e.position.x, e.position.y, 0.0)
			apply_reaction_strike(e, "knockdown", -1 if e.flip_h == false else 1, 0, {
				"attack_id": next_attack_id("slick"), "wall": b.x,
				"duration": 0.97, "fall_duration": 0.14, "allow_grounded": false, "breaks_armor": true,
			})
			continue
		for hit2 in st.butter_hits(e.position):
			var key2 := "%d_b%d" % [e.get_instance_id(), int(hit2[0])]
			if _shock_hit_id.has(key2):
				continue
			_shock_hit_id[key2] = true
			if str(hit2[1]) == "heat":
				fire_strike(e, 1, -1)
			else:
				apply_reaction_strike(e, "knockdown", -1, 1, {
					"attack_id": next_attack_id("butter"), "wall": b.x,
					"duration": 0.8, "fall_duration": 0.14, "allow_grounded": false, "breaks_armor": true,
				})
			break


# ---- Brimstone ----------------------------------------------------------
func brimstone_on() -> bool:
	return BRIM_HAZARD and current_level == 6 and current_zone == 1


func _end_brimstone() -> void:
	if is_instance_valid(level2_street):
		level2_street.brim = {}
	if is_instance_valid(brim_sprite):
		brim_sprite.visible = false
	_brim_hit.clear()


func _nearest_lane(y: float) -> float:
	var best: float = L3_LANE_Y[0]
	for ly in L3_LANE_Y:
		if absf(float(ly) - y) < absf(best - y):
			best = float(ly)
	return best


func start_brimstone(lane_y: float, dir: float) -> void:
	var left: float = $Camera.position.x - 480.0
	level2_street.brim = {"x": left - 160.0 if dir > 0 else left + 1120.0, "y": lane_y, "dir": dir, "t": -BRIM_WARN}
	_brim_hit.clear()


func _step_brimstone(dt: float) -> void:
	var st = level2_street
	if not brimstone_on():
		if not st.brim.is_empty():
			_end_brimstone()
		return
	if st.brim.is_empty():
		if wave_active and not soul_returning():
			brim_wait -= dt
			if brim_wait <= 0.0:
				brim_wait = BRIM_EVERY
				start_brimstone(_nearest_lane(feet.y), 1.0 if randf() < 0.5 else -1.0)
		return
	var b: Dictionary = st.brim
	b["t"] = float(b["t"]) + dt
	if float(b["t"]) < 0.0:
		return
	var d: float = b["dir"]
	b["x"] = float(b["x"]) + d * BRIM_SPEED * dt
	var x: float = b["x"]
	var y: float = b["y"]
	brim_sprite.visible = true
	brim_sprite.position = Vector2(roundf(x), y)
	brim_sprite.flip_h = d < 0.0
	brim_sprite.frame = int(float(b["t"]) * 12.5) % 8
	if is_instance_valid(fx) and int(float(b["t"]) * 60.0) % 6 == 0:
		fx.dust(Vector2(x - d * 60.0, y))
	# Run the hero down.
	if not _brim_hit.has("hero") and absf(feet.y - y) < 24.0 and absf(feet.x - x) < BRIM_REACH:
		_brim_hit["hero"] = true
		if hazard_hit_player(1, x - d * 60.0, true):
			camera_shake_time = maxf(camera_shake_time, 0.2)
			camera_shake_amp = maxf(camera_shake_amp, 5.0)
	# And anyone else in the lane.
	var wb := wave_bounds()
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e) or e.has_method("is_boss_body"):
			continue
		if e.has_method("is_flying") and e.is_flying():
			continue
		var key := str(e.get_instance_id())
		if _brim_hit.has(key) or absf(e.position.y - y) > 24.0 or absf(e.position.x - x) > BRIM_REACH:
			continue
		_brim_hit[key] = true
		apply_reaction_strike(e, "knockdown", int(d), 1, {
			"attack_id": next_attack_id("brimstone"), "wall": wb.y if d > 0 else wb.x,
			"duration": 0.9, "fall_duration": 0.14, "allow_grounded": false, "breaks_armor": true,
		})
	var left: float = $Camera.position.x - 480.0
	if (d > 0.0 and x > left + 1140.0) or (d < 0.0 and x < left - 180.0):
		_end_brimstone()


# Hell Belle's charge knocks down every grounded fighter in her path (once each).
func belle_trample(belle: Node2D) -> void:
	var b := wave_bounds()
	var charge_id := int(belle.get_meta("charge_id", 0))
	for o in enemies.duplicate():
		if o == belle or not is_instance_valid(o) or o.has_method("is_boss_body"):
			continue
		if (o.has_method("is_flying") and o.is_flying()) or bool(o.get("down")):
			continue
		var ahead: float = (o.position.x - belle.position.x) * float(belle.get("r_dir"))
		if absf(o.position.x - belle.position.x) < 75.0 and ahead >= 0.0 and absf(o.position.y - belle.position.y) < 23.0:
			var key := "%d_%d" % [belle.get_instance_id(), charge_id]
			if str(o.get_meta("trampled", "")) == key:
				continue
			o.set_meta("trampled", key)
			apply_reaction_strike(o, "knockdown", int(belle.get("r_dir")), 1, {
				"attack_id": next_attack_id("belle"), "wall": b.y if int(belle.get("r_dir")) > 0 else b.x,
				"duration": 0.9, "fall_duration": 0.14, "allow_grounded": false, "breaks_armor": true,
			})


func ice_blocks(from: Vector2, to_x: float) -> bool:
	return current_level == 5 and is_instance_valid(level2_street) and level2_street.ice_blocks(from, to_x)


func start_sour() -> void:
	sour_t = SOUR_TIME


func sour_active() -> bool:
	return sour_t > 0.0


# A floor hazard hit (shock tile): a jolt and a short recoil; knockdown for the
# coast's surf and steam; Sour for Level 4's acid.
func hazard_hit_player(dmg: int, from_x: float, knockdown: bool = false, sour: bool = false) -> bool:
	if hurt > 0.0 or respawn_guard > 0.0 or is_reaper_cinematic_protected() or soul_returning():
		return false
	fx_hero_hit(knockdown or dmg >= 2)
	if sour and is_instance_valid(fx):
		fx.droplets(feet, Color("d7e94a"))
	hp -= 0 if god_mode else maxi(1, dmg)
	hurt = 0.6
	break_player_combo()
	if hp <= 0:
		defeat(from_x)
		refresh()
		return true
	if knockdown and is_instance_valid(hero_react) and hero_react.play_hit("backhand", from_x):
		var dur := 0.0
		for tile in hero_react.TIMELINES["backhand"]["tiles"]:
			dur += float(tile[1])
		hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5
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
	return true


# ---- Red snapper ankle latch (Crimson Coast kit) ----------------------------
# The pinch clamps on: the hero moves at 37% and can't attack for up to 1.85 s.
# Three taps of attack (or special, or a lane change) shake it off. Either way
# the crab drops off hurt (1 damage, knocked away), as in the kit.
const LATCH_TIME := 1.85
const LATCH_SLOW := 0.37
const LATCH_SHAKES := 3
var latch_crab: Node = null
var latch_t := 0.0
var latch_shakes := 0
var _latch_prev_y := 0.0


func latch_active() -> bool:
	return is_instance_valid(latch_crab) and latch_t > 0.0 and enemies.has(latch_crab)


func start_ankle_latch(e: Node) -> void:
	if latch_active() or not is_instance_valid(e):
		return
	latch_crab = e
	latch_t = LATCH_TIME
	latch_shakes = 0
	e.start_latch()


func step_ankle_latch(dt: float, shakes: int) -> void:
	if not latch_crab.is_latched():
		end_ankle_latch(false)
		return
	# Knocked flat by something else: the crab lets go.
	if player_launch_time > 0.0 or (is_instance_valid(hero_react) and str(hero_react.mode) in ["down", "flight", "held"]):
		end_ankle_latch(false)
		return
	latch_t -= dt
	latch_shakes += shakes
	if latch_shakes >= LATCH_SHAKES or latch_t <= 0.0:
		end_ankle_latch(true)


func end_ankle_latch(hurt_crab: bool) -> void:
	var e = latch_crab
	latch_crab = null
	latch_t = 0.0
	latch_shakes = 0
	if not is_instance_valid(e):
		return
	e.release_latch()
	if hurt_crab and enemies.has(e):
		var away := 1 if e.position.x >= feet.x else -1
		var b := wave_bounds()
		apply_reaction_strike(e, "knockdown", away, 1, {
			"attack_id": next_attack_id("latch"), "wall": b.y if away > 0 else b.x,
			"duration": 0.8, "fall_duration": 0.14, "allow_grounded": true, "breaks_armor": true,
		})
		respawn_guard = maxf(respawn_guard, 0.35)


# Shared by every support whose attack can hit the player (Raelin's stomp, Ember's bombs).
func apply_support_friendly_fire(center: Vector2, dmg: int) -> void:
	apply_raelin_friendly_fire(center, dmg)

func apply_raelin_friendly_fire(center: Vector2, dmg: int) -> void:
	if is_reaper_cinematic_protected() or respawn_guard > 0.0:
		return
	hp -= 0 if god_mode else maxi(1, dmg)
	hurt = 0.88
	if is_support_tossing():
		cancel_support_toss()
		refresh_support_hud()
	silver.cancel()
	mags_sprite.cancel_combo()
	comet_sprite.cancel_combo()
	bowman_sprite.cancel_combo()
	eva_sprite.cancel_combo()
	kyubi_sprite.cancel_combo()
	if idle_anim != null:
		idle_anim.cancel()
	if hp <= 0:
		defeat(center.x)
		refresh()
		refresh_bonk_rain_homing()
		return
	# A support's blast knocks the hero down like any heavy hit.
	if is_instance_valid(hero_react) and hero_react.play_hit("earthbreaker", center.x):
		var dur := 0.0
		for tile in hero_react.TIMELINES["earthbreaker"]["tiles"]:
			dur += float(tile[1])
		hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5
		return
	player_launch_dir = -1.0 if feet.x < center.x else 1.0
	player_launch_time = PLAYER_LAUNCH_DURATION
	_apply_player_launch_visual()

func _apply_player_launch_visual() -> void:
	if player_launch_time <= 0.0:
		actor.position = feet.round() - Vector2(0.0, roundf(boss_hold_lift))
		if is_instance_valid(player_shadow):
			player_shadow.position = Vector2(0.0, boss_hold_lift / maxf(0.2, actor.scale.y))
		return
	var u := clampf(1.0 - player_launch_time / PLAYER_LAUNCH_DURATION, 0.0, 1.0)
	var lift := 4.0 * PLAYER_LAUNCH_PEAK * u * (1.0 - u)
	actor.position = feet.round() - Vector2(0.0, roundf(lift))
	if is_instance_valid(player_shadow):
		var sy := maxf(0.2, actor.scale.y)
		player_shadow.position = Vector2(0.0, lift / sy)

func fight(dt: float, attack: bool, special_press: bool = false) -> void:
	if attack or special_press or step.length() > 0.001:
		player_engaged = true
	hurt -= dt
	# After a hit (or a throw/toss) the attack button has to be let go before it
	# counts again, so a button held through a hit doesn't start a new combo.
	if _attack_needs_release:
		if attack:
			attack = false
		else:
			_attack_needs_release = false
	if hit_flinch > 0.0:
		hit_flinch -= dt
		if attack:
			_attack_needs_release = true
		attack = false
		yo_taps = 0
	if player_launch_time > 0.0:
		player_launch_time = maxf(0.0, player_launch_time - dt)
		var bounds := wave_bounds()
		feet.x = clampf(feet.x + player_launch_dir * PLAYER_LAUNCH_SPEED * dt, bounds.x, bounds.y)
		_apply_player_launch_visual()
		step_toss_sweep()
		if attack:
			_attack_needs_release = true
		attack = false
		special_press = false
		yo_taps = 0
		bonk_tapped = false
	if not is_mags_bonk_rain_active():
		mags_sprite.flip_h = hero.flip_h
	comet_sprite.flip_h = hero.flip_h
	bowman_sprite.flip_h = hero.flip_h
	if not is_eva_null_rift_active():
		eva_sprite.flip_h = hero.flip_h
	if not is_kyubi_legion_active():
		kyubi_sprite.flip_h = hero.flip_h
	if is_support_tossing():
		attack = false
		special_press = false
		yo_taps = 0
		bonk_tapped = false
	if is_mags():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			bonk_rain_pending = false
		if pressed and bonk_charges > 0 and not is_mags_bonk_rain_active() and not is_support_tossing():
			if not cast_mags_bonk_rain() and special_press and get_bonk_rain_targets(feet).is_empty():
				# Pressed while every enemy was still off screen: remember it while held.
				bonk_rain_pending = true
		elif bonk_rain_pending and special_press and bonk_ready:
			if cast_mags_bonk_rain():
				bonk_rain_pending = false
		_special_strike += 1
		mags_bonk_rain.step(dt)
		_special_strike -= 1
		if not is_mags_bonk_rain_active():
			mags_sprite.step_combo(dt, attack, yo_taps)
			mags_sprite.step_walk(dt, step.length() > 0.001, step.length())
		yo_taps = 0
		mags_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_mags_bonk_rain_active() else Color.WHITE
	elif is_comet():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if pressed and bonk_ready:
			cast_comet_beast()
		if is_comet_beast_active():
			comet_beast.set_facing(hero.flip_h)
			_special_strike += 1
			comet_beast.step(dt, step.length() > 0.001, step.length(), attack, yo_taps)
			_special_strike -= 1
			yo_taps = 0
		else:
			_special_strike += 1
			comet_beast.step(dt, false, 0.0, false, 0)
			_special_strike -= 1
			comet_sprite.step_combo(dt, attack, yo_taps)
			yo_taps = 0
			comet_sprite.step_walk(dt, step.length() > 0.001, step.length())
			comet_sprite.modulate = Color.SALMON if hurt > 0.64 else Color.WHITE
	elif is_bowman():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			holy_light_pending = false
		if pressed and bonk_charges > 0 and not is_bowman_holy_light_active() and not is_support_tossing():
			if not cast_bowman_holy_light() and special_press and get_holy_light_target_enemies(feet).is_empty():
				holy_light_pending = true
		elif holy_light_pending and special_press and bonk_ready:
			if cast_bowman_holy_light():
				holy_light_pending = false
		_special_strike += 1
		bowman_holy_light.step(dt)
		_special_strike -= 1
		if not is_bowman_holy_light_active():
			bowman_sprite.step_combo(dt, attack, yo_taps)
			bowman_sprite.step_walk(dt, step.length() > 0.001, step.length())
		yo_taps = 0
		bowman_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_bowman_holy_light_active() else Color.WHITE
	elif is_eva():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			null_rift_pending = false
		if pressed and bonk_charges > 0 and not is_eva_null_rift_active() and not is_support_tossing():
			if not cast_eva_null_rift() and special_press and get_null_rift_target_enemies(feet).is_empty():
				null_rift_pending = true
		elif null_rift_pending and special_press and bonk_ready:
			if cast_eva_null_rift():
				null_rift_pending = false
		_special_strike += 1
		eva_null_rift.step(dt)
		_special_strike -= 1
		if not is_eva_null_rift_active():
			eva_sprite.step_combo(dt, attack, yo_taps)
			eva_sprite.step_walk(dt, step.length() > 0.001)
		yo_taps = 0
		eva_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_eva_null_rift_active() else Color.WHITE
	elif is_kyubi():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			kyubi_legion_pending = false
		if pressed and bonk_charges > 0 and not is_kyubi_legion_active() and not is_support_tossing():
			if not cast_kyubi_legion() and special_press and get_kyubi_legion_target_enemies(feet).is_empty():
				kyubi_legion_pending = true
		elif kyubi_legion_pending and special_press and bonk_ready:
			if cast_kyubi_legion():
				kyubi_legion_pending = false
		_special_strike += 1
		kyubi_legion.step(dt)
		_special_strike -= 1
		if not is_kyubi_legion_active():
			kyubi_sprite.step_combo(dt, attack, yo_taps)
			kyubi_sprite.step_walk(dt, step.length() > 0.001)
		yo_taps = 0
		kyubi_sprite.step_beasts(dt)
		kyubi_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_kyubi_legion_active() else Color.WHITE
	else:
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if special_wind > 0.0:
			special_wind -= dt
		if pressed and bonk_ready:
			silver.cancel()
			bonk_charges -= 1
			special_wind = SPECIAL_WIND
			special_hit_done = false
			if bonk_volley_on():
				camera_shake_time = maxf(camera_shake_time, 0.18)
				camera_shake_amp = maxf(camera_shake_amp, 5.0)
				if bonk_volley.native_cast or not bonk_volley.proxies.is_empty():
					bonk_volley.use_proxy_hands(hero.get_parent().scale.x)
				_bonk_volley_cast_damage.clear()
				bonk_volley.cast(feet, player_facing(), get_bonk_rain_target_enemies(feet))
		if special_wind <= 0.0:
			silver.advance(dt, attack, yo_taps)
		yo_taps = 0
		update_pose()
		hero.modulate = Color.SALMON if hurt > 0.64 and special_wind <= 0.0 else Color.WHITE
	var push_min := STREET_MIN_X
	var push_max := street_max_x()
	if wave_active:
		push_min = waves[wave_index].min_x
		push_max = waves[wave_index].max_x
	var bonk_t := 1.0 - special_wind / SPECIAL_WIND
	if special_wind > 0.0 and not special_hit_done and bonk_t >= SPECIAL_HIT_T:
		special_hit_done = true
		if not bonk_volley_on():
			bonk_burst(push_min, push_max)
	if is_instance_valid(bonk_volley) and bonk_volley.is_active():
		_special_strike += 1
		bonk_volley.view_left = $Camera.position.x - 480.0
		bonk_volley.step(dt)
		_special_strike -= 1
	for slot in coop_bonk_rains:
		var ctrl = coop_bonk_rains[slot]
		if is_instance_valid(ctrl):
			_special_strike += 1
			ctrl.step(dt)
			_special_strike -= 1
	for slot in coop_holy_lights:
		var ctrl = coop_holy_lights[slot]
		if is_instance_valid(ctrl):
			_special_strike += 1
			ctrl.step(dt)
			_special_strike -= 1
	for slot in coop_null_rifts:
		var ctrl = coop_null_rifts[slot]
		if is_instance_valid(ctrl):
			_special_strike += 1
			ctrl.step(dt)
			_special_strike -= 1
	for slot in coop_kyubi_legions:
		var ctrl = coop_kyubi_legions[slot]
		if is_instance_valid(ctrl):
			_special_strike += 1
			ctrl.step(dt)
			_special_strike -= 1
	rival_gate = maxf(0.0, rival_gate - dt)
	step_daggers(dt)
	step_burns(dt)
	step_smashes(dt)
	step_status_fx(dt)
	_step_boss_fleeing(dt)
	var active_bounds := wave_bounds()
	for e in corpses.duplicate():
		if not is_instance_valid(e):
			corpses.erase(e)
			continue
		var clamp_corpse: bool = e.get_meta("entered", false)
		# Killed by fire: the burn plays out (hit, flung back through the air,
		# landing face up) before the defeat fade starts.
		if is_burning(e) and float(e.get_meta("burn_node").age) < BURN_TIME:
			apply_depth_scale(e, e.position.y)
			continue
		# Killed while already burning: once the burn has landed, switch the
		# knockdown to the proper lying defeat so it fades instead of rising.
		if is_burning(e) and "reaction" in e and e.reaction != null and e.reaction.state != e.reaction.State.DEFEATED and e.has_method("begin_knockdown"):
			e.begin_knockdown(true)
		if e.has_meta("time_lock"):
			apply_depth_scale(e, e.position.y)
			continue
		if e.advance_knockdown(dt, active_bounds, clamp_corpse):
			corpses.erase(e)
			e.queue_free()
			continue
		apply_depth_scale(e, e.position.y)
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		if e.get_meta("smashing", false):
			continue
		if e.has_meta("time_lock"):      # Tyrak: frozen in time, exact pose, no moves or attacks
			apply_depth_scale(e, e.position.y)
			continue
		if step_caught(e, dt):
			apply_depth_scale(e, e.position.y)
			continue
		if e.has_method("is_boss_body"):
			e.boss_step(dt, feet, active_bounds)
			apply_depth_scale(e, e.position.y)
			continue
		if is_instance_valid(sylas) and sylas.is_enemy_charmed(e):
			var foe: Node2D = sylas.get_charmed_target(e)
			var c_contact := false
			if is_instance_valid(foe) and enemies.has(foe):
				var c_gap: Vector2 = e.position - foe.position
				var c_side := 1 if c_gap.x >= 0.0 else -1
				var c_goal := Vector2(foe.position.x + float(c_side) * 46.0, foe.position.y)
				c_contact = e.advance(dt, foe.position, c_goal, active_bounds, true)
			else:
				e.advance(dt, e.position, e.position, active_bounds, false)
			contain_thug(e)
			apply_depth_scale(e, e.position.y)
			if c_contact and is_instance_valid(foe) and enemies.has(foe):
				sylas.on_charmed_hit(e, foe)
			continue
		var gap: Vector2 = e.position-feet
		var side := 1 if gap.x >= 0 else -1
		var speed_flank: bool = ("flank_aggression" in e and e.flank_aggression and absf(gap.x) > 84.0)
		var goal := flank_spot(e) if (player_attacking() or hit_flinch > 0.0 or speed_flank) and e.get_meta("entered") else approach_spot(e, side)
		var contact: bool = e.advance(dt, feet, goal, active_bounds, e.get_meta("entered", false))
		contain_thug(e)
		apply_depth_scale(e, e.position.y)
		if (e.has_method("is_rift_held") and e.is_rift_held()) or (e.has_method("is_legion_grabbed") and e.is_legion_grabbed()):
			contact = false
		if is_support_summon_protected():
			contact = false
		if contact and hurt <= 0.0 and respawn_guard <= 0.0:
			if is_comet() and is_comet_beast_active():
				continue
			if is_mags() and is_mags_bonk_rain_active() and mags_bonk_rain.rain.lift() > 8.0:
				continue
			if is_kyubi() and kyubi_sprite.guard_rear(side):
				var bounds := wave_bounds()
				var pushed_x: float = e.position.x + side * 22.0
				if e.get_meta("entered"):
					pushed_x = clampf(pushed_x, bounds.x, bounds.y)
				e.position.x = pushed_x
				e.stagger(0.38, true)
				kyubi_sprite.sync_beasts()
				continue
			var enemy_dmg: int = damage.enemy + (int(e.damage_bonus) if "damage_bonus" in e else 0)
			if e.has_method("contact_bonus"):
				enemy_dmg += int(e.contact_bonus())
			hp -= 0 if god_mode else enemy_dmg
			hurt = 0.88
			break_player_combo()
			if hp <= 0:
				defeat(e.position.x)
				refresh()
				refresh_bonk_rain_homing()
				return
			# Hit reaction: light hits recoil, heavy ones knock the hero down.
			# (Bosses play their own reactions through boss_hit_player.)
			var react := "" if (e.has_method("is_boss_body") or not ENEMY_HIT_REACTIONS) else enemy_hit_reaction(e)
			# Snap's flash dazes, Feedback's cable and the Collector's hook pull
			# (drawn hero strips), in place of the plain recoil.
			if react != "" and is_instance_valid(hero_react) and not bool(hero_react.TIMELINES[react]["down"]):
				var move_contact := str(e.get("last_contact"))
				if move_contact == "flash" and hero_react.has_clip(&"dazed"):
					react = "dazed"
				elif (move_contact == "cable" or move_contact == "hook") and hero_react.has_clip(&"pulled"):
					react = "pulled"
			var knockdown: bool = react != "" and bool(hero_react.TIMELINES[react]["down"])
			if knockdown and is_instance_valid(hero_react) and hero_react.play_hit(react, e.position.x):
				var dur := 0.0
				for tile in hero_react.TIMELINES[react]["tiles"]:
					dur += float(tile[1])
				hurt = dur + hero_react.DOWN_HOLD + 0.35 + 0.5   # can't be hit again while down
				sour_t = 0.0
				fx_hero_hit(true)
				camera_shake_time = maxf(camera_shake_time, 0.14)
				camera_shake_amp = maxf(camera_shake_amp, 5.0)
				continue
			var push_dist: float = float(e.last_hit_push) if "last_hit_push" in e else 0.0
			if push_dist > 0.0:
				var push_dir := -1.0 if side >= 0 else 1.0
				var bounds := wave_bounds()
				feet.x = clampf(feet.x + push_dir * push_dist, bounds.x, bounds.y)
				actor.position = feet.round()
			# Light hits recoil from where the enemy's push left the hero.
			if react != "" and is_instance_valid(hero_react):
				hero_react.play_hit(react, e.position.x)
			fx_hero_hit(false)
			if str(e.get("last_contact")) == "snapper" and e.has_method("start_latch"):
				start_ankle_latch(e)
			if react == "sour" or str(e.get("last_contact")) == "acid":
				start_sour()
			if str(e.get("last_contact")) == "cream" and is_instance_valid(level2_street):
				level2_street.blind(feet)
			match str(e.get("last_contact")):
				"flash":
					stun_t = FLASH_STUN
					if is_instance_valid(level2_street):
						level2_street.flash()
				"cable":
					cable_t = CABLE_TIME
					cable_to = e.position.x + 52.0 * float(e.get("r_dir"))
				"hook":
					cable_t = 0.39
					cable_to = e.position.x + 69.0 * float(e.get("r_dir"))
			var hit_shake: float = float(e.last_hit_shake) if "last_hit_shake" in e else 0.0
			if hit_shake > 0.0:
				camera_shake_time = maxf(camera_shake_time, hit_shake)
				camera_shake_amp = 6.0
			if hp <= 0:
				defeat()
				refresh()
				refresh_bonk_rain_homing()
				return
	if god_mode:
		hp = MAX_HP
	if camera_shake_time > 0.0:
		camera_shake_time = maxf(0.0, camera_shake_time - dt)
		var decay := clampf(camera_shake_time / 0.14, 0.0, 1.0)
		var phase := camera_shake_time * 95.0
		$Camera.offset = Vector2(sin(phase) * camera_shake_amp * decay, cos(phase * 1.37) * camera_shake_amp * 0.55 * decay)
	else:
		$Camera.offset = Vector2.ZERO
	refresh_bonk_rain_homing()
	pin_null_rift_holds()
	step_idle_anim(dt, attack, special_press)
	step_respawn_guard(dt)   # last, so the blink wins over the hit tint

# --- LAST CALL low-health warning (Mark approved, 2026-12-28) ---------------
# At 2 HP or less a small neon LAST CALL sign lights by the health bar (one
# short shake as it comes on), the hero idles worn out (idle_anim_fx), and at
# 1 HP the sign pulses slowly with a quiet heartbeat. Reduced-flash mode holds
# the sign steady with no flicker, shake or pulse. Nothing changes gameplay.
const LAST_CALL_HP := 2
const HEARTBEAT_EVERY := 0.95
static var reduced_flash := false
var last_call_t := -1.0          # seconds since health dropped into LAST CALL; -1 = not low
var _heartbeat_t := 0.0


func is_last_call() -> bool:
	return hp > 0 and hp <= LAST_CALL_HP


func step_last_call(dt: float) -> void:
	if is_last_call():
		last_call_t = 0.0 if last_call_t < 0.0 else last_call_t + dt
	else:
		last_call_t = -1.0
	if idle_anim != null:
		idle_anim.low_health = is_last_call()
	if hp == 1:
		_heartbeat_t -= dt
		if _heartbeat_t <= 0.0:
			play_sfx("heartbeat")
			_heartbeat_t = HEARTBEAT_EVERY
	else:
		_heartbeat_t = 0.0


# Sign frame (0 off, 1-2 lighting, 3 lit, 4 dim) for the HUD.
func flash_reduced() -> bool:
	GameStateRef.ensure_settings()
	return reduced_flash or GameStateRef.reduced_flash


func last_call_frame() -> int:
	if last_call_t < 0.0:
		return 0
	if flash_reduced():
		return 3
	if last_call_t < 0.11:
		return 1
	if last_call_t < 0.24:
		return 2
	if hp == 1:
		return 3 if fmod(last_call_t - 0.24, 1.5) < 0.75 else 4
	return 3


# Short shake of the health bar as LAST CALL comes on (x offset, HUD pixels).
func last_call_shake() -> float:
	if flash_reduced() or last_call_t < 0.0 or last_call_t >= 0.3:
		return 0.0
	return roundf(sin(last_call_t * 70.0) * 2.0 * (1.0 - last_call_t / 0.3))


func step_idle_anim(dt: float, attack: bool = false, special_press: bool = false) -> void:
	step_last_call(dt)
	if idle_anim == null:
		return
	var can_idle := (
		step.length() <= 0.001
		and not attack
		and not special_press
		and not player_attacking()
		and not is_support_tossing()
		and not is_reaper_combat_locked()
		and hurt <= 0.0
		and special_wind <= 0.0
		and not is_comet_beast_active()
		and not is_mags_bonk_rain_active()
		and not is_bowman_holy_light_active()
		and not is_eva_null_rift_active()
		and not is_kyubi_legion_active()
	)
	idle_anim.step(dt, character_id, hero.flip_h, can_idle)

# After enemies have moved this frame, refresh un-landed BONK Rain marks so the
# ground rings and falling asteroids drawn this frame sit on their targets.
func refresh_bonk_rain_homing() -> void:
	if mags_bonk_rain != null and mags_bonk_rain.is_active():
		mags_bonk_rain.update_homing(enemies)
		mags_bonk_rain._queue_redraw_all()
	for slot in coop_bonk_rains:
		var ctrl = coop_bonk_rains[slot]
		if is_instance_valid(ctrl) and ctrl.is_active():
			ctrl.update_homing(enemies)
			ctrl._queue_redraw_all()

func player_facing() -> int:
	return -1 if hero.flip_h else 1

# Enter2Credits is mid yo-yo swing or mid BONK.
func player_attacking() -> bool:
	if is_mags():
		return mags_sprite.is_attacking() or is_mags_bonk_rain_active()
	if is_comet():
		return comet_beast.is_attacking() if is_comet_beast_active() else comet_sprite.is_attacking()
	if is_bowman():
		return bowman_sprite.is_attacking() or is_bowman_holy_light_active()
	if is_eva():
		return eva_sprite.is_attacking() or is_eva_null_rift_active()
	if is_kyubi():
		return kyubi_sprite.is_attacking() or is_kyubi_legion_active()
	return silver.frame >= 0 or special_wind > 0.0

# Mid ordinary combo (not a special): what a reverse double tap may cancel.
func player_combo_attacking() -> bool:
	if is_mags():
		return mags_sprite.is_attacking() and not is_mags_bonk_rain_active()
	if is_comet():
		return not is_comet_beast_active() and comet_sprite.is_attacking()
	if is_bowman():
		return bowman_sprite.is_attacking() and not is_bowman_holy_light_active()
	if is_eva():
		return eva_sprite.is_attacking() and not is_eva_null_rift_active()
	if is_kyubi():
		return kyubi_sprite.is_attacking() and not is_kyubi_legion_active()
	return silver.frame >= 0 and special_wind <= 0.0


func _special_in_play() -> bool:
	if is_mags():
		return is_mags_bonk_rain_active()
	if is_comet():
		return is_comet_beast_active()
	if is_bowman():
		return is_bowman_holy_light_active()
	if is_eva():
		return is_eva_null_rift_active()
	if is_kyubi():
		return is_kyubi_legion_active()
	return special_wind > 0.0


# Free to dash or turn: not hurt, held, launched, stunned, sliding or casting.
func _dash_allowed() -> bool:
	if game_over or bonus_active() or soul_returning() or _special_in_play():
		return false
	if player_launch_time > 0.0 or is_support_tossing() or hit_flinch > 0.0:
		return false
	if stun_t > 0.0 or cable_t > 0.0 or slip_t > 0.0 or skid_t > 0.0 or latch_active():
		return false
	if is_instance_valid(hero_react) and hero_react.active() and str(hero_react.mode) != "move":
		return false
	return true


func _set_player_facing(face: int) -> void:
	hero.flip_h = face < 0
	if not is_mags_bonk_rain_active():
		mags_sprite.flip_h = hero.flip_h
	comet_sprite.flip_h = hero.flip_h
	comet_beast.set_facing(hero.flip_h)
	if not is_bowman_holy_light_active():
		bowman_sprite.flip_h = hero.flip_h
	if not is_eva_null_rift_active():
		eva_sprite.flip_h = hero.flip_h
	if not is_kyubi_legion_active():
		kyubi_sprite.flip_h = hero.flip_h


# Reverse double tap mid combo: drop the combo, turn round, back to the guard.
func combo_turn(face: int) -> void:
	silver.cancel()
	mags_sprite.cancel_combo()
	comet_sprite.cancel_combo()
	bowman_sprite.cancel_combo()
	eva_sprite.cancel_combo()
	kyubi_sprite.cancel_combo()
	if idle_anim != null:
		idle_anim.cancel()
	yo_taps = 0
	_attack_needs_release = true      # a held attack button waits for a fresh press
	_set_player_facing(face)


func stop_dash() -> void:
	dash.cancel()
	if is_instance_valid(hero_react):
		hero_react.end_move()


# Reads double taps, runs the dash / dash attack, and returns this frame's dash
# travel (zero when not dashing). Called with the frame's (possibly locked) input.
func _step_dash_input(dt: float, move: Vector2, attack_tapped: bool) -> Vector2:
	if dash.active() and not _dash_allowed():
		stop_dash()
	var tap: Vector2i = dash.read_taps(move, dt)
	if tap != Vector2i.ZERO and _dash_allowed():
		if player_combo_attacking():
			if tap.x != 0 and tap.x != player_facing():
				combo_turn(tap.x)
		elif not dash.active() and dash.start(tap, current_move_speed()):
			if tap.x != 0:
				_set_player_facing(tap.x)
	if not dash.active():
		return Vector2.ZERO
	var has_strip: bool = is_instance_valid(hero_react) and hero_react.has_clip(&"dash")
	if dash.dashing and attack_tapped:
		_attack_needs_release = true
		if is_instance_valid(hero_react) and hero_react.has_clip(&"dash_attack"):
			dash.start_attack()
		else:
			# No dash-attack art yet: the dash stops and the combo starts from here.
			stop_dash()
			_attack_needs_release = false
			return Vector2.ZERO
	var travel: Vector2 = dash.step(dt)
	if dash.take_hit():
		dash_attack_hit()
	if has_strip:
		if dash.dashing:
			hero_react.show_move(&"dash", dash.dash_frame(), hero.flip_h)
		elif dash.attacking:
			hero_react.show_move(&"dash_attack", dash.attack_frame(), hero.flip_h)
		else:
			hero_react.end_move()
	if travel == Vector2.ZERO and not dash.active():
		return Vector2.ZERO
	return travel if travel != Vector2.ZERO else Vector2(0.0001 * player_facing(), 0.0)


# The dash attack's strike: Kane's F2 yo-yo, as far as the disc reaches in the art.
# Same hit as the combo finisher (damage, push, stagger, breaks armor); no i-frames.
func dash_attack_hit() -> void:
	_hero_strike += 1
	var facing := player_facing()
	var vs := float(IdleAnimFx.CHARACTER_VISUAL_SCALES.get(str(character_id), 1.0))
	var reach: float = HeroDash.ATTACK_REACH * vs * depth_scale(feet.y)
	var wall: float = STREET_MIN_X if facing < 0 else street_max_x()
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	for e in enemies.duplicate():
		if "reaction" in e and e.reaction != null and not e.reaction.can_accept_standing_hit():
			continue
		if not hero_reaches(feet, facing, reach, DEPTH[2], e, enemy_body_half(e)):
			continue
		if hit_enemy(e, damage.yoyo):
			continue
		var kb_mult: float = float(e.knockback_mult) if "knockback_mult" in e else 1.0
		var space := maxf(0.0, (wall - e.position.x) * facing)
		e.position.x += facing * minf(PUSH[2] * kb_mult, space)
		e.stagger(STAGGER[2], true)
	_hero_strike -= 1


# While the player attacks, ALL thugs aggressively circle behind and pack right into punch range
# so multiple enemies can attack simultaneously instead of waiting in a back line.
const FLANK_BACK := 42.0
const FLANK_SPREAD := 6.0
const FLANK_LANE := 62.0

func flank_spot(e: Thug) -> Vector2:
	var facing := player_facing()
	var bounds := wave_bounds()
	# Tightly pack behind the player inside punching distance with slight lane spread.
	var mates: Array = []
	for other in enemies:
		if other.get_meta("entered"):
			mates.append(other)
	mates.sort_custom(func(a, b): return a.position.x < b.position.x if a.position.x != b.position.x else a.get_index() < b.get_index())
	var rank := maxi(0, mates.find(e))
	var back_x := feet.x - facing * (FLANK_BACK + FLANK_SPREAD * mini(rank, 2))
	# Keep the spot inside the wave when the player hugs a wall.
	if back_x < bounds.x + 8.0 or back_x > bounds.y - 8.0:
		back_x = feet.x + facing * (FLANK_BACK + FLANK_SPREAD * mini(rank, 2))
	back_x = clampf(back_x, bounds.x, bounds.y)
	var rel := (e.position.x - feet.x) * facing
	var lane_gap := e.position.y - feet.y
	if rel < -12.0:
		# Behind: line up inside DEPTH_TOLERANCE (18 px) and punch immediately!
		e.set_meta("flank_side", 0)
		var y_jitter := 0.0 if rank == 0 else (7.0 if rank % 2 == 1 else -7.0)
		return Vector2(back_x, clampf(feet.y + y_jitter, STREET_TOP_Y, STREET_BOTTOM_Y))
	var side: int = e.get_meta("flank_side")
	if side == 0:
		side = 1 if lane_gap >= 0.0 else -1
	# Pick the other way around if this side runs off the street edge.
	if feet.y + side * FLANK_LANE > STREET_BOTTOM_Y or feet.y + side * FLANK_LANE < STREET_TOP_Y:
		side = -side
	e.set_meta("flank_side", side)
	var pass_y := clampf(feet.y + side * FLANK_LANE, STREET_TOP_Y, STREET_BOTTOM_Y)
	# Arc diagonally toward the passing line behind the player instead of
	# stepping straight out, so the thug keeps moving around while in front.
	return Vector2(back_x, pass_y)

# Once combat is underway (or for Speed/Heavy thugs), EVERY enemy rushes straight into
# punching range on both sides so multiple enemies attack simultaneously.
func approach_spot(e: Thug, side: int) -> Vector2:
	var rank := 0
	var opposite_count := 0
	for other in enemies:
		if other == e:
			continue
		if (other.position.x < feet.x) != (side < 0):
			opposite_count += 1
			continue
		var ahead := (e.position.x - other.position.x) * side
		if ahead > 0.0 or (ahead == 0.0 and other.get_index() < e.get_index()):
			rank += 1
	var y_spread := 0.0 if rank == 0 else (7.0 if rank % 2 == 1 else -7.0)
	if "archetype_id" in e and e.archetype_id == "heavy":
		# Heavy Thug marches straight into haymaker range immediately
		return Vector2(feet.x + side * 54.0, clampf(feet.y + y_spread, STREET_TOP_Y, STREET_BOTTOM_Y))
	if "archetype_id" in e and e.archetype_id == "speed":
		# Speed Thug sprints straight into close boxer jab range immediately
		return Vector2(feet.x + side * 44.0, clampf(feet.y + y_spread, STREET_TOP_Y, STREET_BOTTOM_Y))
	# If nobody is attacking the player's opposite side, wrap around to sandwich & attack!
	if rank == 1 and opposite_count == 0 and e.get_meta("entered", false):
		var bounds := wave_bounds()
		var wrap_x := clampf(feet.x - side * 48.0, bounds.x, bounds.y)
		if absf(wrap_x - feet.x) >= 34.0:
			var pass_dir := 1.0 if (e.position.y >= feet.y) else -1.0
			var wrap_y := feet.y if absf(e.position.x - wrap_x) < 36.0 else clampf(feet.y + pass_dir * 44.0, STREET_TOP_Y, STREET_BOTTOM_Y)
			return Vector2(wrap_x, wrap_y)
	# In active combat, Standard Thugs ALSO rush straight into punching range together (no waiting!)
	if player_engaged:
		var close_x := 46.0 + 5.0 * mini(rank, 2)
		return Vector2(feet.x + side * close_x, clampf(feet.y + y_spread, STREET_TOP_Y, STREET_BOTTOM_Y))
	var y := feet.y
	if rank > 0:
		y += 30.0 if rank % 2 == 1 else -30.0
	return Vector2(feet.x + side * (54 + 52 * rank), clampf(y, STREET_TOP_Y, STREET_BOTTOM_Y))


# ===================================================================
# Zone 3 — MENOGA boss fight, gate and Level 1 ending
# ===================================================================

func spawn_menoga() -> void:
	var cam: float = waves[wave_index].camera
	var m: Sprite2D = MenogaScript.new()
	var players := maxi(1, get_tree().get_nodes_in_group(&"players").size())
	m.setup(self, players)
	var life: int = int(m.get_meta("base_life")) + enemy_hp_bonus
	m.set_meta("life", life)
	m.set_meta("max_life", life)
	m.set_meta("max_hp", life)
	m.set_meta("lane", 1)
	m.set_meta("entry", "right")
	m.set_meta("entered", true)
	m.set_meta("flank_side", 0)
	m.position = Vector2(cam + 960.0 + 90.0, lane_y(0.0, 1))
	m.add_to_group(&"enemies")
	$Actors.add_child(m)
	enemies.append(m)
	apply_depth_scale(m, m.position.y)
	menoga = m
	# Two thugs left over from the last wave, about to run for it.
	var extras: Array = []
	for i in 2:
		var x := Thug.new()
		x.position = Vector2(cam + 600.0 + 100.0 * i, lane_y(0.0, 0 if i == 0 else 2))
		x.flip_h = false
		$Actors.add_child(x)
		apply_depth_scale(x, x.position.y)
		extras.append(x)
	m.start_intro(extras)


func boss_intro_active() -> bool:
	return current_zone == 3 and is_instance_valid(menoga) and menoga.intro_active()


func boss_intro_card_alpha() -> float:
	return menoga.intro_card_alpha() if boss_intro_active() else 0.0


# Called every frame in Zone 3 before input is used. Returns true while the
# story (intro, being carried, walking into the gate, results) owns the controls.
func step_zone3_story(dt: float, attack_pressed: bool) -> bool:
	if current_level >= 2:
		return _step_level2_exit(dt, attack_pressed)
	if is_instance_valid(zone3_street):
		zone3_street.step_fx(dt)
	if boss_intro_active():
		if menoga_intro_seen and attack_pressed:
			menoga.skip_intro()
		return true
	if is_instance_valid(menoga) and not menoga.is_dead and menoga.state != "intro":
		menoga_intro_seen = true
	if boss_holding:
		return true
	match gate_state:
		"opening":
			gate_t += dt
			zone3_street.set_open(gate_t / GATE_OPEN_TIME)
			if fmod(gate_t, 0.5) < dt:
				boss_shake(0.2, 3.0)
			if gate_t >= GATE_OPEN_TIME:
				gate_state = "open"
				gate_t = 0.0
		"open":
			if absf(feet.x - zone3_street.GATE_X) <= GATE_ENTER_HALF_W and feet.y <= STREET_TOP_Y + 22.0:
				if BONUS_ROUND and bonus_result == "":
					start_bonus_round()     # at the doors, before going in
				else:
					gate_state = "entering"
					gate_t = 0.0
		"entering":
			gate_t += dt
			feet = feet.move_toward(Vector2(zone3_street.GATE_X, STREET_TOP_Y), 120.0 * dt)
			actor.modulate.a = clampf(1.0 - (gate_t - 0.4) / 0.9, 0.0, 1.0)
			if gate_t >= 1.5:
				_finish_level()
			return true
		"bonus":
			if is_instance_valid(bonus):
				if bonus is BeatBonus:
					bonus.step(dt, yo_taps, bonk_tapped)   # ATK and SP are separate here
				else:
					bonus.step(dt, yo_taps + (1 if bonk_tapped else 0))
				if bonus.finished():
					_end_bonus_round()
			else:
				gate_state = "entering"
				gate_t = 0.0
			return true
		"complete":
			return _step_results(dt, attack_pressed)
	return false


func _step_results(dt: float, attack_pressed: bool) -> bool:
	gate_t += dt
	if gate_t > 1.0 and attack_pressed:
		if has_next_level():
			start_level(current_level + 1)
		else:
			current_level = 1
			continues_left = START_CONTINUES   # a new run
			load_zone(1)
	return true


func has_next_level() -> bool:
	return current_level < LAST_LEVEL


# Level 2 has no gate: after Zone 3's last wave the hero walks into the
# freight lift (same spot as Level 1's doors) and the results follow.
func _step_level2_exit(dt: float, attack_pressed: bool) -> bool:
	match gate_state:
		"open":
			var reached_exit: bool = feet.x >= COAST_EXIT_X if current_level in [3, 5, 7, 8] else (absf(feet.x - LEVEL_EXIT_X) <= GATE_ENTER_HALF_W and feet.y <= STREET_TOP_Y + 22.0)
			if current_zone == 3 and reached_exit:
				gate_state = "entering"
				gate_t = 0.0
		"entering":
			gate_t += dt
			var exit_to := Vector2(COAST_EXIT_X + 160.0, feet.y) if current_level in [3, 5, 7, 8] else Vector2(LEVEL_EXIT_X, STREET_TOP_Y)
			feet = feet.move_toward(exit_to, 120.0 * dt)
			actor.modulate.a = clampf(1.0 - (gate_t - 0.4) / 0.9, 0.0, 1.0)
			if gate_t >= 1.5:
				_finish_level()
			return true
		"complete":
			return _step_results(dt, attack_pressed)
	return false


func exit_prompt_text() -> String:
	match current_level:
		8: return "LET HIM SLEEP  >"
		7: return "SIGN OFF  >"
		6: return "INTO THE RIFT  ^"
		5: return "OFF THE GRIDDLE  >"
		4: return "THE GILDED DOORS  ^"
		3: return "TO THE WHIRLPOOL  >"
		2: return "TAKE THE LIFT  v"
	return "ENTER THE CLUB  ^"


func exit_x() -> float:
	return COAST_EXIT_X if current_level in [3, 5, 7, 8] else LEVEL_EXIT_X


func level_tagline() -> String:
	match current_level:
		8: return "Fox U is fed. The last batch is done."
		7: return "Transmission ended"
		6: return "Out of the Open Inferno"
		5: return "Butter believe it!"
		4: return "When life gives you lemons..."
		3: return "The Crimson Coast is clear"
		2: return "Going down: the lift to the basement"
	return "You made it inside Club Tartarus"


# --- Bonus round (bonus/balloon_bonus.gd) -----------------------------------
# At the club doors once each level's boss has fallen, before the hero goes
# in: a balloon pump race against that level's mini-boss and boss. Winning gives one extra life (it carries into the next level; a
# new run from the results screen starts at START_LIVES as always).
const BalloonBonus := preload("res://bonus/balloon_bonus.gd")
const BeatBonus := preload("res://bonus/beat_bonus.gd")   # Level 2: Drop the Beat
const BONUS_LIFE_CAP := 9
var bonus: Node2D = null
var bonus_layer: CanvasLayer = null
var bonus_result := ""          # "", "won", "lost"
var current_level := 1


func start_bonus_round() -> void:
	gate_state = "bonus"
	gate_t = 0.0
	bonus_result = ""
	bonus_layer = CanvasLayer.new()
	bonus_layer.layer = 50          # above the HUD, below the touch controls
	add_child(bonus_layer)
	if BeatBonus.ready_for_level(current_level):
		bonus = BeatBonus.new()
		bonus_layer.add_child(bonus)
		bonus.setup(character_id, BeatBonus.level_lineup(current_level))
	else:
		bonus = BalloonBonus.new()
		bonus_layer.add_child(bonus)
		bonus.setup(character_id, BalloonBonus.level_lineup(current_level))
	yo_taps = 0
	bonk_tapped = false


func bonus_active() -> bool:
	return gate_state == "bonus" and is_instance_valid(bonus)


func _end_bonus_round() -> void:
	var won: bool = bonus.player_won()
	bonus_result = "won" if won else "lost"
	if won:
		lives = mini(lives + 1, BONUS_LIFE_CAP)
	if is_instance_valid(bonus_layer):
		bonus_layer.queue_free()
	bonus = null
	bonus_layer = null
	# Then through the doors to the results.
	gate_state = "entering"
	gate_t = 0.0
	refresh()


# Test helper: end the bonus round at once.
func finish_bonus(hero_wins: bool) -> void:
	if bonus_active():
		bonus.force_result(hero_wins)
		_end_bonus_round()


func _finish_level() -> void:
	gate_state = "complete"
	gate_t = 0.0
	level_completed.emit()


func gate_prompt_visible() -> bool:
	return current_zone == 3 and gate_state == "open"


func on_boss_defeated(_boss: Sprite2D) -> void:
	boss_holding = false
	boss_hold_lift = 0.0
	actor.rotation = 0.0
	boss_shake(0.5, 8.0)
	# The rest of her crew runs for it.
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		enemies.erase(e)
		if e.is_in_group(&"enemies"):
			e.remove_from_group(&"enemies")
		boss_fleeing.append(e)
	if current_zone == 3:
		gate_state = "opening"
		gate_t = -1.2   # a beat after she hits the floor


func _step_boss_fleeing(dt: float) -> void:
	for f in boss_fleeing.duplicate():
		if not is_instance_valid(f):
			boss_fleeing.erase(f)
			continue
		var away := 1.0 if f.position.x >= feet.x else -1.0
		f.flip_h = away > 0.0
		f.walk_speed = 200.0
		f.walk_to(Vector2(f.position.x + away * 300.0, f.position.y), dt)
		apply_depth_scale(f, f.position.y)
		var cam_left: float = $Camera.position.x - 480.0
		if f.position.x < cam_left - 120.0 or f.position.x > cam_left + 1080.0:
			boss_fleeing.erase(f)
			f.queue_free()


func boss_player_hittable() -> bool:
	if hurt > 0.0 or respawn_guard > 0.0 or boss_holding or player_launch_time > 0.0:
		return false
	if is_instance_valid(hero_react) and hero_react.carried_or_flying():
		return false
	if is_support_summon_protected():
		return false
	if is_comet() and is_comet_beast_active():
		return false
	if is_mags() and is_mags_bonk_rain_active() and mags_bonk_rain.rain.lift() > 8.0:
		return false
	return gate_state == "closed"


# An enemy hit knocks the hero out of their combo: the chain resets and they
# can't swing again for a short flinch.
const HIT_FLINCH := 0.28
var hit_flinch := 0.0
var _attack_needs_release := false
# Respawn shield: after losing a life the hero blinks and can't be hurt for a moment.
const RESPAWN_GUARD := 2.5
var respawn_guard := 0.0
var _respawn_blinking := false
# Which reaction a normal enemy's hit plays on the hero (hero_reactor clips).
# Light: jab / cross recoil. Heavy: knockdown with a get-up.
func enemy_hit_reaction(e) -> String:
	var hit: String = str(e.get("last_contact")) if "last_contact" in e else "punch"
	match hit:
		"knife":
			return "cross"
		"fire":
			return "earthbreaker"
		"blocker", "acrobat":
			return "hammer"
		"kick":
			if KICKS_KNOCK_DOWN:
				return "hammer"
		"charger":
			return "backhand"
		# Level 3 crabs
		"snapper", "nut":
			return "jab"
		"creeper":
			return "cross"
		"shell", "fiddler":
			return "hammer"
		"slam", "ghost":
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
			return "sour"
		# Level 5 dairy
		"tackle":
			return "backhand"
		"toast_hit", "cream", "dive":
			return "jab"
		"knife":
			return "cross"
		"charge", "ram":
			return "bull_rush"
		# Level 7 TMN
		"flash", "cable", "hop", "hook", "choc", "choc_slam":
			return "jab"
		"uppercut":
			return "cross"
		"bash":
			return "backhand"
		"gallop":
			return "bull_rush"
		"static":
			return "backhand"
		"slate":
			return "cross"
		"churn":
			return "hammer"
	if str(e.get("archetype_id")) == "heavy":
		return "backhand"
	_light_hit_flip = not _light_hit_flip
	return "jab" if _light_hit_flip else "cross"


var _light_hit_flip := false


func break_player_combo() -> void:
	stop_dash()
	silver.cancel()
	mags_sprite.cancel_combo()
	comet_sprite.cancel_combo()
	bowman_sprite.cancel_combo()
	eva_sprite.cancel_combo()
	kyubi_sprite.cancel_combo()
	if idle_anim != null:
		idle_anim.cancel()
	yo_taps = 0
	hit_flinch = HIT_FLINCH


func _cancel_player_actions() -> void:
	stop_dash()
	if is_support_tossing():
		cancel_support_toss()
		refresh_support_hud()
	silver.cancel()
	mags_sprite.cancel_combo()
	comet_sprite.cancel_combo()
	bowman_sprite.cancel_combo()
	eva_sprite.cancel_combo()
	kyubi_sprite.cancel_combo()
	if idle_anim != null:
		idle_anim.cancel()


# One confirmed hit from Menoga. kind = the hero reaction: jab, cross, hammer,
# backhand, bull_rush or earthbreaker. Jab and cross leave the hero hittable
# again quickly so the combo can chain; knockdowns keep wake-up protection.
func boss_hit_player(dmg: int, from_x: float, kind: Variant) -> bool:
	if not boss_player_hittable():
		return false
	fx_hero_hit(true)
	var k := str(kind) if kind is String else ("hammer" if bool(kind) else "jab")
	hp -= 0 if god_mode else maxi(1, dmg)
	_cancel_player_actions()
	hit_flinch = HIT_FLINCH
	camera_shake_time = maxf(camera_shake_time, 0.14)
	camera_shake_amp = maxf(camera_shake_amp, 5.0)
	if hp <= 0:
		hurt = 0.88
		defeat(from_x)
		refresh()
		return true
	var reacted: bool = is_instance_valid(hero_react) and hero_react.play_hit(k, from_x)
	var knockdown := k not in ["jab", "cross"]
	if reacted:
		var tl: Dictionary = hero_react.TIMELINES[k]
		var dur := 0.0
		for e in tl["tiles"]:
			dur += float(e[1])
		hurt = (dur + hero_react.DOWN_HOLD + 0.35 + 0.5) if knockdown else 0.15
	else:
		hurt = 0.88
		if knockdown:
			player_launch_dir = -1.0 if feet.x < from_x else 1.0
			player_launch_time = PLAYER_LAUNCH_DURATION
			_apply_player_launch_visual()
	return true


func boss_try_grab(boss: Sprite2D) -> bool:
	if not boss_player_hittable():
		return false
	boss_holding = true
	_cancel_player_actions()
	if is_instance_valid(hero_react):
		hero_react.begin_hold(boss)
	return true


# Orc Toss playback frames 1..7: follow her hands.
func boss_hold_frame(boss: Sprite2D, playback_frame: int, attach: Vector2) -> void:
	if not boss_holding:
		return
	hurt = maxf(hurt, 0.2)
	if is_instance_valid(hero_react) and hero_react.mode == "held":
		hero_react.hold_step(playback_frame)
	else:
		boss_hold_player(boss.position, attach, boss.facing())


# attach = held torso centre relative to her feet (already mirrored for facing).
func boss_hold_player(boss_pos: Vector2, attach: Vector2, boss_facing: int) -> void:
	if not boss_holding:
		return
	feet = Vector2(boss_pos.x + attach.x, boss_pos.y)
	boss_hold_lift = maxf(0.0, -attach.y - 28.0) * depth_scale(boss_pos.y)
	actor.rotation = (PI * 0.5) * float(-boss_facing) if attach.y < -90.0 else 0.0
	hurt = maxf(hurt, 0.2)
	refresh()


func boss_release_player() -> void:
	boss_holding = false
	boss_hold_lift = 0.0
	actor.rotation = 0.0
	hurt = maxf(hurt, 0.5)
	if is_instance_valid(hero_react):
		hero_react.cancel_hold()


var _toss_sweep_from := Vector2.INF
var _toss_swept: Array = []
var _toss_dir := 1


func boss_throw_player(boss_facing: int, dmg: int) -> void:
	if is_instance_valid(hero_react) and hero_react.mode == "held":
		boss_holding = false
		_toss_dmg = dmg
		_toss_dir = boss_facing
		_toss_swept.clear()
		hurt = 2.4
		hero_react.begin_throw()
		return
	boss_release_player()
	hp -= 0 if god_mode else maxi(1, dmg)
	hurt = 0.88
	camera_shake_time = maxf(camera_shake_time, 0.2)
	camera_shake_amp = maxf(camera_shake_amp, 7.0)
	if hp <= 0:
		defeat()
		refresh()
		return
	player_launch_dir = float(boss_facing)
	player_launch_time = PLAYER_LAUNCH_DURATION
	_toss_dir = boss_facing
	_toss_sweep_from = feet
	_toss_swept.clear()
	_apply_player_launch_visual()


# While the thrown hero flies, knock down every thug the body passes (once each).
func step_toss_sweep() -> void:
	if player_launch_time <= 0.0 or _toss_sweep_from == Vector2.INF:
		_toss_sweep_from = Vector2.INF
		return
	if not is_instance_valid(menoga):
		return
	for e in enemies.duplicate():
		if not is_instance_valid(e) or e == menoga or _toss_swept.has(e):
			continue
		if menoga.rules.toss_sweeps(_toss_sweep_from, feet, e.position):
			_toss_swept.append(e)
			apply_reaction_strike(e, "knockdown", _toss_dir, 1, {"attack_id": next_attack_id("orc_toss")})
	_toss_sweep_from = feet


func boss_add_count() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and e != menoga:
			n += 1
	return n


func boss_summon_adds(count: int) -> void:
	for i in count:
		var from_left := i % 2 == 0
		var x := offscreen_x(from_left, 0)
		var lane := 0 if i % 2 == 0 else 2
		spawn_thug(Vector2(x, lane_y(x, lane)), lane, 2, false, "left" if from_left else "right", "speed")


func boss_shake(t: float, amp: float) -> void:
	camera_shake_time = maxf(camera_shake_time, t)
	camera_shake_amp = maxf(camera_shake_amp, amp)


func boss_roar_push(origin: Vector2) -> void:
	# The roar shoves a close player back a step (no damage).
	if absf(feet.x - origin.x) < 120.0 and absf(feet.y - origin.y) < 40.0 and not boss_holding:
		var bounds := wave_bounds()
		feet.x = clampf(feet.x + signf(feet.x - origin.x + 0.01) * 46.0, bounds.x, bounds.y)


func boss_dust(_at: Vector2, _dir: int) -> void:
	pass


func boss_crash_fx(_at: Vector2, _dir: int) -> void:
	pass


# Thrown hero's ground path this frame: knock down each thug it crosses, once.
func boss_toss_swept(prev: Vector2, cur: Vector2) -> void:
	if not is_instance_valid(menoga):
		return
	for e in enemies.duplicate():
		if not is_instance_valid(e) or e == menoga or _toss_swept.has(e):
			continue
		if menoga.rules.toss_sweeps(prev, cur, e.position):
			_toss_swept.append(e)
			apply_reaction_strike(e, "knockdown", _toss_dir, 1, {"attack_id": next_attack_id("orc_toss")})


# Floor contact after the throw: the shared player damage, once.
func boss_toss_landed() -> void:
	hp -= 0 if god_mode else maxi(1, _toss_dmg)
	_toss_dmg = 0
	camera_shake_time = maxf(camera_shake_time, 0.2)
	camera_shake_amp = maxf(camera_shake_amp, 7.0)
	hurt = maxf(hurt, hero_react.DOWN_HOLD + 0.35 + 0.5)
	if hp <= 0:
		defeat()
		refresh()


# ===================================================================
# Zone 2 mini-boss — AXEL GRAVES ("Breaker")
# ===================================================================

func spawn_breaker() -> void:
	var b: Sprite2D = BreakerScript.new()
	b.setup(self, maxi(1, get_tree().get_nodes_in_group(&"players").size()))
	var life: int = int(b.get_meta("base_life")) + enemy_hp_bonus
	b.set_meta("life", life)
	b.set_meta("max_life", life)
	b.set_meta("max_hp", life)
	b.set_meta("lane", 1)
	b.set_meta("entry", "right")
	b.set_meta("entered", true)
	b.set_meta("flank_side", 0)
	b.position = Vector2(waves[wave_index].max_x, lane_y(0.0, 1))
	b.add_to_group(&"enemies")
	$Actors.add_child(b)
	enemies.append(b)
	apply_depth_scale(b, b.position.y)
	breaker = b


# Nearest unbroken crate or barrel he can pick up.
func breaker_find_prop(from: Vector2, radius: float) -> Node2D:
	var best: Node2D = null
	var best_d := radius
	var bounds := wave_bounds()
	for p in zone2_props:
		if not is_instance_valid(p) or not p.intact or not (str(p.kind) in ["crate", "barrel"]):
			continue
		if p.position.x < bounds.x or p.position.x > bounds.y:
			continue
		var d: float = from.distance_to(p.position)
		if d < best_d:
			best_d = d
			best = p
	return best


# On lift the street prop disappears into his hands (no reward).
func breaker_lift_prop(p: Node2D) -> void:
	zone2_props.erase(p)
	if is_instance_valid(p):
		p.queue_free()


# A thrown prop hits the ground or a hero: break animation only, no loot.
func breaker_shatter(kind: String, at: Vector2) -> void:
	var p: Node2D = Zone2PropScript.new()
	p.setup(kind, at)
	$Actors.add_child(p)
	p.take_hit(at.x - 1.0)
	p.take_hit(at.x - 1.0)
	zone2_props.append(p)
	boss_shake(0.1, 4.0)


func breaker_drop_lucky_crate(at: Vector2) -> void:
	var bounds := wave_bounds()
	var spot := Vector2(clampf(at.x, bounds.x + 30.0, bounds.y - 30.0), clampf(at.y, STREET_TOP_Y + 6.0, STREET_BOTTOM_Y - 6.0))
	var p: Node2D = Zone2PropScript.new()
	p.setup("lucky_crate", spot)
	p.broken.connect(_on_zone2_prop_broken)
	$Actors.add_child(p)
	zone2_props.append(p)


func boss_grab_front(boss: Sprite2D) -> bool:
	if not boss_player_hittable():
		return false
	boss_holding = true
	_cancel_player_actions()
	if is_instance_valid(hero_react):
		hero_react.begin_front_hold(boss)
	return true


func boss_hold_front(boss: Sprite2D) -> void:
	if not boss_holding:
		return
	hurt = maxf(hurt, 0.2)
	var bounds := wave_bounds()
	feet = Vector2(clampf(boss.position.x + float(boss.facing()) * 46.0 * boss.scale.y, bounds.x, bounds.y), boss.position.y + 1.0)
	refresh()


func boss_release_front(dmg: int, from_x: float) -> void:
	boss_release_player()
	hurt = 0.0
	boss_hit_player(dmg, from_x, "hammer")


# ===================================================================
# Summons stand on the street: depth-sorted with the fighters
# ===================================================================
# Each support's summoned figure is moved under a small wrapper inside the
# y-sorted $Actors. The wrapper sits at the figure's feet, so the player and
# enemies walk in front of it (lower on screen) or behind it (higher). A second
# node cancels the wrapper's offset, so every kit keeps drawing in the same
# world coordinates it always used.
var _summon_depth: Array = []      # [{"wrap", "node", "foot": Callable}]


func _summon_entries() -> Array:
	var out: Array = []
	var center := func(n): return n.global_position
	if is_instance_valid(support) and "rose" in support:
		out.append([support.rose, center])
	for s in [cora, saber, jc, nachtnova, mango, bones, tulcavaryar]:
		if is_instance_valid(s) and s.skill is Node2D:
			out.append([s.skill, center])
	if is_instance_valid(sylas) and sylas.fx is Node2D:
		out.append([sylas.fx, center])
	if is_instance_valid(jes) and jes.skill is Node2D:
		var k = jes.skill
		out.append([k, func(_n): return k.actor.global_position if is_instance_valid(k.actor) else k.global_position])
	if is_instance_valid(shyver) and shyver.fx is Node2D:
		var k2 = shyver.fx
		out.append([k2, func(_n): return k2.actor.global_position if is_instance_valid(k2.actor) else k2.global_position])
	if is_instance_valid(ember_shade) and ember_shade.skill is Node2D:
		var k3 = ember_shade.skill
		out.append([k3, func(_n): return k3.to_global(k3.base)])
	if is_instance_valid(raelin) and raelin.stomp_fx != null and raelin.stomp_fx.body_node is Node2D:
		var f = raelin.stomp_fx
		out.append([f.body_node, func(_n): return f.get_stand_anchor()])
	if is_instance_valid(exa) and exa.mop_fx != null and exa.mop_fx.body_node is Node2D:
		var f2 = exa.mop_fx
		out.append([f2.body_node, func(_n): return f2.current_pos])
	if is_instance_valid(rayn) and rayn.storm_fx != null and rayn.storm_fx.actor_node is Node2D:
		var f3 = rayn.storm_fx
		out.append([f3.actor_node, func(_n): return f3.anchor])
	return out


func _put_summons_on_street() -> void:
	_summon_depth.clear()
	for e in _summon_entries():
		var node: Node2D = e[0]
		if not is_instance_valid(node):
			continue
		var wrap := Node2D.new()
		wrap.name = "SummonDepth"
		var cancel := Node2D.new()
		cancel.name = "Counter"
		wrap.add_child(cancel)
		$Actors.add_child(wrap)
		var g := node.global_position
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		cancel.add_child(node)
		node.global_position = g
		node.z_as_relative = true
		node.z_index = 0
		_summon_depth.append({"wrap": wrap, "cancel": cancel, "node": node, "foot": e[1]})


func step_summon_depth() -> void:
	for d in _summon_depth:
		var node: Node2D = d["node"]
		if not is_instance_valid(node):
			continue
		var foot_y: float = 0.0
		if node.is_visible_in_tree():
			var f: Vector2 = d["foot"].call(node)
			foot_y = f.y
		d["wrap"].position = Vector2(0.0, foot_y)
		d["cancel"].position = Vector2(0.0, -foot_y)


func summon_foot(index: int) -> float:
	return float(_summon_depth[index]["wrap"].position.y) if index < _summon_depth.size() else 0.0


# ===================================================================
# Fire damage: Dragon Burn reaction (Burn kit)
# ===================================================================
# Any fire hit on a regular enemy plays the burn: the enemy's own sprite is
# hidden, the burn sheets (fire, then body) play over 2 s while the reaction
# system knocks it down and slides it, then the enemy's own ground pose and
# get-up (or defeat) take over. Rosa's fire uses the green copies. Bosses and
# mini-bosses take the damage without the burn (no boss launch rules).
const BurnScript := preload("res://burn/burn.gd")
const BURN_TIME: float = BurnScript.DURATION   # 24 burn frames at BurnScript.FPS
const BURN_GETUP_TIME := 0.64        # burn.gd GETUP_TIMES
var burns: Array = []        # [{"enemy", "node", "rosa_fx"}]


func is_burning(e: Node) -> bool:
	return is_instance_valid(e) and e.has_meta("burn_node") and is_instance_valid(e.get_meta("burn_node"))


func _burn_kind(e: Node) -> StringName:
	var arch := str(e.get("archetype_id")) if "archetype_id" in e else "standard"
	match arch:
		"speed": return &"Speed"
		"heavy": return &"Heavy"
		"knife": return &"Knife"
		"blocker": return &"Blocker"
		"acrobat": return &"Acrobat"
		"charger": return &"Charger"
		"bottle": return &"Bottle"
	return &"Standard"


# How long this enemy's face-up get-up takes after the burn (7-frame rival
# get-ups use their own recovery time; classic thugs 0.64 s).
func burn_getup_time(e: Node) -> float:
	return BurnScript.getup_total(_burn_kind(e))


# One fire hit: damage plus the burn reaction. Returns true if it KO'd.
func _fire_fx(e: Node2D) -> void:
	if is_instance_valid(fx) and is_instance_valid(e):
		fx.embers(e.position)
	if current_level == 5 and is_instance_valid(level2_street) and is_instance_valid(e):
		level2_street.melt_near(e.position)


func fire_strike(e: Sprite2D, dmg: int, push_dir: int, green: bool = false, attack_id: Variant = null) -> bool:
	if not is_instance_valid(e) or not enemies.has(e):
		return false
	var rank := str(e.get_meta("rank", "normal"))
	var aid: Variant = attack_id if attack_id != null else next_attack_id("fire")
	_fire_fx(e)
	if is_burning(e):
		return hit_enemy(e, dmg, false) if dmg > 0 else false
	if rank == "boss" or rank == "miniboss" or e.has_method("is_boss_body"):
		if dmg > 0:
			return apply_reaction_strike(e, "lean", push_dir, dmg, {"attack_id": aid, "lean_level": 1, "breaks_armor": true})
		return false
	if e.has_method("is_crab") and e.is_crab():
		# Crabs have a burn loop of their own (Crimson Coast kit) instead of the
		# 24-frame human burn: knocked down, smouldering for a moment.
		if e.has_method("untargetable") and e.untargetable():
			return false
		e.crab_burn(green)
		var cb := wave_bounds()
		var at := e.position
		var stick := str(e.get("archetype_id")) == "stick"
		var landed := apply_reaction_strike(e, "knockdown", push_dir, dmg, {
			"attack_id": aid, "wall": cb.y if push_dir > 0 else cb.x,
			"duration": 0.9, "fall_duration": 0.14, "allow_grounded": true, "breaks_armor": true,
		})
		# A Butter Stick beaten with fire melts into a slick.
		if stick and current_level == 5 and (not is_instance_valid(e) or int(e.get_meta("life", 0)) <= 0) and is_instance_valid(level2_street):
			level2_street.add_slick(at.x, at.y)
		return landed
	var bounds := wave_bounds()
	var ko: bool = apply_reaction_strike(e, "knockdown", push_dir, dmg, {
		"attack_id": aid,
		"wall": bounds.y if push_dir > 0 else bounds.x,
		"duration": BURN_TIME + burn_getup_time(e),
		"fall_duration": 0.14,
		"allow_grounded": true,
		"breaks_armor": true,
	})
	start_burn(e, push_dir, green)
	return ko


func start_burn(e: Sprite2D, push_dir: int, green: bool) -> void:
	if not is_instance_valid(e) or is_burning(e):
		return
	if e.has_meta("afterburn") and is_instance_valid(e.get_meta("afterburn")):
		e.get_meta("afterburn").extinguish()
	fx_status("fire", e)
	var b: Node2D = BurnScript.new()
	b.kind = _burn_kind(e)
	var own_getup := "res://enemies/%s/burn_getup.png" % str(e.get("art_id")) if "art_id" in e and not str(e.get("art_id")).is_empty() else ""
	if not own_getup.is_empty() and ResourceLoader.exists(own_getup):
		b.getup_tex = load(own_getup)
	b.green = green
	b.z_index = 3                       # above the fire streams
	b.scale = Vector2(1.0 if push_dir >= 0 else -1.0, 1.0)   # the art falls away to the right
	e.add_child(b)
	# After add_child: NOTIFICATION_READY re-enables _process, which made the
	# burn run twice a frame (double speed). step_burns steps it.
	b.set_process(false)
	e.set_meta("burn_node", b)
	e.self_modulate.a = 0.0             # hide only the enemy's own sprite
	var rosa_fx: Node = e.get_meta("fire") if e.has_meta("fire") else null
	if is_instance_valid(rosa_fx):
		rosa_fx.visible = false
	burns.append({"enemy": e, "node": b, "rosa_fx": rosa_fx, "green": green,
		"dir": 1 if push_dir >= 0 else -1, "start_x": e.position.x})


func step_burns(dt: float) -> void:
	for r in burns.duplicate():
		# Untyped first: a freed enemy can't be assigned to a typed variable.
		var e_any = r["enemy"]
		var b_any = r["node"]
		if not is_instance_valid(e_any) or not is_instance_valid(b_any):
			burns.erase(r)
			continue
		var e: Sprite2D = e_any
		var b: Node2D = b_any
		b._process(dt)
		_burn_push(r, float(b.age))
		var lying := _burn_still_lying(e)
		b.getup = not lying
		var age := float(b.age)
		var rx_on: bool = e.reaction != null and e.reaction.is_active() if "reaction" in e else false
		# Safety net: if anything ever frees a living burning enemy before the
		# burn is done, end the burn now so a burning silhouette never walks.
		if not lying and not rx_on and enemies.has(e) and age < BURN_TIME:
			_end_burn(r)
			continue
		if not lying and (age >= BURN_TIME + burn_getup_time(e) or (age >= BURN_TIME and not rx_on)):
			# The burn played the get-up, so the enemy is standing now: end its
			# knockdown too, or its own face-down lie and kneel would replay.
			if rx_on and not e.reaction.defeated:
				e.reaction._finish_recovery()
			_end_burn(r)


# Fire knocks the body back 1.5 character widths, timed to the burn art: the
# slide runs while the body is airborne (frames 0-20) and stops on the landing
# frame. Fast off the hit, easing into the landing. Walls stop it.
const BURN_PUSH := 112.0              # 1.5 x the standard thug's 75 px body width
const BURN_AIR_TIME: float = BurnScript.AIR_TIME   # burn art lands on frame 20


# The burn art lands the body face up; it then gets up face up with the burn's
# own get-up frames and hands back standing. A KO'd body keeps lying face up
# (the burn's last frame) while it fades.
func _burn_still_lying(e: Sprite2D) -> bool:
	var rx = e.reaction if "reaction" in e else null
	return rx != null and rx.defeated


func _burn_push(r: Dictionary, age: float) -> void:
	var e: Sprite2D = r["enemy"]
	var u := clampf(age / BURN_AIR_TIME, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - u, 1.6)
	var dist := BURN_PUSH * absf(e.scale.y) * ease
	var x: float = float(r["start_x"]) + float(r["dir"]) * dist
	if e.get_meta("entered", false):
		var bounds := wave_bounds()
		x = clampf(x, bounds.x, bounds.y)
	e.position.x = x


func _end_burn(r: Dictionary) -> void:
	burns.erase(r)
	var e = r["enemy"]
	if is_instance_valid(r["node"]):
		r["node"].queue_free()
	if is_instance_valid(e):
		e.self_modulate.a = 1.0
		e.remove_meta("burn_node")
		var fx = r["rosa_fx"]
		if is_instance_valid(fx):
			fx.visible = true
		elif enemies.has(e) and r.get("node_done", true):
			start_afterburn(e, bool(r.get("green", false)))


# After getting up from the burn the enemy smoulders for a few seconds (orange,
# or green if Rosa lit it). Skipped while Rosa's own flames are still on it.
const AfterburnScript := preload("res://burn/afterburn.gd")


func start_afterburn(e: Sprite2D, green: bool) -> void:
	if not is_instance_valid(e):
		return
	var a: Node2D = e.get_meta("afterburn") if e.has_meta("afterburn") else null
	if not is_instance_valid(a):
		a = AfterburnScript.new()
		e.add_child(a)
		e.set_meta("afterburn", a)
	a.ignite(green)


func is_afterburning(e: Node) -> bool:
	return is_instance_valid(e) and e.has_meta("afterburn") and is_instance_valid(e.get_meta("afterburn")) and e.get_meta("afterburn").is_burning_now()


func clear_burns() -> void:
	for r in burns.duplicate():
		_end_burn(r)
	burns.clear()


# Mags' flame sword: the finishing slash (strike 3) sets regular enemies alight
# with the burn reaction in place of the plain launch. The burn's own lift plays
# the launch. Strikes 1-2 stay normal sword hits; bosses keep the launch rules.
var mags_flame_burn := true   # tests of the plain launch physics switch this off


func _mags_flame_burns(e: Sprite2D) -> bool:
	if not mags_flame_burn or not is_instance_valid(e):
		return false
	var rank := str(e.get_meta("rank", "normal"))
	return rank != "boss" and rank != "miniboss" and not e.has_method("is_boss_body")
