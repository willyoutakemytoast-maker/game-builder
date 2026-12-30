extends Node2D
# Inside-the-club and coast zones: one 2560 x 496 backdrop per zone, upper
# left at (0, 44), floor from local y 330 (screen 374) down.
#   Level 2 (Level-2-Backdrops kit): dance floor, VIP lounge, boiler room.
#   Level 3 (Crimson Coast kit, res://Level3): Devil's Boardwalk, Shipwreck
#   Beach, the Boiling Lagoon.
#
# Hazards (all hit heroes and enemies alike; the host applies the hits):
#   Level 2 Zone 1 shock floor: the kit's shock_tile.png, eight 80 x 55
#     frames at 8 fps, a tile at (80 * column, 330 + 55 * lane). Frames 0-2
#     warn (frame 2 held 0.25 s more), 3-6 discharge, 7 fades.
#   Level 3 Zone 2 surf: the lane is marked for 1 s, then a wave rolls in from
#     the right (390 px/s, 3.25 s). Every 5.3 s during a wave.
#   Level 3 Zone 3 steam: a patch by the hero is marked for 1 s, then erupts
#     (live for 0.68 s). Every 3.6 s during a wave.
#   Level 4 (Lemon kit, res://Level4), a flashing oval marks each one 1.05 s
#   ahead, by the hero, during waves:
#     Zone 1 falling fruit (every 4.4 s): Sour on impact (0.23 s).
#     Zone 2 hydraulic press (every 5.7 s): 2 damage and a knockdown (0.23 s);
#       four conveyor belts, each across all three lanes, push fighters
#       along at 59 px/s.
#     Zone 3 dripping pipe (every 4.8 s): an acid pool, Sour for 1.64 s.
#     Broken dispensers and barrels leave an acid pool too (add_pool).
#   Level 5 (Butter kit, res://Level5), marked 0.82 s ahead by the hero:
#     butter slicks (5.2 s): the host makes fighters skid or trip on them;
#       Bowman's Holy Light freezes the slicks on screen into ice (freeze_view),
#       which blocks the way for 4.1 s, then melts back into butter;
#     Zone 1 drops slicks (every 5 s);
#     Zone 2 alternates mixer blades (roll 189 px/s for 1.7 s, 1 damage and a
#       knockdown) and cream pours (0.73 s: 1 damage and blinded);
#     Zone 3 hot spots drift 94 px/s for 2.25 s (1 damage, set enemies
#       alight), melt ice they pass and leave a slick behind.

const WIDTH := 2560
const LIMIT := WIDTH - 960
const TOP := 44.0
const FLOOR_LOCAL := 330.0
const TILE := Vector2(80, 55)
const COLS := 32
const LANES := 3
const FPS := 8.0
const WARN_HOLD := 0.25
const BACKDROPS := {
	2: {
		1: preload("res://level2/zone1/backdrop.png"),
		2: preload("res://level2/zone2/backdrop.png"),
		3: preload("res://level2/zone3/backdrop.png"),
	},
	3: {
		1: preload("res://Level3/zone1/backdrop.png"),
		2: preload("res://Level3/zone2/backdrop.png"),
		3: preload("res://Level3/zone3/backdrop.png"),
	},
	4: {
		1: preload("res://Level4/zone1/backdrop.png"),
		2: preload("res://Level4/zone2/backdrop.png"),
		3: preload("res://Level4/zone3/backdrop.png"),
	},
	5: {
		1: preload("res://Level5/zone1/backdrop.png"),
		2: preload("res://Level5/zone2/backdrop.png"),
		3: preload("res://Level5/zone3/backdrop.png"),
	},
	6: {
		1: preload("res://Level6/zone1/backdrop.png"),
		2: preload("res://Level6/zone2/backdrop.png"),
		3: preload("res://Level6/zone3/backdrop.png"),
	},
	7: {
		1: preload("res://Level7/zone1/backdrop.png"),
		2: preload("res://Level7/zone2/backdrop.png"),
		3: preload("res://Level7/zone3/backdrop.png"),
	},
	8: {
		1: preload("res://Level8/zone1/backdrop.png"),
		2: preload("res://Level8/zone2/backdrop.png"),
		3: preload("res://Level8/zone3/backdrop.png"),
	},
}
# Level 7 (TMN kit): studio lights over the backdrop, and Snap's camera flash.
const StudioLights := preload("res://Level7/studio_lights.gd")
var studio: Node2D = null
var flash_t := 0.0
const FLASH_TIME := 0.32
# Level 6 Boneyard: Brimstone's lane, marked before he gallops through
# (the host moves him and lands the hits): {"x", "y", "dir", "t"}; t < 0 = warning.
var brim := {}
# Level 6 (Serpent kit): the animated scenery over the upper backdrop.
const InfernoSky := preload("res://Level6/inferno_sky.gd")
var sky: Node2D = null
const L5_ART := {
	"pool": preload("res://Level5/fx/pool.png"),       # 4 x 160x60, pivot (80,52)
	"ice": preload("res://Level5/fx/ice.png"),         # 4 x 160x96, pivot (80,88)
	"splash": preload("res://Level5/fx/splash.png"),   # 4 x 160x112, pivot (80,104)
	"heat": preload("res://Level5/fx/heat.png"),       # 4 x 176x96, pivot (88,88)
	"blade": preload("res://Level5/fx/blade.png"),     # 4 x 128x104, pivot (64,96)
	"pipe": preload("res://Level5/fx/pipe.png"),       # 4 x 208x220, pivot (151,211)
	"lens": preload("res://Level5/fx/lens.png"),       # 4 x 320x216, pivot (160,108)
	"cream": preload("res://Level5/fx/cream.png"),     # 4 x 80x64, pivot (40,32)
}
const L5_EVERY := {1: 5.0, 2: 4.65, 3: 4.35}
const L5_WARN := 0.82
const POOL_LIFE := 5.2
const ICE_LIFE := 4.1
const BLIND_TIME := 1.28
# Milk splats (Mark: Mario Kart ink, but milk). Kane's sheet: 6 splat shapes
# x 4 frames (impact, full, drips, thinning), 320x256 cells. Splats pop in at
# random spots, hold for BLIND_TIME, then slide down and thin out over
# MILK_DRIP. Without the sheet the old lens splats play.
const MILK_PATH := "res://Level5/fx/milk_splats.png"
const MILK_CELL := Vector2(320, 256)
const MILK_DRIP := 1.1
var milk_tex: Texture2D = null
var milk_splats: Array = []      # [{pos (screen), row, flip, delay, age}]
const L4_ART := {
	"fall": preload("res://Level4/fx/fall.png"),       # 4 x 112x112, pivot (56,104)
	"splash": preload("res://Level4/fx/splash.png"),   # 4 x 160x126, pivot (80,118)
	"pool": preload("res://Level4/fx/pool.png"),       # 4 x 160x64, pivot (80,56)
	"belt": preload("res://Level4/fx/belt.png"),       # 3 x 256x48, pivot (128,24)
	"press": preload("res://Level4/fx/press.png"),     # 3 x 160x240, pivot (80,232)
	"pipe": preload("res://Level4/fx/pipe.png"),       # 3 x 160x240, pivot (108,232)
}
const L4_EVERY := {1: 4.4, 2: 5.7, 3: 4.8}
# Zone 3 acid pipes hang from the ceiling at fixed spots [x, lane], always in
# view (Mark: they mustn't pop out of nowhere). The one nearest the hero warns
# and drips; none within reach = no drip that time.
const L4_PIPES := [[300.0, 0], [640.0, 2], [980.0, 1], [1320.0, 0], [1660.0, 2], [2000.0, 1], [2340.0, 0]]
const L4_PIPE_REACH := 260.0
# Mark: the long hanging pipes look broken. Off until Kane's drop-in ceiling
# pipe art replaces them; the drip then comes down from the top of the screen.
const L4_FIXED_PIPES := false
const L4_WARN := 1.05
# Kane's ceiling pipe drop (Mark: a short pipe comes down a little from the top
# of the screen, pours, and goes back up). Same hazard timing as before:
# warned at t<0, acid live 0..1.64.
const PIPE_DROP := preload("res://Level4/fx/pipe_drop.png")      # 6 x 160x120, origin (80,0), nozzle (80,84) when open
const ACID_STREAM := preload("res://Level4/fx/acid_stream.png")  # 4 x 48x320, tiles vertically
const ACID_SPLASH := preload("res://Level4/fx/acid_splash.png")  # 6 x 192x96, origin (96,84)
const PIPE_TOP := 44.0          # top of the play picture
const CREAM_PIPE := preload("res://Level5/fx/butter_pipe_drop.png")   # Kane: 6 x 160x120, mouth (80,84)
const CREAM_STREAM := preload("res://Level5/fx/cream_stream.png")     # Kane: 4 x 48x320, tiles; at pipe (56,78)
const ROD_TOP := preload("res://Level4/fx/press_rod_top.png")         # Kane: 58x22, join (29,22)
const ROD_SHAFT := preload("res://Level4/fx/press_rod_shaft.png")     # Kane: 36x32, tiles
const ROD_BOTTOM := preload("res://Level4/fx/press_rod_bottom.png")   # Kane: 56x18, joins (28,0)/(28,18)
const PIPE_NOZZLE := [9.0, 22.0, 40.0, 59.0, 75.0, 84.0]
const ACID_MOUTH_X := 0.0       # Kane's pipe: mouth x 58-101 = stream x-24 + cols 2-45
const ACID_MOUTH_TOP := 78.0    # Kane: stream starts 6 px inside the dark throat (pipe-fit manifest)
const ACID_W := 48.0            # the stream art at full width


# Which pipe frame shows at hazard time t (-1 = not on screen).
static func pipe_drop_frame(t: float) -> int:
	if t < -1.05 or t >= 1.65:
		return -1
	if t < -0.55:
		return clampi(int((t + 1.05) * 12.0), 0, 5)      # sliding down
	if t < 1.25:
		return 5                                       # down and pouring
	return clampi(5 - int((t - 1.25) * 15.0), 0, 5)    # back up


# Level 5 cream pour (Mark: from the ceiling like Level 4). Same hazard
# timing as before: warned from t=-0.82, live 0..0.73. The pipe slides down
# during the warning, pours, and is back up by 0.73.
static func cream_pipe_frame(t: float) -> int:
	if t < -0.82 or t >= 0.73:
		return -1
	if t < -0.32:
		return clampi(int((t + 0.82) * 12.0), 0, 5)
	if t < 0.45:
		return 5
	return clampi(5 - int((t - 0.45) * 21.0), 0, 5)


static func cream_span(t: float, floor_y: float) -> Array:
	var top := PIPE_TOP + 78.0
	if t < -0.12 or t >= 0.45:
		return []
	var bottom := floor_y if t >= 0.0 else lerpf(top, floor_y, (t + 0.12) / 0.12)
	if t > 0.33:
		top = lerpf(top, floor_y, (t - 0.33) / 0.12)
	return [top, bottom]


# Floor impact: splashes up, keeps splashing while the acid pours, then
# settles into the flat pool once the stream ends.
static func acid_splash_frame(t: float) -> int:
	if t < 0.25:
		return mini(2, int(t * 12.0))
	if t < 1.25:
		return 2 - (int(t * 8.0) % 2)
	return mini(5, 3 + int((t - 1.25) * 12.0))


# Acid column at time t: [top, bottom] screen y, or [] when not pouring.
static func acid_span(t: float, floor_y: float) -> Array:
	var top := PIPE_TOP + PIPE_NOZZLE[5]
	if t < -0.15 or t >= 1.25:
		return []
	var bottom := floor_y if t >= 0.0 else lerpf(top, floor_y, (t + 0.15) / 0.15)
	if t > 1.1:
		top = lerpf(top, floor_y, (t - 1.1) / 0.15)
	return [top, bottom]
const LANE_Y := [399.0, 450.0, 503.0]
# Zone 2 conveyors: [x, lane, direction]
const BELTS := [[470.0, 1, 1], [1020.0, 0, -1], [1450.0, 2, 1], [2060.0, 1, -1]]
const BELT_SPEED := 59.0
const BELT_BANK := preload("res://Level4/fx/belt_bank.png")   # 3 x 256x170
const SHOCK_TEX := preload("res://level2/zone1/shock_tile.png")
const SHOCK_EVERY := 3.2            # seconds between discharges while a wave is on
const PATTERNS := ["lane", "checker", "columns"]

const WAVE_TEX := preload("res://Level3/fx/wave.png")     # 4 x 224x144, pivot (112,136)
const STEAM_TEX := preload("res://Level3/fx/steam.png")   # 4 x 144x192, pivot (72,184)
const SURF_EVERY := 5.3
const STEAM_EVERY := 3.6
const HAZARD_WARN := 1.0
const SURF_SPEED := 390.0
const SURF_LIFE := 3.25
const SURF_HALF := Vector2(79.0, 27.0)
const STEAM_LIVE := 0.68
const STEAM_LIFE := 1.0
const STEAM_HALF := Vector2(34.0, 27.0)

var level := 2
var zone := 1
var backdrop: Sprite2D
var tiles_layer: Node2D           # above the backdrop, below the fighters
var top_layer: Node2D             # the press, the pipe, falling fruit: over the fighters
var clock := 0.0
# Level 4 hazards: {"type": fall/press/pipe/pool, "x", "y", "t" (from -warn), "id"}
var citrus: Array = []
var citrus_wait := 3.0
# Level 5: {"type": pool/ice/blade/pour/heat/splash, "x", "y", "t", "id", "dir"}
var butter: Array = []
var butter_wait := 3.0
var _butter_turn := 0
var blind_t := 0.0                # set by the host: cream in the eyes
var blind_at := Vector2.ZERO
var _view_left := 0.0
# Far-sky parallax (Kane's sky packs, Dec 29): when the zone's stage json has
# {"sky": {"far", "world", "scroll", "cloud"?}}, the far sky scrolls at
# `scroll` x the camera behind a world plate whose sky is cut out, and the
# world plate replaces the backdrop. Zones without it keep the one backdrop.
const StageData := preload("res://fx/stage_dressing.gd")
var far_sky: Sprite2D
var sky_cloud: Sprite2D
var sky_scroll := 0.0
var cloud_scroll := 0.25
var cloud_speed := 0.0
var cloud_x := 0.0
var cloud_y := 0.0
var cloud_span := 0.0
var rng := RandomNumberGenerator.new()

# The current shock discharge (Level 2 Zone 1).
var shock_on := false            # the floor is live (during a wave)
var shock_wait := 1.6            # until the next warning
var shock_t := -1.0              # time into the current discharge (-1 = none)
var shock_tiles: Array = []      # Vector2i(column, lane)
var shock_id := 0                # changes every discharge (one shock per victim each)
var _pattern_i := 0

# Coast hazards (Level 3): {"type", "x", "y", "t" (from -HAZARD_WARN), "id"}
var coast: Array = []
var coast_wait := 3.0
var coast_id := 0


func _ready() -> void:
	rng.randomize()
	far_sky = Sprite2D.new()
	far_sky.centered = false
	far_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	far_sky.visible = false
	add_child(far_sky)
	sky_cloud = Sprite2D.new()
	sky_cloud.centered = false
	sky_cloud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky_cloud.visible = false
	add_child(sky_cloud)
	backdrop = Sprite2D.new()
	backdrop.centered = false
	backdrop.position = Vector2(0, TOP)
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(backdrop)
	sky = InfernoSky.new()
	add_child(sky)
	studio = StudioLights.new()
	add_child(studio)
	tiles_layer = Node2D.new()
	tiles_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tiles_layer.draw.connect(_draw_tiles)
	add_child(tiles_layer)
	top_layer = Node2D.new()
	top_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_layer.z_as_relative = false
	top_layer.z_index = 4
	top_layer.draw.connect(_draw_top)
	add_child(top_layer)
	set_zone(zone)


func set_level_zone(lv: int, z: int) -> void:
	level = clampi(lv, 2, 8)
	set_zone(z)


func set_zone(z: int) -> void:
	zone = clampi(z, 1, 3)
	if is_instance_valid(backdrop):
		backdrop.texture = BACKDROPS[level][zone]
		_setup_sky()
		living = preload("res://fx/living_bg.gd").attach(self, backdrop, level, zone, living)
		if living != null:   # the living layers carry their own sky
			far_sky.visible = false
			sky_cloud.visible = false
			set_process(true)   # living layers need _process even without a sky cloud
	if is_instance_valid(sky):
		sky.visible = level == 6
		sky.set_process(level == 6)
		if level == 6:
			sky.set_stage(zone - 1)
			sky.view_left = _view_left
	if is_instance_valid(studio):
		studio.visible = level == 7
		studio.set_process(level == 7)
		if level == 7:
			studio.set_stage(zone - 1)
			studio.view_left = _view_left
	flash_t = 0.0
	shock_t = -1.0
	shock_tiles.clear()
	shock_wait = 1.6
	coast.clear()
	coast_wait = 3.0
	citrus.clear()
	citrus_wait = 3.0
	butter.clear()
	butter_wait = 3.0
	_butter_turn = 0
	blind_t = 0.0
	brim = {}
	_redraw_tiles()


var living: Node2D = null   # living-background layers, when the zone has them


func set_view(left: float) -> void:
	_view_left = clampf(left, 0.0, float(LIMIT))
	_place_sky()
	if living != null:
		living.set_view(_view_left)
	if is_instance_valid(sky):
		sky.view_left = _view_left
	if is_instance_valid(studio):
		studio.view_left = _view_left


# Reads the zone's optional "sky" entry; missing data or art = the plain backdrop.
func _setup_sky() -> void:
	far_sky.visible = false
	sky_cloud.visible = false
	set_process(false)
	var path := StageData.data_path(level, zone)
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("sky"):
		return
	var sk: Dictionary = data["sky"]
	var dir := path.get_base_dir()
	var far_path := dir.path_join(str(sk.get("far", "")))
	var world_path := dir.path_join(str(sk.get("world", "")))
	if not ResourceLoader.exists(far_path) or not ResourceLoader.exists(world_path):
		return
	far_sky.texture = load(far_path)
	backdrop.texture = load(world_path)
	sky_scroll = float(sk.get("scroll", 0.2))
	far_sky.visible = true
	var cl = sk.get("cloud", null)
	if typeof(cl) == TYPE_DICTIONARY and ResourceLoader.exists(dir.path_join(str(cl.get("file", "")))):
		sky_cloud.texture = load(dir.path_join(str(cl.get("file", ""))))
		cloud_scroll = float(cl.get("scroll", 0.25))
		cloud_speed = float(cl.get("speed", 5.0))
		cloud_y = float(cl.get("y", 20))
		cloud_x = float(cl.get("x", 600))
		cloud_span = float(sky_cloud.texture.get_width())
		sky_cloud.visible = true
		set_process(true)
	_place_sky()


# Far sky at scroll x camera (so it trails the world); pixel-snapped.
func _place_sky() -> void:
	if not is_instance_valid(far_sky) or not far_sky.visible:
		return
	far_sky.position = Vector2(roundf(_view_left * (1.0 - sky_scroll)), TOP)
	if sky_cloud.visible:
		# Screen x of the cloud: its own drift plus parallax; wraps when it
		# leaves the view so one sparse cloud keeps crossing.
		var sx := cloud_x - _view_left * cloud_scroll
		var wrap := 960.0 + cloud_span
		sx = fposmod(sx + cloud_span, wrap) - cloud_span
		sky_cloud.position = Vector2(roundf(_view_left + sx), TOP + cloud_y)


func _process(dt: float) -> void:
	if living != null and is_visible_in_tree():
		living.step(dt)
	if sky_cloud.visible:
		cloud_x -= cloud_speed * dt
		_place_sky()


func near_edge(_x: float) -> float:
	return 520.0


# ------------------------------------------------------------- shock floor

static func lane_of(y: float) -> int:
	return clampi(int(floor((y - (TOP + FLOOR_LOCAL)) / TILE.y)), 0, LANES - 1)


static func column_of(x: float) -> int:
	return clampi(int(floor(x / TILE.x)), 0, COLS - 1)


func frame() -> int:
	if shock_t < 0.0:
		return -1
	var warn_end := 3.0 / FPS + WARN_HOLD
	if shock_t < 2.0 / FPS:
		return int(shock_t * FPS)
	if shock_t < warn_end:
		return 2
	return mini(3 + int((shock_t - warn_end) * FPS), 8)


func discharging() -> bool:
	var f := frame()
	return f >= 3 and f <= 6


# live: the floor works (a wave is on). Call every frame.
func step_shock(dt: float, live: bool) -> void:
	shock_on = live and level == 2 and zone == 1
	if shock_t >= 0.0:
		shock_t += dt
		if frame() >= 8:
			shock_t = -1.0
			shock_tiles.clear()
		_redraw_tiles()
		return
	if not shock_on:
		return
	shock_wait -= dt
	if shock_wait <= 0.0:
		_start_discharge()
		shock_wait = SHOCK_EVERY


func _start_discharge() -> void:
	shock_id += 1
	shock_t = 0.0
	shock_tiles.clear()
	var c0 := column_of(_view_left)
	var c1 := mini(COLS - 1, column_of(_view_left + 959.0))
	var kind: String = PATTERNS[_pattern_i % PATTERNS.size()]
	_pattern_i += 1
	match kind:
		"lane":
			var lane := rng.randi_range(0, LANES - 1)
			for c in range(c0, c1 + 1):
				shock_tiles.append(Vector2i(c, lane))
		"checker":
			var odd := rng.randi_range(0, 1)
			for c in range(c0, c1 + 1):
				for l in LANES:
					if (c + l) % 2 == odd:
						shock_tiles.append(Vector2i(c, l))
		"columns":
			var span := c1 - c0 + 1
			var a := c0 + rng.randi_range(0, maxi(0, span / 2 - 2))
			var b := c0 + span / 2 + rng.randi_range(0, maxi(0, span / 2 - 2))
			for c in [a, a + 1, b, b + 1]:
				if c <= c1:
					for l in LANES:
						shock_tiles.append(Vector2i(c, l))
	_redraw_tiles()


# Is a fighter whose feet are at world position p standing on a live tile?
func shocks_at(p: Vector2) -> bool:
	if not discharging():
		return false
	return shock_tiles.has(Vector2i(column_of(p.x), lane_of(p.y)))


# ------------------------------------------------------------ coast hazards

# live: a wave is on. hero: the hero's feet; facing: +1 / -1.
func step_coast(dt: float, live: bool, hero: Vector2, facing: int) -> void:
	for h in coast.duplicate():
		h["t"] = float(h["t"]) + dt
		if h["type"] == "surf" and float(h["t"]) >= 0.0:
			h["x"] = float(h["x"]) - SURF_SPEED * dt
		var life := SURF_LIFE if h["type"] == "surf" else STEAM_LIFE
		if float(h["t"]) > life:
			coast.erase(h)
	if level == 3 and live and (zone == 2 or zone == 3):
		coast_wait -= dt
		if coast_wait <= 0.0:
			coast_id += 1
			if zone == 2:
				coast_wait = SURF_EVERY
				coast.append({"type": "surf", "x": _view_left + 1100.0, "y": hero.y, "t": -HAZARD_WARN, "id": coast_id})
			else:
				coast_wait = STEAM_EVERY
				var x := clampf(hero.x + facing * 38.0, _view_left + 50.0, _view_left + 900.0)
				coast.append({"type": "steam", "x": x, "y": hero.y, "t": -HAZARD_WARN, "id": coast_id})
	_redraw_tiles()


# The live hazards that would hit a fighter whose feet are at p: [ids].
func coast_hits(p: Vector2) -> Array:
	var out := []
	for h in coast:
		var t: float = h["t"]
		if t < 0.0:
			continue
		var surf: bool = h["type"] == "surf"
		if not surf and t >= STEAM_LIVE:
			continue
		var half := SURF_HALF if surf else STEAM_HALF
		if absf(p.x - float(h["x"])) < half.x and absf(p.y - float(h["y"])) < half.y:
			out.append(int(h["id"]))
	return out


# ------------------------------------------------------- Level 4 hazards

func step_citrus(dt: float, live: bool, hero: Vector2, facing: int) -> void:
	clock += dt
	for h in citrus.duplicate():
		h["t"] = float(h["t"]) + dt
		var life := 1.65 if (h["type"] == "pipe" or h["type"] == "pool") else 0.54
		if float(h["t"]) > life:
			citrus.erase(h)
	if level == 4 and live:
		citrus_wait -= dt
		if citrus_wait <= 0.0:
			citrus_wait = float(L4_EVERY[zone])
			var x := clampf(hero.x + facing * 36.0, _view_left + 68.0, _view_left + 892.0)
			if zone == 3 and L4_FIXED_PIPES:
				var best: Array = []
				var best_d := L4_PIPE_REACH
				for pp in L4_PIPES:
					var d := absf(float(pp[0]) - hero.x)
					if d < best_d and not _pipe_busy(float(pp[0])):
						best = pp
						best_d = d
				if not best.is_empty():
					_add_citrus("pipe", float(best[0]), LANE_Y[int(best[1])], L4_WARN)
			else:
				_add_citrus(["fall", "press", "pipe"][zone - 1], x, hero.y, L4_WARN)
	_redraw_tiles()


func add_pool(x: float, y: float) -> void:
	_add_citrus("pool", x, y, 0.32)


func _pipe_busy(x: float) -> bool:
	for h in citrus:
		if h["type"] == "pipe" and absf(float(h["x"]) - x) < 1.0:
			return true
	return false


func _add_citrus(kind: String, x: float, y: float, delay: float) -> void:
	coast_id += 1
	citrus.append({"type": kind, "x": x, "y": y, "t": -delay, "id": coast_id})


# Live Level 4 hazards at p: [[id, kind]] (kind "press" hits hard; the rest are Sour).
func citrus_hits(p: Vector2) -> Array:
	var out := []
	for h in citrus:
		var t: float = h["t"]
		if t < 0.0:
			continue
		var liquid: bool = h["type"] == "pipe" or h["type"] == "pool"
		if t >= (1.64 if liquid else 0.23):
			continue
		var w := 62.0 if h["type"] == "press" else (54.0 if liquid else 45.0)
		if absf(p.x - float(h["x"])) < w and absf(p.y - float(h["y"])) < 26.0:
			out.append([int(h["id"]), str(h["type"])])
	return out


# Zone 2 conveyor push at p (px/s along x).
func belt_push(p: Vector2) -> float:
	if level != 4 or zone != 2:
		return 0.0
	# Each belt is a band across all three lanes (Mark: floor hazards span
	# the whole floor, so they can't be side-stepped by changing lanes).
	for b in BELTS:
		if absf(p.x - float(b[0])) < 117.0 and p.y >= LANE_Y[0] - 26.0 and p.y <= LANE_Y[2] + 26.0:
			return float(b[2]) * BELT_SPEED
	return 0.0


# --------------------------------------------------------- Level 5 hazards

func step_butter(dt: float, live: bool, hero: Vector2, facing: int) -> void:
	for h in butter.duplicate():
		h["t"] = float(h["t"]) + dt
		var t: float = h["t"]
		if t < 0.0:
			continue
		match str(h["type"]):
			"splash":
				if t > 0.42:
					butter.erase(h)
			"pool":
				if t > POOL_LIFE:
					butter.erase(h)
			"ice":
				if t > ICE_LIFE:
					melt(h)
			"blade", "heat":
				var blade: bool = h["type"] == "blade"
				h["x"] = float(h["x"]) + float(h["dir"]) * (189.0 if blade else 94.0) * dt
				if not blade:
					for piece in butter.duplicate():
						if piece["type"] == "ice" and absf(float(piece["x"]) - float(h["x"])) < 82.0 and absf(float(piece["y"]) - float(h["y"])) < 23.0:
							melt(piece)
				if t > (1.7 if blade else 2.25):
					butter.erase(h)
					if not blade:
						add_slick(float(h["x"]), float(h["y"]))
			"pour":
				if t > 0.73:
					butter.erase(h)
	if level == 5 and live:
		butter_wait -= dt
		if butter_wait <= 0.0:
			butter_wait = float(L5_EVERY[zone])
			var x := clampf(hero.x + facing * (36.0 if zone == 1 else 85.0), _view_left + 76.0, _view_left + 884.0)
			var kind: String = ["pool", "blade" if _butter_turn % 2 == 0 else "pour", "heat"][zone - 1]
			_butter_turn += 1
			add_butter_hazard(kind, x, hero.y, L5_WARN)
	blind_t = maxf(0.0, blind_t - dt)
	for m in milk_splats.duplicate():
		m["age"] = float(m["age"]) + dt
		if float(m["age"]) - float(m["delay"]) > BLIND_TIME + MILK_DRIP:
			milk_splats.erase(m)
	if flash_t > 0.0:
		flash_t = maxf(0.0, flash_t - dt)
	_redraw_tiles()


func add_butter_hazard(kind: String, x: float, y: float, delay: float) -> void:
	coast_id += 1
	butter.append({"type": kind, "x": x, "y": y, "t": -delay, "id": coast_id,
		"dir": 1.0 if x < _view_left + 480.0 else -1.0})


# A butter slick (or a fresh one where one already lies).
func add_slick(x: float, y: float) -> void:
	for h in butter:
		if h["type"] == "pool" and absf(x - float(h["x"])) < 56.0 and absf(y - float(h["y"])) < 25.0:
			h["t"] = 0.0
			return
	add_butter_hazard("pool", x, y, 0.0)
	add_butter_hazard("splash", x, y, 0.0)


func melt(h: Dictionary) -> void:
	h["type"] = "pool"
	h["t"] = 0.0
	coast_id += 1
	h["id"] = coast_id               # a fresh slick: anyone can slip on it again
	add_butter_hazard("splash", float(h["x"]), float(h["y"]), 0.0)


# Bowman's Holy Light: slicks on screen freeze into ice. Returns how many.
func freeze_view() -> int:
	var n := 0
	for h in butter:
		if h["type"] == "pool" and float(h["t"]) >= 0.0 and absf(float(h["x"]) - _view_left - 480.0) < 485.0:
			h["type"] = "ice"
			h["t"] = 0.0
			n += 1
	return n


# Fire near ice melts it back into butter.
func melt_near(p: Vector2, radius: float = 82.0) -> void:
	for h in butter.duplicate():
		if h["type"] == "ice" and absf(float(h["x"]) - p.x) < radius and absf(float(h["y"]) - p.y) < 26.0:
			melt(h)


# The slick under feet at p (id), or -1. Enemies use a slightly smaller patch.
func pool_at(p: Vector2, hero: bool = true) -> int:
	for h in butter:
		if h["type"] == "pool" and float(h["t"]) >= 0.0:
			if absf(p.x - float(h["x"])) < (58.0 if hero else 52.0) and absf(p.y - float(h["y"])) < (20.0 if hero else 22.0):
				return int(h["id"])
	return -1


# Would moving from `from` to x `to_x` walk into ice? (Ice blocks the way.)
func ice_blocks(from: Vector2, to_x: float) -> bool:
	for h in butter:
		if h["type"] != "ice" or absf(float(h["y"]) - from.y) > 22.0:
			continue
		var ix: float = h["x"]
		if absf(to_x - ix) < 57.0 and absf(to_x - ix) < absf(from.x - ix):
			return true
	return false


# Live blades, pours and hot spots at p: [[id, kind]].
func butter_hits(p: Vector2) -> Array:
	var out := []
	for h in butter:
		var t: float = h["t"]
		var kind: String = h["type"]
		if t < 0.0 or not kind in ["blade", "pour", "heat"]:
			continue
		var w := 54.0 if kind == "blade" else (59.0 if kind == "heat" else 36.0)
		if absf(p.x - float(h["x"])) < w and absf(p.y - float(h["y"])) < 24.0:
			out.append([int(h["id"]), kind])
	return out


func blind(at: Vector2) -> void:
	blind_t = BLIND_TIME
	blind_at = at
	if milk_tex == null and ResourceLoader.exists(MILK_PATH):
		milk_tex = load(MILK_PATH)
	if milk_tex != null:
		milk_splats.clear()
		# Spread like Blooper ink: a loose 4 x 2 grid over the screen, one
		# splat per slot with jitter, 5-7 of the 8 slots used.
		var slots: Array = []
		for gx in 4:
			for gy in 2:
				slots.append(Vector2(130.0 + gx * 233.0, 140.0 + gy * 200.0))
		slots.shuffle()
		var n := randi_range(5, 7)
		for i in n:
			var sx: float = slots[i].x + randf_range(-60.0, 60.0)
			var sy: float = slots[i].y + randf_range(-45.0, 45.0)
			milk_splats.append({"pos": Vector2(sx, sy), "row": randi() % 6, "flip": randf() < 0.5,
				"delay": float(i) * 0.05, "age": 0.0, "scale": 1.0})


func _draw_butter_floor() -> void:
	for h in butter:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		if t < 0.0 and h["type"] != "splash":
			_oval(x, y, 56.0)
			continue
		match str(h["type"]):
			"pool":
				var pa := clampf(t / 0.1, 0.0, 1.0) * clampf((POOL_LIFE - t) / 0.4, 0.0, 1.0)
				tiles_layer.draw_texture_rect_region(L5_ART["pool"], Rect2(Vector2(x - 80, y + 8 - 52), Vector2(160, 60)), Rect2((int(t * 7.0) % 4) * 160, 0, 160, 60), Color(1, 1, 1, pa))
			"ice":
				tiles_layer.draw_texture_rect_region(L5_ART["ice"], Rect2(Vector2(x - 80, y - 88), Vector2(160, 96)), Rect2((int(t * 7.0) % 4) * 160, 0, 160, 96))
				if t < 0.4:
					for k in 11:
						var j := t * 160.0
						tiles_layer.draw_rect(Rect2(x + cos(k * 2.4) * j, y - 36.0 + sin(k * 2.4) * j, 5, 4), Color("c7ffff"))
			"splash":
				tiles_layer.draw_texture_rect_region(L5_ART["splash"], Rect2(Vector2(x - 80, y - 104), Vector2(160, 112)), Rect2(mini(3, int(t * 10.0)) * 160, 0, 160, 112), Color(1, 1, 1, clampf((0.42 - t) / 0.15, 0.0, 1.0)))
			"heat":
				tiles_layer.draw_texture_rect_region(L5_ART["heat"], Rect2(Vector2(x - 88, y + 12 - 88), Vector2(176, 96)), Rect2((int(t * 9.0) % 4) * 176, 0, 176, 96), Color(1, 1, 1, clampf((2.25 - t) / 0.3, 0.0, 1.0)))
			"blade":
				tiles_layer.draw_texture_rect_region(L5_ART["blade"], Rect2(Vector2(x - 64, y - 96), Vector2(128, 104)), Rect2((int(t * 15.0) % 4) * 128, 0, 128, 104), Color(1, 1, 1, clampf((1.7 - t) / 0.25, 0.0, 1.0)))


# Kane's press rod: top collar at the ceiling, shaft tiled down, bottom
# coupling on the press head. Short spans clip the shaft (never stretch).
func _draw_press_rod(x: float, top_y: float, head_y: float) -> void:
	var span := head_y - top_y
	if span <= 0.0:
		return
	var shaft_from := top_y + 22.0
	var shaft_to := head_y - 18.0
	var yy := shaft_from
	while yy < shaft_to - 0.5:
		var seg := minf(32.0, shaft_to - yy)
		top_layer.draw_texture_rect_region(ROD_SHAFT, Rect2(Vector2(roundf(x - 18.0), roundf(yy)), Vector2(36, seg)), Rect2(0, 0, 36, seg))
		yy += seg
	top_layer.draw_texture(ROD_BOTTOM, Vector2(roundf(x - 28.0), roundf(maxf(top_y, head_y - 18.0))))
	top_layer.draw_texture(ROD_TOP, Vector2(roundf(x - 29.0), roundf(top_y)))


func _draw_butter_top() -> void:
	for h in butter:
		if h["type"] != "pour":
			continue
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		var qf := cream_pipe_frame(t)
		if qf >= 0:
			top_layer.draw_texture_rect_region(CREAM_PIPE, Rect2(Vector2(x - 80, PIPE_TOP), Vector2(160, 120)), Rect2(qf * 160, 0, 160, 120))
		var span := cream_span(t, y)
		if not span.is_empty():
			var sf := int(t * 12.0 + 8.0) % 4
			var yy: float = span[0]
			while yy < float(span[1]) - 0.5:
				var seg := minf(320.0, float(span[1]) - yy)
				top_layer.draw_texture_rect_region(CREAM_STREAM, Rect2(Vector2(x - 24.0, yy), Vector2(48, seg)), Rect2(sf * 48, 0, 48, seg))
				yy += seg
	if milk_tex != null and not milk_splats.is_empty():
		_draw_milk()
	elif blind_t > 0.0:
		# Cream on the lens: blobs slide down over the top of the screen.
		var edge := clampf(minf((BLIND_TIME - blind_t) * 7.0, blind_t * 4.0), 0.0, 1.0)
		for j in 4:
			var lx := _view_left + 65.0 + j * 280.0
			var ly := float(roundi(-142.0 + edge * (247.0 + (j % 2) * 39.0)))
			top_layer.draw_set_transform(Vector2(lx, ly), 0.0, Vector2(-1.0 if j % 2 == 1 else 1.0, 1.0))
			top_layer.draw_texture_rect_region(L5_ART["lens"], Rect2(Vector2(-160, -108), Vector2(320, 216)), Rect2((3 if j % 2 == 0 else 2) * 320, 0, 320, 216))
			top_layer.draw_set_transform(Vector2.ZERO)
		for j in 8:
			var k := Vector2.from_angle(j * 2.4)
			var c := blind_at + Vector2(175.0 * k.x, -119.0 + 90.0 * k.y + 56.0 * (1.0 - blind_t))
			top_layer.draw_texture_rect_region(L5_ART["cream"], Rect2(c - Vector2(40, 32), Vector2(80, 64)), Rect2((1 + j % 2) * 80, 0, 80, 64))


func _draw_milk() -> void:
	for m in milk_splats:
		var a: float = float(m["age"]) - float(m["delay"])
		if a < 0.0:
			continue
		var f := 1
		var sc: float = m["scale"]
		var slide := 0.0
		var alpha := 1.0
		if a < 0.09:
			f = 0
			sc *= lerpf(0.6, 1.0, a / 0.09)          # pops onto the lens
		elif a > BLIND_TIME:
			var u := clampf((a - BLIND_TIME) / MILK_DRIP, 0.0, 1.0)
			f = 2 if u < 0.5 else 3
			slide = 70.0 * u * u                       # runs down the screen
			alpha = 1.0 - clampf((u - 0.55) / 0.45, 0.0, 1.0)
		var c: Vector2 = Vector2(_view_left, 0.0) + m["pos"] + Vector2(0, slide)
		var size := MILK_CELL * sc
		top_layer.draw_set_transform(c, 0.0, Vector2(-1.0 if m["flip"] else 1.0, 1.0))
		top_layer.draw_texture_rect_region(milk_tex, Rect2(-size * 0.5, size), Rect2(Vector2(f * MILK_CELL.x, int(m["row"]) * MILK_CELL.y), MILK_CELL), Color(1, 1, 1, alpha))
		top_layer.draw_set_transform(Vector2.ZERO)


func _redraw_tiles() -> void:
	if is_instance_valid(tiles_layer):
		tiles_layer.queue_redraw()
	if is_instance_valid(top_layer):
		top_layer.queue_redraw()


func _oval(cx: float, y: float, w: float) -> void:
	for i in 42:
		var a := float(i) * TAU / 42.0
		var col := Color("ffef4a") if int(clock * 8.0) % 2 else Color("f15a11")
		tiles_layer.draw_rect(Rect2(cx + cos(a) * w, y + 13.0 * sin(a), 5, 3), col)


func _draw_citrus_floor() -> void:
	if level == 4 and zone == 3 and L4_FIXED_PIPES:
		for pp in L4_PIPES:
			var px: float = pp[0]
			if _pipe_busy(px):
				continue                      # the active one is drawn on top
			var py: float = LANE_Y[int(pp[1])]
			tiles_layer.draw_rect(Rect2(px - 70, 44, 27, maxf(0.0, py - 263.0)), Color("162b23"))
			tiles_layer.draw_rect(Rect2(px - 64, 44, 6, maxf(0.0, py - 263.0)), Color("588531"))
			tiles_layer.draw_texture_rect_region(L4_ART["pipe"], Rect2(Vector2(px - 108, py - 232), Vector2(160, 240)), Rect2(0, 0, 160, 240))
	if level == 4 and zone == 2:
		for b in BELTS:
			var bx: float = b[0]
			var d: int = int(b[2])
			var f := int(clock * 8.0) % 3
			# Kane's belt bank: one machine across all three lanes (screen y 375-545).
			tiles_layer.draw_set_transform(Vector2(bx, 375.0), 0.0, Vector2(-1.0 if d < 0 else 1.0, 1.0))
			tiles_layer.draw_texture_rect_region(BELT_BANK, Rect2(Vector2(-128, 0), Vector2(256, 170)), Rect2(f * 256, 0, 256, 170))
			tiles_layer.draw_set_transform(Vector2.ZERO)
	for h in citrus:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		if t < 0.0:
			_oval(x, y, 62.0 if h["type"] == "press" else 46.0)
		match str(h["type"]):
			"fall":
				if t >= 0.0:
					tiles_layer.draw_texture_rect_region(L4_ART["splash"], Rect2(Vector2(x - 80, y - 118), Vector2(160, 126)), Rect2(mini(3, int(t * 8.0)) * 160, 0, 160, 126), Color(1, 1, 1, clampf((0.54 - t) / 0.2, 0.0, 1.0)))
			"pipe":
				if t >= 0.0:
					var sa := clampf((1.65 - t) / 0.3, 0.0, 1.0)
					var sf := acid_splash_frame(t)
					tiles_layer.draw_texture_rect_region(ACID_SPLASH, Rect2(Vector2(x - 96, y - 84), Vector2(192, 96)), Rect2(sf * 192, 0, 192, 96), Color(1, 1, 1, sa))
			"pool":
				if t >= 0.0:
					var pa := clampf(t / 0.1, 0.0, 1.0) * clampf((1.65 - t) / 0.3, 0.0, 1.0)
					tiles_layer.draw_texture_rect_region(L4_ART["pool"], Rect2(Vector2(x - 80, y + 9 - 56), Vector2(160, 64)), Rect2((int(t * 9.0) % 4) * 160, 0, 160, 64), Color(1, 1, 1, pa))


func flash() -> void:
	flash_t = FLASH_TIME


func _draw_top() -> void:
	if flash_t > 0.0:
		# Snap's flash: the whole picture goes white, then fades.
		var peak := 0.3 if preload("res://game_state.gd").reduced_flash else 0.85
		top_layer.draw_rect(Rect2(_view_left, 0, 960, 540), Color(1, 1, 0.96, peak * flash_t / FLASH_TIME))
	_draw_butter_top()
	for h in citrus:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		match str(h["type"]):
			"fall":
				if t < 0.0:
					var fy := y - 477.0 * minf(1.0, absf(t) / 0.72)
					top_layer.draw_texture_rect_region(L4_ART["fall"], Rect2(Vector2(x - 56, fy - 104), Vector2(112, 112)), Rect2((int(clock * 9.0) % 4) * 112, 0, 112, 112))
			"press":
				var dist := clampf(maxf((-t - 0.01) * 3.5, (t - 0.21) * 3.4), 0.0, 1.0)
				var v := y - 217.0 * dist
				_draw_press_rod(x, 44.0, 44.0 + maxf(0.0, v - 93.0))
				var pf := 2 - roundi(dist * 2.0)
				top_layer.draw_texture_rect_region(L4_ART["press"], Rect2(Vector2(x - 80, v - 232), Vector2(160, 240)), Rect2(pf * 160, 0, 160, 240))
			"pipe":
				# Mark: the acid comes out of the pipe, in front of it. The pipe
				# draws first; the stream, as wide as the mouth and centred on it,
				# starts in the opening and pours over the front lip.
				var span := acid_span(t, y)
				var sf := int(clock * 12.0) % 4
				var sx := x + ACID_MOUTH_X - ACID_W * 0.5
				var qf := pipe_drop_frame(t)
				if qf >= 0:
					top_layer.draw_texture_rect_region(PIPE_DROP, Rect2(Vector2(x - 80, PIPE_TOP), Vector2(160, 120)), Rect2(qf * 160, 0, 160, 120))
				if not span.is_empty():
					var yy: float = span[0]
					if yy <= PIPE_TOP + PIPE_NOZZLE[5] + 0.5:
						yy = PIPE_TOP + ACID_MOUTH_TOP
					while yy < float(span[1]) - 0.5:
						var seg := minf(320.0, float(span[1]) - yy)
						top_layer.draw_texture_rect_region(ACID_STREAM, Rect2(Vector2(sx, yy), Vector2(ACID_W, seg)), Rect2(sf * 48, 0, 48, seg))
						yy += seg


func _draw_brim() -> void:
	if brim.is_empty():
		return
	var t: float = brim["t"]
	var y: float = brim["y"]
	var d: float = brim["dir"]
	if t < 0.0:
		# The lane lights up: chevrons run the way he'll come, brighter as he nears.
		var heat := clampf(1.0 + t / 1.2, 0.25, 1.0)
		var step := int(fposmod(-t * 9.0, 2.0))
		for i in 17:
			var cx := _view_left + 30.0 + i * 58.0
			var lit := (i + step) % 2 == 0
			var col := Color(1.0, 0.45 + 0.35 * float(lit), 0.1, (0.35 + 0.5 * float(lit)) * heat)
			for k in 4:
				var off := float(k) * d
				tiles_layer.draw_rect(Rect2(cx + off * 3.0, y - 9.0 + k * 2.0, 4, 2), col)
				tiles_layer.draw_rect(Rect2(cx + off * 3.0, y + 7.0 - k * 2.0, 4, 2), col)
		tiles_layer.draw_rect(Rect2(_view_left, y - 1, 960, 2), Color(1.0, 0.3, 0.05, 0.35 * heat))
	else:
		# The moving shadow under the horse, kept apart from the sprite.
		var x: float = brim["x"]
		for k in 3:
			var w := 74.0 - k * 16.0
			tiles_layer.draw_rect(Rect2(x - w, y - 4 + k * 2 - 2, w * 2.0, 6 - k * 2), Color(0, 0, 0, 0.22))
		for k in 5:
			var ex := x - d * (70.0 + k * 22.0)
			tiles_layer.draw_rect(Rect2(ex, y - 3 - (k % 2) * 3, 3, 3), Color(1.0, 0.55 - k * 0.08, 0.1, 0.8 - k * 0.14))


func _draw_tiles() -> void:
	_draw_brim()
	_draw_citrus_floor()
	_draw_butter_floor()
	var f := frame()
	if f >= 0 and f <= 7:
		for tl in shock_tiles:
			var at := Vector2(tl.x * TILE.x, TOP + FLOOR_LOCAL + tl.y * TILE.y)
			tiles_layer.draw_texture_rect_region(SHOCK_TEX, Rect2(at, TILE), Rect2(f * TILE.x, 0, TILE.x, TILE.y))
	for h in coast:
		var t: float = h["t"]
		var x: float = h["x"]
		var y: float = h["y"]
		if h["type"] == "surf":
			if t < 0.0:
				# The lane lights up with chevrons rolling in from the right.
				var shift := int(-t * 80.0) % 40
				for i in range(int(_view_left) + 12, int(_view_left) + 950, 40):
					var j := i + shift
					for a in 5:
						tiles_layer.draw_rect(Rect2(j + a * 2, y - a * 2, 3, 3), Color("87f5fe"))
						tiles_layer.draw_rect(Rect2(j + a * 2, y + a * 2, 3, 3), Color("87f5fe"))
			else:
				var wf := int(t * 9.0) % 4
				var wa := clampf(t / 0.12, 0.0, 1.0) * clampf((SURF_LIFE - t) / 0.4, 0.0, 1.0)
				tiles_layer.draw_texture_rect_region(WAVE_TEX, Rect2(Vector2(x - 112, y - 136), Vector2(224, 144)), Rect2(wf * 224, 0, 224, 144), Color(1, 1, 1, wa))
		else:
			if t < 0.0:
				var col := Color("ffbd59") if int(t * 8.0) % 2 == 0 else Color("f25520")
				for i in 30:
					var a2 := float(i) * TAU / 30.0
					tiles_layer.draw_rect(Rect2(x + cos(a2) * 41.0, y + 12.0 * sin(a2), 4, 2), col)
			var sf := 0 if t < 0.0 else (1 if t < 0.16 else (2 if t < STEAM_LIVE else 3))
			var sa := clampf((STEAM_LIFE - t) / 0.3, 0.0, 1.0)
			tiles_layer.draw_texture_rect_region(STEAM_TEX, Rect2(Vector2(x - 72, y - 184), Vector2(144, 192)), Rect2(sf * 144, 0, 144, 192), Color(1, 1, 1, sa))
